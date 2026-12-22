import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'goldberg_account_avatar.dart';
import 'goldberg_capabilities.dart';
import 'offline_patch_backup.dart';
import 'patch_ini.dart';

enum GoldbergSettingsFormat { ini, json, text }

enum GoldbergSettingsCategory {
  main,
  user,
  app,
  overlay,
  achievements,
  stats,
  items,
  mods,
  leaderboards,
  controller,
  network,
  metadata,
}

class GoldbergSettingsFileSpec {
  const GoldbergSettingsFileSpec({
    required this.path,
    required this.templatePath,
    required this.format,
    required this.category,
  });

  /// POSIX relative path below the game's `steam_settings` directory.
  final String path;

  /// Relative path below the official package's `steam_settings.EXAMPLE`.
  final String templatePath;
  final GoldbergSettingsFormat format;
  final GoldbergSettingsCategory category;
}

class GoldbergSettingsDocument {
  GoldbergSettingsDocument._({
    required this.spec,
    required this.rawText,
    required this.templateText,
    required this.existsOnDisk,
    required this.originalText,
  });

  final GoldbergSettingsFileSpec spec;
  final String rawText;
  final String templateText;
  final bool existsOnDisk;
  final String originalText;

  String get path => spec.path;
  GoldbergSettingsFormat get format => spec.format;
  GoldbergSettingsCategory get category => spec.category;
  bool get isDirty => rawText != originalText;

  /// Decodes JSON while retaining [rawText] as the authoritative editable form.
  Object? get jsonValue {
    if (format != GoldbergSettingsFormat.json) {
      throw StateError('$path is not a JSON document.');
    }
    return jsonDecode(rawText);
  }

  /// Parses INI values for structured editing. Use [withIniEntries] to update
  /// selected values while preserving comments and unrelated lines.
  List<PatchIniEntry> get iniEntries {
    if (format != GoldbergSettingsFormat.ini) {
      throw StateError('$path is not an INI document.');
    }
    return readPatchIniEntries(rawText);
  }

  GoldbergSettingsDocument withRawText(String text) =>
      GoldbergSettingsDocument._(
        spec: spec,
        rawText: text,
        templateText: templateText,
        existsOnDisk: existsOnDisk,
        originalText: originalText,
      );

  GoldbergSettingsDocument withIniEntries(Iterable<PatchIniEntry> entries) =>
      withRawText(updatePatchIniEntries(rawText, entries));

  GoldbergSettingsDocument withJsonValue(Object? value) {
    if (format != GoldbergSettingsFormat.json) {
      throw StateError('$path is not a JSON document.');
    }
    return withRawText(
      '${const JsonEncoder.withIndent('  ').convert(value)}\n',
    );
  }
}

class GoldbergGameSettings {
  GoldbergGameSettings._({
    required this.gameDirectory,
    required this.files,
    this.pendingAssets = const {},
    this.pendingAssetDeletions = const {},
  });

  final String gameDirectory;
  final Map<String, GoldbergSettingsDocument> files;
  final Map<String, List<int>> pendingAssets;
  final Set<String> pendingAssetDeletions;

  String get settingsDirectory => p.join(gameDirectory, 'steam_settings');

  GoldbergSettingsDocument operator [](String relativePath) =>
      files[relativePath] ??
      (throw ArgumentError.value(
        relativePath,
        'relativePath',
        'Unknown settings file',
      ));

  GoldbergGameSettings withDocument(GoldbergSettingsDocument document) {
    if (!files.containsKey(document.path)) {
      throw ArgumentError.value(
        document.path,
        'document.path',
        'Unknown settings file',
      );
    }
    return GoldbergGameSettings._(
      gameDirectory: gameDirectory,
      files: Map.unmodifiable({...files, document.path: document}),
      pendingAssets: pendingAssets,
      pendingAssetDeletions: pendingAssetDeletions,
    );
  }
}

class GoldbergStagedInfo {
  const GoldbergStagedInfo(this.settings, this.changedPaths);

  final GoldbergGameSettings settings;
  final Set<String> changedPaths;
}

/// Reads and writes Goldberg files using the installed package's examples.
/// Missing files have an empty editable value with examples exposed
/// separately through [GoldbergSettingsDocument.templateText]. Loading never
/// creates or changes a game file.
class GoldbergGameSettingsService {
  GoldbergGameSettingsService({
    required this.packageTemplateDirectory,
    this.backupDirectory,
  });

