import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../steam_protocol/app_info.dart';

const _maxAppInfoBytes = 512 * 1024 * 1024;
const _maxAppInfoRecords = 100000;
const _maxAppInfoStrings = 200000;
const _maxAppInfoDepth = 64;
const _shardedMagic = 0x0756442a;
const _legacyMagic = 0x07564429;
const _imageExtensions = ['.png', '.jpg', '.jpeg', '.webp'];

class LocalSteamLibraryAssets {
  const LocalSteamLibraryAssets({
    this.heroFile,
    this.logoFile,
    this.headerFile,
    this.portraitFile,
  });

  final String? heroFile;
  final String? logoFile;
  final String? headerFile;
  final String? portraitFile;

  bool get hasArtwork =>
      heroFile != null ||
      logoFile != null ||
      headerFile != null ||
      portraitFile != null;
}

class LocalSteamAppInfoSnapshot {
  const LocalSteamAppInfoSnapshot({
    required this.info,
    required this.stamp,
    required this.readAt,
  });

  final SteamAppInfo info;
  final String stamp;
  final DateTime readAt;
}

class LocalSteamGameData {
  const LocalSteamGameData({this.appInfo, required this.assets});

  final LocalSteamAppInfoSnapshot? appInfo;
  final LocalSteamLibraryAssets assets;
}

class LocalSteamDataReader {
  final Map<String, LocalSteamAppInfoSnapshot> _appInfoMemory = {};

  Future<LocalSteamGameData> read(
    String steamPath,
    int appId, {
    required String language,
  }) async {
    if (steamPath.trim().isEmpty) {
      return const LocalSteamGameData(assets: LocalSteamLibraryAssets());
    }
    final root = p.normalize(p.absolute(steamPath));
    final appInfo = await _readAppInfo(root, appId);
    final assets = await _readAssets(root, appId, language);
    return LocalSteamGameData(appInfo: appInfo, assets: assets);
  }

  Future<LocalSteamAppInfoSnapshot?> readAppInfo(
    String steamPath,
    int appId,
  ) async {
    if (steamPath.trim().isEmpty) return null;
    return _readAppInfo(p.normalize(p.absolute(steamPath)), appId);
  }

  Future<LocalSteamAppInfoSnapshot?> _readAppInfo(
    String root,
    int appId,
  ) async {
    final memoryKey = '$root\u0000$appId';
    final previous = _appInfoMemory[memoryKey];

    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final stamp = await _appInfoStamp(root);
        if (stamp == null) return previous;
        if (previous?.stamp == stamp) return previous;
        final parsed = await Isolate.run(
          () => _readLocalAppInfo(root, appId, stamp),
        );
        if (parsed != null && await _appInfoStamp(root) == stamp) {
          _appInfoMemory[memoryKey] = parsed;
          return parsed;
        }
      } on FileSystemException {
        // Steam may be replacing a shard while it is being read.
      } on FormatException {
        // A transient partial write can be retried without touching the file.
      }
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
      }
    }
    return previous;
  }

  Future<LocalSteamLibraryAssets> _readAssets(
    String root,
    int appId,
    String language,
  ) async {
    final directory = Directory(
      p.join(root, 'appcache', 'librarycache', '$appId'),
    );
    final files = <String, File>{};
    final cachedFiles = <String, (File, DateTime)>{};
    try {
      if (!await directory.exists()) return const LocalSteamLibraryAssets();
      final hashDirectories = <Directory>[];
      await for (final entity in directory.list(followLinks: false)) {
        final name = p.basename(entity.path).toLowerCase();
        if (entity is File && _imageExtensions.any(name.endsWith)) {
          files[name] = entity;
        } else if (entity is Directory &&
            RegExp(r'^[0-9a-f]{40}$').hasMatch(name)) {
          hashDirectories.add(entity);
        }
      }
      for (final hashDirectory in hashDirectories) {
        try {
          await for (final entity in hashDirectory.list(followLinks: false)) {
            if (entity is! File) continue;
            final name = p.basename(entity.path).toLowerCase();
            if (files.containsKey(name) ||
                !_imageExtensions.any(name.endsWith)) {
              continue;
            }
            final modified = (await entity.stat()).modified;
            final previous = cachedFiles[name];
            if (previous == null || modified.isAfter(previous.$2)) {
              cachedFiles[name] = (entity, modified);
            }
          }
        } on FileSystemException {
          // Steam can remove an obsolete asset directory during an update.
        }
      }
    } on FileSystemException {
      // Available AppInfo and assets remain usable during cache replacement.
    }
    for (final entry in cachedFiles.entries) {
      files[entry.key] = entry.value.$1;
    }
    String? resolve(List<String> bases) {
      for (final base in bases) {
        for (final extension in _imageExtensions) {
          final file = files['$base$extension'];
          if (file != null) return file.path;
        }
      }
      return null;
    }

    final locale = language.trim().toLowerCase();
    final suffixes = [if (locale.isNotEmpty) '_$locale', '_english', ''];
    return LocalSteamLibraryAssets(
      heroFile: resolve([for (final suffix in suffixes) 'library_hero$suffix']),
      logoFile: resolve([for (final suffix in suffixes) 'logo$suffix']),
      headerFile: resolve([
        for (final prefix in ['library_header', 'header'])
          for (final suffix in suffixes) '$prefix$suffix',
      ]),
      portraitFile: resolve([
        for (final base in ['library_600x900', 'library_capsule'])
          for (final suffix in suffixes) '$base$suffix',
      ]),
    );
  }
}

