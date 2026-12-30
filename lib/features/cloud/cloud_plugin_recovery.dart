part of 'cloud_service.dart';

class CloudPluginBackup {
  const CloudPluginBackup({
    required this.path,
    required this.createdAt,
    required this.size,
    required this.originalPath,
    required this.version,
    required this.legacy,
  });
  final String path;
  final DateTime createdAt;
  final int size;
  final String? originalPath, version;
  final bool legacy;
}

class CloudPluginRestorePlan {
  const CloudPluginRestorePlan({
    required this.backup,
    required this.targetPath,
    required this.currentDigest,
    required this.backupDigest,
  });
  final CloudPluginBackup backup;
  final String targetPath;
  final String? currentDigest, backupDigest;
}

class _PluginRecoveryData {
  const _PluginRecoveryData(this.backup, this.dll, this.metadata, this.enabled);
  final CloudPluginBackup backup;
  final List<int>? dll;
  final Map<String, dynamic>? metadata;
  final bool? enabled;
}

extension CloudPluginRecovery on CloudService {
  String get _pluginBackupRoot => paths.file('backups/cloud-dll');

  Future<CloudPluginBackup> _savePluginRecovery(
    File target, {
    required String reason,
  }) async {
    final directory = await Directory(_pluginBackupRoot)
        .create(recursive: true);
    final root = await directory.createTemp('plugin-');
    final bytes = await target.exists() ? await target.readAsBytes() : null;
    final metadata = await installedPluginMetadata();
    final metadataJson = metadata == null ? null : await _readPluginMetadata();
    final toml = await _readKernelConfig();
    final at = DateTime.now().toUtc();
    if (bytes != null) {
      await writeBytesAtomic(File(p.join(root.path, 'plugin.dll')), bytes);
    }
    await writeBytesAtomic(
      File(p.join(root.path, 'manifest.json')),
      utf8.encode(
        jsonEncode({
          'version': 1,
          'createdAt': at.toIso8601String(),
          'reason': reason,
          'target': p.normalize(p.absolute(target.path)),
          'sha256': bytes == null ? null : sha256.convert(bytes).toString(),
          'metadata': metadataJson,
          'enabled':
              CloudService._tomlValue(toml.$2, 'cloud', 'enabled') == 'true',
        }),
      ),
    );
    return CloudPluginBackup(
      path: root.path,
      createdAt: at,
      size: bytes?.length ?? 0,
      originalPath: target.path,
      version: metadata?.tag,
      legacy: false,
    );
  }

  Future<List<CloudPluginBackup>> pluginBackups() async {
    final directory = Directory(_pluginBackupRoot);
    if (!await directory.exists()) return [];
    final result = <CloudPluginBackup>[];
    await for (final entity in directory.list(followLinks: false)) {
      if ((entity is Directory &&
              await File(p.join(entity.path, 'manifest.json')).exists()) ||
          (entity is File &&
              p.extension(entity.path).toLowerCase() == '.dll')) {
        result.add((await _readPluginRecovery(entity.path)).backup);
      }
    }
    return result..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<_PluginRecoveryData> _readPluginRecovery(String path) async {
    final root = await Directory(_pluginBackupRoot).resolveSymbolicLinks();
    final type = await FileSystemEntity.type(path, followLinks: false);
    final resolved = type == FileSystemEntityType.directory
        ? await Directory(path).resolveSymbolicLinks()
        : await File(path).resolveSymbolicLinks();
    if (!p.equals(p.dirname(resolved), root) ||
        (type != FileSystemEntityType.file &&
            type != FileSystemEntityType.directory)) {
      throw const FormatException('Invalid plugin backup path');
    }
    if (type == FileSystemEntityType.file) {
      if (p.extension(path).toLowerCase() != '.dll') {
        throw const FormatException('Invalid legacy plugin backup');
      }
      final file = File(path);
      final bytes = await file.readAsBytes();
      return _PluginRecoveryData(
        CloudPluginBackup(
          path: path,
          createdAt: (await file.stat()).modified,
          size: bytes.length,
          originalPath: null,
          version: null,
          legacy: true,
        ),
        bytes,
        null,
        null,
      );
    }
    Future<List<int>> read(String name) async {
      final file = File(p.join(path, name));
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw const FormatException(
          'Plugin backup contains a linked or missing file',
        );
      }
      return file.readAsBytes();
    }

    final json = jsonDecode(utf8.decode(await read('manifest.json')));
    if (json is! Map<String, dynamic> ||
        json['version'] != 1 ||
        json['target'] is! String ||
        !p.isAbsolute(json['target'] as String) ||
        json['createdAt'] is! String ||
        json['enabled'] is! bool ||
        (json['sha256'] != null &&
            (json['sha256'] is! String ||
                !RegExp(r'^[a-f0-9]{64}$')
                    .hasMatch(json['sha256'] as String)))) {
      throw const FormatException('Invalid plugin backup manifest');
    }
    final digest = json['sha256'] as String?;
    final bytes = digest == null ? null : await read('plugin.dll');
    if (bytes != null && sha256.convert(bytes).toString() != digest) {
      throw const FormatException('Plugin backup checksum mismatch');
    }
    final rawMetadata = json['metadata'];
    if (rawMetadata != null &&
        (rawMetadata is! Map<String, dynamic> ||
            rawMetadata['tag'] is! String ||
            rawMetadata['sha256'] != digest ||
            rawMetadata['repository'] is! String ||
            ReleaseRepository.tryParse(rawMetadata['repository'] as String) ==
                null ||
            rawMetadata['installedAt'] is! String ||
            DateTime.tryParse(rawMetadata['installedAt'] as String) == null)) {
      throw const FormatException('Invalid plugin backup installation record');
    }
    final metadata = rawMetadata as Map<String, dynamic>?;
    return _PluginRecoveryData(
      CloudPluginBackup(
        path: path,
        createdAt: DateTime.parse(json['createdAt'] as String),
        size: bytes?.length ?? 0,
        originalPath: json['target'] as String,
        version: metadata?['tag'] as String?,
        legacy: false,
      ),
      bytes,
      metadata,
      json['enabled'] as bool,
    );
  }

