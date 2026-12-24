import 'dart:io';

import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/features/library/game_versions.dart';
import 'package:fl_steam_lua/features/library/kv1.dart';
import 'package:fl_steam_lua/features/steam_protocol/app_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test(
    'matches mounted builds and full-width manifest IDs by branch',
    () async {
      final library = await Directory.systemTemp.createTemp('game-versions-');
      addTearDown(() => library.delete(recursive: true));
      final game = GameEntry(
        appId: 440,
        name: 'Fixture',
        libraryPath: library.path,
      );
      final file = File(
        p.join(library.path, 'steamapps', 'appmanifest_440.acf'),
      );
      await file.parent.create();
      expect(await LocalGameVersion.read(game), isNull);
      const gid = '18446744073709551615';
      await file.writeAsString(
        Kv1.stringify({
          'AppState': {
            'appid': '440',
            'buildid': '12',
            'TargetBuildID': '23',
            'UserConfig': {'BetaKey': 'public'},
            'MountedConfig': {'BetaKey': 'preview'},
            'InstalledDepots': {
              '441': {'manifest': gid, 'size': '23456789012'},
            },
            'MountedDepots': {'442': '321'},
          },
        }),
      );
      final local = (await LocalGameVersion.read(game))!;
      final remote = SteamGameVersion.fromInfo(
        SteamAppInfo.fromData(440, {
          'depots': {
            'branches': {
              'public': {'buildid': '23'},
              'preview': {'buildid': '12', 'timeupdated': '1700000000'},
            },
            '441': {
              'manifests': {
                'preview': {'gid': gid, 'download': '98765'},
                'public': {'gid': '987654321'},
              },
            },
            '442': {'depotfromapp': '228980'},
            '443': {
              'dlcappid': '450',
              'manifests': {
                'public': {'gid': '18446744073709551616'},
              },
            },
          },
        }),
        language: 'english',
      );
      expect(local.buildId, 12);
      expect(local.targetBuildId, 23);
      expect(remote.branches[local.branch]!.buildId, local.buildId);
      expect(local.depots[441]!.size, 23456789012);
      expect(local.depots[441]!.gid, BigInt.parse(gid));
      final manifest = remote.depots[441]!.manifests[local.branch]!;
      expect(manifest.gid, local.depots[441]!.gid);
      expect(manifest.downloadSize, 98765);
      expect(local.depots[442]!.gid, BigInt.from(321));
      expect(remote.depots[442]!.sharedAppId, 228980);
      expect(remote.depots[443]!.dlcAppId, 450);
      expect(remote.depots[443]!.manifests['public']!.gid, isNull);

      await file.writeAsString('"AppState" { "appid" "999" }');
      await expectLater(LocalGameVersion.read(game), throwsFormatException);
    },
  );

  test('selects published localized artwork and rejects external paths', () {
    const hash = '1111111111111111111111111111111111111111';
    final version = SteamGameVersion.fromInfo(
      SteamAppInfo.fromData(440, {
        'common': {
          'library_assets_full': {
            'library_logo': {
              'image': {'schinese': '$hash/logo_schinese.png'},
              'image2x': {'schinese': '$hash/logo_schinese_2x.png'},
              'logo_position': {'width_pct': '42.5', 'height_pct': 'NaN'},
            },
            'library_hero': {
              'image': {'schinese': '$hash/library_hero_schinese.jpg'},
              'image2x': {'english': '$hash/library_hero_2x.jpg'},
            },
            'library_capsule': {
              'image': {'english': 'https://invalid.example/logo.png'},
            },
          },
        },
      }),
      language: 'schinese',
    );
    expect(version.logoUrl, endsWith('/440/$hash/logo_schinese_2x.png'));
    expect(version.heroUrl, endsWith('/440/$hash/library_hero_schinese.jpg'));
    expect(version.logoWidth, .425);
    expect(version.logoHeight, 1);
    expect(version.portraitUrl, isEmpty);
  });
}
