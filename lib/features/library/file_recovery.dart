import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/atomic_file.dart';
import '../../core/task_center.dart';

typedef FileRecoveryWriter = Future<void> Function(File file, List<int> bytes);

class FileRecoveryBackup {
  const FileRecoveryBackup({
    required this.path,
    required this.fileName,
    required this.createdAt,
    required this.bytes,
    required this.operation,
    this.targetPath,
    this.digest,
    this.appId,
  });

  final String path, fileName, operation;
  final DateTime createdAt;
  final int bytes;
  final String? targetPath, digest;
  final int? appId;
}

class FileRecoveryPreview {
  const FileRecoveryPreview({
    required this.backup,
    required this.targetPath,
    required this.sourceDigest,
    required this.currentDigest,
  });

  final FileRecoveryBackup backup;
  final String targetPath, sourceDigest;
  final String? currentDigest;
  bool get overwrites => currentDigest != null;
}

/// Persistent recovery records for user-authored Lua and overwritten imports.
/// Destinations are checked against the library's current content directories.
class FileRecoveryStore {
  FileRecoveryStore({required this.paths, FileRecoveryWriter? writer})
    : _write = writer ?? writeBytesAtomic;

  final AppPaths paths;
  final FileRecoveryWriter _write;
  static const _folders = ['library', 'lua', 'content-imports'];
  static const _extensions = {'.lua', '.manifest', '.bin'};
  String get _root => p.normalize(p.absolute(paths.file('backups')));
  String get _index => p.join(_root, 'file-recovery-index');

  String _indexPath(String relative) =>
      p.join(_index, '${sha256.convert(utf8.encode(relative))}.json');

  Future<void> register({
    required String backupPath,
    required String targetPath,
    required String operation,
    int? appId,
  }) async {
    final source = p.normalize(p.absolute(backupPath));
    await _checkBackup(source);
    final target = p.normalize(p.absolute(targetPath));
    if (!_extensions.contains(p.extension(target).toLowerCase())) {
      throw const FormatException('Unsupported recovery file');
    }
    final data = await File(source).readAsBytes();
    final relative = p.relative(source, from: _root);
    await writeBytesAtomic(
      File(_indexPath(relative)),
      utf8.encode(
        jsonEncode({
          'backup': relative,
          'target': target,
          'fileName': p.basename(target),
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'bytes': data.length,
          'sha256': sha256.convert(data).toString(),
          'operation': operation,
          'appId': appId ?? _luaAppId(p.basename(target)),
        }),
      ),
    );
  }

  Future<String?> capture(
    File target, {
    required String operation,
    int? appId,
  }) async {
    final type = await FileSystemEntity.type(target.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file) {
      throw FileSystemException(
        'Recovery source must be a regular file',
        target.path,
      );
    }
    final backup = File(
      p.join(
        _root,
        'library',
        '${DateTime.now().microsecondsSinceEpoch}-${p.basename(target.path)}',
      ),
    );
    await backup.parent.create(recursive: true);
    await target.copy(backup.path);
    await register(
      backupPath: backup.path,
      targetPath: target.path,
      operation: operation,
      appId: appId,
    );
    return backup.path;
  }

