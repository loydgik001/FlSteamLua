part of 'kernel_service.dart';

enum KernelRecoveryKind { residual, installation }

class KernelRecoveryBackup {
  const KernelRecoveryBackup({
    required this.path,
    required this.createdAt,
    required this.kind,
    required this.targetRoot,
    this.beforeRecovery = false,
  });

  final String path;
  final DateTime createdAt;
  final KernelRecoveryKind kind;
  final String? targetRoot;
  final bool beforeRecovery;
}

class KernelRecoveryPreview {
  const KernelRecoveryPreview._({
    required this.backup,
    required this.targetRoot,
    required this.items,
    required this.currentDigests,
    required this.paths,
  });

  final KernelRecoveryBackup backup;
  final String targetRoot;
  final List<Map<String, dynamic>> items;
  final Map<String, String> currentDigests;
  final List<String> paths;
}

extension KernelRecovery on KernelService {
  String get _recoveryUndoRoot => paths.file('backups/kernel-recovery');

  Future<List<KernelRecoveryBackup>> recoveryBackups() async {
    final result = <KernelRecoveryBackup>[];
    final sources = [
      (backupDirectory, KernelRecoveryKind.residual),
      (
        paths.file('backups/kernel-install-mode'),
        KernelRecoveryKind.installation,
      ),
      (_recoveryUndoRoot, KernelRecoveryKind.residual),
    ];
    for (final (root, fallbackKind) in sources) {
      if (!await Directory(root).exists()) continue;
      await _regularRecoveryDirectory(root);
      await for (final child in Directory(root).list(followLinks: false)) {
        if (child is! Directory) continue;
        if (root == backupDirectory &&
            !p.basename(child.path).startsWith('residual-')) {
          continue;
        }
        try {
          final manifest = File(p.join(child.path, 'recovery.json'));
          final migration = File(p.join(child.path, 'migration.json'));
          final data = await manifest.exists()
              ? await _readRecoveryJson(manifest)
              : await migration.exists()
              ? await _readRecoveryJson(migration)
              : null;
          result.add(
            KernelRecoveryBackup(
              path: child.path,
              createdAt: data == null
                  ? (await child.stat()).modified
                  : DateTime.parse(data['createdAt'] as String),
              kind: data?['kind'] == null
                  ? fallbackKind
                  : KernelRecoveryKind.values.byName(data!['kind'] as String),
              targetRoot: data?['targetRoot'] as String?,
              beforeRecovery: data?['beforeRecovery'] == true,
            ),
          );
        } catch (error) {
          _warnings.add(
            localizationsFor(settings.language).kernelRecoveryInvalidBackup,
          );
        }
      }
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Future<KernelRecoveryPreview> previewRecovery(
    KernelRecoveryBackup backup, {
    String? targetRoot,
  }) async {
    await _validateRecoverySource(backup.path);
    final manifestFile = File(p.join(backup.path, 'recovery.json'));
    final migrationFile = File(p.join(backup.path, 'migration.json'));
    final manifest = await manifestFile.exists()
        ? await _readRecoveryJson(manifestFile)
        : null;
    final migration = manifest == null && await migrationFile.exists()
        ? await _readRecoveryJson(migrationFile)
        : null;
    final recordedRoot = (manifest ?? migration)?['targetRoot'] as String?;
    if (recordedRoot != null &&
        targetRoot != null &&
        !p.equals(p.normalize(recordedRoot), p.normalize(targetRoot))) {
      throw StateError(
        localizationsFor(settings.language).kernelRecoveryTargetMismatch,
      );
    }
    final root = recordedRoot ?? targetRoot;
    if (root == null) {
      throw StateError(
        localizationsFor(settings.language).kernelRecoveryChooseTarget,
      );
    }
    await _validateRecoveryTarget(root);
    late List<Map<String, dynamic>> items;
    if (manifest != null) {
      items = (manifest['items'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } else {
      final List<String> names;
      if (migration != null) {
        names = (migration['items'] as List).cast<String>();
      } else {
        // Older residual folders do not distinguish a whole-directory backup
        // from parents of individual files (for example bin/dwmapi.dll).
        // Restore only the recorded files, never replace their parent folder.
        await _rejectDirectoryLinks(backup.path);
        names = [
          await for (final child in Directory(
            backup.path,
          ).list(recursive: true, followLinks: false))
            if (child is File) p.relative(child.path, from: backup.path),
        ];
      }
      items = await _recoveryItems(backup.path, names);
      if (items.any((item) => item['digest'] == 'missing')) {
        throw FormatException(
          localizationsFor(settings.language).kernelRecoveryInvalidBackup,
        );
      }
    }
    final seen = <String>{};
    final current = <String, String>{};
    final changes = <String>{};
    for (final item in items) {
      final relative = item['path'] as String;
      _validateRecoveryRelative(relative);
      if (item['digest'] == 'missing' && manifest?['beforeRecovery'] != true) {
        throw FormatException(
          localizationsFor(settings.language).kernelRecoveryInvalidBackup,
        );
      }
      if (!seen.add(relative) ||
          seen.any(
            (other) =>
                other != relative &&
                (p.isWithin(other, relative) || p.isWithin(relative, other)),
          )) {
        throw FormatException(
          localizationsFor(settings.language).kernelRecoveryInvalidBackup,
        );
      }
      final savedPath = p.join(backup.path, relative);
      await _validateRecoveryParents(backup.path, savedPath);
      final digest = await _recoveryDigest(savedPath);
      if (digest != item['digest']) {
        throw FormatException(
          localizationsFor(settings.language).kernelRecoveryInvalidBackup,
        );
      }
      final destination = p.join(root, relative);
      await _validateRecoveryParents(root, destination);
      current[relative] = await _recoveryDigest(destination);
      changes.add(relative);
      for (final location in [savedPath, destination]) {
        if (await FileSystemEntity.type(location, followLinks: false) ==
            FileSystemEntityType.directory) {
          await for (final file in Directory(
            location,
          ).list(recursive: true, followLinks: false)) {
            changes.add(
              p.join(relative, p.relative(file.path, from: location)),
            );
          }
        }
      }
    }
    if (items.isEmpty) {
      throw StateError(localizationsFor(settings.language).kernelRecoveryEmpty);
    }
    return KernelRecoveryPreview._(
      backup: backup,
      targetRoot: p.normalize(p.absolute(root)),
      items: items,
      currentDigests: current,
      paths: changes.toList()..sort(),
    );
  }

  Future<void> restoreRecovery(
    KernelRecoveryPreview preview, {
    TaskContext? context,
  }) => _exclusive(() => _restoreRecovery(preview, context: context));

  Future<void> _restoreRecovery(
    KernelRecoveryPreview preview, {
    TaskContext? context,
  }) async {
    await _requireStoppedSteam();
    context?.checkCancelled();
    final fresh = await previewRecovery(
      preview.backup,
      targetRoot: preview.targetRoot,
    );
    if (!mapEquals(fresh.currentDigests, preview.currentDigests) ||
        jsonEncode(fresh.items) != jsonEncode(preview.items)) {
      throw StateError(
        localizationsFor(settings.language).kernelRecoveryTargetChanged,
      );
    }
    final undoRoot = p.join(
      _recoveryUndoRoot,
      '${DateTime.now().microsecondsSinceEpoch}',
    );
    await Directory(undoRoot).create(recursive: true);
    final undoItems = await _recoveryItems(
      preview.targetRoot,
      preview.currentDigests.keys,
    );
    for (final item in undoItems) {
      context?.checkCancelled();
      await _copyRecoveryItem(
        preview.targetRoot,
        undoRoot,
        item,
        inject: false,
      );
      if (await _recoveryDigest(p.join(undoRoot, item['path'] as String)) !=
          item['digest']) {
        throw StateError(
          localizationsFor(settings.language).kernelRecoveryTargetChanged,
        );
      }
    }
    await _writeRecoveryManifest(
      undoRoot,
      preview.targetRoot,
      preview.backup.kind,
      undoItems,
      beforeRecovery: true,
    );
    context?.checkCancelled();
    try {
      for (final item in preview.items) {
        context?.checkCancelled();
        await _removeRecoveryTarget(preview.targetRoot, item['path'] as String);
        await _copyRecoveryItem(
          preview.backup.path,
          preview.targetRoot,
          item,
          inject: true,
        );
      }
      context?.checkCancelled();
    } catch (_) {
      for (final item in undoItems) {
        await _removeRecoveryTarget(preview.targetRoot, item['path'] as String);
        await _copyRecoveryItem(
          undoRoot,
          preview.targetRoot,
          item,
          inject: false,
        );
      }
      rethrow;
    }
    await _detectInstalled();
    _notifyRecoveryChanged();
  }

  Future<void> _validateRecoverySource(String path) async {
    final roots = [
      backupDirectory,
      paths.file('backups/kernel-install-mode'),
      _recoveryUndoRoot,
    ];
    if (!roots.any(
      (root) => p.equals(
        p.dirname(p.normalize(p.absolute(path))),
        p.normalize(p.absolute(root)),
      ),
    )) {
      throw FormatException(
        localizationsFor(settings.language).kernelRecoveryInvalidBackup,
      );
    }
    await _regularRecoveryDirectory(p.dirname(path));
    await _regularRecoveryDirectory(path);
  }

  Future<void> _validateRecoveryTarget(String root) async {
    if (!p.isAbsolute(root) ||
        ![steamRoot, dedicatedRoot].any(
          (known) =>
              known.isNotEmpty &&
              p.equals(
                p.normalize(p.absolute(known)),
                p.normalize(p.absolute(root)),
              ),
        )) {
      throw StateError(
        localizationsFor(settings.language).kernelRecoveryTargetMismatch,
      );
    }
    await _regularRecoveryDirectory(root);
  }

  void _validateRecoveryRelative(String relative) {
    if (relative.isEmpty ||
        relative.contains(':') ||
        p.isAbsolute(relative) ||
        p.normalize(relative) != relative ||
        relative == '.' ||
        relative == '..' ||
        relative.startsWith('..${p.separator}')) {
      throw FormatException(
        localizationsFor(settings.language).kernelRecoveryInvalidBackup,
      );
    }
  }

  Future<void> _validateRecoveryParents(String root, String target) async {
    var directory = p.dirname(target);
    while (!p.equals(directory, root)) {
      if (!p.isWithin(root, directory)) {
        throw FormatException(
          localizationsFor(settings.language).kernelRecoveryInvalidBackup,
        );
      }
      final type = await FileSystemEntity.type(directory, followLinks: false);
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.directory) {
        throw FileSystemException(
          localizationsFor(settings.language).kernelRecoveryInvalidBackup,
          directory,
        );
      }
      directory = p.dirname(directory);
    }
  }

  Future<void> _regularRecoveryDirectory(String path) async {
    if (await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw FileSystemException(
        localizationsFor(settings.language).kernelRecoveryInvalidBackup,
        path,
      );
    }
    if (await pathContainsLink(path)) {
      throw FileSystemException(
        localizationsFor(settings.language).kernelRecoveryInvalidBackup,
        path,
      );
    }
  }

  Future<Map<String, dynamic>> _readRecoveryJson(File file) async {
    await _assertRegularFile(file);
    return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
  }

  Future<String> _recoveryDigest(String path) async {
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return 'missing';
    if (type == FileSystemEntityType.file) {
      return 'file:${await sha256.bind(File(path).openRead()).first}';
    }
    if (type != FileSystemEntityType.directory) {
      throw FileSystemException(
        localizationsFor(settings.language).kernelRecoveryInvalidBackup,
        path,
      );
    }
    final entries = await Directory(path).list(followLinks: false).toList();
    entries.sort((a, b) => a.path.compareTo(b.path));
    final values = <String>[];
    for (final child in entries) {
      values.add(
        '${p.basename(child.path)}:${await _recoveryDigest(child.path)}',
      );
    }
    return 'directory:${sha256.convert(utf8.encode(jsonEncode(values)))}';
  }

  Future<Map<String, dynamic>> _recoveryItem(
    String root,
    String relative,
  ) async {
    _validateRecoveryRelative(relative);
    return {
      'path': relative,
      'digest': await _recoveryDigest(p.join(root, relative)),
    };
  }

  Future<List<Map<String, dynamic>>> _recoveryItems(
    String root,
    Iterable<String> names,
  ) async => [for (final name in names) await _recoveryItem(root, name)];

  Future<void> _writeRecoveryManifest(
    String root,
    String targetRoot,
    KernelRecoveryKind kind,
    List<Map<String, dynamic>> items, {
    bool beforeRecovery = false,
  }) => writeJsonAtomic(File(p.join(root, 'recovery.json')), {
    'createdAt': DateTime.now().toUtc().toIso8601String(),
    'targetRoot': targetRoot,
    'kind': kind.name,
    'beforeRecovery': beforeRecovery,
    'items': items,
  }, encoder: _prettyJson);

  Future<void> _removeRecoveryTarget(String root, String relative) async {
    final target = p.join(root, relative);
    await _validateRecoveryParents(root, target);
    final type = await FileSystemEntity.type(target, followLinks: false);
    if (type == FileSystemEntityType.directory) {
      await _rejectDirectoryLinks(target);
      await Directory(target).delete(recursive: true);
    } else if (type == FileSystemEntityType.file) {
      await File(target).delete();
    } else if (type != FileSystemEntityType.notFound) {
      throw FileSystemException(
        localizationsFor(settings.language).kernelRecoveryInvalidBackup,
        target,
      );
    }
  }

  Future<void> _copyRecoveryItem(
    String sourceRoot,
    String targetRoot,
    Map<String, dynamic> item, {
    required bool inject,
  }) async {
    if (item['digest'] == 'missing') return;
    final relative = item['path'] as String;
    final source = p.join(sourceRoot, relative);
    final target = p.join(targetRoot, relative);
    final type = await FileSystemEntity.type(source, followLinks: false);
    if (type == FileSystemEntityType.file) {
      await File(target).parent.create(recursive: true);
      final bytes = await File(source).readAsBytes();
      if (inject) {
        await _fileWriter(File(target), bytes);
      } else {
        await writeBytesAtomic(File(target), bytes);
      }
    } else if (type == FileSystemEntityType.directory) {
      await Directory(target).create(recursive: true);
      await for (final child in Directory(source).list(followLinks: false)) {
        final childRelative = p.join(relative, p.basename(child.path));
        await _copyRecoveryItem(
          sourceRoot,
          targetRoot,
          await _recoveryItem(sourceRoot, childRelative),
          inject: inject,
        );
      }
    } else {
      throw FileSystemException(
        localizationsFor(settings.language).kernelRecoveryInvalidBackup,
        source,
      );
    }
  }
}
