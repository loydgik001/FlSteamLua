import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/download_manager.dart';
import '../../core/release_repository.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../network/network_preferences.dart';
import 'offline_patch_backup.dart';
import 'offline_patch_config.dart';
import 'patch_ini.dart';
import 'patching_service.dart'
    show TemporaryGoldbergPatch, readArchiveFiles, validateArchivePath;
import 'steam_api_interface_codec.dart';
import 'steamless_options.dart';
import 'steamless_service.dart';
import 'ticket_authorization.dart';

enum OfflinePatchTool { goldberg, steamless }

class OfflinePatchException implements Exception {
  const OfflinePatchException(this.code, [this.details = '']);

  final String code;
  final String details;

  @override
  String toString() => details.isEmpty ? code : '$code: $details';
}

class OfflinePatchAsset {
  const OfflinePatchAsset({
    required this.name,
    required this.url,
    required this.size,
    this.sha256,
    this.tool = OfflinePatchTool.goldberg,
  });

  final String name;
  final Uri url;
  final int size;
  final String? sha256;
  final OfflinePatchTool tool;

  bool get isSupported => _supportsAsset(name, tool);
}

bool _supportsAsset(String name, OfflinePatchTool tool) {
  final lower = name.toLowerCase();
  if (!{'.zip', '.7z'}.contains(p.extension(lower))) return false;
  return switch (tool) {
    OfflinePatchTool.goldberg => lower.startsWith('emu-win-release'),
    OfflinePatchTool.steamless => lower.contains('steamless'),
  };
}

class OfflinePatchRelease {
  const OfflinePatchRelease({
    required this.version,
    required this.name,
    required this.notes,
    required this.assets,
    this.publishedAt,
    this.prerelease = false,
  });

  final String version;
  final String name;
  final String notes;
  final DateTime? publishedAt;
  final bool prerelease;
  final List<OfflinePatchAsset> assets;

  List<OfflinePatchAsset> get supportedAssets =>
      assets.where((asset) => asset.isSupported).toList();
}

class OfflinePatchReleasePage {
  const OfflinePatchReleasePage({
    required this.releases,
    required this.hasMore,
  });

  final List<OfflinePatchRelease> releases;
  final bool hasMore;
}

class OfflinePatchInstallation {
  const OfflinePatchInstallation({
    required this.version,
    required this.root,
    this.executable,
  });

  final String version;
  final String root;
  final String? executable;
}

class OfflineGameInstallation {
  const OfflineGameInstallation({
    required this.build,
    required this.version,
    required this.settingsLocations,
    this.executable,
    this.launcherPath,
  });

  final OfflinePatchBuild build;
  final String version;

  /// Absolute paths to the deployed `steam_settings` directories themselves.
  final List<String> settingsLocations;
  final String? executable;
  final String? launcherPath;
}

typedef OfflinePatchProcessRunner = Future<int> Function(
  String executable,
  List<String> arguments, {
  required String workingDirectory,
  required Map<String, String> environment,
  required void Function(String line) onLog,
  TaskContext? task,
});

class OfflinePatchService {
  OfflinePatchService({
    required this.paths,
    required this.settings,
    http.Client? client,
    this.processRunner,
    TicketRegistry? ticketRegistry,
  }) : _client = client ?? NetworkHttpClient(settings: settings),
       _ownsClient = client == null,
       _ticketRegistry = ticketRegistry ?? WindowsTicketRegistry();

  static const repository = ReleaseRepository(
    host: RepositoryHost.github,
    slug: 'Detanup01/gbe_fork',
  );
  static const steamlessRepository = ReleaseRepository(
    host: RepositoryHost.github,
    slug: 'atom0s/Steamless',
  );

  static ReleaseRepository repositoryForTool(OfflinePatchTool tool) =>
      tool == OfflinePatchTool.goldberg ? repository : steamlessRepository;

  final AppPaths paths;
  final SettingsStore settings;
  final http.Client _client;
  final bool _ownsClient;
  final TicketRegistry _ticketRegistry;
  final OfflinePatchProcessRunner? processRunner;
  bool _busy = false;
  bool get busy => _busy;

