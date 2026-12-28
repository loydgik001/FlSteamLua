import 'dart:io';

import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/game_launch_mode.dart';
import 'package:fl_steam_lua/features/library/game_launch_command.dart';
import 'package:fl_steam_lua/features/library/game_versions.dart';
import 'package:fl_steam_lua/features/library/kv1.dart';
import 'package:fl_steam_lua/features/library/local_steam_data.dart';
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
      localAssets: const LocalSteamLibraryAssets(
        heroFile: 'fixture-hero.jpg',
        logoFile: 'fixture-logo.png',
        portraitFile: 'fixture-portrait.jpg',
        headerFile: 'fixture-header.jpg',
      ),
    );
    expect(version.logoUrl, endsWith('/440/$hash/logo_schinese_2x.png'));
    expect(version.heroUrl, endsWith('/440/$hash/library_hero_schinese.jpg'));
    expect(version.logoWidth, .425);
    expect(version.logoHeight, 1);
    expect(version.portraitUrl, isEmpty);
    expect(version.heroFile, 'fixture-hero.jpg');
    expect(version.logoFile, 'fixture-logo.png');
    expect(version.portraitFile, 'fixture-portrait.jpg');
    expect(version.headerFile, 'fixture-header.jpg');
    final localOnly = SteamGameVersion.fromInfo(
      SteamAppInfo.fromData(440, const {}),
      language: 'english',
      localAssets: const LocalSteamLibraryAssets(heroFile: 'fixture-hero.jpg'),
    );
    expect(localOnly.heroUrl, isEmpty);
    expect(localOnly.hasArtwork, isTrue);
  });

  test('filters, ranks and maps Steam launch options', () {
    final version = SteamGameVersion.fromInfo(
      SteamAppInfo.fromData(440, {
        'config': {
          'launch': {
            '0': {
              'executable': 'Game32.exe',
              'description': '32-bit',
              'type': 'default',
              'workingdir': 'bin32',
              'config': {'oslist': 'windows', 'osarch': '32'},
            },
            '3': {
              'executable': 'Game64.exe',
              'arguments': '-safe',
              'description': '64-bit',
              'type': 'default',
              'workingdir': 'bin64',
              'config': {'oslist': 'windows', 'osarch': '64'},
            },
            '4': {
              'executable': 'Game64.exe',
              'description': 'Experimental',
              'type': 'option1',
              'config': {
                'oslist': 'windows',
                'osarch': '64',
                'betakey': 'test',
              },
            },
            '5': {
              'executable': 'Legacy.bat',
              'arguments': '-legacy',
              'description': 'Legacy',
              'config': {'oslist': 'windows', 'osarch': '64'},
            },
            '6': {
              'executable': 'Game.sh',
              'description': 'Linux',
              'type': 'option2',
              'config': {'oslist': 'linux', 'osarch': '64'},
            },
          },
        },
      }),
      language: 'english',
    );
    expect(version.launches, hasLength(5));
    expect(version.launches[1].steamOption, 0);
    expect(version.launches[1].workingDirectory, 'bin64');
    expect(version.launches[2].steamOption, 1);
    expect(version.launches[2].betaKey, 'test');
    expect(version.launches[3].steamOption, isNull);

    final stable = availableGameLaunchOptions(version, branch: 'public');
    expect(stable.map((launch) => launch.description), ['64-bit', 'Legacy']);
    final beta = availableGameLaunchOptions(version, branch: 'test');
    expect(beta.map((launch) => launch.description), [
      '64-bit',
      'Experimental',
      'Legacy',
    ]);
  });

  test(
    'parses Windows command-line arguments without breaking quoted values',
    () {
      expect(parseWindowsCommandLineArguments(''), isEmpty);
      expect(
        parseWindowsCommandLineArguments(
          r'-logfile "output log.txt" -ExecCmds="sg.TextureQuality 1; r.X 2"',
        ),
        ['-logfile', 'output log.txt', '-ExecCmds=sg.TextureQuality 1; r.X 2'],
      );
      expect(parseWindowsCommandLineArguments(r'"a\"b" "trailing slash\\"'), [
        'a"b',
        'trailing slash\\',
      ]);
      expect(
        () => parseWindowsCommandLineArguments('"unterminated'),
        throwsA(
          isA<GameLaunchException>().having(
            (error) => error.failure,
            'failure',
            GameLaunchFailure.invalidArguments,
          ),
        ),
      );
    },
  );

  test(
    'resolves game launch executables inside the installation directory',
    () {
      final root = Directory.systemTemp.createTempSync('game-launch-command-');
      addTearDown(() => root.deleteSync(recursive: true));
      final mods = Directory(p.join(root.path, 'mods'))..createSync();
      File(p.join(root.path, 'Game.exe')).writeAsStringSync('fixture');
      File(p.join(root.path, 'Legacy.bat')).writeAsStringSync('fixture');
      final game = GameEntry(
        appId: 440,
        name: 'Fixture',
        installPath: root.path,
        isInstalled: true,
      );

      final exe = resolveGameLaunchCommand(
        game,
        const GameLaunch(
          executable: 'Game.exe',
          arguments: '-safe "mod path"',
          workingDirectory: 'mods',
        ),
      );
      expect(exe.executable, p.join(root.path, 'Game.exe'));
      expect(exe.arguments, ['-safe', 'mod path']);
      expect(exe.workingDirectory, mods.path);
      expect(exe.runInShell, isFalse);

      final batch = resolveGameLaunchCommand(
        game,
        const GameLaunch(executable: 'Legacy.bat'),
      );
      expect(batch.runInShell, isTrue);
      expect(
        () => resolveGameLaunchCommand(
          game,
          const GameLaunch(executable: '../outside.exe'),
        ),
        throwsA(
          isA<GameLaunchException>().having(
            (error) => error.failure,
            'failure',
            GameLaunchFailure.invalidExecutable,
          ),
        ),
      );
    },
  );
}
