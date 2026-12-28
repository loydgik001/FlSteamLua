part of 'patching_service.dart';

/// A launch snapshots the current installation, including any permanent patch.
/// The journal is complete before the first game file changes.
class TemporaryGoldbergPatch {
  TemporaryGoldbergPatch(this.paths, this.appId, this.directory);

  final AppPaths paths;
  final int appId;
  final String directory;
  bool _locked = false;

  static Directory storage(AppPaths paths) =>
      paths.directory(p.join('backups', 'goldberg-lan'));
  Directory get _folder => Directory(p.join(storage(paths).path, '$appId'));
  File get _journal => File(p.join(_folder.path, 'launch.json'));

  Future<bool> get pending => _journal.exists();

  void acquire() {
    if (!PatchDirectoryLock.acquire(directory)) {
      throw const OfflinePatchBackupException('busy');
    }
    _locked = true;
  }

  void release() {
    if (_locked) PatchDirectoryLock.release(directory);
    _locked = false;
  }

  Future<void> apply(Map<String, List<int>> files, TaskContext? task) async {
    await _rejectLinks(paths.root, p.relative(_folder.path, from: paths.root));
    if (await pending) throw const OfflinePatchBackupException('restoreLan');
    final entries = <String, Map<String, Object?>>{};
    final created = <String>{};
    final folder = _folder;
    await folder.create(recursive: true);
    final backups = <String>{};
    try {
      for (final file in files.entries) {
        task?.checkCancelled();
        final relative = validateArchivePath(
          p.relative(file.key, from: directory),
        );
        final state = await PatchingService._fileState(directory, relative);
        final digest = state.digest;
        final deployed = _hash(file.value);
        if (digest == deployed) continue;
        if (digest != null && backups.add(digest)) {
          final bytes = await _readVerifiedBytes(
            File(file.key),
            digest,
            _PatchReadFailure.planChanged,
          );
          await PatchingService._writeFile(
            File(p.join(folder.path, '$digest.bin')),
            bytes,
          );
        } else if (digest == null && !await File(file.key).parent.exists()) {
          created.add(p.dirname(relative));
        }
        entries[relative] = {'before': digest, 'deployed': deployed};
      }
      await PatchingService._writeFile(
        _journal,
        utf8.encode(
          jsonEncode({
            'directory': directory,
            'files': entries,
            'created': created.toList(),
          }),
        ),
      );
      var done = 0;
      for (final entry in entries.entries) {
        task?.checkCancelled();
        final state = await PatchingService._fileState(directory, entry.key);
        if (state.digest != entry.value['before']) {
          throw const PatchPlanChangedException();
        }
        final target = File(p.join(directory, entry.key));
        await PatchingService._writeFile(target, files[target.path]!);
        task?.reportProgress(p.basename(entry.key), ++done / entries.length);
      }
      task?.checkCancelled();
    } catch (_) {
      if (await pending) {
        await restore();
      } else {
        await _clearBackups(backups);
      }
      rethrow;
    }
  }

  Future<void> restore() async {
    try {
      await _rejectLinks(
        paths.root,
        p.relative(_journal.path, from: paths.root),
      );
      final data = jsonDecode(await _journal.readAsString(encoding: utf8));
      if (data is! Map<String, dynamic> ||
          data['directory'] is! String ||
          !p.equals(data['directory'] as String, directory) ||
          data['files'] is! Map<String, dynamic> ||
          data['created'] is! List) {
        throw const FormatException('Invalid Goldberg launch journal');
      }
      final entries = data['files'] as Map<String, dynamic>;
      final originals = <String, Uint8List?>{};
      final backups = <String>{};
      final conflicts = <String>[];
      for (final entry in entries.entries) {
        final relative = validateArchivePath(entry.key);
        final record = entry.value;
        if (record is! Map<String, dynamic> ||
            !record.containsKey('before') ||
            _validDigest(record['deployed']) == null ||
            !_managed(relative)) {
          throw const FormatException('Invalid Goldberg launch entry');
        }
        final original = _validDigest(record['before']);
        if (original != null) backups.add(original);
        final current = await PatchingService._fileState(directory, relative);
        if (current.digest == original) continue;
        if (current.digest != null && current.digest != record['deployed']) {
          conflicts.add(relative);
          continue;
        }
        originals[relative] = original == null
            ? null
            : await _readVerifiedBytes(
                File(p.join(_folder.path, '$original.bin')),
                original,
                _PatchReadFailure.recoveryChecksum,
              );
      }
      final created = <Directory>[];
      for (final raw in data['created'] as List) {
        if (raw is! String || p.basename(raw) != 'steam_settings') {
          throw const FormatException('Invalid Goldberg settings directory');
        }
        final relative = validateArchivePath(raw);
        await _rejectLinks(directory, relative);
        created.add(Directory(p.join(directory, relative)));
      }
      for (final entry in originals.entries) {
        final file = File(p.join(directory, entry.key));
        try {
          if (entry.value case final bytes?) {
            await PatchingService._writeFile(file, bytes);
          } else {
            await file.delete();
          }
        } on FileSystemException catch (error) {
          conflicts.add(error.toString());
        }
      }
      for (final folder in created) {
        if (await folder.exists() &&
            await folder.list(followLinks: false).isEmpty) {
          await folder.delete();
        }
      }
      if (conflicts.isNotEmpty) {
        throw FileSystemException(
          'Unrestored files: ${conflicts.join(', ')}',
          _journal.path,
        );
      }
      await _journal.delete();
      await _clearBackups(backups);
    } on Exception catch (error) {
      throw OfflinePatchBackupException('restoreLan', error.toString());
    } finally {
      release();
    }
  }

  Future<void> _clearBackups(Set<String> digests) async {
    for (final digest in digests) {
      final file = File(p.join(_folder.path, '$digest.bin'));
      if (await file.exists()) await file.delete();
    }
    if (await _folder.list(followLinks: false).isEmpty) await _folder.delete();
  }

  static bool _managed(String relative) {
    final name = p.basename(relative).toLowerCase();
    if (const {
      'steam_api.dll',
      'steam_api64.dll',
      'steam_appid.txt',
    }.contains(name)) {
      return true;
    }
    return p.basename(p.dirname(relative)) == 'steam_settings' &&
        const {
          'steam_interfaces.txt',
          'configs.main.ini',
          'configs.overlay.ini',
          'configs.user.ini',
        }.contains(name);
  }
}