Future<String?> _appInfoStamp(String root) async {
  var hash = 0x811c9dc5;
  void mixInt(int value) {
    for (var shift = 0; shift < 64; shift += 8) {
      hash = ((hash ^ ((value >> shift) & 0xff)) * 0x01000193) & 0xffffffff;
    }
  }

  void mixString(String value) {
    for (final byte in utf8.encode(value)) {
      hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
    }
  }

  final entries = <MapEntry<String, FileStat>>[];
  final directory = Directory(p.join(root, 'appcache', 'appinfo'));
  if (await directory.exists()) {
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path).toLowerCase();
      if (!RegExp(r'^appinfo_[0-9a-f]+\.vdf$').hasMatch(name)) continue;
      entries.add(MapEntry(name, await entity.stat()));
    }
  }
  final legacy = File(p.join(root, 'appcache', 'appinfo.vdf'));
  if (await legacy.exists()) {
    entries.add(MapEntry('appinfo.vdf', await legacy.stat()));
  }
  if (entries.isEmpty) return null;
  entries.sort((left, right) => left.key.compareTo(right.key));
  mixInt(entries.length);
  for (final entry in entries) {
    if (entry.value.type != FileSystemEntityType.file) {
      throw const FileSystemException('Appinfo file disappeared during scan');
    }
    mixString(entry.key);
    mixInt(entry.value.size);
    mixInt(entry.value.modified.microsecondsSinceEpoch);
    mixInt(entry.value.changed.microsecondsSinceEpoch);
  }
  return '${entries.length}-${hash.toRadixString(16).padLeft(8, '0')}';
}

LocalSteamAppInfoSnapshot? _readLocalAppInfo(
  String root,
  int appId,
  String stamp,
) {
  final shardDirectory = Directory(p.join(root, 'appcache', 'appinfo'));
  final files =
      (shardDirectory.existsSync()
            ? shardDirectory
                  .listSync(followLinks: false)
                  .whereType<File>()
                  .where(
                    (file) => RegExp(
                      r'^appinfo_[0-9a-f]+\.vdf$',
                      caseSensitive: false,
                    ).hasMatch(p.basename(file.path)),
                  )
                  .toList()
            : <File>[])
        ..sort((left, right) => left.path.compareTo(right.path));
  for (final file in files) {
    try {
      final bytes = _readSnapshotBytes(file);
      if (bytes == null) continue;
      final tree = _findShardedAppInfo(bytes, appId);
      if (tree != null) {
        return LocalSteamAppInfoSnapshot(
          info: SteamAppInfo.fromData(appId, tree),
          stamp: stamp,
          readAt: DateTime.now().toUtc(),
        );
      }
    } on FormatException {
      continue;
    } on FileSystemException {
      continue;
    }
  }
  final legacy = File(p.join(root, 'appcache', 'appinfo.vdf'));
  final bytes = _readSnapshotBytes(legacy);
  if (bytes == null) return null;
  final tree = _readLegacyAppInfo(bytes, appId);
  if (tree == null) return null;
  return LocalSteamAppInfoSnapshot(
    info: SteamAppInfo.fromData(appId, tree),
    stamp: stamp,
    readAt: DateTime.now().toUtc(),
  );
}

