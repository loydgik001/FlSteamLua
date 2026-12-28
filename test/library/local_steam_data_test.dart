import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_steam_lua/features/library/local_steam_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory steam;

  setUp(() async {
    steam = await Directory.systemTemp.createTemp('local-steam-data-');
  });
  tearDown(() => steam.delete(recursive: true));

  test(
    'reads the requested shard tree and preserves launch and UFS data',
    () async {
      final bytes = _shardBytes([
        {
          'appid': 999,
          'common': {'name': 'Other'},
        },
        {
          'appid': 440,
          'common': {'name': '本地游戏'},
          'config': {
            'launch': {
              '0': {'executable': 'game.exe', 'arguments': '-dx11'},
            },
          },
          'ufs': {'quota': '100000'},
          'depots': {
            '441': {
              'manifests': {
                'public': {'gid': BigInt.parse('18446744073709551615')},
              },
            },
          },
        },
      ]);
      final file = await _writeShard(steam, '00', bytes);
      final reader = LocalSteamDataReader();
      final first = (await reader.readAppInfo(steam.path, 440))!;
      expect(first.info.name, '本地游戏');
      expect(first.info.data['config']['launch']['0']['arguments'], '-dx11');
      expect(first.info.data['ufs']['quota'], '100000');
      expect(
        first.info.depots.single.manifestGid,
        BigInt.parse('18446744073709551615'),
      );
      expect(await reader.readAppInfo(steam.path, 440), same(first));
      expect(await file.readAsBytes(), bytes);
    },
  );

  test(
    'reads legacy AppInfo without a shard directory and bounds each record',
    () async {
      final info = {
        'appid': 440,
        'common': {'name': 'Legacy'},
      };
      final file = File(p.join(steam.path, 'appcache', 'appinfo.vdf'));
      await file.parent.create(recursive: true);
      await file.writeAsBytes(_legacyBytes(info));
      expect(
        await Directory(p.join(steam.path, 'appcache', 'appinfo')).exists(),
        isFalse,
      );
      final snapshot = (await LocalSteamDataReader().readAppInfo(
        steam.path,
        440,
      ))!;
      expect(snapshot.info.name, 'Legacy');

      await file.writeAsBytes(_legacyBytes(info, shortenRecord: true));
      expect(await LocalSteamDataReader().readAppInfo(steam.path, 440), isNull);
    },
  );

  test(
    'invalidates a changed older shard even when size and maximum time match',
    () async {
      final target = await _writeShard(
        steam,
        '00',
        _shardBytes([
          {
            'appid': 440,
            'common': {'name': 'First'},
          },
        ]),
      );
      final other = await _writeShard(
        steam,
        '01',
        _shardBytes([
          {
            'appid': 999,
            'common': {'name': 'Other'},
          },
        ]),
      );
      await target.setLastModified(DateTime.utc(2026, 1, 1));
      await other.setLastModified(DateTime.utc(2026, 1, 3));
      final reader = LocalSteamDataReader();
      final first = (await reader.readAppInfo(steam.path, 440))!;
      final size = await target.length();
      await target.writeAsBytes(
        _shardBytes([
          {
            'appid': 440,
            'common': {'name': 'Later'},
          },
        ]),
      );
      await target.setLastModified(DateTime.utc(2026, 1, 2));
      expect(await target.length(), size);
      final updated = (await reader.readAppInfo(steam.path, 440))!;
      expect(updated.info.name, 'Later');
      expect(updated.stamp, isNot(first.stamp));
    },
  );

  test(
    'keeps the last valid snapshot during a partial write and recovers',
    () async {
      final bytes = _shardBytes([
        {
          'appid': 440,
          'common': {'name': 'First'},
        },
      ]);
      final file = await _writeShard(steam, '00', bytes);
      final reader = LocalSteamDataReader();
      final first = (await reader.readAppInfo(steam.path, 440))!;
      await file.writeAsBytes(bytes.sublist(0, bytes.length - 1));
      expect(await reader.readAppInfo(steam.path, 440), same(first));
      await file.writeAsBytes(
        _shardBytes([
          {
            'appid': 440,
            'common': {'name': 'Updated'},
          },
        ]),
      );
      expect((await reader.readAppInfo(steam.path, 440))!.info.name, 'Updated');
    },
  );

  test(
    'resolves localized assets from direct files and hashed cache directories',
    () async {
      final directory = Directory(
        p.join(steam.path, 'appcache', 'librarycache', '440'),
      );
      final hashDirectory = Directory(
        p.join(directory.path, List.filled(40, 'a').join()),
      );
      await hashDirectory.create(recursive: true);
      final directHero = File(p.join(directory.path, 'library_hero.jpg'));
      final cachedHero = File(p.join(hashDirectory.path, 'library_hero.jpg'));
      final logo = File(p.join(hashDirectory.path, 'logo_schinese.png'));
      final englishHeader = File(p.join(directory.path, 'header_english.jpg'));
      final portrait = File(p.join(hashDirectory.path, 'library_capsule.jpg'));
      for (final file in [
        directHero,
        cachedHero,
        logo,
        englishHeader,
        portrait,
      ]) {
        await file.writeAsString('fixture', encoding: utf8);
      }
      final data = await LocalSteamDataReader().read(
        steam.path,
        440,
        language: 'schinese',
      );
      expect(data.appInfo, isNull);
      expect(data.assets.heroFile, directHero.path);
      expect(data.assets.logoFile, logo.path);
      expect(data.assets.headerFile, englishHeader.path);
      expect(data.assets.portraitFile, portrait.path);
    },
  );
}

