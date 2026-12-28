import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/task_center.dart';

class OfflinePatchBackupException implements Exception {
  const OfflinePatchBackupException(this.code, [this.details = '']);

  final String code;
  final String details;

  @override
  String toString() => details.isEmpty ? code : '$code: $details';
}

abstract final class PatchDirectoryLock {
  static final _active = <String>{};

  static bool acquire(String directory) =>
      _active.add(p.canonicalize(directory));
  static bool held(String directory) =>
      _active.contains(p.canonicalize(directory));
  static void release(String directory) =>
      _active.remove(p.canonicalize(directory));
}

/// Originals use adjacent `.bak` files. The manifest only tracks managed paths.
class OfflinePatchBackupStore {
  OfflinePatchBackupStore(String directory)
    : directory = p.normalize(p.absolute(directory));

  static const manifestName = '.flsteamlua-offline-patch.json';

  final String directory;
  String get manifestPath => p.join(directory, manifestName);

  Future<bool> hasBackup() async => (await _managedFiles()).isNotEmpty;

  Future<Map<String, dynamic>?> metadata() async => (await _read())?.metadata;

  Future<List<int>?> originalBytes(String destination) async {
    final relative = await _relative(destination);
    final backup = File('${p.join(directory, relative)}.bak');
    await _rejectLinks(backup.path);
    if (await backup.exists()) return backup.readAsBytes();
    final file = File(p.join(directory, relative));
    return await file.exists() ? file.readAsBytes() : null;
  }

  Future<T> transaction<T>(
    Future<T> Function(OfflinePatchBackupTransaction transaction) operation, {
    TaskContext? task,
  }) async {
    if (!PatchDirectoryLock.acquire(directory)) {
      throw const OfflinePatchBackupException('busy');
    }
    OfflinePatchBackupTransaction? transaction;
    try {
      final original = await _read();
      transaction = OfflinePatchBackupTransaction._(
        this,
        original ?? _BackupState(),
        original != null,
        task,
      );
      final result = await operation(transaction);
      task?.checkCancelled();
      await _writeState(transaction._state);
      return result;
    } catch (_) {
      await transaction?._rollback();
      rethrow;
    } finally {
      PatchDirectoryLock.release(directory);
    }
  }

  Future<void> restore({String? executable, TaskContext? task}) async {
    final state = await _read();
    final managed = await _managedFiles(executable: executable);
    if (managed.isEmpty && state == null) return;
    // Read originals before changing the first target, then retain .bak on failure.
    final originals = <String, List<int>?>{};
    final backups = <String>[];
    for (final relative in managed) {
      final target = p.join(directory, relative);
      final backup = File('$target.bak');
      await _rejectLinks(backup.path);
      if (await backup.exists()) {
        originals[relative] = await backup.readAsBytes();
        backups.add(backup.path);
      } else if (state?.files[relative] == false) {
        originals[relative] = null;
      } else {
        throw OfflinePatchBackupException('invalidBackup', relative);
      }
    }
    await transaction((transaction) async {
      for (final entry in originals.entries) {
        task?.checkCancelled();
        if (entry.value case final bytes?) {
          await transaction.writeBytes(entry.key, bytes);
        } else {
          await transaction.deleteFile(entry.key);
        }
        task?.log(p.join(directory, entry.key));
      }
      for (final path in backups) {
        await transaction._deleteBackup(path);
      }
    }, task: task);
    // Cancellation is checked before the commit above. Complete its cleanup.
    if (state != null) await _removeEmptyDirectories(state.directories);
    final manifest = File(manifestPath);
    if (await manifest.exists()) await manifest.delete();
  }