Uint8List? _readSnapshotBytes(File file) {
  final before = file.statSync();
  if (before.type != FileSystemEntityType.file) return null;
  final size = before.size;
  if (size < 32 || size > _maxAppInfoBytes) return null;
  final handle = file.openSync(mode: FileMode.read);
  late final Uint8List bytes;
  try {
    bytes = handle.readSync(size);
  } finally {
    handle.closeSync();
  }
  final after = file.statSync();
  if (bytes.length != size ||
      after.type != FileSystemEntityType.file ||
      after.size != size ||
      after.modified != before.modified ||
      after.changed != before.changed) {
    throw const FormatException('Appinfo file changed while being read');
  }
  return bytes;
}

Map<String, dynamic>? _findShardedAppInfo(Uint8List bytes, int appId) {
  if (bytes.length < 32 || _u32(bytes, 0) != _shardedMagic) {
    throw const FormatException('Invalid sharded appinfo header');
  }
  final recordCount = _u32(bytes, 16);
  final stringBlock = _u32(bytes, 20);
  final stringCount = _u32(bytes, 24);
  if (recordCount == 0 ||
      recordCount > _maxAppInfoRecords ||
      stringCount > _maxAppInfoStrings ||
      stringBlock > bytes.length ||
      bytes.length - stringBlock < 44) {
    throw const FormatException('Invalid sharded appinfo table');
  }
  final strings = _readStrings(bytes, stringBlock + 44, stringCount);
  var offset = stringBlock + 44;
  for (final string in strings) {
    offset += utf8.encode(string).length + 1;
  }
  for (var index = 0; index < recordCount; index++) {
    if (offset + 20 > bytes.length) {
      throw const FormatException('Truncated appinfo record table');
    }
    offset += 20;
    final parsed = _parseIndexedTree(bytes, offset, strings);
    offset = parsed.$2;
    final appInfo = parsed.$1['appinfo'];
    if (appInfo is! Map<String, dynamic>) continue;
    final id = int.tryParse('${appInfo['appid'] ?? appInfo['AppID'] ?? ''}');
    if (id == appId) {
      return appInfo;
    }
  }
  return null;
}

Map<String, dynamic>? _readLegacyAppInfo(Uint8List bytes, int appId) {
  if (bytes.length < 16 || _u32(bytes, 0) != _legacyMagic) {
    throw const FormatException('Invalid legacy appinfo header');
  }
  final stringOffset = _u64(bytes, 8);
  if (stringOffset < 16 || stringOffset + 4 > bytes.length) {
    throw const FormatException('Invalid legacy appinfo string offset');
  }
  final stringCount = _u32(bytes, stringOffset);
  if (stringCount > _maxAppInfoStrings) {
    throw const FormatException('Invalid legacy appinfo string count');
  }
  final strings = _readStrings(bytes, stringOffset + 4, stringCount);
  var offset = 16;
  while (offset + 8 <= stringOffset) {
    final recordAppId = _u32(bytes, offset);
    final size = _u32(bytes, offset + 4);
    offset += 8;
    if (recordAppId == 0 || size == 0) break;
    final end = offset + size;
    if (end > stringOffset) {
      throw const FormatException('Truncated legacy appinfo record');
    }
    if (recordAppId == appId) {
      if (size < 60) {
        throw const FormatException('Invalid legacy appinfo record');
      }
      final parsed = _parseIndexedTree(
        Uint8List.sublistView(bytes, offset + 60, end),
        0,
        strings,
      );
      final appInfo = parsed.$1['appinfo'];
      if (appInfo is Map<String, dynamic>) {
        if (appInfo.isEmpty) {
          throw const FormatException('Empty local appinfo record');
        }
        final id = int.tryParse(
          '${appInfo['appid'] ?? appInfo['AppID'] ?? appId}',
        );
        if (id != appId) {
          throw const FormatException('Mismatched legacy appinfo record');
        }
        return appInfo;
      }
      return null;
    }
    offset = end;
  }
  return null;
}