  Future<CloudPluginRestorePlan> previewPluginRestore(
    CloudPluginBackup backup,
  ) async {
    final data = await _readPluginRecovery(backup.path);
    final toml = await _readKernelConfig();
    final target = p.normalize(p.absolute(_pluginTarget(toml.$2)));
    if (data.backup.originalPath != null &&
        !p.equals(target, p.normalize(p.absolute(data.backup.originalPath!)))) {
      throw const FormatException(
        'Plugin backup belongs to a different installation path',
      );
    }
    return CloudPluginRestorePlan(
      backup: data.backup,
      targetPath: target,
      currentDigest: await _pluginFileDigest(File(target)),
      backupDigest: data.dll == null
          ? null
          : sha256.convert(data.dll!).toString(),
    );
  }

  Future<String?> _pluginFileDigest(File file) async {
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file) {
      throw const FormatException('Plugin target is not a regular file');
    }
    return (await sha256.bind(file.openRead()).first).toString();
  }

  Future<void> restorePluginBackup(
    CloudPluginRestorePlan plan, {
    bool allowLegacyTarget = false,
    TaskContext? context,
  }) async {
    await _withPlugin(
      () => _restorePluginBackup(
        plan,
        allowLegacyTarget: allowLegacyTarget,
        context: context,
      ),
      extra: [ResourceAccess.read(ResourceScope.file(plan.backup.path))],
    );
    await refresh(includeRemote: false);
  }

  Future<void> _restorePluginBackup(
    CloudPluginRestorePlan plan, {
    bool allowLegacyTarget = false,
    TaskContext? context,
  }) async {
    if (plan.backup.legacy && !allowLegacyTarget) {
      throw const FormatException(
        'Confirm the destination for this legacy DLL backup',
      );
    }
    if ((await _processReader()).any(
      (process) =>
          p.basename(process.executablePath).toLowerCase() == 'steam.exe',
    )) {
      throw StateError(_l10n.cloudSteamMustStop);
    }
    final fresh = await previewPluginRestore(plan.backup);
    if (fresh.targetPath != plan.targetPath ||
        fresh.currentDigest != plan.currentDigest ||
        fresh.backupDigest != plan.backupDigest) {
      throw const FormatException('Plugin or backup changed after preview');
    }
    final data = await _readPluginRecovery(plan.backup.path);
    context?.checkCancelled();
    final target = File(plan.targetPath);
    final undo = await _savePluginRecovery(target, reason: 'before-restore');
    final original = await _pluginRecoveryRollbackFiles(target);
    try {
      await _applyPluginRecovery(data, target);
      if (await _pluginFileDigest(target) != plan.backupDigest) {
        throw const FormatException('Restored plugin checksum mismatch');
      }
      context?.setOutputPath(undo.path);
    } catch (_) {
      await _rollbackPluginRecovery(original);
      rethrow;
    }
    _pluginRevision.value++;
  }

  Future<Map<File, List<int>?>> _pluginRecoveryRollbackFiles(
    File target,
  ) async {
    final files = [
      target,
      File(paths.file(CloudService._pluginMetadataFile)),
      _configFile,
      File(p.join(_kernelRoot(), 'opensteamtool.toml')),
      File(p.join(_kernelRoot(), 'cloud_redirect', 'config.json')),
    ];
    return {
      for (final file in files)
        file: await file.exists() ? await file.readAsBytes() : null,
    };
  }

  Future<void> _rollbackPluginRecovery(Map<File, List<int>?> original) async {
    final failures = <String>[];
    for (final entry in original.entries) {
      try {
        await _restorePluginFile(entry.key, entry.value);
      } catch (error) {
        failures.add('${entry.key.path}: $error');
      }
    }
    _versionStamp = null;
    if (failures.isNotEmpty) {
      throw StateError('Plugin rollback failed: $failures');
    }
  }

  Future<void> _applyPluginRecovery(
    _PluginRecoveryData data,
    File target,
  ) async {
    await _restorePluginFile(target, data.dll);
    final metadata = data.metadata;
    await _restorePluginFile(
      File(paths.file(CloudService._pluginMetadataFile)),
      metadata == null
          ? null
          : utf8.encode(jsonEncode({...metadata, 'path': target.path})),
    );
    // Storage selection and credentials remain current. Only plugin enablement
    // belongs to this recovery snapshot; unknown legacy DLLs stay disabled.
    await _setKernelEnabled(data.enabled ?? false);
    _versionStamp = null;
  }
}