  Future<Set<String>> _managedFiles({String? executable}) async {
    final state = await _read();
    final result = {...?state?.files.keys};
    final apiDirectories = <String>{directory};
    final executables = <String>[];
    await for (final entity in Directory(
      directory,
    ).list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path).toLowerCase();
      if (name == 'steam_api.dll.bak' || name == 'steam_api64.dll.bak') {
        final target = p.withoutExtension(entity.path);
        result.add(await _relative(target));
        apiDirectories.add(p.dirname(target));
      } else if (name == 'steam_api.dll' || name == 'steam_api64.dll') {
        apiDirectories.add(p.dirname(entity.path));
      } else if (name.endsWith('.exe.bak')) {
        executables.add(entity.path);
      }
    }
    for (final path in executables) {
      if (apiDirectories.contains(p.dirname(path))) {
        result.add(await _relative(p.withoutExtension(path)));
      }
    }
    final selected = executable ?? state?.metadata['executable'] as String?;
    if (selected != null) {
      final relative = await _relative(selected);
      if (await File('${p.join(directory, relative)}.bak').exists()) {
        result.add(relative);
      }
    }
    return result;
  }

  Future<_BackupState?> _read() async {
    await _checkRoot();
    final manifest = File(manifestPath);
    if (!await manifest.exists()) return null;
    final value = jsonDecode(await manifest.readAsString(encoding: utf8));
    if (value is! Map<String, dynamic> ||
        value['format'] != 1 ||
        value['files'] is! List ||
        value['directories'] is! List ||
        value['metadata'] is! Map<String, dynamic>) {
      throw const OfflinePatchBackupException('invalidBackup');
    }
    final result = _BackupState(
      metadata: Map<String, dynamic>.from(value['metadata'] as Map),
    );
    for (final entry in value['files'] as List) {
      if (entry is! Map<String, dynamic> ||
          entry['path'] is! String ||
          entry['existed'] is! bool) {
        throw const OfflinePatchBackupException('invalidBackup');
      }
      final relative = await _relative(entry['path'] as String);
      if (result.files.containsKey(relative)) {
        throw const OfflinePatchBackupException('invalidBackup');
      }
      result.files[relative] = entry['existed'] as bool;
    }
    for (final entry in value['directories'] as List) {
      if (entry is! String) {
        throw const OfflinePatchBackupException('invalidBackup');
      }
      result.directories.add(await _relative(entry));
    }
    return result;
  }

  Future<void> _writeState(_BackupState state) =>
      File(manifestPath).writeAsString(
        const JsonEncoder.withIndent('  ').convert(state.toJson()),
        encoding: utf8,
        flush: true,
      );

  Future<void> _checkRoot() async {
    if (!await Directory(directory).exists() ||
        p.dirname(directory) == directory) {
      throw const OfflinePatchBackupException('invalidDirectory');
    }
    await _rejectLinks(manifestPath);
  }

  Future<String> _relative(String destination) async {
    final absolute = p.normalize(
      p.isAbsolute(destination) ? destination : p.join(directory, destination),
    );
    if (!p.isWithin(directory, absolute) || p.equals(manifestPath, absolute)) {
      throw OfflinePatchBackupException('invalidBackupPath', destination);
    }
    await _rejectLinks(absolute);
    return p.relative(absolute, from: directory);
  }

  Future<void> _rejectLinks(String path) async {
    var current = path;
    while (p.isWithin(directory, current) || p.equals(directory, current)) {
      if (await FileSystemEntity.type(current, followLinks: false) ==
          FileSystemEntityType.link) {
        throw OfflinePatchBackupException('invalidBackupPath', current);
      }
      if (p.equals(current, directory)) break;
      current = p.dirname(current);
    }
  }

  Future<void> _removeEmptyDirectories(Iterable<String> relativePaths) async {
    final directories = relativePaths.toList()
      ..sort((left, right) => right.length.compareTo(left.length));
    for (final relative in directories) {
      final path = Directory(p.join(directory, relative));
      if (await path.exists() && await path.list(followLinks: false).isEmpty) {
        await path.delete();
      }
    }
  }
}

class OfflinePatchBackupTransaction {
  OfflinePatchBackupTransaction._(
    this._store,
    _BackupState state,
    this._manifestExisted,
    this._task,
  ) : _state = state.copy(),
      _originalState = state;

  final OfflinePatchBackupStore _store;
  final TaskContext? _task;
  final _BackupState _state;
  final _BackupState _originalState;
  final bool _manifestExisted;
  final Map<String, List<int>?> _before = {};
  final Set<String> _createdDirectories = {};
  final Set<String> _createdBackups = {};

  Future<List<int>?> originalBytes(String destination) =>
      _store.originalBytes(destination);