  String get dataDirectory => paths.file(p.join('data', 'offline-patch'));
  String toolDirectory(OfflinePatchTool tool) =>
      p.join(dataDirectory, 'tools', tool.name);
  String get installDirectory => toolDirectory(OfflinePatchTool.goldberg);
  String get goldbergTemplateDirectory =>
      p.join(installDirectory, 'steam_settings.EXAMPLE');
  String get _configPath => p.join(dataDirectory, 'deployment.json');
  String _installationPath(OfflinePatchTool tool) =>
      p.join(dataDirectory, 'installed-${tool.name}.json');

  Future<OfflinePatchInstallation?> inspect({
    OfflinePatchTool tool = OfflinePatchTool.goldberg,
  }) async {
    final metadata = File(_installationPath(tool));
    if (!await metadata.exists()) return null;
    final value = jsonDecode(await metadata.readAsString(encoding: utf8));
    if (value is! Map<String, dynamic> ||
        value['version'] is! String ||
        (value['version'] as String).isEmpty) {
      throw const OfflinePatchException('invalidInstallation');
    }
    final root = toolDirectory(tool);
    if (tool == OfflinePatchTool.goldberg) {
      if (!await File(p.join(root, 'regular', 'x64', 'steam_api64.dll'))
              .exists() ||
          !await File(p.join(root, 'regular', 'x86', 'steam_api.dll'))
              .exists()) {
        return null;
      }
      return OfflinePatchInstallation(
        version: value['version'] as String,
        root: root,
      );
    }
    final relative = value['executable'];
    if (relative is! String) {
      throw const OfflinePatchException('invalidInstallation');
    }
    final executable = p.join(root, validateArchivePath(relative));
    if (!await File(executable).exists()) return null;
    return OfflinePatchInstallation(
      version: value['version'] as String,
      root: root,
      executable: executable,
    );
  }

  Future<OfflinePatchConfig> loadConfig() async {
    final file = File(_configPath);
    return await file.exists()
        ? OfflinePatchConfig.fromJson(
            jsonDecode(await file.readAsString(encoding: utf8)),
          )
        : OfflinePatchConfig(
            language: settings.language.startsWith('zh')
                ? 'schinese'
                : 'english',
          );
  }

  Future<void> saveConfig(OfflinePatchConfig config) async {
    config.validate();
    final file = File(_configPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(config.toJson()),
      encoding: utf8,
      flush: true,
    );
  }

  Future<SteamlessOptions> loadSteamlessOptions() async {
    final file = File(p.join(dataDirectory, 'steamless.json'));
    return await file.exists()
        ? SteamlessOptions.fromJson(
            jsonDecode(await file.readAsString(encoding: utf8)),
          )
        : const SteamlessOptions();
  }

