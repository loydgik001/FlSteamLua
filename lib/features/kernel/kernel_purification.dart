part of 'kernel_service.dart';

class KernelPurificationSnapshot {
  KernelPurificationSnapshot._({
    required this.steamPath,
    required this.installRoot,
    required this.installMode,
    required Map<String, List<int>> files,
  }) : _files = Map.unmodifiable({
         for (final entry in files.entries)
           entry.key: List<int>.unmodifiable(entry.value),
       });

  final String steamPath, installRoot;
  final KernelInstallMode installMode;
  final Map<String, List<int>> _files;

  int get fileCount => _files.length;
}

extension KernelPurification on KernelService {
  Future<KernelPurificationSnapshot?> preparePurification({
    TaskContext? context,
  }) => _exclusive(() async {
    context?.checkCancelled();
    await _requireStoppedSteam();
    final root = installRoot;
    if (await pathContainsLink(root)) {
      throw FileSystemException('Kernel directory contains a link', root);
    }
    await _detectInstalled();
    if (!installed.installed) return null;

    final files = <String, List<int>>{};
    var totalBytes = 0;
    for (final name in await _existingManaged(root)) {
      context?.checkCancelled();
      final file = File(p.join(root, name));
      await _validatePurificationFile(file);
      totalBytes += await file.length();
      if (totalBytes > _maxUncompressedBytes) {
        throw FileSystemException('Installed kernel exceeds 512 MB', root);
      }
      files[name] = await file.readAsBytes();
    }
    return KernelPurificationSnapshot._(
      steamPath: steamRoot,
      installRoot: root,
      installMode: installMode,
      files: files,
    );
  });

  Future<void> restorePurification(
    KernelPurificationSnapshot snapshot, {
    TaskContext? context,
  }) => _exclusive(() async {
    if (!p.equals(snapshot.steamPath, steamRoot) ||
        !p.equals(snapshot.installRoot, installRoot) ||
        snapshot.installMode != installMode) {
      throw StateError(_texts.kernelInstallationChanged);
    }
    await _requireStoppedSteam();
    for (final entry in snapshot._files.entries) {
      context?.checkCancelled();
      final file = File(p.join(snapshot.installRoot, entry.key));
      await _validatePurificationFile(file, allowMissing: true);
      if (await file.exists() &&
          listEquals(await file.readAsBytes(), entry.value)) {
        continue;
      }
      await _fileWriter(file, entry.value);
    }
    await _detectInstalled();
    notifyListeners();
  });

  Future<void> _validatePurificationFile(
    File file, {
    bool allowMissing = false,
  }) async {
    if (await pathContainsLink(file.path)) {
      throw FileSystemException('Kernel file contains a link', file.path);
    }
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.file &&
        !(allowMissing && type == FileSystemEntityType.notFound)) {
      throw FileSystemException(
        'Kernel target is not a regular file',
        file.path,
      );
    }
  }
}