  final String packageTemplateDirectory;
  final String? backupDirectory;

  /// Stages a chosen account image without changing identity or avatar options.
  GoldbergGameSettings stageAccountAvatar(
    GoldbergGameSettings settings,
    GoldbergAccountAvatar avatar,
  ) => GoldbergGameSettings._(
    gameDirectory: settings.gameDirectory,
    files: settings.files,
    pendingAssets: Map.unmodifiable({
      for (final entry in settings.pendingAssets.entries)
        if (!GoldbergAccountAvatar.filenames.contains(entry.key))
          entry.key: entry.value,
      avatar.filename: avatar.bytes,
    }),
    pendingAssetDeletions: Set.unmodifiable({
      ...settings.pendingAssetDeletions.difference(
        GoldbergAccountAvatar.filenames,
      ),
      ...GoldbergAccountAvatar.filenames.where(
        (filename) => filename != avatar.filename,
      ),
    }),
  );

  /// Fills missing definitions in the current draft. Existing values win.
  GoldbergStagedInfo stageGeneratedInfo(
    GoldbergGameSettings settings, {
    required Map<String, String> files,
    Map<String, List<int>> assets = const {},
    GoldbergCapabilities capabilities = const GoldbergCapabilities.all(),
  }) {
    final documents = {...settings.files};
    final changed = <String>{};
    for (final entry in files.entries) {
      _resolveRelative(settings.settingsDirectory, entry.key);
      if (!_isSupportedAdditionalTextPath(entry.key)) {
        throw FormatException('Unsupported generated document: ${entry.key}');
      }
      final original =
          documents[entry.key] ??
          GoldbergSettingsDocument._(
            spec: GoldbergSettingsFileSpec(
              path: entry.key,
              templatePath: entry.key,
              format: GoldbergSettingsFormat.text,
              category: GoldbergSettingsCategory.controller,
            ),
            rawText: '',
            templateText: '',
            existsOnDisk: false,
            originalText: '',
          );
      if (!capabilities.supportsCategory(original.category)) continue;
      final merged = switch (original.format) {
        GoldbergSettingsFormat.ini => _appendMissingIniDefaults(
          original.rawText,
          entry.value,
        ),
        GoldbergSettingsFormat.json =>
          '${const JsonEncoder.withIndent('  ').convert(_mergeDefinitions(jsonDecode(original.rawText), jsonDecode(entry.value)))}\n',
        GoldbergSettingsFormat.text => _mergeGeneratedText(
          original.path,
          original.rawText,
          entry.value,
        ),
      };
      final updated = original.withRawText(merged);
      capabilities.validateDocument(updated);
      documents[entry.key] = updated;
      if (merged != original.rawText) changed.add(entry.key);
    }
    final pending = {...settings.pendingAssets};
    final achievements = documents['achievements.json'];
    final referenced = <String>{
      if (achievements != null)
        for (final definition in (jsonDecode(
          achievements.rawText,
        ) as List).whereType<Map<String, dynamic>>())
          for (final key in ['icon', 'icongray'])
            if (definition[key] is String) definition[key] as String,
    };
    for (final entry in assets.entries) {
      _resolveRelative(settings.settingsDirectory, entry.key);
      if (p.posix.split(entry.key) case ['achievement_images', _]) {
        if (!referenced.contains(entry.key)) continue;
        pending[entry.key] = entry.value;
        changed.add(entry.key);
      } else {
        throw FormatException('Unsupported generated asset: ${entry.key}');
      }
    }
    return GoldbergStagedInfo(
      GoldbergGameSettings._(
        gameDirectory: settings.gameDirectory,
        files: Map.unmodifiable(documents),
        pendingAssets: Map.unmodifiable(pending),
        pendingAssetDeletions: settings.pendingAssetDeletions,
      ),
      Set.unmodifiable(changed),
    );
  }