  Future<List<FileRecoveryBackup>> backups({int? appId}) async {
    final result = <FileRecoveryBackup>[];
    for (final folder in _folders) {
      final directory = Directory(p.join(_root, folder));
      if (!await directory.exists()) continue;
      await _checkParents(directory.path, _root);
      await for (final entry in directory.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entry is! File) continue;
        final name = _legacyName(folder, p.basename(entry.path));
        if (!_extensions.contains(p.extension(name).toLowerCase())) continue;
        final relative = p.relative(entry.path, from: _root);
        final metadata = File(_indexPath(relative));
        FileRecoveryBackup backup;
        if (await metadata.exists()) {
          await _checkParents(metadata.path, _root);
          final value = jsonDecode(await metadata.readAsString());
          if (value is! Map<String, dynamic> ||
              value['backup'] != relative ||
              value['fileName'] != name ||
              value['target'] is! String ||
              !p.isAbsolute(value['target'] as String) ||
              p.basename(value['target'] as String) != name ||
              value['bytes'] is! int ||
              (value['bytes'] as int) < 0 ||
              value['sha256'] is! String ||
              !RegExp(r'^[a-f0-9]{64}$').hasMatch(value['sha256'] as String) ||
              value['operation'] is! String ||
              value['createdAt'] is! String ||
              (value['appId'] != null && value['appId'] is! int)) {
            throw FileSystemException(
              'Invalid file recovery record',
              metadata.path,
            );
          }
          backup = FileRecoveryBackup(
            path: entry.path,
            fileName: name,
            createdAt: DateTime.parse(value['createdAt'] as String),
            bytes: value['bytes'] as int,
            operation: value['operation'] as String,
            targetPath: value['target'] as String,
            digest: value['sha256'] as String,
            appId: value['appId'] as int?,
          );
        } else {
          final stat = await entry.stat();
          backup = FileRecoveryBackup(
            path: entry.path,
            fileName: name,
            createdAt: stat.modified,
            bytes: stat.size,
            operation: 'unrecorded',
            appId: _luaAppId(name),
          );
        }
        if (appId == null || backup.appId == appId) result.add(backup);
      }
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Future<FileRecoveryPreview> preview(
    FileRecoveryBackup backup, {
    required List<String> allowedRoots,
    String? targetPath,
  }) async {
    final target = targetPath ?? backup.targetPath;
    if (target == null) {
      throw const FormatException('Select the recovery destination first');
    }
    await _checkTarget(backup, target, allowedRoots);
    final bytes = await _readBackup(backup);
    final current = File(target);
    return FileRecoveryPreview(
      backup: backup,
      targetPath: p.normalize(p.absolute(target)),
      sourceDigest: sha256.convert(bytes).toString(),
      currentDigest: await current.exists()
          ? sha256.convert(await current.readAsBytes()).toString()
          : null,
    );
  }

  Future<void> restore(
    FileRecoveryPreview preview, {
    required List<String> allowedRoots,
    TaskContext? context,
  }) async {
    context?.checkCancelled();
    await _checkTarget(preview.backup, preview.targetPath, allowedRoots);
    final bytes = await _readBackup(preview.backup);
    if (sha256.convert(bytes).toString() != preview.sourceDigest) {
      throw const FileSystemException('Backup changed after recovery preview');
    }
    final target = File(preview.targetPath);
    final before = await target.exists() ? await target.readAsBytes() : null;
    final currentDigest = before == null
        ? null
        : sha256.convert(before).toString();
    if (currentDigest != preview.currentDigest) {
      throw const FileSystemException(
        'Destination changed after recovery preview',
      );
    }
    if (before != null) {
      await capture(
        target,
        operation: 'beforeRestore',
        appId: preview.backup.appId,
      );
    }
    context?.checkCancelled();
    try {
      await _write(target, bytes);
    } catch (_) {
      if (before == null) {
        if (await target.exists()) await target.delete();
      } else {
        await writeBytesAtomic(target, before);
      }
      rethrow;
    }
    context?.setOutputPath(target.path);
  }

  Future<List<int>> _readBackup(FileRecoveryBackup backup) async {
    await _checkBackup(backup.path);
    final bytes = await File(backup.path).readAsBytes();
    if (backup.digest != null &&
        (bytes.length != backup.bytes ||
            sha256.convert(bytes).toString() != backup.digest)) {
      throw const FileSystemException('Backup checksum mismatch');
    }
    if (p.extension(backup.fileName).toLowerCase() == '.lua') {
      utf8.decode(bytes);
    }
    return bytes;
  }

  Future<void> _checkBackup(String source) async {
    final normalized = p.normalize(p.absolute(source));
    if (!_folders.any(
      (folder) => p.isWithin(p.join(_root, folder), normalized),
    )) {
      throw FileSystemException(
        'Backup is outside the content backup directories',
        source,
      );
    }
    await _checkParents(normalized, _root);
    if (await FileSystemEntity.type(normalized, followLinks: false) !=
        FileSystemEntityType.file) {
      throw FileSystemException('Backup is not a regular file', source);
    }
  }

  Future<void> _checkTarget(
    FileRecoveryBackup backup,
    String target,
    List<String> roots,
  ) async {
    if (!p.isAbsolute(target) ||
        p.basename(target) != backup.fileName ||
        !_extensions.contains(p.extension(target).toLowerCase())) {
      throw const FormatException('Invalid recovery destination');
    }
    final path = p.normalize(p.absolute(target));
    final root = roots
        .where((root) => p.isWithin(p.normalize(p.absolute(root)), path))
        .firstOrNull;
    if (root == null) {
      throw FileSystemException(
        'Destination is outside the configured content directories',
        target,
      );
    }
    await _checkParents(path, p.normalize(p.absolute(root)));
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type != FileSystemEntityType.file &&
        type != FileSystemEntityType.notFound) {
      throw FileSystemException('Destination is not a regular file', target);
    }
  }

  static Future<void> _checkParents(String path, String root) async {
    var current = p.normalize(p.absolute(path));
    final boundary = p.normalize(p.absolute(root));
    while (p.isWithin(boundary, current) || p.equals(boundary, current)) {
      if (await FileSystemEntity.type(current, followLinks: false) ==
          FileSystemEntityType.link) {
        throw FileSystemException(
          'Recovery path contains a symbolic link',
          current,
        );
      }
      if (p.equals(current, boundary)) break;
      current = p.dirname(current);
    }
  }

  static String _legacyName(String folder, String name) => folder == 'lua'
      ? name.replaceFirst(RegExp(r'\.\d+\.bak$'), '')
      : name.replaceFirst(RegExp(r'^\d+-'), '');

  static int? _luaAppId(String name) =>
      p.extension(name).toLowerCase() == '.lua'
      ? int.tryParse(p.basenameWithoutExtension(name))
      : null;
}