  void updateMetadata(Map<String, Object?> values) =>
      _state.metadata.addAll(values);

  Future<void> writeBytes(String destination, List<int> bytes) async {
    final relative = await _capture(destination);
    await _ensureParent(relative);
    await File(p.join(_store.directory, relative))
        .writeAsBytes(bytes, flush: true);
    _task?.checkCancelled();
  }

  Future<void> copyFile(String source, String destination) async =>
      writeBytes(destination, await File(source).readAsBytes());

  /// Removes a previous deployment's file without consuming its first backup.
  Future<void> resetFile(String destination) async {
    final relative = await _store._relative(destination);
    if (_state.files[relative] == false) {
      await deleteFile(relative);
    } else if (_state.files[relative] == true) {
      await copyFile('${p.join(_store.directory, relative)}.bak', relative);
    }
  }

  Future<void> deleteFile(String destination) async {
    final relative = await _capture(destination);
    final file = File(p.join(_store.directory, relative));
    if (await file.exists()) await file.delete();
    _task?.checkCancelled();
  }

  Future<void> _deleteBackup(String path) async {
    _task?.checkCancelled();
    final relative = await _store._relative(path);
    _before[relative] = await File(path).readAsBytes();
    await File(path).delete();
    _task?.checkCancelled();
  }

  Future<String> _capture(String destination) async {
    _task?.checkCancelled();
    final relative = await _store._relative(destination);
    if (_before.containsKey(relative)) return relative;
    final target = p.join(_store.directory, relative);
    final type = await FileSystemEntity.type(target, followLinks: false);
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.file) {
      throw OfflinePatchBackupException('invalidBackupPath', relative);
    }
    final exists = type == FileSystemEntityType.file;
    _before[relative] = exists ? await File(target).readAsBytes() : null;
    if (_state.files[relative] == true && !await File('$target.bak').exists()) {
      throw OfflinePatchBackupException('invalidBackup', relative);
    }
    if (!_state.files.containsKey(relative)) {
      final backup = File('$target.bak');
      await _store._rejectLinks(backup.path);
      final backupExists = await backup.exists();
      if (exists && !backupExists) {
        _createdBackups.add(backup.path);
        await File(target).copy(backup.path);
      }
      _state.files[relative] = exists || backupExists;
    }
    return relative;
  }

  Future<void> _ensureParent(String relative) async {
    var parent = p.dirname(p.join(_store.directory, relative));
    while (p.isWithin(_store.directory, parent) &&
        !await Directory(parent).exists()) {
      final relativeParent = p.relative(parent, from: _store.directory);
      _createdDirectories.add(relativeParent);
      _state.directories.add(relativeParent);
      parent = p.dirname(parent);
    }
    await Directory(p.dirname(p.join(_store.directory, relative)))
        .create(recursive: true);
  }

  Future<void> _rollback() async {
    for (final entry in _before.entries.toList().reversed) {
      final target = File(p.join(_store.directory, entry.key));
      if (entry.value case final bytes?) {
        await target.parent.create(recursive: true);
        await target.writeAsBytes(bytes, flush: true);
      } else if (await target.exists()) {
        await target.delete();
      }
    }
    for (final path in _createdBackups) {
      if (await File(path).exists()) await File(path).delete();
    }
    await _store._removeEmptyDirectories(_createdDirectories);
    if (_manifestExisted) {
      await _store._writeState(_originalState);
    } else {
      final manifest = File(_store.manifestPath);
      if (await manifest.exists()) await manifest.delete();
    }
  }
}

class _BackupState {
  _BackupState({Map<String, dynamic>? metadata}) : metadata = metadata ?? {};

  final Map<String, bool> files = {};
  final Set<String> directories = {};
  final Map<String, dynamic> metadata;

  _BackupState copy() => _BackupState(metadata: Map.of(metadata))
    ..files.addAll(files)
    ..directories.addAll(directories);

  Map<String, Object?> toJson() => {
    'format': 1,
    'files': [
      for (final entry in files.entries)
        {'path': p.posix.joinAll(p.split(entry.key)), 'existed': entry.value},
    ],
    'directories': [
      for (final path in directories) p.posix.joinAll(p.split(path)),
    ],
    'metadata': metadata,
  };
}