  static Object? _mergeDefinitions(Object? current, Object? generated) {
    if (current is Map && generated is Map) {
      return <String, Object?>{
        for (final entry in generated.entries) entry.key as String: entry.value,
        for (final entry in current.entries)
          entry.key as String: generated.containsKey(entry.key)
              ? _mergeDefinitions(entry.value, generated[entry.key])
              : entry.value,
      };
    }
    if (current is List && generated is List) {
      final existing = {
        for (final value in current)
          if (value is Map && value['name'] is String)
            value['name'] as String: value,
      };
      return [
        for (final value in current)
          if (value is Map && value['name'] is String)
            _mergeDefinitions(
              value,
              generated
                  .whereType<Map<String, dynamic>>()
                  .where((item) => item['name'] == value['name'])
                  .firstOrNull,
            )
          else
            value,
        for (final value in generated)
          if (value is Map &&
              value['name'] is String &&
              !existing.containsKey(value['name']))
            value,
      ];
    }
    return current;
  }

  static String _mergeGeneratedText(
    String path,
    String current,
    String generated,
  ) {
    if (current.trim().isEmpty) return generated;
    if (path == 'steam_appid.txt' || path == 'steam_interfaces.txt') {
      return current;
    }
    if (p.posix.split(path).first == 'controller') {
      return _appendMissingIniDefaults(current, generated);
    }
    final existing = const LineSplitter()
        .convert(current)
        .map((line) => line.trim())
        .toSet();
    final missing = const LineSplitter()
        .convert(generated)
        .where(
          (line) => line.trim().isNotEmpty && !existing.contains(line.trim()),
        );
    if (missing.isEmpty) return current;
    return '$current${current.endsWith('\n') ? '' : '\n'}${missing.join('\n')}\n';
  }

  static const supportedFiles = <GoldbergSettingsFileSpec>[
    GoldbergSettingsFileSpec(
      path: 'configs.main.ini',
      templatePath: 'configs.main.EXAMPLE.ini',
      format: GoldbergSettingsFormat.ini,
      category: GoldbergSettingsCategory.main,
    ),
    GoldbergSettingsFileSpec(
      path: 'configs.user.ini',
      templatePath: 'configs.user.EXAMPLE.ini',
      format: GoldbergSettingsFormat.ini,
      category: GoldbergSettingsCategory.user,
    ),
    GoldbergSettingsFileSpec(
      path: 'configs.app.ini',
      templatePath: 'configs.app.EXAMPLE.ini',
      format: GoldbergSettingsFormat.ini,
      category: GoldbergSettingsCategory.app,
    ),
    GoldbergSettingsFileSpec(
      path: 'configs.overlay.ini',
      templatePath: 'configs.overlay.EXAMPLE.ini',
      format: GoldbergSettingsFormat.ini,
      category: GoldbergSettingsCategory.overlay,
    ),
    GoldbergSettingsFileSpec(
      path: 'achievements.json',
      templatePath: 'achievements_EXAMPLE.json',
      format: GoldbergSettingsFormat.json,
      category: GoldbergSettingsCategory.achievements,
    ),
    GoldbergSettingsFileSpec(
      path: 'stats.json',
      templatePath: 'stats.EXAMPLE.json',
      format: GoldbergSettingsFormat.json,
      category: GoldbergSettingsCategory.stats,
    ),
    GoldbergSettingsFileSpec(
      path: 'items.json',
      templatePath: 'items.EXAMPLE.json',
      format: GoldbergSettingsFormat.json,
      category: GoldbergSettingsCategory.items,
    ),
    GoldbergSettingsFileSpec(
      path: 'default_items.json',
      templatePath: 'default_items.EXAMPLE.json',
      format: GoldbergSettingsFormat.json,
      category: GoldbergSettingsCategory.items,
    ),
    GoldbergSettingsFileSpec(
      path: 'leaderboards.txt',
      templatePath: 'leaderboards.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.leaderboards,
    ),
    GoldbergSettingsFileSpec(
      path: 'mods.json',
      templatePath: 'mods.EXAMPLE.json',
      format: GoldbergSettingsFormat.json,
      category: GoldbergSettingsCategory.mods,
    ),
    GoldbergSettingsFileSpec(
      path: 'branches.json',
      templatePath: 'branches.EXAMPLE.json',
      format: GoldbergSettingsFormat.json,
      category: GoldbergSettingsCategory.app,
    ),
    GoldbergSettingsFileSpec(
      path: 'gc.json',
      templatePath: 'gc.EXAMPLE.json',
      format: GoldbergSettingsFormat.json,
      category: GoldbergSettingsCategory.main,
    ),
    GoldbergSettingsFileSpec(
      path: 'custom_broadcasts.txt',
      templatePath: 'custom_broadcasts.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.network,
    ),
    GoldbergSettingsFileSpec(
      path: 'auto_accept_invite.txt',
      templatePath: 'auto_accept_invite.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.network,
    ),
    GoldbergSettingsFileSpec(
      path: 'depots.txt',
      templatePath: 'depots.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.app,
    ),
    GoldbergSettingsFileSpec(
      path: 'installed_app_ids.txt',
      templatePath: 'installed_app_ids.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.app,
    ),
    GoldbergSettingsFileSpec(
      path: 'purchased_keys.txt',
      templatePath: 'purchased_keys.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.user,
    ),
    GoldbergSettingsFileSpec(
      path: 'subscribed_groups.txt',
      templatePath: 'subscribed_groups.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.network,
    ),
    GoldbergSettingsFileSpec(
      path: 'subscribed_groups_clans.txt',
      templatePath: 'subscribed_groups_clans.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.network,
    ),
    GoldbergSettingsFileSpec(
      path: 'supported_languages.txt',
      templatePath: 'supported_languages.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.metadata,
    ),
    GoldbergSettingsFileSpec(
      path: 'steam_appid.txt',
      templatePath: 'steam_appid.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.metadata,
    ),
    GoldbergSettingsFileSpec(
      path: 'steam_interfaces.txt',
      templatePath: 'steam_interfaces.EXAMPLE.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.metadata,
    ),
    GoldbergSettingsFileSpec(
      path: 'controller/InGameControls.txt',
      templatePath: 'controller.EXAMPLE/InGameControls.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.controller,
    ),
    GoldbergSettingsFileSpec(
      path: 'controller/MenuControls.txt',
      templatePath: 'controller.EXAMPLE/MenuControls.txt',
      format: GoldbergSettingsFormat.text,
      category: GoldbergSettingsCategory.controller,
    ),
  ];