  Future<void> saveSteamlessOptions(SteamlessOptions options) async {
    final file = File(p.join(dataDirectory, 'steamless.json'));
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(options.toJson()),
      encoding: utf8,
      flush: true,
    );
  }

  Future<OfflinePatchReleasePage> releases({
    int page = 1,
    OfflinePatchTool tool = OfflinePatchTool.goldberg,
  }) async {
    final repository = repositoryForTool(tool);
    final response = await _client
        .get(repository.releases(page: page), headers: repository.headers)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw OfflinePatchException('downloadFailed', '${response.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) throw const OfflinePatchException('invalidRelease');
    final releases = <OfflinePatchRelease>[];
    for (final value in decoded) {
      if (value is! Map<String, dynamic> ||
          value['tag_name'] is! String ||
          (value['tag_name'] as String).isEmpty ||
          value['assets'] is! List) {
        throw const OfflinePatchException('invalidRelease');
      }
      if (value['draft'] == true) continue;
      final assets = <OfflinePatchAsset>[];
      for (final raw in value['assets'] as List) {
        if (raw is! Map<String, dynamic> ||
            raw['name'] is! String ||
            raw['browser_download_url'] is! String ||
            raw['size'] is! int) {
          throw const OfflinePatchException('invalidRelease');
        }
        final name = raw['name'] as String;
        final url = Uri.tryParse(raw['browser_download_url'] as String);
        final size = raw['size'] as int;
        final digest = raw['digest'];
        if (name.isEmpty ||
            p.windows.basename(name) != name ||
            name.contains('/') ||
            url == null ||
            !repository.ownsReleaseAsset(url) ||
            size < 0 ||
            (digest != null &&
                (digest is! String ||
                    !RegExp(r'^sha256:[0-9a-fA-F]{64}$').hasMatch(digest)))) {
          throw const OfflinePatchException('invalidRelease');
        }
        assets.add(
          OfflinePatchAsset(
            name: name,
            url: url,
            size: size,
            tool: tool,
            sha256: digest is String ? digest.substring(7).toLowerCase() : null,
          ),
        );
      }
      releases.add(
        OfflinePatchRelease(
          version: value['tag_name'] as String,
          name: value['name'] as String? ?? value['tag_name'] as String,
          notes: value['body'] as String? ?? '',
          publishedAt: DateTime.tryParse(
            value['published_at'] as String? ?? '',
          ),
          prerelease: value['prerelease'] == true,
          assets: assets,
        ),
      );
    }
    return OfflinePatchReleasePage(
      releases: releases,
      hasMore: (response.headers['link'] ?? '').contains('rel="next"'),
    );
  }

  Future<void> install(
    OfflinePatchRelease release,
    OfflinePatchAsset asset, {
    OfflinePatchTool tool = OfflinePatchTool.goldberg,
    TaskContext? task,
  }) => _exclusive(() async {
    if (!_supportsAsset(asset.name, tool) ||
        !repositoryForTool(tool).ownsReleaseAsset(asset.url)) {
      throw const OfflinePatchException('unsupportedRelease');
    }
    final downloads = Directory(
      paths.file(p.join('downloads', 'offline-patch')),
    );
    await downloads.create(recursive: true);
    final archive = File(p.join(downloads.path, asset.name));
    final staging = Directory(p.join(dataDirectory, 'installing-${tool.name}'));
    try {
      await DownloadManager(_client).file(
        asset.url,
        archive,
        task: task,
        expectedBytes: asset.size,
        maxBytes: 1024 * 1024 * 1024,
        headers: {'User-Agent': 'FlSteamLua'},
        progressEnd: 0.8,
        verify: asset.sha256 == null
            ? null
            : (file) async =>
                  (await sha256.bind(file.openRead()).first).toString() ==
                  asset.sha256,
      );
      final files = await readArchiveFiles(archive.path);
      final marker = tool == OfflinePatchTool.goldberg
          ? p.join('regular', 'x64', 'steam_api64.dll')
          : 'Steamless.CLI.exe';
      final candidates = files.keys.where((path) {
        final segments = p.split(path);
        final suffix = p.split(marker);
        return segments.length >= suffix.length &&
            p.equals(
              p.joinAll(segments.skip(segments.length - suffix.length)),
              marker,
            );
      }).toList();
      if (candidates.length != 1) {
        throw const OfflinePatchException('invalidArchive');
      }
      final packageRoot = tool == OfflinePatchTool.goldberg
          ? p.dirname(p.dirname(p.dirname(candidates.single)))
          : p.dirname(candidates.single);
      final payload = <String, List<int>>{};
      for (final entry in files.entries) {
        if (packageRoot != '.' && !p.isWithin(packageRoot, entry.key)) continue;
        payload[validateArchivePath(
              packageRoot == '.'
                  ? entry.key
                  : p.relative(entry.key, from: packageRoot),
            )] =
            entry.value;
      }
      if (tool == OfflinePatchTool.goldberg) {
        for (final entry in _goldbergBinaries.entries) {
          final bytes = payload[entry.key];
          if (bytes == null ||
              _peArchitecture(bytes, entry.key) != entry.value) {
            throw OfflinePatchException('invalidArchive', entry.key);
          }
        }
      } else {
        _peArchitecture(payload['Steamless.CLI.exe']!, 'Steamless.CLI.exe');
      }
      if (await staging.exists()) await staging.delete(recursive: true);
      await staging.create(recursive: true);
      for (final entry in payload.entries) {
        task?.checkCancelled();
        final output = File(p.join(staging.path, entry.key));
        await output.parent.create(recursive: true);
        await output.writeAsBytes(entry.value, flush: true);
      }
      task?.checkCancelled();
      final destination = Directory(toolDirectory(tool));
      await destination.parent.create(recursive: true);
      if (await destination.exists()) await destination.delete(recursive: true);
      await staging.rename(destination.path);
      await File(_installationPath(tool)).writeAsString(
        jsonEncode({
          'version': release.version,
          'asset': asset.name,
          if (tool == OfflinePatchTool.steamless)
            'executable': 'Steamless.CLI.exe',
        }),
        encoding: utf8,
        flush: true,
      );
      task?.setOutputPath(destination.path);
    } finally {
      if (await archive.exists()) await archive.delete();
      if (await staging.exists()) await staging.delete(recursive: true);
    }
  });

  Future<OfflineGameInstallation?> inspectGame(String directory) async {
    await _validateDirectory(directory);
    final metadata = await OfflinePatchBackupStore(directory).metadata();
    if (metadata == null || !metadata.containsKey('build')) return null;
    final build = OfflinePatchBuild.values
        .where((value) => value.name == metadata['build'])
        .firstOrNull;
    final version = metadata['version'];
    final locations = metadata['settingsLocations'];
    final digests = metadata['binaryDigests'];
    if (build == null ||
        version is! String ||
        locations is! List ||
        locations.any((value) => value is! String) ||
        digests is! Map<String, dynamic> ||
        digests.isEmpty) {
      throw const OfflinePatchException('invalidInstallation');
    }
    String? managedPath(Object? value) {
      if (value == null) return null;
      if (value is! String ||
          !p.isWithin(
            p.normalize(p.absolute(directory)),
            p.normalize(p.absolute(value)),
          )) {
        throw const OfflinePatchException('invalidInstallation');
      }
      return value;
    }

    for (final entry in digests.entries) {
      final path = managedPath(entry.key)!;
      final digest = entry.value;
      if (digest is! String || !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
        throw const OfflinePatchException('invalidInstallation');
      }
      final file = File(path);
      if (!await file.exists() ||
          (await sha256.bind(file.openRead()).first).toString() != digest) {
        return null;
      }
    }

    return OfflineGameInstallation(
      build: build,
      version: version,
      settingsLocations: [for (final value in locations) managedPath(value)!],
      executable: managedPath(metadata['executable']),
      launcherPath: managedPath(metadata['launcherPath']),
    );
  }

  Future<bool> hasBackup(String directory) =>
      OfflinePatchBackupStore(directory).hasBackup();

  Future<List<String>> gameExecutables(String directory) async {
    await _validateDirectory(directory);
    final result = <String>[];
    await for (final entity in Directory(
      directory,
    ).list(recursive: true, followLinks: false)) {
      if (entity is! File || p.extension(entity.path).toLowerCase() != '.exe') {
        continue;
      }
      final name = p.basename(entity.path).toLowerCase();
      if (name == 'steamclient_loader.exe' ||
          name.endsWith('.unpacked.exe') ||
          name.contains('crash') ||
          name.contains('unins') ||
          name.contains('redist')) {
        continue;
      }
      try {
        _peArchitecture(await entity.readAsBytes(), entity.path);
        result.add(entity.path);
      } on OfflinePatchException {
        // Non-PE files with an .exe suffix are not runnable choices.
      }
    }
    result.sort((left, right) {
      final depth = p.split(left).length.compareTo(p.split(right).length);
      return depth == 0
          ? left.toLowerCase().compareTo(right.toLowerCase())
          : depth;
    });
    return result;
  }

  Future<String?> detectExecutable(String directory) async {
    final choices = await gameExecutables(directory);
    return choices.length == 1 ? choices.single : null;
  }

  Future<void> deploy(
    String directory,
    OfflinePatchConfig config, {
    required String appId,
    String? executable,
    TaskContext? task,
  }) => _exclusive(() async {
    await _validateDirectory(directory);
    config.validate(appId: appId);
    final installed = await _requireInstallation(OfflinePatchTool.goldberg);
    final encryptedTicket = _ticketRegistry.read(int.parse(appId))['ETicket'];
    final ticket = encryptedTicket == null || encryptedTicket.isEmpty
        ? null
        : base64Encode(encryptedTicket);
    final backup = OfflinePatchBackupStore(directory);
    final previous = await backup.metadata();
    final output = <String, List<int>>{};
    final settingsLocations = <String>{};
    final selectedExecutable = executable ?? await detectExecutable(directory);
    if (selectedExecutable != null) {
      await _validateExecutable(directory, selectedExecutable);
    }
    String? launcherPath;

    if (config.build == OfflinePatchBuild.steamClient) {
      if (selectedExecutable == null) {
        throw const OfflinePatchException('executableRequired');
      }
      final architecture = _peArchitecture(
        await File(selectedExecutable).readAsBytes(),
        selectedExecutable,
      );
      for (final name in [
        'steamclient.dll',
        'steamclient64.dll',
        'GameOverlayRenderer.dll',
        'GameOverlayRenderer64.dll',
      ]) {
        output[p.join(directory, name)] = await _binary(
          installed.root,
          p.join('steamclient_experimental', name),
        );
      }
      launcherPath = p.join(directory, 'steamclient_loader.exe');
      output[launcherPath] = await _binary(
        installed.root,
        p.join(
          'steamclient_experimental',
          'steamclient_loader_${architecture.name}.exe',
        ),
      );
      output[p.join(directory, 'ColdClientLoader.ini')] = utf8.encode(
        _coldClientConfig(directory, selectedExecutable, appId),
      );
      settingsLocations.add(p.join(directory, 'steam_settings'));
    } else {
      settingsLocations.addAll(
        await _apiPatch(
          directory,
          installed,
          config.build,
          output,
          backup: backup,
          task: task,
        ),
      );
    }
    for (final location in settingsLocations) {
      await _basicSettings(output, location, appId, config, ticket: ticket);
    }
    output[p.join(directory, 'steam_appid.txt')] = utf8.encode(appId);
    await backup.transaction((transaction) async {
      final previousFiles = previous?['deploymentFiles'];
      if (previousFiles != null &&
          (previousFiles is! List ||
              previousFiles.any((value) => value is! String))) {
        throw const OfflinePatchException('invalidInstallation');
      }
      for (final path in (previousFiles as List? ?? const []).cast<String>()) {
        if (!output.containsKey(path)) await transaction.resetFile(path);
      }
      var index = 0;
      for (final entry in output.entries) {
        await transaction.writeBytes(entry.key, entry.value);
        task?.log(entry.key);
        task?.reportProgress(p.basename(entry.key), ++index / output.length);
      }
      transaction.updateMetadata({
        'build': config.build.name,
        'version': installed.version,
        'settingsLocations': settingsLocations.toList(),
        'executable': selectedExecutable,
        'launcherPath': launcherPath,
        'deploymentFiles': output.keys.toList(),
        'binaryDigests': {
          for (final entry in output.entries)
            if ({'.dll', '.exe'}.contains(p.extension(entry.key).toLowerCase()))
              entry.key: sha256.convert(entry.value).toString(),
        },
      });
    }, task: task);
    task?.setOutputPath(launcherPath ?? directory);
  });

  Future<TemporaryGoldbergPatch> prepareGoldbergLan(
    String directory, {
    required int appId,
    required String executable,
    String? steamId,
    String? playerName,
    String? language,
    TaskContext? task,
  }) => _exclusive(() async {
    task?.checkCancelled();
    await _validateDirectory(directory);
    final installed = await _requireInstallation(OfflinePatchTool.goldberg);
    await _validateExecutable(directory, executable);
    final config = await loadConfig()
      ..build = OfflinePatchBuild.onlineFix;
    if (steamId != null) config.steamId = steamId;
    if (playerName != null) config.accountName = playerName;
    if (language != null && OfflinePatchConfig.languages.contains(language)) {
      config.language = language;
    }
    config.validate(appId: '$appId');
    final patch = TemporaryGoldbergPatch(paths, appId, directory)..acquire();
    try {
      final output = <String, List<int>>{};
      final locations = await _apiPatch(
        directory,
        installed,
        config.build,
        output,
        task: task,
      );
      for (final location in locations) {
        await _basicSettings(
          output,
          location,
          '$appId',
          config,
          temporary: true,
        );
      }
      for (final root in {directory, p.dirname(executable)}) {
        output[p.join(root, 'steam_appid.txt')] = utf8.encode('$appId');
      }
      await patch.apply(output, task);
      return patch;
    } catch (_) {
      patch.release();
      rethrow;
    }
  });

  static Future<Set<String>> _apiPatch(
    String directory,
    OfflinePatchInstallation installed,
    OfflinePatchBuild build,
    Map<String, List<int>> output, {
    OfflinePatchBackupStore? backup,
    TaskContext? task,
  }) async {
    final files = await _apiFiles(directory);
    if (files.isEmpty) throw const OfflinePatchException('steamApiMissing');
    final locations = <String>{};
    for (final file in files) {
      task?.checkCancelled();
      final original = backup == null
          ? await file.readAsBytes()
          : (await backup.originalBytes(file.path))!;
      final architecture = _peArchitecture(original, file.path);
      final name = architecture == _Architecture.x64
          ? 'steam_api64.dll'
          : 'steam_api.dll';
      output[file.path] = await _binary(
        installed.root,
        p.join(build.binaryDirectory, architecture.name, name),
      );
      final location = p.join(p.dirname(file.path), 'steam_settings');
      locations.add(location);
      final path = p.join(location, 'steam_interfaces.txt');
      if (backup == null && await File(path).exists()) continue;
      final interfaces = SteamApiInterfaceCodec.extract(original);
      if (interfaces.isNotEmpty) {
        output[path] = utf8.encode('${interfaces.join('\n')}\n');
      }
    }
    return locations;
  }

  Future<void> restore(String directory, {TaskContext? task}) =>
      _exclusive(() async {
        await _validateDirectory(directory);
        await OfflinePatchBackupStore(directory).restore(task: task);
        task?.setOutputPath(directory);
      });

  Future<void> unpack(
    String directory,
    String executable, {
    SteamlessOptions options = const SteamlessOptions(),
    TaskContext? task,
  }) => _exclusive(() async {
    await _validateDirectory(directory);
    final installed = await _requireInstallation(OfflinePatchTool.steamless);
    await SteamlessService.unpack(
      installed.executable!,
      directory,
      executable,
      options: options,
      backup: OfflinePatchBackupStore(directory),
      runner: processRunner,
      task: task,
    );
  });

  Future<OfflinePatchInstallation> _requireInstallation(
    OfflinePatchTool tool,
  ) async =>
      await inspect(tool: tool) ??
      (throw const OfflinePatchException('notInstalled'));

  static Future<List<int>> _binary(String root, String relative) async {
    final file = File(p.join(root, relative));
    if (!await file.exists()) {
      throw OfflinePatchException('invalidInstallation', relative);
    }
    final bytes = await file.readAsBytes();
    if (_peArchitecture(bytes, relative) != _goldbergBinaries[relative]) {
      throw OfflinePatchException('invalidInstallation', relative);
    }
    return bytes;
  }

  static Future<void> _basicSettings(
    Map<String, List<int>> output,
    String location,
    String appId,
    OfflinePatchConfig config, {
    String? ticket,
    bool temporary = false,
  }) async {
    output[p.join(location, 'steam_appid.txt')] = utf8.encode(appId);
    final userPath = p.join(location, 'configs.user.ini');
    final user = await _readText(userPath);
    final userKeys = temporary
        ? {
            for (final entry in readPatchIniEntries(user))
              if (entry.section == 'user::general' && entry.value.isNotEmpty)
                entry.key,
          }
        : const <String>{};
    output[userPath] = utf8.encode(
      updatePatchIniEntries(user, [
        if (!userKeys.contains('account_name'))
          PatchIniEntry(
            section: 'user::general',
            key: 'account_name',
            value: config.accountName,
          ),
        if (!userKeys.contains('account_steamid') &&
            (!temporary || config.steamId != OfflinePatchConfig.defaultSteamId))
          PatchIniEntry(
            section: 'user::general',
            key: 'account_steamid',
            value: config.steamId,
          ),
        if (!userKeys.contains('language'))
          PatchIniEntry(
            section: 'user::general',
            key: 'language',
            value: config.language,
          ),
        if (ticket != null)
          PatchIniEntry(section: 'user::general', key: 'ticket', value: ticket),
        if (!temporary)
          PatchIniEntry(
            section: 'user::saves',
            key: 'local_save_path',
            value: config.useSteamSavePath ? config.steamSavePath : '',
          ),
      ]),
    );
    for (final entry in {
      'configs.main.ini': '[main::general]\nnew_app_ticket=1\ngc_token=1\n',
      if (!temporary) 'configs.app.ini': '[app::dlcs]\nunlock_all=1\n',
      'configs.overlay.ini': '[overlay::general]\n',
    }.entries) {
      final path = p.join(location, entry.key);
      final current = await _readText(path);
      final preset = switch (entry.key) {
        'configs.main.ini' => [
          PatchIniEntry(
            section: 'main::connectivity',
            key: 'disable_networking',
            value: config.build == OfflinePatchBuild.regular ? '1' : '0',
          ),
          if (config.build != OfflinePatchBuild.regular)
            PatchIniEntry(
              section: 'main::connectivity',
              key: 'disable_lan_only',
              value: config.build == OfflinePatchBuild.onlineFix ? '1' : '0',
            ),
          if (config.build == OfflinePatchBuild.onlineFix)
            PatchIniEntry(
              section: 'main::connectivity',
              key: 'offline',
              value: '0',
            ),
        ],
        'configs.overlay.ini' => [
          PatchIniEntry(
            section: 'overlay::general',
            key: 'enable_experimental_overlay',
            value: config.build == OfflinePatchBuild.regular ? '0' : '1',
          ),
        ],
        _ => const <PatchIniEntry>[],
      };
      output[path] = utf8.encode(
        updatePatchIniEntries(
          current.isEmpty && !temporary ? entry.value : current,
          preset,
        ),
      );
    }
    if (temporary) return;
    final languagesPath = p.join(location, 'supported_languages.txt');
    final languages = await _readText(languagesPath);
    final values = const LineSplitter()
        .convert(languages)
        .map((value) => value.trim())
        .toSet();
    output[languagesPath] = utf8.encode(
      values.contains(config.language)
          ? languages
          : '${languages.isEmpty || languages.endsWith('\n') ? languages : '$languages\n'}${config.language}\n',
    );
  }

  static Future<String> _readText(String path) async {
    final file = File(path);
    return await file.exists() ? file.readAsString(encoding: utf8) : '';
  }

  static Future<List<File>> _apiFiles(String directory) async {
    final result = <File>[
      await for (final entity in Directory(
        directory,
      ).list(recursive: true, followLinks: false))
        if (entity is File &&
            {
              'steam_api.dll',
              'steam_api64.dll',
            }.contains(p.basename(entity.path).toLowerCase()))
          entity,
    ];
    result.sort((left, right) {
      final depth = p
          .split(left.path)
          .length
          .compareTo(p.split(right.path).length);
      return depth == 0
          ? left.path.toLowerCase().compareTo(right.path.toLowerCase())
          : depth;
    });
    return result;
  }

  static Future<void> _validateExecutable(
    String directory,
    String executable,
  ) async {
    final root = p.normalize(p.absolute(directory));
    final target = p.normalize(p.absolute(executable));
    if (!p.isWithin(root, target) ||
        p.extension(target).toLowerCase() != '.exe' ||
        !await File(target).exists() ||
        !p.isWithin(
          await Directory(root).resolveSymbolicLinks(),
          await File(target).resolveSymbolicLinks(),
        )) {
      throw const OfflinePatchException('invalidExecutable');
    }
    final file = await File(target).open();
    try {
      final header = await file.read(64);
      if (header.length < 64) throw OfflinePatchException('invalidPe', target);
      final offset = ByteData.sublistView(header)
          .getUint32(0x3c, Endian.little);
      await file.setPosition(offset);
      final pe = await file.read(24);
      _peMachine(header, pe, target);
    } finally {
      await file.close();
    }
  }

  static String _coldClientConfig(
    String directory,
    String executable,
    String appId,
  ) =>
      '[SteamClient]\n'
      'Exe=${p.relative(executable, from: directory)}\n'
      'ExeRunDir=${p.dirname(p.relative(executable, from: directory))}\n'
      'ExeCommandLine=\nAppId=$appId\n'
      'SteamClientDll=steamclient.dll\nSteamClient64Dll=steamclient64.dll\n\n'
      '[Injection]\nForceInjectSteamClient=1\nForceInjectGameOverlayRenderer=1\n'
      'DllsToInjectFolder=\nIgnoreInjectionError=1\nIgnoreLoaderArchDifference=0\n\n'
      '[Persistence]\nMode=0\n\n[Debug]\nResumeByDebugger=0\n';

  Future<T> _exclusive<T>(Future<T> Function() operation) async {
    if (_busy) throw const OfflinePatchException('busy');
    _busy = true;
    try {
      return await operation();
    } finally {
      _busy = false;
    }
  }

  static Future<void> _validateDirectory(String directory) async {
    if (directory.trim().isEmpty ||
        !p.isAbsolute(directory) ||
        p.dirname(p.normalize(directory)) == p.normalize(directory) ||
        !await Directory(directory).exists()) {
      throw const OfflinePatchException('invalidDirectory');
    }
  }

  void close() {
    if (_ownsClient) _client.close();
  }
}