List<String> _readStrings(Uint8List bytes, int start, int count) {
  final strings = <String>[];
  var offset = start;
  for (var index = 0; index < count; index++) {
    final end = _cstringEnd(bytes, offset);
    strings.add(utf8.decode(bytes.sublist(offset, end)));
    offset = end + 1;
  }
  return strings;
}

(Map<String, dynamic>, int) _parseIndexedTree(
  Uint8List bytes,
  int offset,
  List<String> strings, [
  int depth = 0,
]) {
  if (depth >= _maxAppInfoDepth) {
    throw const FormatException('Appinfo tree is too deep');
  }
  final result = <String, dynamic>{};
  while (offset < bytes.length) {
    final type = bytes[offset++];
    if (type == 8 || type == 9) return (result, offset);
    if (offset + 4 > bytes.length) {
      throw const FormatException('Truncated appinfo key index');
    }
    final keyIndex = _u32(bytes, offset);
    offset += 4;
    if (keyIndex >= strings.length) {
      throw const FormatException('Invalid appinfo string index');
    }
    final key = strings[keyIndex];
    switch (type) {
      case 0:
        final child = _parseIndexedTree(bytes, offset, strings, depth + 1);
        result[key] = child.$1;
        offset = child.$2;
      case 1:
        final end = _cstringEnd(bytes, offset);
        result[key] = utf8.decode(bytes.sublist(offset, end));
        offset = end + 1;
      case 2:
        _require(bytes, offset, 4);
        result[key] =
            '${ByteData.sublistView(bytes, offset, offset + 4).getInt32(0, Endian.little)}';
        offset += 4;
      case 3:
        _require(bytes, offset, 4);
        result[key] =
            '${ByteData.sublistView(bytes, offset, offset + 4).getFloat32(0, Endian.little)}';
        offset += 4;
      case 4 || 6:
        _require(bytes, offset, 4);
        result[key] =
            '${ByteData.sublistView(bytes, offset, offset + 4).getUint32(0, Endian.little)}';
        offset += 4;
      case 5:
        final end = _cstringEnd(bytes, offset);
        result[key] = utf8.decode(bytes.sublist(offset, end));
        offset = end + 1;
      case 7:
        _require(bytes, offset, 8);
        final data = ByteData.sublistView(bytes, offset, offset + 8);
        final value =
            (BigInt.from(data.getUint32(4, Endian.little)) << 32) |
            BigInt.from(data.getUint32(0, Endian.little));
        result[key] = '$value';
        offset += 8;
      case 10:
        _require(bytes, offset, 8);
        result[key] =
            '${ByteData.sublistView(bytes, offset, offset + 8).getInt64(0, Endian.little)}';
        offset += 8;
      default:
        throw FormatException('Unsupported appinfo value type $type');
    }
  }
  throw const FormatException('Unterminated appinfo tree');
}

int _cstringEnd(Uint8List bytes, int start) {
  if (start < 0 || start >= bytes.length) {
    throw const FormatException('Invalid appinfo string offset');
  }
  var offset = start;
  while (offset < bytes.length && bytes[offset] != 0) {
    offset++;
  }
  if (offset >= bytes.length) {
    throw const FormatException('Unterminated appinfo string');
  }
  return offset;
}

void _require(Uint8List bytes, int offset, int length) {
  if (offset < 0 || length < 0 || offset + length > bytes.length) {
    throw const FormatException('Truncated appinfo value');
  }
}

int _u32(Uint8List bytes, int offset) {
  _require(bytes, offset, 4);
  return ByteData.sublistView(
    bytes,
    offset,
    offset + 4,
  ).getUint32(0, Endian.little);
}

int _u64(Uint8List bytes, int offset) {
  _require(bytes, offset, 8);
  return ByteData.sublistView(
    bytes,
    offset,
    offset + 8,
  ).getUint64(0, Endian.little);
}
