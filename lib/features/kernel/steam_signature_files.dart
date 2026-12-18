import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/path_links.dart';

Future<bool> hasOtherSteamSignatureFiles(File current) async {
  if (await pathContainsLink(current.parent.path)) {
    throw FileSystemException(
      'Steam signature directory contains a link',
      current.parent.path,
    );
  }
  if (!await current.parent.exists()) return false;
  await for (final entity in current.parent.list(followLinks: false)) {
    if (p.extension(entity.path).toLowerCase() == '.toml' &&
        !p.equals(entity.path, current.path)) {
      return true;
    }
  }
  return false;
}

Future<int> deleteSteamSignatureFiles(
  Directory directory, {
  String? keep,
}) async {
  if (await pathContainsLink(directory.path)) {
    throw FileSystemException(
      'Steam signature directory contains a link',
      directory.path,
    );
  }
  final type = await FileSystemEntity.type(directory.path, followLinks: false);
  if (type == FileSystemEntityType.notFound) return 0;
  if (type != FileSystemEntityType.directory) {
    throw FileSystemException(
      'Steam signature path is not a directory',
      directory.path,
    );
  }
  var deleted = 0;
  await for (final entity in directory.list(followLinks: false)) {
    if (p.extension(entity.path).toLowerCase() != '.toml' ||
        keep != null && p.equals(entity.path, keep)) {
      continue;
    }
    if (await FileSystemEntity.type(entity.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw FileSystemException(
        'Steam signature is not a regular file',
        entity.path,
      );
    }
    await File(entity.path).delete();
    deleted++;
  }
  return deleted;
}

Future<void> writeSteamSignatureFile(File target, List<int> bytes) async {
  if (await pathContainsLink(target.path)) {
    throw FileSystemException(
      'Steam signature path contains a link',
      target.path,
    );
  }
  final type = await FileSystemEntity.type(target.path, followLinks: false);
  if (type != FileSystemEntityType.notFound &&
      type != FileSystemEntityType.file) {
    throw FileSystemException(
      'Steam signature is not a regular file',
      target.path,
    );
  }
  await target.parent.create(recursive: true);
  final temporary = File(
    '${target.path}.tmp-${DateTime.now().microsecondsSinceEpoch}',
  );
  try {
    await temporary.writeAsBytes(bytes, flush: true);
    await temporary.rename(target.path);
  } finally {
    if (await temporary.exists()) await temporary.delete();
  }
  await deleteSteamSignatureFiles(target.parent, keep: target.path);
}