enum _Architecture { x86, x64 }

_Architecture _peArchitecture(List<int> bytes, String path) {
  if (bytes.length < 64) {
    throw OfflinePatchException('invalidPe', path);
  }
  final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  final offset = ByteData.sublistView(data).getUint32(0x3c, Endian.little);
  if (offset > bytes.length - 24) {
    throw OfflinePatchException('invalidPe', path);
  }
  return _peMachine(data, Uint8List.sublistView(data, offset), path);
}

_Architecture _peMachine(Uint8List header, Uint8List pe, String path) {
  if (header[0] != 0x4d ||
      header[1] != 0x5a ||
      pe.length < 24 ||
      ByteData.sublistView(pe).getUint32(0, Endian.little) != 0x4550) {
    throw OfflinePatchException('invalidPe', path);
  }
  return switch (ByteData.sublistView(pe).getUint16(4, Endian.little)) {
    0x14c => _Architecture.x86,
    0x8664 => _Architecture.x64,
    _ => throw OfflinePatchException('unsupportedArchitecture', path),
  };
}

final _goldbergBinaries = <String, _Architecture>{
  for (final build in ['regular', 'experimental']) ...{
    p.join(build, 'x86', 'steam_api.dll'): _Architecture.x86,
    p.join(build, 'x64', 'steam_api64.dll'): _Architecture.x64,
  },
  p.join('steamclient_experimental', 'steamclient.dll'): _Architecture.x86,
  p.join('steamclient_experimental', 'steamclient64.dll'): _Architecture.x64,
  p.join('steamclient_experimental', 'GameOverlayRenderer.dll'):
      _Architecture.x86,
  p.join('steamclient_experimental', 'GameOverlayRenderer64.dll'):
      _Architecture.x64,
  p.join('steamclient_experimental', 'steamclient_loader_x86.exe'):
      _Architecture.x86,
  p.join('steamclient_experimental', 'steamclient_loader_x64.exe'):
      _Architecture.x64,
};
