part of 'cloud_migration.dart';

class CloudMigrationBackupFile {
  const CloudMigrationBackupFile(this.path, this.file, this.digest);
  final String path;
  final String? file, digest;
}

class CloudMigrationBackup {
  const CloudMigrationBackup({
    required this.path,
    required this.createdAt,
    required this.target,
    required this.files,
  });
  final String path;
  final DateTime createdAt;
  final CloudTarget target;
  final List<CloudMigrationBackupFile> files;
}

class CloudMigrationRestorePlan {
  const CloudMigrationRestorePlan(this.backup, this.currentDigests);
  final CloudMigrationBackup backup;
  final Map<String, String?> currentDigests;
}

extension CloudMigrationRecovery on CloudMigration {
  Future<List<CloudMigrationBackup>> backups() async {
    final root = Directory(backupRoot);
    if (!await root.exists()) return [];
    final result = <CloudMigrationBackup>[];
    await for (final entry in root.list(followLinks: false)) {
      if (entry is Directory &&
          await File(p.join(entry.path, 'manifest.json')).exists()) {
        result.add(await _readRecovery(entry.path));
      }
    }
    return result..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<CloudMigrationBackup> _readRecovery(String path) async {
    final root = await Directory(backupRoot).resolveSymbolicLinks();
    if (await FileSystemEntity.type(path, followLinks: false) !=
            FileSystemEntityType.directory ||
        !p.equals(
          p.dirname(await Directory(path).resolveSymbolicLinks()),
          root,
        )) {
      throw const FormatException(
        'Migration backup is outside the backup directory',
      );
    }
    final manifest = File(p.join(path, 'manifest.json'));
    if (await FileSystemEntity.type(manifest.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FormatException('Invalid migration backup manifest path');
    }
    final document = jsonDecode(await manifest.readAsString());
    if (document is! Map<String, dynamic> ||
        document['version'] != 1 ||
        !const [
          'migration-conflicts',
          'before-migration-restore',
        ].contains(document['operation']) ||
        document['target'] is! Map<String, dynamic> ||
        document['files'] is! List) {
      throw const FormatException('Invalid migration backup manifest');
    }
    final target = CloudTarget.fromJson(
      document['target'] as Map<String, dynamic>,
    );
    if (target.storageId.isEmpty ||
        target.fingerprint.isEmpty ||
        target.provider.isEmpty) {
      throw const FormatException('Missing migration backup storage identity');
    }
    final files = <CloudMigrationBackupFile>[];
    final names = <String>{};
    for (final raw in document['files'] as List) {
      if (raw is! Map || raw['path'] is! String) {
        throw const FormatException('Invalid migration backup entry');
      }
      final remote = raw['path'] as String;
      if (remote != normalizeRemotePath(remote) ||
          remote.contains(':') ||
          !RegExp(r'^\d+/\d+/.+').hasMatch(remote) ||
          !names.add(remote)) {
        throw const FormatException('Invalid migration backup remote path');
      }
      final name = raw['file'];
      final digest = raw['sha256'];
      if (raw['absent'] == true &&
          document['operation'] == 'before-migration-restore') {
        files.add(CloudMigrationBackupFile(remote, null, null));
        continue;
      }
      if (name is! String ||
          !RegExp(r'^\d+\.bin$').hasMatch(name) ||
          digest is! String ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(digest)) {
        throw const FormatException('Invalid migration backup file');
      }
      final file = File(p.join(path, name));
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          await cloudBytesDigest(await file.readAsBytes()) != digest) {
        throw const FormatException('Migration backup checksum mismatch');
      }
      files.add(CloudMigrationBackupFile(remote, name, digest));
    }
    return CloudMigrationBackup(
      path: path,
      createdAt: document['createdAt'] == null
          ? (await manifest.stat()).modified
          : DateTime.parse(document['createdAt'] as String),
      target: target,
      files: List.unmodifiable(files),
    );
  }

  Future<Map<String, Uint8List?>> _currentRecoveryFiles(
    CloudMigrationBackup backup,
    RemoteStore store, {
    TaskContext? context,
  }) async {
    final present = <String>{};
    final games = backup.files
        .map((file) => file.path.split('/').take(2).join('/'))
        .toSet();
    for (final game in games) {
      present.addAll(
        (await cloudRemoteInventory(
          store,
          game,
          context: context,
        )).map((file) => file.path),
      );
    }
    return {
      for (final file in backup.files)
        file.path: present.contains(file.path)
            ? await store.read(file.path)
            : null,
    };
  }

  Future<CloudMigrationRestorePlan> previewRestore(
    CloudMigrationBackup backup, {
    TaskContext? context,
  }) async {
    final fresh = await _readRecovery(backup.path);
    if (!(await targetFor(fresh.target.storageId)).matches(fresh.target)) {
      throw const FormatException(
        'Migration backup belongs to a different storage configuration',
      );
    }
    final current = await _currentRecoveryFiles(
      fresh,
      await storeFor(fresh.target.storageId),
      context: context,
    );
    return CloudMigrationRestorePlan(fresh, {
      for (final entry in current.entries)
        entry.key: entry.value == null
            ? null
            : await cloudBytesDigest(entry.value!),
    });
  }

  Future<CloudMigrationBackup> restore(
    CloudMigrationRestorePlan plan, {
    TaskContext? context,
  }) => coordinator.run([
    ResourceAccess.read(ResourceScope.file(plan.backup.path)),
    ..._resources(plan.backup.target, [
      for (final path
          in plan.backup.files
              .map((file) => file.path.split('/').take(2).join('/'))
              .toSet())
        CloudRemoteGame(path.split('/').first, int.parse(path.split('/').last)),
    ], write: true),
  ], () => _restore(plan, context: context));

  Future<CloudMigrationBackup> _restore(
    CloudMigrationRestorePlan plan, {
    TaskContext? context,
  }) async {
    final backup = await _readRecovery(plan.backup.path);
    if (!(await targetFor(backup.target.storageId)).matches(backup.target) ||
        !backup.target.matches(plan.backup.target) ||
        backup.files.length != plan.backup.files.length ||
        backup.files.any(
          (file) => !plan.backup.files.any(
            (old) => old.path == file.path && old.digest == file.digest,
          ),
        )) {
      throw const FormatException(
        'Migration backup or storage changed after preview',
      );
    }
    final store = await storeFor(backup.target.storageId);
    final current = await _currentRecoveryFiles(
      backup,
      store,
      context: context,
    );
    for (final entry in current.entries) {
      final digest = entry.value == null
          ? null
          : await cloudBytesDigest(entry.value!);
      if (!plan.currentDigests.containsKey(entry.key) ||
          digest != plan.currentDigests[entry.key]) {
        throw const FormatException(
          'Destination changed after recovery preview',
        );
      }
    }
    context?.checkCancelled();
    final root = await Directory(backupRoot).create(recursive: true);
    final undo = await root.createTemp('migration-');
    final undoRecords = <Map<String, dynamic>>[];
    for (final entry in current.entries) {
      final bytes = entry.value;
      final name = '${undoRecords.length}.bin';
      if (bytes != null) {
        await writeBytesAtomic(File(p.join(undo.path, name)), bytes);
      }
      undoRecords.add({
        'path': entry.key,
        if (bytes == null) 'absent': true,
        if (bytes != null) 'file': name,
        if (bytes != null) 'sha256': await cloudBytesDigest(bytes),
      });
    }
    await writeBytesAtomic(
      File(p.join(undo.path, 'manifest.json')),
      utf8.encode(
        jsonEncode({
          'version': 1,
          'operation': 'before-migration-restore',
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'target': backup.target.toJson(),
          'files': undoRecords,
        }),
      ),
    );
    final files = [...backup.files]
      ..sort((a, b) {
        int order(CloudMigrationBackupFile file) => CloudMigrationFile(
          path: file.path,
          size: 0,
          sourceDigest: '',
          destinationDigest: null,
        ).publishOrder;
        return order(a).compareTo(order(b));
      });
    final attempted = <String>[];
    try {
      for (final file in files) {
        context?.checkCancelled();
        attempted.add(file.path);
        context?.report(file.path);
        if (file.file == null) {
          if (current[file.path] != null) await store.delete(file.path);
        } else {
          await store.write(
            file.path,
            await File(p.join(backup.path, file.file!)).readAsBytes(),
          );
          if (await cloudBytesDigest(await store.read(file.path)) !=
              file.digest) {
            throw const FormatException(
              'Recovered migration file verification failed',
            );
          }
        }
      }
    } catch (error) {
      final failures = <String>[];
      for (final path in attempted.reversed) {
        try {
          final bytes = current[path];
          if (bytes == null) {
            await store.delete(path);
          } else {
            await store.write(path, bytes);
            if (await cloudBytesDigest(await store.read(path)) !=
                await cloudBytesDigest(bytes)) {
              throw const FormatException(
                'Recovery rollback verification failed',
              );
            }
          }
        } catch (failure) {
          failures.add('$path: $failure');
        }
      }
      if (failures.isNotEmpty) {
        throw StateError('$error; rollback: $failures; backup: ${undo.path}');
      }
      rethrow;
    }
    context?.setOutputPath(undo.path);
    return _readRecovery(undo.path);
  }
}