Future<File> _writeShard(Directory steam, String index, List<int> bytes) async {
  final file = File(
    p.join(steam.path, 'appcache', 'appinfo', 'appinfo_$index.vdf'),
  );
  await file.parent.create(recursive: true);
  return file.writeAsBytes(bytes);
}

(List<Uint8List>, List<String>) _encodeTrees(List<Map<String, dynamic>> infos) {
  final stringIndexes = <String, int>{};
  void writeTree(Map<String, dynamic> tree, BytesBuilder output) {
    for (final entry in tree.entries) {
      final index = stringIndexes.putIfAbsent(
        entry.key,
        () => stringIndexes.length,
      );
      final value = entry.value;
      output.addByte(
        value is Map<String, dynamic>
            ? 0
            : value is int
            ? 2
            : value is BigInt
            ? 7
            : 1,
      );
      output.add(
        (ByteData(4)..setUint32(0, index, Endian.little)).buffer.asUint8List(),
      );
      if (value is Map<String, dynamic>) {
        writeTree(value, output);
      } else if (value is int) {
        output.add(
          (ByteData(4)..setInt32(0, value, Endian.little)).buffer.asUint8List(),
        );
      } else if (value is BigInt) {
        output.add([
          for (var index = 0; index < 8; index++)
            ((value >> (8 * index)) & BigInt.from(255)).toInt(),
        ]);
      } else {
        output.add(utf8.encode('$value'));
        output.addByte(0);
      }
    }
    output.addByte(8);
  }

  final trees = <Uint8List>[];
  for (final info in infos) {
    final output = BytesBuilder();
    writeTree({'appinfo': info}, output);
    trees.add(output.takeBytes());
  }
  return (trees, stringIndexes.keys.toList());
}

Uint8List _shardBytes(List<Map<String, dynamic>> infos) {
  final (trees, strings) = _encodeTrees(infos);
  final header = ByteData(76)
    ..setUint32(0, 0x0756442a, Endian.little)
    ..setUint32(16, infos.length, Endian.little)
    ..setUint32(20, 32, Endian.little)
    ..setUint32(24, strings.length, Endian.little);
  final output = BytesBuilder()..add(header.buffer.asUint8List());
  for (final string in strings) {
    output.add(utf8.encode(string));
    output.addByte(0);
  }
  for (final tree in trees) {
    output.add(Uint8List(20));
    output.add(tree);
  }
  return output.takeBytes();
}

Uint8List _legacyBytes(
  Map<String, dynamic> info, {
  bool shortenRecord = false,
}) {
  final (trees, strings) = _encodeTrees([info]);
  final tree = trees.single;
  final header = ByteData(16)
    ..setUint32(0, 0x07564429, Endian.little)
    ..setUint64(8, 16 + 8 + 60 + tree.length + 4, Endian.little);
  final record = ByteData(8)
    ..setUint32(0, info['appid'] as int, Endian.little)
    ..setUint32(4, 60 + tree.length - (shortenRecord ? 1 : 0), Endian.little);
  final output = BytesBuilder()
    ..add(header.buffer.asUint8List())
    ..add(record.buffer.asUint8List())
    ..add(Uint8List(60))
    ..add(tree)
    ..add(Uint8List(4))
    ..add(
      (ByteData(
        4,
      )..setUint32(0, strings.length, Endian.little)).buffer.asUint8List(),
    );
  for (final string in strings) {
    output.add(utf8.encode(string));
    output.addByte(0);
  }
  return output.takeBytes();
}
