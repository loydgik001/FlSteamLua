import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:ffi/ffi.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/game_launch_mode.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/steam_process_actions.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:fl_steam_lua/features/library/kv1.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/library/game_versions.dart';
import 'package:fl_steam_lua/platform/windows/dedicated_steam_launcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:win32/win32.dart'
    show FILE_ATTRIBUTE_READONLY, GetFileAttributes;

void main() {
  late Directory fixture;
  late Directory steam;
  late AppPaths paths;
  late SettingsStore settings;
  late LibraryService library;
  final opened = <Uri>[];

  Future<File> write(String path, String content) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    return file.writeAsString(content);
  }

  Future<void> manifest(
    String root,
    int appId,
    String name, {
    bool installed = true,
  }) async {
    await write(
      p.join(root, 'steamapps', 'appmanifest_$appId.acf'),
      Kv1.stringify({
        'AppState': {
          'appid': '$appId',
          'name': name,
          'installdir': 'game-$appId',
          'StateFlags': installed ? '4' : '1024',
          'SizeOnDisk': '123456',
          'LastPlayed': '1700000000',
        },
      }),
    );
    if (installed) {
      await Directory(p.join(root, 'steamapps', 'common', 'game-$appId'))
          .create(recursive: true);
    }
  }

  setUp(() async {
    fixture = await Directory.systemTemp.createTemp('flsteamlua-library-');
    steam = await Directory(p.join(fixture.path, 'Steam')).create();
    paths = AppPaths(p.join(fixture.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', steam.path);
    opened.clear();
    library = LibraryService(
      paths: paths,
      settings: settings,
      processRunner: (command, args) async => ProcessResult(1, 0, <int>[], ''),
      uriOpener: (uri) async {
        opened.add(uri);
        return true;
      },
    );
  });

  tearDown(() async {
    library.dispose();
    settings.dispose();
    await fixture.delete(recursive: true);
  });

  test(
    'local account catalogue rejects invalid SteamID64 directory identities',
    () async {
      await write(
        p.join(steam.path, 'config', 'loginusers.vdf'),
        Kv1.stringify({
          'users': {
            'invalid': {'AccountName': 'invalid-text'},
            '76561197960265728': {'AccountName': 'zero-account'},
            '76561202255233024': {'AccountName': 'outside-account-range'},
            '../76561197960265770': {'AccountName': 'invalid-path'},
            '76561197960265770': {
              'AccountName': 'valid',
              'PersonaName': 'Valid account',
              'MostRecent': '1',
            },
          },
        }),
      );
      final accounts = await library.listAccounts();
      expect(accounts, hasLength(1));
      expect(accounts.single.accountId, '42');
      expect(accounts.single.personaName, 'Valid account');
      expect(accounts.single.mostRecent, isTrue);
    },
  );

  test(
    'local account catalogue carries each real cached avatar path',
    () async {
      await write(
        p.join(steam.path, 'config', 'loginusers.vdf'),
        Kv1.stringify({
          'users': {
            '76561197960265770': {
              'AccountName': 'alice',
              'PersonaName': 'Alice',
              'MostRecent': '1',
            },
            '76561197960265771': {'AccountName': 'bob', 'PersonaName': 'Bob'},
            '76561197960265772': {
              'AccountName': 'carol',
              'PersonaName': 'Carol',
            },
          },
        }),
      );
      final cache = Directory(p.join(steam.path, 'config', 'avatarcache'));
      await cache.create(recursive: true);
      final alice = File(p.join(cache.path, '76561197960265770.png'));
      final bob = File(p.join(cache.path, '76561197960265771.jpg'));
      await alice.writeAsBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR42mMUSTnBwMDAxMDAwMDAAAAOdgFEn1yZ+AAAAABJRU5ErkJggg==',
        ),
      );
      await bob.writeAsBytes(
        base64Decode(
          '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAACAAIDASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAb/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/8QAFQEBAQAAAAAAAAAAAAAAAAAABQf/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oADAMBAAIRAxEAPwCcAAKI/9k=',
        ),
      );
      final accounts = await library.listAccounts();
      final byName = {
        for (final account in accounts) account.accountName: account,
      };
      expect(byName['alice']!.avatarPath, alice.path);
      expect(byName['bob']!.avatarPath, bob.path);
      expect(byName['carol']!.avatarPath, isNull);
      expect(accounts.first.accountName, 'alice');
      expect(accounts.first.mostRecent, isTrue);
      expect(library.avatarPath(byName['alice']!), alice.path);
      expect(library.avatarPath(byName['bob']!), bob.path);
      expect(
        await File(p.join(cache.path, '76561197960265772.png')).exists(),
        isFalse,
      );
    },
  );

  test(
    'reads current Steam account playtime for installed and Lua games',
    () async {
      await manifest(steam.path, 10, 'Installed Game');
      await write(
        p.join(steam.path, 'config', 'lua', '20.lua'),
        'addappid(20)',
      );
      await write(
        paths.file('data/library.json'),
        jsonEncode({
          '10': {'playtimeMinutes': 9000, 'lastPlayed': '2030-01-01'},
        }),
      );
      await write(
        p.join(steam.path, 'config', 'loginusers.vdf'),
        Kv1.stringify({
          'users': {
            '76561197960265729': {'AccountName': 'current', 'AutoLogin': '1'},
            '76561197960265730': {'AccountName': 'other', 'AutoLogin': '0'},
          },
        }),
      );
      Future<void> history(String account, int minutes) => write(
        p.join(steam.path, 'userdata', account, 'config', 'localconfig.vdf'),
        Kv1.stringify({
          'UserLocalConfigStore': {
            'Software': {
              'Valve': {
                'Steam': {
                  'Apps': {
                    '10': {'Playtime': '$minutes', 'LastPlayed': '1793637603'},
                    '20': {'Playtime': '90', 'LastPlayed': '1793637000'},
                  },
                },
              },
            },
          },
        }),
      ).then((_) {});
      await history('1', 1247);
      await history('2', 9999);

      await library.scan();
      expect(
        library.games.firstWhere((g) => g.appId == 10).playtimeMinutes,
        1247,
      );
      expect(
        library.games.firstWhere((g) => g.appId == 20).playtimeMinutes,
        90,
      );
      expect(
        library.games.firstWhere((g) => g.appId == 10).lastPlayed,
        DateTime.fromMillisecondsSinceEpoch(1793637603000),
      );

      await history('1', 1250);
      await library.scan();
      expect(
        library.games.firstWhere((g) => g.appId == 10).playtimeMinutes,
        1250,
      );
      expect(library.accounts.first.accountName, 'current');
      expect(library.accounts.first.mostRecent, isTrue);

      await write(
        p.join(steam.path, 'config', 'loginusers.vdf'),
        Kv1.stringify({
          'users': {
            '76561197960265729': {'AccountName': 'current', 'MostRecent': '0'},
            '76561197960265730': {'AccountName': 'other', 'MostRecent': '1'},
          },
        }),
      );
      await library.scan();
      expect(
        library.games.firstWhere((g) => g.appId == 10).playtimeMinutes,
        9999,
      );
    },
  );

  test(
    'missing Steam history does not use client time or another account',
    () async {
      await manifest(steam.path, 10, 'Installed Game');
      await write(
        p.join(steam.path, 'config', 'lua', '20.lua'),
        'addappid(20)',
      );
      await write(
        paths.file('data/library.json'),
        jsonEncode({
          '10': {'playtimeMinutes': 9000, 'lastPlayed': '2030-01-01'},
          '20': {'playtimeMinutes': 8000, 'lastPlayed': '2030-01-01'},
        }),
      );
      await library.scan();
      for (final game in library.games) {
        expect(game.playtimeMinutes, isNull);
        expect(game.lastPlayed, isNull);
      }

      await write(
        p.join(steam.path, 'config', 'loginusers.vdf'),
        Kv1.stringify({
          'users': {
            '76561197960265729': {'AccountName': 'current', 'MostRecent': '1'},
          },
        }),
      );
      await write(
        p.join(steam.path, 'userdata', '1', 'config', 'localconfig.vdf'),
        Kv1.stringify({
          'UserLocalConfigStore': {
            'Software': {
              'Valve': {
                'Steam': {
                  'apps': {
                    '10': {'Playtime': '0'},
                    '20': {'Playtime': '-1', 'LastPlayed': '1793637603'},
                  },
                },
              },
            },
          },
        }),
      );
      await library.scan();
      expect(library.games.firstWhere((g) => g.appId == 10).playtimeMinutes, 0);
      expect(
        library.games.firstWhere((g) => g.appId == 20).playtimeMinutes,
        isNull,
      );
      expect(
        library.games.firstWhere((g) => g.appId == 20).lastPlayed,
        isNotNull,
      );
    },
  );

  test(
    'unifies installed and Lua records without inventing ownership',
    () async {
      await manifest(steam.path, 10, 'Installed Game');
      await write(
        p.join(steam.path, 'config', 'lua', '10.lua'),
        'addappid(10)',
      );
      await write(
        p.join(steam.path, 'config', 'lua', 'Disable', '20.lua'),
        'addappid(20)',
      );
      await library.scan();
      expect(library.games, hasLength(2));
      final installed = library.games.firstWhere((game) => game.appId == 10);
      expect(installed.isInstalled, isTrue);
      expect(installed.hasLua, isTrue);
      expect(installed.luaEnabled, isTrue);
      expect(installed.ownership, GameOwnership.unknown);
      expect(installed.sizeOnDisk, 123456);
      final luaOnly = library.games.firstWhere((game) => game.appId == 20);
      expect(luaOnly.luaEnabled, isFalse);
      expect(luaOnly.isInstalled, isFalse);
      expect(luaOnly.ownership, GameOwnership.unknown);
    },
  );

  test(
    'duplicate AppID prefers actual installed copy and active Lua',
    () async {
      final other = await Directory(p.join(fixture.path, 'Other Library'))
          .create();
      await write(
        p.join(steam.path, 'steamapps', 'libraryfolders.vdf'),
        Kv1.stringify({
          'libraryfolders': {
            '0': {'path': steam.path},
            '1': {'path': other.path},
          },
        }),
      );
      await manifest(steam.path, 42, 'Missing copy', installed: false);
      await manifest(other.path, 42, 'Working copy');
      await write(
        p.join(steam.path, 'config', 'lua', '42.lua'),
        'addappid(42)',
      );
      await write(
        p.join(steam.path, 'config', 'lua', 'Disable', '42.lua'),
        'addappid(42)',
      );
      await library.scan();
      expect(library.games, hasLength(1));
      expect(library.games.single.name, 'Working copy');
      expect(library.games.single.libraryPath, other.path);
      expect(library.games.single.luaEnabled, isTrue);
    },
  );

  test('detects active manifest pins and ignores commented pins', () async {
    await write(
      p.join(steam.path, 'config', 'lua', '10.lua'),
      'addappid(10)\nsetManifestid(11,"123456789",0)',
    );
    await write(
      p.join(steam.path, 'config', 'lua', '20.lua'),
      'addappid(20)\n-- setManifestid(21,"987654321",0)',
    );
    await library.scan();
    expect(
      library.games.firstWhere((game) => game.appId == 10).versionPinned,
      isTrue,
    );
    expect(
      library.games.firstWhere((game) => game.appId == 20).versionPinned,
      isFalse,
    );
  });

  test(
    'handles broken individual manifests and rejects install traversal',
    () async {
      await manifest(steam.path, 10, 'Valid');
      await write(
        p.join(steam.path, 'steamapps', 'appmanifest_20.acf'),
        '"AppState" {',
      );
      await write(
        p.join(steam.path, 'steamapps', 'appmanifest_30.acf'),
        '"AppState" { "appid" "30" "installdir" "../../outside" }',
      );
      await library.scan();
      expect(library.games.map((game) => game.appId), [10]);
      expect(library.warnings, hasLength(2));
    },
  );

  test(
    'reads configured TOML Lua paths including relative locations',
    () async {
      await write(
        p.join(steam.path, 'opensteamtool.toml'),
        '[other]\nactive = true\n[lua]\npaths = ["custom/lua", "D:/not-existing"]\n',
      );
      await write(
        p.join(steam.path, 'custom', 'lua', '77.lua'),
        'addappid(77)',
      );
      await library.scan();
      expect(library.games.single.appId, 77);
      expect(
        library.games.single.luaPath,
        p.join(steam.path, 'custom', 'lua', '77.lua'),
      );
    },
  );

  test('Lua enable and disable moves files without dropping content', () async {
    final source = await write(
      p.join(steam.path, 'config', 'lua', '10.lua'),
      '-- keep\naddappid(10)',
    );
    await library.scan();
    await library.toggleLua(10, false);
    expect(await source.exists(), isFalse);
    expect(library.games.single.luaEnabled, isFalse);
    expect(
      await File(library.games.single.luaPath!).readAsString(),
      '-- keep\naddappid(10)',
    );
    await library.toggleLua(10, true);
    expect(await source.exists(), isTrue);
    expect(library.games.single.luaEnabled, isTrue);
  });

  test(
    'favorites persist in new app data and Lua deletion creates no backup',
    () async {
      await write(
        p.join(steam.path, 'config', 'lua', '10.lua'),
        'addappid(10)',
      );
      await library.scan();
      await library.setFavorite(10, true);
      await library.scan();
      expect(library.games.single.isFavorite, isTrue);
      final data = jsonDecode(
        await File(paths.file(p.join('data', 'library.json'))).readAsString(),
      ) as Map;
      expect(data['10']['favorite'], isTrue);
      await library.deleteLua(10);
      expect(library.games, isEmpty);
      final backups = paths.directory(p.join('backups', 'library'));
      expect(await backups.exists(), isFalse);
    },
  );

  test('imports content into correct roots and skips existing files', () async {
    final source = p.join(fixture.path, 'input');
    await write(p.join(source, '10.lua'), 'addappid(10)');
    await write(p.join(source, 'UserGameStatsSchema_10.bin'), 'binary');
    await write(p.join(source, '11_1234.manifest'), 'manifest');
    final files = [
      p.join(source, '10.lua'),
      p.join(source, 'UserGameStatsSchema_10.bin'),
      p.join(source, '11_1234.manifest'),
    ];
    final result = await library.importFiles(files);
    expect(result.written, hasLength(3));
    expect(result.errors, isEmpty);
    expect(
      await File(p.join(steam.path, 'config', 'lua', '10.lua')).readAsString(),
      'addappid(10)',
    );
    expect(
      await File(
        p.join(steam.path, 'appcache', 'stats', 'UserGameStatsSchema_10.bin'),
      ).exists(),
      isTrue,
    );
    expect(
      await File(p.join(steam.path, 'depotcache', '11_1234.manifest')).exists(),
      isTrue,
    );
    final repeated = await library.importFiles(files);
    expect(repeated.written, isEmpty);
    expect(repeated.skipped, hasLength(3));
  });

  test('zip import flattens Lua into a core-loaded directory and rejects traversal', () async {
    final archive = Archive()
      ..addFile(
        ArchiveFile(
          'config/lua/nested/10.lua',
          12,
          utf8.encode('addappid(10)'),
        ),
      )
      ..addFile(
        ArchiveFile('depotcache/11_1234.manifest', 8, utf8.encode('manifest')),
      );
    final zip = File(p.join(fixture.path, 'games.zip'));
    await zip.writeAsBytes(ZipEncoder().encode(archive));
    final result = await library.importFiles([zip.path]);
    expect(result.errors, isEmpty);
    expect(result.written, hasLength(2));
    expect(
      await File(p.join(steam.path, 'config', 'lua', '10.lua')).exists(),
      isTrue,
    );
    expect(library.games.single.appId, 10);
    final malicious = Archive()
      ..addFile(ArchiveFile('../20.lua', 12, utf8.encode('addappid(20)')));
    final badZip = File(p.join(fixture.path, 'bad.zip'));
    await badZip.writeAsBytes(ZipEncoder().encode(malicious));
    final rejected = await library.importFiles([badZip.path]);
    expect(rejected.errors, hasLength(1));
    expect(
      await File(p.join(steam.path, 'config', '20.lua')).exists(),
      isFalse,
    );
  });

  test(
    'lists local accounts and updates only most recent offline preference',
    () async {
      final login = await write(
        p.join(steam.path, 'config', 'loginusers.vdf'),
        Kv1.stringify({
          'users': {
            '76561198000000001': {
              'AccountName': 'alice',
              'PersonaName': 'Alice',
              'MostRecent': '1',
            },
            '76561198000000002': {
              'AccountName': 'bob',
              'PersonaName': 'Bob',
              'MostRecent': '0',
            },
          },
        }),
      );
      await library.scan();
      expect(library.accounts.map((account) => account.accountName), [
        'alice',
        'bob',
      ]);
      final avatar = await write(
        p.join(steam.path, 'config', 'avatarcache', '76561198000000001.png'),
        'fixture',
      );
      expect(library.avatarPath(library.accounts.first), avatar.path);
      await library.setOfflineMode(true);
      final parsed = Kv1.parse(await login.readAsString());
      expect(parsed['users']['76561198000000001']['WantsOfflineMode'], '1');
      expect(parsed['users']['76561198000000002']['WantsOfflineMode'], isNull);
    },
  );

  test('account removal retains userdata and other accounts', () async {
    final login = await write(
      p.join(steam.path, 'config', 'loginusers.vdf'),
      Kv1.stringify({
        'users': {
          '76561197960265770': {
            'AccountName': 'alice',
            'PersonaName': 'Alice',
            'MostRecent': '1',
          },
          '76561197960265771': {
            'AccountName': 'bob',
            'PersonaName': 'Bob',
            'RememberPassword': '1',
          },
        },
      }),
    );
    await library.refreshAccounts();
    final alice = library.accounts.first;
    final userdata = await write(
      p.join(steam.path, 'userdata', '42', '10', 'remote', 'save.dat'),
      'saved game',
    );
    final avatar = await write(
      p.join(steam.path, 'config', 'avatarcache', '${alice.steamId}.png'),
      'cached avatar',
    );
    await library.openAccountUserdata(alice);
    expect(
      opened.single,
      Uri.directory(
        p.join(steam.path, 'userdata', '42'),
        windows: Platform.isWindows,
      ),
    );
    await library.removeAccount(alice);
    expect(library.accounts.single.accountName, 'bob');
    expect(library.accounts.single.personaName, 'Bob');
    expect(Kv1.parse(await login.readAsString())['users'], {
      '76561197960265771': {
        'AccountName': 'bob',
        'PersonaName': 'Bob',
        'RememberPassword': '1',
      },
    });
    expect(await userdata.readAsString(), 'saved game');
    expect(await avatar.readAsString(), 'cached avatar');
    await expectLater(library.removeAccount(alice), throwsStateError);
    expect(library.accounts.single.accountName, 'bob');
  });

  test('account switching applies offline choice before restart and defaults online', () async {
    final login = await write(
      p.join(steam.path, 'config', 'loginusers.vdf'),
      Kv1.stringify({
        'users': {
          '76561197960265770': {
            'AccountName': 'alice',
            'MostRecent': '1',
            'AutoLogin': '1',
            'WantsOfflineMode': '0',
            'SkipOfflineModeWarning': '0',
          },
          '76561197960265771': {'AccountName': 'bob', 'RememberPassword': '1'},
        },
      }),
    );
    var running = true;
    var expectedOffline = true;
    final calls = <String>[];
    library.dispose();
    library = LibraryService(
      paths: paths,
      settings: settings,
      processRunner: (command, args) async {
        if (command == 'tasklist.exe') {
          return ProcessResult(1, 0, running ? '"steam.exe","1"' : '', '');
        }
        fail('Unexpected process action: $command');
      },
      uriOpener: (uri) async {
        expect(uri.toString(), 'steam://exit');
        calls.add('stop');
        running = false;
        return true;
      },
      autoLoginWriter: (accountName) async {
        calls.add('select:$accountName');
      },
      processStarter: (executable, arguments, {workingDirectory}) async {
        expect(executable, p.join(steam.path, 'steam.exe'));
        expect(workingDirectory, steam.path);
        expect(arguments, isEmpty);
        final users = Kv1.parse(await login.readAsString())['users'];
        expect(users['76561197960265770']['MostRecent'], '0');
        expect(users['76561197960265770']['AutoLogin'], '0');
        expect(users['76561197960265770']['WantsOfflineMode'], '0');
        final bob = users['76561197960265771'];
        expect(bob['MostRecent'], '1');
        expect(bob['AutoLogin'], '1');
        expect(bob['WantsOfflineMode'], expectedOffline ? '1' : '0');
        expect(bob['SkipOfflineModeWarning'], expectedOffline ? '1' : '0');
        expect(bob['RememberPassword'], '1');
        expect(library.accounts.first.accountName, 'bob');
        expect(library.accounts.first.mostRecent, isTrue);
        expect(library.offlineSetting.confirmed, expectedOffline);
        expect(settings.get<bool>('offlineMode', false), expectedOffline);
        calls.add('start');
        running = true;
      },
    );

    await library.switchAccount('bob', offline: true);
    expectedOffline = false;
    await library.switchAccount('bob');
    expect(calls, [
      'stop',
      'select:bob',
      'start',
      'stop',
      'select:bob',
      'start',
    ]);
    await expectLater(library.switchAccount('unknown'), throwsArgumentError);
    expect(calls, hasLength(6));
  });

  test('launch and install URI fallback opens requested AppID', () async {
    await write(p.join(steam.path, 'config', 'lua', '10.lua'), 'addappid(10)');
    await library.scan();
    await library.launch(10);
    await library.launch(
      10,
      launchArguments: const ['-onlinefix', '-realappid'],
    );
    await library.install(10);
    expect(opened.map((uri) => uri.toString()), [
      'steam://rungameid/10',
      'steam://run/10//-onlinefix%20-realappid/',
      'steam://install/10',
    ]);
    expect(library.games.single.isRunning, isFalse);
  });

  test(
    'Steam launch mode uses Steam even when the executable exists',
    () async {
      await manifest(steam.path, 10, 'Installed Game');
      await write(
        p.join(steam.path, 'steamapps', 'common', 'game-10', 'game.exe'),
        'fixture',
      );
      await library.scan();

      await library.launch(10, mode: GameLaunchMode.steam);

      expect(opened.map((uri) => uri.toString()), ['steam://rungameid/10']);
    },
    skip: !Platform.isWindows,
  );

  test('Steam-ready mode waits for registry readiness before launching the executable', () async {
    await manifest(steam.path, 10, 'Installed Game');
    final executable = await write(
      p.join(steam.path, 'steamapps', 'common', 'game-10', 'game.exe'),
      'fixture',
    );
    await write(p.join(steam.path, 'steam.exe'), 'fixture');
    final events = <String>[];
    var readyReads = 0;
    library.dispose();
    library = LibraryService(
      paths: paths,
      settings: settings,
      processRunner: (command, args) async => ProcessResult(1, 0, '', ''),
      processStarter: (executable, arguments, {workingDirectory}) async {
        events.add('steam');
      },
      steamRegistryReadyReader: () {
        readyReads++;
        return readyReads >= 3;
      },
      steamReadyDelay: (duration) async {
        events.add('wait');
      },
      gameStarter:
          (
            target,
            arguments, {
            workingDirectory,
            environment,
            bool runInShell = false,
          }) async {
            events.add('game');
            expect(p.equals(target, executable.path), isTrue);
            expect(arguments, isEmpty);
            expect(workingDirectory, p.dirname(executable.path));
            expect(environment, {'SteamAppId': '10', 'SteamGameId': '10'});
            expect(runInShell, isFalse);
            return Process.start(
              Platform.environment['ComSpec'] ?? 'cmd.exe',
              const ['/c', 'exit', '0'],
            );
          },
    );
    await library.scan();
    expect(library.games.single.executablePath, executable.path);

    await library.launch(10, mode: GameLaunchMode.steamReadyExecutable);

    expect(events, ['steam', 'wait', 'wait', 'game']);
    expect(readyReads, 3);
  }, skip: !Platform.isWindows);

  test(
    'program-only mode starts the executable without touching Steam',
    () async {
      await manifest(steam.path, 10, 'Installed Game');
      await write(
        p.join(steam.path, 'steamapps', 'common', 'game-10', 'game.exe'),
        'fixture',
      );
      final events = <String>[];
      library.dispose();
      library = LibraryService(
        paths: paths,
        settings: settings,
        steamRegistryReadyReader: () {
          fail('Steam readiness must not be read');
        },
        gameStarter:
            (
              executable,
              arguments, {
              workingDirectory,
              environment,
              bool runInShell = false,
            }) async {
              events.add('game');
              return Process.start(
                Platform.environment['ComSpec'] ?? 'cmd.exe',
                const ['/c', 'exit', '0'],
              );
            },
        processStarter: (executable, arguments, {workingDirectory}) async {
          fail('Steam must not be started');
        },
      );
      await library.scan();

      await library.launch(10, mode: GameLaunchMode.executableOnly);

      expect(events, ['game']);
    },
    skip: !Platform.isWindows,
  );

  test(
    'Steam-ready mode times out when the registry never becomes ready',
    () async {
      await manifest(steam.path, 10, 'Installed Game');
      await write(
        p.join(steam.path, 'steamapps', 'common', 'game-10', 'game.exe'),
        'fixture',
      );
      await write(p.join(steam.path, 'steam.exe'), 'fixture');
      library.dispose();
      library = LibraryService(
        paths: paths,
        settings: settings,
        processRunner: (command, args) async => ProcessResult(1, 0, '', ''),
        processStarter: (executable, arguments, {workingDirectory}) async {},
        steamRegistryReadyReader: () => false,
        steamReadyTimeout: Duration.zero,
      );
      await library.scan();

      await expectLater(
        library.launch(10, mode: GameLaunchMode.steamReadyExecutable),
        throwsA(
          isA<GameLaunchException>().having(
            (error) => error.failure,
            'failure',
            GameLaunchFailure.steamNotReady,
          ),
        ),
      );
    },
    skip: !Platform.isWindows,
  );

  test('Steam launch option uses the option URI', () async {
    await manifest(steam.path, 10, 'Installed Game');
    await library.scan();

    await library.launch(10, steamLaunchOption: 1);

    expect(opened.map((uri) => uri.toString()), ['steam://launch/10/option1']);
  });

  test('unmapped game launch option runs its configured command', () async {
    await manifest(steam.path, 10, 'Installed Game');
    final gameRoot = p.join(steam.path, 'steamapps', 'common', 'game-10');
    await write(p.join(gameRoot, 'Legacy.exe'), 'fixture');
    await Directory(p.join(gameRoot, 'work')).create(recursive: true);
    String? launched;
    List<String>? launchedArguments;
    String? launchedDirectory;
    library.dispose();
    library = LibraryService(
      paths: paths,
      settings: settings,
      gameStarter:
          (
            executable,
            arguments, {
            workingDirectory,
            environment,
            bool runInShell = false,
          }) async {
            launched = executable;
            launchedArguments = arguments;
            launchedDirectory = workingDirectory;
            return Process.start(
              Platform.environment['ComSpec'] ?? 'cmd.exe',
              const ['/c', 'exit', '0'],
            );
          },
    );
    await library.scan();

    await library.launch(
      10,
      gameLaunchOption: const GameLaunch(
        executable: 'Legacy.exe',
        arguments: '-safe "mod path"',
        workingDirectory: 'work',
      ),
    );

    expect(launched, p.join(gameRoot, 'Legacy.exe'));
    expect(launchedArguments, ['-safe', 'mod path']);
    expect(launchedDirectory, p.join(gameRoot, 'work'));
  }, skip: !Platform.isWindows);

  for (final arguments in const [
    ['-onlinefix'],
    ['-onlinefix', '-realappid'],
  ]) {
    test(
      'installed game online launch ${arguments.join(' ')} goes through Steam',
      () async {
        await manifest(steam.path, 10, 'Installed Game');
        final executable = await write(
          p.join(steam.path, 'steamapps', 'common', 'game-10', 'game.exe'),
          'not an executable: Steam must handle this launch',
        );
        library.dispose();
        library = LibraryService(
          paths: paths,
          settings: settings,
          processRunner: (command, args) async =>
              ProcessResult(1, 0, '"steam.exe","1"', ''),
          uriOpener: (uri) async {
            opened.add(uri);
            return true;
          },
        );
        await library.scan();
        expect(library.games.single.executablePath, executable.path);

        await library.launch(10, launchArguments: arguments);

        expect(opened.map((uri) => uri.toString()), [
          'steam://run/10//${Uri.encodeComponent(arguments.join(' '))}/',
        ]);
        expect(library.games.single.isRunning, isFalse);
      },
    );
  }

  group('Spacewar language', () {
    test('reads the selected language from a game manifest', () async {
      await manifest(steam.path, 731, 'Fixture game');
      final file = File(p.join(steam.path, 'steamapps', 'appmanifest_731.acf'));
      final parsed = Kv1.parse(await file.readAsString());
      final state = parsed['AppState'] as Map<String, dynamic>;
      state['UserConfig'] = {'language': 'german'};
      state['MountedConfig'] = {'language': 'japanese'};
      await file.writeAsString(Kv1.stringify(parsed));
      await library.scan();

      final game = library.games.single;
      expect(await library.readGameSteamLanguage(game), 'german');

      state['UserConfig'] = <String, dynamic>{};
      await file.writeAsString(Kv1.stringify(parsed));
      expect(await library.readGameSteamLanguage(game), 'japanese');
    });

    test(
      'reads and updates the installed manifest in a secondary library',
      () async {
        final secondary = p.join(fixture.path, 'another-library');
        await manifest(secondary, 480, 'Spacewar');
        await write(
          p.join(steam.path, 'steamapps', 'libraryfolders.vdf'),
          Kv1.stringify({
            'libraryfolders': {
              '0': {'path': steam.path},
              '1': {'path': secondary},
            },
          }),
        );
        final file = File(
          p.join(secondary, 'steamapps', 'appmanifest_480.acf'),
        );
        final before = Kv1.parse(await file.readAsString());
        final state = before['AppState'] as Map<String, dynamic>;
        state['UserConfig'] = {'language': 'english', 'custom': 'preserve'};
        state['MountedConfig'] = {'language': 'english', 'BetaKey': 'public'};
        state['InstalledDepots'] = {
          '481': {'manifest': '3183503801510301321', 'size': '1906055'},
        };
        await file.writeAsString(Kv1.stringify(before));
        await library.scan();

        expect(await library.readSpacewarLanguage(), 'english');
        await library.setSpacewarLanguage('schinese');

        state['UserConfig']['language'] = 'schinese';
        state['MountedConfig']['language'] = 'schinese';
        expect(Kv1.parse(await file.readAsString()), before);
        expect(await library.readSpacewarLanguage(), 'schinese');
        expect(
          await File(p.join(steam.path, 'steamapps', 'appmanifest_480.acf'))
              .exists(),
          isFalse,
        );
      },
    );

    test(
      'reads mounted language and adds a missing user language section',
      () async {
        await manifest(steam.path, 480, 'Spacewar');
        final file = File(
          p.join(steam.path, 'steamapps', 'appmanifest_480.acf'),
        );
        final parsed = Kv1.parse(await file.readAsString());
        parsed['AppState']['MountedConfig'] = {'language': 'japanese'};
        await file.writeAsString(Kv1.stringify(parsed));
        await library.scan();

        expect(await library.readSpacewarLanguage(), 'japanese');
        await library.setSpacewarLanguage('english');

        final updated = Kv1.parse(await file.readAsString());
        expect(updated['AppState']['UserConfig']['language'], 'english');
        expect(updated['AppState']['MountedConfig']['language'], 'english');
      },
    );

    test(
      'refuses writes while Steam is running without changing the manifest',
      () async {
        await manifest(steam.path, 480, 'Spacewar');
        final file = File(
          p.join(steam.path, 'steamapps', 'appmanifest_480.acf'),
        );
        final before = await file.readAsString();
        library.dispose();
        library = LibraryService(
          paths: paths,
          settings: settings,
          processRunner: (command, args) async =>
              ProcessResult(1, 0, '"steam.exe","1"', ''),
        );
        await library.scan();

        await expectLater(
          library.setSpacewarLanguage('schinese'),
          throwsA(isA<SteamRunningException>()),
        );
        expect(await file.readAsString(), before);
      },
    );

    test('does not create a manifest for an uninstalled game', () async {
      await library.scan();
      expect(await library.readSpacewarLanguage(), isNull);
      await expectLater(
        library.setSpacewarLanguage('schinese'),
        throwsStateError,
      );
      expect(
        await File(p.join(steam.path, 'steamapps', 'appmanifest_480.acf'))
            .exists(),
        isFalse,
      );
    });

    test('does not recreate a manifest removed after scanning', () async {
      await manifest(steam.path, 480, 'Spacewar');
      await library.scan();
      final file = File(p.join(steam.path, 'steamapps', 'appmanifest_480.acf'));
      await file.delete();

      expect(await library.readSpacewarLanguage(), isNull);
      await expectLater(
        library.setSpacewarLanguage('schinese'),
        throwsStateError,
      );
      expect(await file.exists(), isFalse);
    });

    test('does not overwrite a malformed manifest', () async {
      await manifest(steam.path, 480, 'Spacewar');
      await library.scan();
      final file = File(p.join(steam.path, 'steamapps', 'appmanifest_480.acf'));
      const malformed = '"AppState" { "appid" "480"';
      await file.writeAsString(malformed);

      await expectLater(library.readSpacewarLanguage(), throwsFormatException);
      await expectLater(
        library.setSpacewarLanguage('schinese'),
        throwsFormatException,
      );
      expect(await file.readAsString(), malformed);
    });
  });

  test(
    'Lua game information persists across scans and service reloads',
    () async {
      await write(
        p.join(steam.path, 'config', 'lua', '10.lua'),
        'addappid(10)',
      );
      await library.scan();
      await library.updateGameMetadata(
        10,
        name: 'Lua Adventure',
        coverUrl: 'https://example.test/10.jpg',
      );
      await library.scan();
      expect(library.games.single.name, 'Lua Adventure');
      expect(library.games.single.coverUrl, 'https://example.test/10.jpg');
      final reloaded = LibraryService(paths: paths, settings: settings);
      try {
        await reloaded.scan();
        expect(reloaded.games.single.name, 'Lua Adventure');
        expect(reloaded.games.single.coverUrl, 'https://example.test/10.jpg');
        expect(reloaded.games.single.hasLua, isTrue);
      } finally {
        reloaded.dispose();
      }
    },
  );

  test(
    'Lua editor saves the disabled file and backs up its original text',
    () async {
      final file = await write(
        p.join(steam.path, 'config', 'lua', 'Disable', '10.lua'),
        '-- original\naddappid(10)',
      );
      await library.scan();
      expect(await library.readLua(10), '-- original\naddappid(10)');
      await library.saveLua(10, '-- edited\naddappid(10)\naddappid(11)');
      expect(
        await file.readAsString(),
        '-- edited\naddappid(10)\naddappid(11)',
      );
      expect(library.games.single.luaEnabled, isFalse);
      expect(
        await File(p.join(steam.path, 'config', 'lua', '10.lua')).exists(),
        isFalse,
      );
      final backup = await paths
          .directory(p.join('backups', 'library'))
          .list()
          .single;
      expect(
        await File(backup.path).readAsString(),
        '-- original\naddappid(10)',
      );
    },
  );

  test('disabled Lua returns to its core-loaded directory', () async {
    final source = await write(
      p.join(steam.path, 'config', 'lua', 'Disable', '10.lua'),
      'addappid(10)',
    );
    await library.scan();
    await library.toggleLua(10, true);
    expect(await source.exists(), isFalse);
    expect(
      library.games.single.luaPath,
      p.join(steam.path, 'config', 'lua', '10.lua'),
    );
    expect(library.games.single.luaEnabled, isTrue);
    await library.toggleLua(10, false);
    expect(await source.exists(), isTrue);
    expect(library.games.single.luaEnabled, isFalse);
  });

  test(
    'batch Lua operations keep successes and report individual failures',
    () async {
      await write(
        p.join(steam.path, 'config', 'lua', '10.lua'),
        'addappid(10)',
      );
      await write(
        p.join(steam.path, 'config', 'lua', '20.lua'),
        'addappid(20)',
      );
      await library.scan();
      final result = await library.setLuaEnabled([10, 999, 20], false);
      expect(result.written, hasLength(2));
      expect(result.errors.keys, ['999']);
      expect(library.games.every((game) => !game.luaEnabled), isTrue);
      final removed = await library.deleteLuaFiles([10, 20]);
      expect(removed.errors, isEmpty);
      expect(removed.written, hasLength(2));
      expect(library.games, isEmpty);
      final backups = paths.directory(p.join('backups', 'library'));
      expect(await backups.exists(), isFalse);
    },
  );

  test(
    'exports enabled and disabled Lua without moving or overwriting files',
    () async {
      final enabled = await write(
        p.join(steam.path, 'config', 'lua', '10.lua'),
        '-- enabled',
      );
      final disabled = await write(
        p.join(steam.path, 'config', 'lua', 'Disable', '20.lua'),
        '-- disabled',
      );
      await library.scan();
      final directory = p.join(fixture.path, 'export');
      await write(p.join(directory, '10.lua'), '-- keep existing');
      final result = await library.exportLua([10, 20], directory);
      expect(result.errors, isEmpty);
      expect(result.written, [p.join(directory, '20.lua')]);
      expect(result.skipped, [p.join(directory, '10.lua')]);
      expect(
        await File(p.join(directory, '10.lua')).readAsString(),
        '-- keep existing',
      );
      expect(
        await File(p.join(directory, '20.lua')).readAsString(),
        '-- disabled',
      );
      expect(await enabled.exists(), isTrue);
      expect(await disabled.exists(), isTrue);
    },
  );

  test(
    'Lua directory action opens the actual disabled-file location',
    () async {
      final source = await write(
        p.join(steam.path, 'config', 'lua', 'Disable', '10.lua'),
        'addappid(10)',
      );
      await library.scan();
      await library.openLuaDirectory(appId: 10);
      await library.openLuaDirectory();
      expect(opened, [
        Uri.directory(p.dirname(source.path), windows: Platform.isWindows),
        Uri.directory(
          p.join(steam.path, 'config', 'lua'),
          windows: Platform.isWindows,
        ),
      ]);
    },
  );

  test('game website shortcuts use the selected AppID', () async {
    await library.openSteamDb(4348910);
    await library.openStore(620);
    expect(opened, [
      Uri.parse('https://steamdb.info/app/4348910/'),
      Uri.parse('https://store.steampowered.com/app/620/'),
    ]);
  });

  test('Steam update control preserves unrelated Steam.cfg keys', () async {
    final config = File(p.join(steam.path, 'Steam.cfg'));
    await config.writeAsString(
      'OtherSetting=keep\n'
      'BootStrapperInhibitAll=enable\n'
      'BootStrapperForceSelfUpdate=disable\n',
    );

    expect(
      await library.readSteamUpdateControl(),
      isA<SteamUpdateControlSettings>()
          .having(
            (value) => value.disableUpdateCheck,
            'disableUpdateCheck',
            isTrue,
          )
          .having(
            (value) => value.disableForcedUpdate,
            'disableForcedUpdate',
            isTrue,
          ),
    );

    final updated = await library.setSteamUpdateControl(
      const SteamUpdateControlSettings(disableForcedUpdate: true),
    );
    expect(updated.disableUpdateCheck, isFalse);
    expect(updated.disableForcedUpdate, isTrue);
    final content = await config.readAsString();
    expect(content, contains('OtherSetting=keep'));
    expect(content, contains('BootStrapperForceSelfUpdate=disable'));
    expect(content, isNot(contains('BootStrapperInhibitAll')));
    if (Platform.isWindows) {
      int attributes() {
        final path = config.path.toNativeUtf16();
        try {
          return GetFileAttributes(path);
        } finally {
          calloc.free(path);
        }
      }

      expect(attributes() & FILE_ATTRIBUTE_READONLY, isNot(0));
      final restored = await library.setSteamUpdateControl(
        const SteamUpdateControlSettings(),
      );
      expect(restored.disableUpdateCheck, isFalse);
      expect(restored.disableForcedUpdate, isFalse);
      expect(attributes() & FILE_ATTRIBUTE_READONLY, 0);
      expect(await config.readAsString(), contains('OtherSetting=keep'));
    }
  });

  test('Steam lifecycle actions start, stop and restart the client', () async {
    var running = false;
    var starts = 0;
    var exits = 0;
    final lifecycle = LibraryService(
      paths: paths,
      settings: settings,
      processRunner: (command, args) async {
        if (command == 'tasklist.exe') {
          return ProcessResult(
            1,
            0,
            running ? '"steam.exe","1","Console","1","1 K"' : '',
            '',
          );
        }
        expect(command, isNot('taskkill.exe'));
        return ProcessResult(3, 1, '', 'Unexpected command');
      },
      uriOpener: (uri) async {
        expect(uri.toString(), 'steam://exit');
        exits++;
        running = false;
        return true;
      },
      processStarter: (executable, arguments, {workingDirectory}) async {
        starts++;
        running = true;
        expect(executable, p.join(steam.path, 'steam.exe'));
        expect(workingDirectory, steam.path);
      },
    );
    addTearDown(lifecycle.dispose);

    expect(await lifecycle.processActions.isRunning(), isFalse);
    await lifecycle.processActions.start();
    expect(starts, 1);
    expect(await lifecycle.processActions.isRunning(), isTrue);
    await lifecycle.processActions.restart();
    expect(starts, 2);
    expect(await lifecycle.processActions.isRunning(), isTrue);
    await lifecycle.processActions.stop();
    expect(await lifecycle.processActions.isRunning(), isFalse);
    expect(exits, 2);
  });

  test(
    'Steam shutdown only forces termination after the normal exit timeout',
    () async {
      var running = true;
      var elapsed = Duration.zero;
      final calls = <String>[];
      final lifecycle = LibraryService(
        paths: paths,
        settings: settings,
        processRunner: (command, arguments) async {
          if (command == 'tasklist.exe') {
            return ProcessResult(1, 0, running ? '"steam.exe","1"' : '', '');
          }
          expect(command, 'taskkill.exe');
          expect(elapsed, greaterThanOrEqualTo(const Duration(seconds: 15)));
          calls.add('force');
          running = false;
          return ProcessResult(2, 0, '', '');
        },
        uriOpener: (uri) async {
          expect(uri.toString(), 'steam://exit');
          calls.add('exit');
          return true;
        },
      );
      addTearDown(lifecycle.dispose);
      await runZoned(
        lifecycle.stopSteam,
        zoneSpecification: ZoneSpecification(
          createTimer: (_, parent, zone, duration, callback) {
            elapsed += duration;
            return parent.createTimer(zone, Duration.zero, callback);
          },
        ),
      );
      expect(calls, ['exit', 'force']);
      expect(running, isFalse);
    },
  );

  test(
    'Steam update marker is created after normal exit and before restarting',
    () async {
      await write(p.join(steam.path, 'steam.exe'), 'fixture');
      final marker = await write(p.join(steam.path, '.crash'), 'old marker');
      var running = true;
      final calls = <String>[];
      final lifecycle = LibraryService(
        paths: paths,
        settings: settings,
        processRunner: (command, arguments) async {
          expect(command, 'tasklist.exe');
          return ProcessResult(1, 0, running ? '"steam.exe","1"' : '', '');
        },
        uriOpener: (uri) async {
          expect(uri.toString(), 'steam://exit');
          await marker.delete();
          running = false;
          calls.add('exit');
          return true;
        },
        processStarter: (_, arguments, {workingDirectory}) async {
          expect(await marker.exists(), isTrue);
          expect(await marker.length(), 0);
          expect(workingDirectory, steam.path);
          running = true;
          calls.add('start');
        },
      );
      addTearDown(lifecycle.dispose);
      await lifecycle.triggerSteamUpdate();
      expect(calls, ['exit', 'start']);
      await write(
        p.join(steam.path, 'Steam.cfg'),
        'BootStrapperInhibitAll=enable\n',
      );
      await expectLater(lifecycle.triggerSteamUpdate(), throwsStateError);
      expect(calls, ['exit', 'start']);
    },
  );

  test(
    'dedicated mode starts Steam through the injector before URI actions',
    () async {
      final dedicatedRoot = Directory(
        p.join(fixture.path, 'profile', 'FlSteamLua'),
      );
      await File(p.join(steam.path, 'steam.exe')).writeAsString('fixture');
      await File(p.join(dedicatedRoot.path, 'OpenSteamTool.dll'))
          .create(recursive: true);
      final app = Directory(p.join(fixture.path, 'app-runtime'));
      await app.create();
      final helper = File(p.join(app.path, 'dedicated_steam_launcher.exe'));
      await helper.writeAsString('fixture');
      final launches = <String>[];
      final launcher = DedicatedSteamLauncher(
        executable: p.join(app.path, 'fl_steam_lua.exe'),
        runner: (executable, arguments) async {
          launches.add(executable);
          return ProcessResult(1, 0, '', '');
        },
      );
      library.dispose();
      library = LibraryService(
        paths: paths,
        settings: settings,
        dedicatedRoot: dedicatedRoot.path,
        dedicatedLauncher: launcher,
        processRunner: (command, args) async =>
            ProcessResult(1, 0, <int>[], ''),
        uriOpener: (uri) async {
          opened.add(uri);
          return true;
        },
      );
      await settings.set(
        'kernelInstallMode',
        KernelInstallMode.dedicatedDirectory.name,
      );

      await library.install(42);

      expect(launches, [helper.path]);
      expect(opened.single.toString(), 'steam://install/42');
      final config = await File(p.join(dedicatedRoot.path, 'launch.ini'))
          .readAsString();
      expect(config, contains('SteamRoot=${steam.path}'));
      expect(config, contains('KernelRoot=${dedicatedRoot.path}'));
    },
  );

  test(
    'dedicated mode injects Steam before waiting and launching the game',
    () async {
      final dedicatedRoot = Directory(
        p.join(fixture.path, 'profile', 'FlSteamLua'),
      );
      await File(p.join(steam.path, 'steam.exe')).writeAsString('fixture');
      await File(p.join(dedicatedRoot.path, 'OpenSteamTool.dll'))
          .create(recursive: true);
      final app = Directory(p.join(fixture.path, 'app-runtime'));
      await app.create();
      await File(p.join(app.path, 'dedicated_steam_launcher.exe'))
          .writeAsString('fixture');
      await manifest(steam.path, 10, 'Installed Game');
      await write(
        p.join(steam.path, 'steamapps', 'common', 'game-10', 'game.exe'),
        'fixture',
      );
      final events = <String>[];
      library.dispose();
      library = LibraryService(
        paths: paths,
        settings: settings,
        dedicatedRoot: dedicatedRoot.path,
        dedicatedLauncher: DedicatedSteamLauncher(
          executable: p.join(app.path, 'fl_steam_lua.exe'),
          runner: (executable, arguments) async {
            events.add('inject');
            return ProcessResult(1, 0, '', '');
          },
        ),
        processRunner: (command, args) async => ProcessResult(1, 0, '', ''),
        steamRegistryReadyReader: () {
          events.add('ready');
          return events.contains('inject');
        },
        gameStarter:
            (
              executable,
              arguments, {
              workingDirectory,
              environment,
              bool runInShell = false,
            }) async {
              events.add('game');
              return Process.start(
                Platform.environment['ComSpec'] ?? 'cmd.exe',
                const ['/c', 'exit', '0'],
              );
            },
      );
      await settings.set(
        'kernelInstallMode',
        KernelInstallMode.dedicatedDirectory.name,
      );
      await library.scan();

      await library.launch(10, mode: GameLaunchMode.steamReadyExecutable);

      expect(events, ['inject', 'ready', 'game']);
    },
    skip: !Platform.isWindows,
  );

  for (final state in ['not installed', 'disabled', 'uninstalled']) {
    test('dedicated mode starts vanilla Steam when kernel is $state', () async {
      final dedicatedRoot = Directory(p.join(fixture.path, 'profile', 'ost'));
      await File(p.join(steam.path, 'steam.exe')).writeAsString('fixture');
      await settings.set(
        'kernelInstallMode',
        KernelInstallMode.dedicatedDirectory.name,
      );
      final kernel = KernelService(
        paths: paths,
        settings: settings,
        dedicatedRoot: dedicatedRoot.path,
        isSteamRunning: () async => false,
      );
      addTearDown(kernel.dispose);
      if (state != 'not installed') {
        await write(p.join(dedicatedRoot.path, 'OpenSteamTool.dll'), 'kernel');
        if (state == 'disabled') {
          await kernel.setEnabled(false);
        } else {
          await kernel.uninstall();
        }
      }
      final calls = <String>[];
      library.dispose();
      library = LibraryService(
        paths: paths,
        settings: settings,
        dedicatedRoot: dedicatedRoot.path,
        dedicatedLauncher: DedicatedSteamLauncher(
          runner: (_, _) async =>
              throw StateError('Kernel injection attempted'),
        ),
        processRunner: (_, _) async => ProcessResult(1, 0, '', ''),
        processStarter: (executable, arguments, {workingDirectory}) async {
          expect(executable, p.join(steam.path, 'steam.exe'));
          expect(arguments, isEmpty);
          expect(workingDirectory, steam.path);
          calls.add('vanilla');
        },
        uriOpener: (uri) async {
          calls.add(uri.toString());
          return true;
        },
      );

      await library.startSteam();
      await library.install(42);

      expect(calls, ['vanilla', 'vanilla', 'steam://install/42']);
      expect(
        await File(p.join(dedicatedRoot.path, 'launch.ini')).exists(),
        isFalse,
      );
    });
  }
}