  /// Returns distinct, sorted Steam API DLL parents, falling back to the game
  /// root when no API DLL is present. Each path can be passed to [load].
  Future<List<String>> configurationLocations(String gameDirectory) async {
    final root = await _existingAbsoluteDirectory(
      gameDirectory,
      'gameDirectory',
    );
    final locations = <String, String>{};
    await for (final entity in Directory(
      root,
    ).list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path).toLowerCase();
      if (name != 'steam_api.dll' && name != 'steam_api64.dll') continue;
      final directory = p.normalize(entity.parent.absolute.path);
      locations.putIfAbsent(p.canonicalize(directory), () => directory);
    }
    if (locations.isEmpty) return [root];
    return locations.values.toList()..sort((left, right) {
      final depth = p.split(left).length.compareTo(p.split(right).length);
      return depth == 0
          ? left.toLowerCase().compareTo(right.toLowerCase())
          : depth;
    });
  }

  Future<GoldbergGameSettings> load(String gameDirectory) async {
    final game = await _existingAbsoluteDirectory(
      gameDirectory,
      'gameDirectory',
    );
    final target = p.join(game, 'steam_settings');
    final files = <String, GoldbergSettingsDocument>{};

    for (final spec in supportedFiles) {
      final destination = _resolveRelative(target, spec.path);
      final actual = File(destination);
      final exists = await actual.exists();
      final templateText = await _templateText(spec);
      final text = exists
          ? await actual.readAsString(encoding: utf8)
          : _emptyText(spec);
      files[spec.path] = GoldbergSettingsDocument._(
        spec: spec,
        rawText: text,
        templateText: templateText,
        existsOnDisk: exists,
        originalText: text,
      );
    }

    await _loadAdditionalTextFiles(target, files);
    return GoldbergGameSettings._(
      gameDirectory: game,
      files: Map.unmodifiable(files),
    );
  }

  /// Persists only explicit dirty paths. If a dirty document still matches its
  /// disk contents, no write is performed.
  Future<GoldbergGameSettings> save(
    GoldbergGameSettings settings, {
    Set<String>? dirtyPaths,
    GoldbergCapabilities capabilities = const GoldbergCapabilities.all(),
  }) async {
    final game = await _existingAbsoluteDirectory(
      settings.gameDirectory,
      'gameDirectory',
    );
    final dirty =
        dirtyPaths ??
        {
          for (final document in settings.files.values)
            if (document.isDirty) document.path,
        };
    final targetRoot = p.join(game, 'steam_settings');

    // Preflight the full selection so a later restricted edit cannot leave
    // earlier documents partially saved.
    for (final path in dirty) {
      final document = settings.files[path];
      if (document == null) {
        throw ArgumentError.value(path, 'dirtyPaths', 'Unknown settings file');
      }
      if (!document.isDirty) continue;
      _resolveRelative(targetRoot, path);
      capabilities.validateDocument(document);
    }

    for (final path in settings.pendingAssets.keys) {
      _resolveRelative(targetRoot, path);
    }
    for (final path in settings.pendingAssetDeletions) {
      _resolveRelative(targetRoot, path);
    }

    if (backupDirectory != null) {
      await OfflinePatchBackupStore(backupDirectory!)
          .transaction((transaction) async {
            for (final path in settings.pendingAssetDeletions) {
              final destination = _resolveRelative(targetRoot, path);
              if (await File(destination).exists()) {
                await transaction.deleteFile(destination);
              }
            }
            for (final path in dirty) {
              final document = settings[path];
              if (!document.isDirty) continue;
              final destination = _resolveRelative(targetRoot, path);
              await transaction.writeBytes(
                destination,
                utf8.encode(document.rawText),
              );
            }
            for (final entry in settings.pendingAssets.entries) {
              await transaction.writeBytes(
                _resolveRelative(targetRoot, entry.key),
                entry.value,
              );
            }
          });
      return load(game);
    }

    for (final path in settings.pendingAssetDeletions) {
      final file = File(_resolveRelative(targetRoot, path));
      if (await file.exists()) await file.delete();
    }
    for (final path in dirty) {
      final document = settings[path];
      if (!document.isDirty) continue;
      final output = File(p.joinAll([targetRoot, ...p.posix.split(path)]));
      if (await output.exists() &&
          await output.readAsString(encoding: utf8) == document.rawText) {
        continue;
      }
      await output.parent.create(recursive: true);
      await output.writeAsString(document.rawText, encoding: utf8, flush: true);
    }
    for (final entry in settings.pendingAssets.entries) {
      final output = File(_resolveRelative(targetRoot, entry.key));
      await output.parent.create(recursive: true);
      await output.writeAsBytes(entry.value, flush: true);
    }
    return load(game);
  }

  /// Deletes only explicitly selected, registered settings files.
  Future<GoldbergGameSettings> delete(
    GoldbergGameSettings settings,
    Set<String> paths,
  ) async {
    final game = await _existingAbsoluteDirectory(
      settings.gameDirectory,
      'gameDirectory',
    );
    final targetRoot = p.join(game, 'steam_settings');
    for (final path in paths) {
      if (!settings.files.containsKey(path)) {
        throw ArgumentError.value(path, 'paths', 'Unknown settings file');
      }
      final filePath = _resolveRelative(targetRoot, path);
      final file = File(filePath);
      if (await file.exists()) await file.delete();
    }
    return load(game);
  }

  /// Adds generated package files without discarding files already configured
  /// for the game. Existing INI keys win while absent defaults are appended;
  /// existing JSON and text documents are preserved unless listed in
  /// [replacePaths]. This is intended for patch/apply integration.
  Future<GoldbergGameSettings> mergeGeneratedSettings(
    GoldbergGameSettings settings, {
    required String generatedSettingsDirectory,
    Set<String> replacePaths = const {},
    Map<String, List<PatchIniEntry>> ensureIniEntries = const {},
  }) async {
    final game = await _existingAbsoluteDirectory(
      settings.gameDirectory,
      'gameDirectory',
    );
    final generated = await _existingAbsoluteDirectory(
      generatedSettingsDirectory,
      'generatedSettingsDirectory',
    );
    final targetRoot = p.join(game, 'steam_settings');
    final generatedRoot = p.normalize(generated);
    for (final path in replacePaths) {
      if (!settings.files.containsKey(path)) {
        throw ArgumentError.value(
          path,
          'replacePaths',
          'Unknown settings file',
        );
      }
    }
    for (final path in ensureIniEntries.keys) {
      if (!settings.files.containsKey(path) ||
          settings.files[path]!.format != GoldbergSettingsFormat.ini) {
        throw ArgumentError.value(
          path,
          'ensureIniEntries',
          'Expected a registered INI settings file',
        );
      }
    }

    await _mergeGeneratedTree(
      targetRoot,
      generatedRoot,
      replacePaths: replacePaths,
      ensureIniEntries: ensureIniEntries,
      registeredPaths: settings.files.keys.toSet(),
    );
    return load(game);
  }

  /// Merges the generated tool directory into a specific `steam_settings`
  /// directory. Existing content wins.
  Future<void> mergeGeneratedSettingsIntoDirectory({
    required String destinationSettingsDirectory,
    required String generatedSettingsDirectory,
    Map<String, List<PatchIniEntry>> ensureIniEntries = const {},
  }) async {
    if (destinationSettingsDirectory.trim().isEmpty ||
        !p.isAbsolute(destinationSettingsDirectory)) {
      throw ArgumentError.value(
        destinationSettingsDirectory,
        'destinationSettingsDirectory',
        'Must be an absolute path',
      );
    }
    final targetRoot = p.normalize(destinationSettingsDirectory);
    final generatedRoot = await _existingAbsoluteDirectory(
      generatedSettingsDirectory,
      'generatedSettingsDirectory',
    );
    for (final path in ensureIniEntries.keys) {
      if (!supportedFiles.any(
        (spec) =>
            spec.path == path && spec.format == GoldbergSettingsFormat.ini,
      )) {
        throw ArgumentError.value(
          path,
          'ensureIniEntries',
          'Expected a supported INI settings file',
        );
      }
    }
    await _mergeGeneratedTree(
      targetRoot,
      generatedRoot,
      replacePaths: const {},
      ensureIniEntries: ensureIniEntries,
      registeredPaths: supportedFiles.map((spec) => spec.path).toSet(),
    );
  }

  Future<String> _templateText(GoldbergSettingsFileSpec spec) async {
    final template = File(
      _resolveRelative(packageTemplateDirectory, spec.templatePath),
    );
    return await template.exists() ? template.readAsString(encoding: utf8) : '';
  }

  static String _emptyText(GoldbergSettingsFileSpec spec) =>
      switch (spec.path) {
        'achievements.json' || 'stats.json' || 'branches.json' => '[]\n',
        'items.json' ||
        'default_items.json' ||
        'mods.json' ||
        'gc.json' => '{}\n',
        _ => '',
      };

  static Future<void> _mergeGeneratedTree(
    String targetRoot,
    String generatedRoot, {
    required Set<String> replacePaths,
    required Map<String, List<PatchIniEntry>> ensureIniEntries,
    required Set<String> registeredPaths,
  }) async {
    final generatedFiles = <String, File>{};
    await for (final entity in Directory(
      generatedRoot,
    ).list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final path = p.posix.joinAll(
        p.split(p.relative(entity.path, from: generatedRoot)),
      );
      generatedFiles[path] = entity;
    }

    for (final entry in generatedFiles.entries) {
      final path = entry.key;
      final source = entry.value;
      final destination = File(_resolveRelative(targetRoot, path));
      final registered = registeredPaths.contains(path);
      if (!_isMergeableGeneratedPath(path, registeredPaths)) continue;
      if (!await destination.exists()) {
        await destination.parent.create(recursive: true);
        await source.copy(destination.path);
        continue;
      }
      if (replacePaths.contains(path)) {
        await source.copy(destination.path);
        continue;
      }
      if (!registered ||
          p.posix.dirname(path) != '.' ||
          p.posix.extension(path).toLowerCase() != '.ini') {
        continue;
      }
      final generatedText = await source.readAsString(encoding: utf8);
      final currentText = await destination.readAsString(encoding: utf8);
      final merged = _appendMissingIniDefaults(currentText, generatedText);
      if (merged != currentText) {
        await destination.writeAsString(merged, encoding: utf8, flush: true);
      }
    }

    for (final entry in ensureIniEntries.entries) {
      final path = entry.key;
      final destination = File(_resolveRelative(targetRoot, path));
      final currentText = await destination.exists()
          ? await destination.readAsString(encoding: utf8)
          : '';
      final defaults = updatePatchIniEntries('', entry.value);
      final merged = _appendMissingIniDefaults(currentText, defaults);
      if (merged != currentText) {
        await destination.parent.create(recursive: true);
        await destination.writeAsString(merged, encoding: utf8, flush: true);
      }
    }
  }

  static bool _isMergeableGeneratedPath(
    String path,
    Set<String> registeredPaths,
  ) {
    if (registeredPaths.contains(path)) return true;
    final segments = p.posix.split(path);
    if (segments.length == 1 &&
        {
          '.ini',
          '.json',
          '.txt',
        }.contains(p.posix.extension(path).toLowerCase())) {
      return true;
    }
    return switch (segments.firstOrNull) {
      'achievement_images' ||
      'controller' ||
      'fonts' ||
      'http' ||
      'images' ||
      'mods' ||
      'mod_images' ||
      'sounds' => true,
      _ => false,
    };
  }

  Future<void> _loadAdditionalTextFiles(
    String settingsDirectory,
    Map<String, GoldbergSettingsDocument> files,
  ) async {
    final directory = Directory(settingsDirectory);
    if (!await directory.exists()) return;
    final controller = Directory(p.join(settingsDirectory, 'controller'));
    final entities = directory.list(followLinks: false);
    final candidates = <File>[
      await for (final entity in entities)
        if (entity is File) entity,
      if (await controller.exists())
        await for (final entity in controller.list(followLinks: false))
          if (entity is File) entity,
    ];
    for (final entity in candidates) {
      final relativeNative = p.relative(entity.path, from: settingsDirectory);
      final path = p.posix.joinAll(p.split(relativeNative));
      if (files.containsKey(path) || !_isSupportedAdditionalTextPath(path)) {
        continue;
      }
      final format = switch (p.extension(path).toLowerCase()) {
        '.ini' => GoldbergSettingsFormat.ini,
        '.json' => GoldbergSettingsFormat.json,
        _ => GoldbergSettingsFormat.text,
      };
      final text = await entity.readAsString(encoding: utf8);
      final spec = GoldbergSettingsFileSpec(
        path: path,
        templatePath: path,
        format: format,
        category: p.posix.split(path).first == 'controller'
            ? GoldbergSettingsCategory.controller
            : GoldbergSettingsCategory.metadata,
      );
      files[path] = GoldbergSettingsDocument._(
        spec: spec,
        rawText: text,
        templateText: '',
        existsOnDisk: true,
        originalText: text,
      );
    }
  }

  static bool _isSupportedAdditionalTextPath(String path) {
    final segments = p.posix.split(path);
    final fileName = p.posix.basename(path);
    if (![
      '.ini',
      '.json',
      '.txt',
    ].contains(p.extension(fileName).toLowerCase())) {
      return false;
    }
    return switch (segments) {
      [_] => true,
      ['controller', _] when p.extension(fileName).toLowerCase() == '.txt' =>
        true,
      _ => false,
    };
  }

  static Future<String> _existingAbsoluteDirectory(
    String value,
    String name,
  ) async {
    if (value.trim().isEmpty || !p.isAbsolute(value)) {
      throw ArgumentError.value(
        value,
        name,
        'Must be an absolute directory path',
      );
    }
    final directory = Directory(p.normalize(value));
    if (!await directory.exists()) {
      throw FileSystemException('Directory does not exist', value);
    }
    return p.normalize(directory.absolute.path);
  }

  static String _resolveRelative(String root, String relative) {
    if (relative.trim().isEmpty ||
        p.isAbsolute(relative) ||
        relative.contains('\\') ||
        p.posix
            .split(relative)
            .any((segment) => segment == '..' || segment == '.')) {
      throw ArgumentError.value(
        relative,
        'relative',
        'Invalid settings file path',
      );
    }
    final normalizedRoot = p.normalize(root);
    final result = p.normalize(
      p.joinAll([normalizedRoot, ...p.posix.split(relative)]),
    );
    if (!p.isWithin(normalizedRoot, result)) {
      throw ArgumentError.value(
        relative,
        'relative',
        'Settings path escapes its root',
      );
    }
    return result;
  }

  static String _appendMissingIniDefaults(String current, String defaults) {
    final present = {
      for (final entry in readPatchIniEntries(current))
        (entry.section, entry.key),
    };
    final missing = [
      for (final entry in readPatchIniEntries(defaults))
        if (!present.contains((entry.section, entry.key)))
          PatchIniEntry(
            section: entry.section,
            key: entry.key,
            value: entry.value,
          ),
    ];
    return updatePatchIniEntries(current, missing);
  }
}
