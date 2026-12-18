import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/library/kv1.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/tools/lua_vdf_converter.dart';
import 'package:fl_steam_lua/features/tools/tools_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '../support/recording_library.dart';

void main() {
  late Directory temp;
  late AppPaths paths;
  late SettingsStore settings;
  late RecordingLibrary library;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('flsteam-tools-');
    paths = AppPaths(p.join(temp.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    library = RecordingLibrary(paths: paths, settings: settings);
  });
  tearDown(() async {
    library.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });

  test('conversion roundtrip retains keys and optional manifest IDs', () {
    final converter = LuaVdfConverter();
    const lua =
        '-- addappid(999,1,"COMMENT")\naddappid(50)\n'
        'addappid(71, 1, "KEY-A")\naddappid(72,1,"KEY-B")\n'
        'setManifestid(71,"99988877766554433",0)\n';
    final vdf = converter.luaToVdf(lua, 50);
    final root = Kv1.parse(vdf);
    expect((root['AppState'] as Map)['appid'], '50');
    final back = converter.vdfToLua(vdf, includeManifestIds: true);
    expect(back, contains('addappid(71, 1, "KEY-A")'));
    expect(back, contains('setManifestid(71, "99988877766554433", 0)'));
    expect(back, isNot(contains('999, 1')));
    expect(converter.vdfToLua(vdf), isNot(contains('setManifestid')));
  });

  test('batch conversion does not overwrite existing files', () async {
    final source = File(p.join(temp.path, '50.lua'));
    await source.writeAsString('addappid(50)\naddappid(71,1,"KEY")');
    final output = Directory(p.join(temp.path, 'out'));
    await output.create();
    final target = File(p.join(output.path, '50.vdf'));
    await target.writeAsString('keep');
    final result = await LuaVdfConverter().convertFiles([
      source.path,
    ], outputDirectory: output.path);
    expect(result.single.succeeded, false);
    expect(await target.readAsString(), 'keep');
  });

  test('pin updates remove duplicates and unpin keeps records without history backups', () async {
    final lua = File(p.join(temp.path, '50.lua'));
    await lua.writeAsString(
      'addappid(50)\naddappid(71,1,"KEY")\n'
      '--setManifestid(71,"123",0)\nsetManifestid(71,"124",0)\n-- keep me\n',
    );
    final service = ToolsService(
      paths: paths,
      settings: settings,
      library: library,
    );
    addTearDown(service.dispose);
    final game = GameEntry(appId: 50, name: 'Fixture', luaPath: lua.path);
    library.entries = [game];
    await service.pinManifests(game, {71: '55500011122233344', 72: '567'});
    final pinned = await lua.readAsString();
    expect('setManifestid(71,'.allMatches(pinned).length, 1);
    expect(pinned, contains('setManifestid(71,"55500011122233344",0)'));
    expect(pinned, contains('-- keep me'));
    await service.unpinManifests(game);
    expect(await lua.readAsString(), contains('--setManifestid(71,'));
    expect(await paths.directory('backups/lua').exists(), isFalse);
  });

  test('installed manifests supports both ACF depot layouts', () async {
    final steamapps = Directory(p.join(temp.path, 'library', 'steamapps'));
    await steamapps.create(recursive: true);
    await File(p.join(steamapps.path, 'appmanifest_50.acf')).writeAsString(
      '"AppState" { "appid" "50" "InstalledDepots" { "71" { "manifest" "99900011122233344" } } '
      '"MountedDepots" { "72" "777888999" } }',
    );
    final service = ToolsService(
      paths: paths,
      settings: settings,
      library: library,
    );
    addTearDown(service.dispose);
    final result = await service.installedManifests(
      GameEntry(
        appId: 50,
        name: 'Fixture',
        libraryPath: p.dirname(steamapps.path),
      ),
    );
    expect(result, {71: '99900011122233344', 72: '777888999'});
  });

  test('manifest pinning resolves the current Lua file after another entry point toggles it', () async {
    final steam = Directory(p.join(temp.path, 'steam'));
    final source = File(p.join(steam.path, 'config', 'lua', '50.lua'));
    await source.parent.create(recursive: true);
    await source.writeAsString('addappid(50)\naddappid(71,1,"KEY")\n');
    await settings.set('steamPath', steam.path);
    final actual = LibraryService(paths: paths, settings: settings);
    final service = ToolsService(
      paths: paths,
      settings: settings,
      library: actual,
    );
    try {
      await actual.scan();
      final staleGame = actual.games.single;
      await actual.toggleLua(50, false);
      await service.pinManifests(staleGame, {71: '555'});

      final current = actual.games.single;
      expect(current.luaEnabled, isFalse);
      expect(current.versionPinned, isTrue);
      expect(await source.exists(), isFalse);
      expect(
        await File(current.luaPath!).readAsString(),
        contains('setManifestid(71,"555",0)'),
      );
      await service.unpinManifests(staleGame);
      expect(actual.games.single.versionPinned, isFalse);
    } finally {
      service.dispose();
      actual.dispose();
    }
  });

  test('clears every Steam depotcache manifest for the game depots', () async {
    final primary = Directory(p.join(temp.path, 'steam'));
    final secondary = Directory(p.join(temp.path, 'secondary'));
    await Directory(p.join(primary.path, 'steamapps')).create(recursive: true);
    await Directory(p.join(secondary.path, 'steamapps'))
        .create(recursive: true);
    await settings.set('steamPath', primary.path);
    await File(p.join(primary.path, 'steamapps', 'libraryfolders.vdf'))
        .writeAsString(
          Kv1.stringify({
            'libraryfolders': {
              '0': {'path': primary.path},
              '1': {'path': secondary.path},
            },
          }),
        );
    final lua = File(p.join(temp.path, '50.lua'));
    await lua.writeAsString(
      'addappid(50)\naddappid(71,1,"KEY")\nsetManifestid(72,"123",0)\n',
    );
    for (final path in [
      p.join(primary.path, 'depotcache', '50_1.manifest'),
      p.join(primary.path, 'depotcache', '71_2.manifest'),
      p.join(primary.path, 'depotcache', '72_3.manifest'),
      p.join(primary.path, 'depotcache', '99_4.manifest'),
      p.join(primary.path, 'steamapps', 'depotcache', '71_5.manifest'),
      p.join(secondary.path, 'depotcache', '72_6.manifest'),
      p.join(secondary.path, 'steamapps', 'depotcache', '71_7.manifest'),
    ]) {
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsString('manifest');
    }

    final service = ToolsService(
      paths: paths,
      settings: settings,
      library: library,
    );
    library.entries = [
      GameEntry(appId: 50, name: 'Fixture', luaPath: lua.path),
    ];
    addTearDown(service.dispose);
    expect(
      await service.clearDepotcacheManifests(
        GameEntry(appId: 50, name: 'Fixture', luaPath: lua.path),
      ),
      6,
    );
    expect(
      await File(p.join(primary.path, 'depotcache', '99_4.manifest')).exists(),
      isTrue,
    );
  });

  test(
    'clears ACF depots for an uninstalled game and preserves the ACF',
    () async {
      final steam = Directory(p.join(temp.path, 'steam'));
      await settings.set('steamPath', steam.path);
      final acf = File(p.join(steam.path, 'steamapps', 'appmanifest_50.acf'));
      const content =
          '"AppState" { "appid" "50" "InstalledDepots" { '
          '"71" { "manifest" "123" } } "MountedDepots" { "72" "456" } }';
      await acf.parent.create(recursive: true);
      await acf.writeAsString(content, encoding: utf8);
      final cache = Directory(p.join(steam.path, 'depotcache'));
      await cache.create();
      for (final name in [
        '71_123.manifest',
        '71_789.manifest',
        '72_456.manifest',
        '99_123.manifest',
      ]) {
        await File(p.join(cache.path, name)).writeAsString('manifest');
      }
      final service = ToolsService(
        paths: paths,
        settings: settings,
        library: library,
      );
      addTearDown(service.dispose);
      final game = GameEntry(
        appId: 50,
        name: 'Fixture',
        libraryPath: steam.path,
      );

      expect(game.isInstalled, isFalse);
      expect(service.hasAppManifest(game), isTrue);
      expect(await service.clearDepotcacheManifests(game), 3);
      for (final name in [
        '71_123.manifest',
        '71_789.manifest',
        '72_456.manifest',
      ]) {
        expect(await File(p.join(cache.path, name)).exists(), isFalse);
      }
      expect(
        await File(p.join(cache.path, '99_123.manifest')).exists(),
        isTrue,
      );
      expect(await acf.readAsString(encoding: utf8), content);
    },
  );

  test(
    'latest manifests checks endpoint response and keeps large GIDs as text',
    () async {
      final service = ToolsService(
        paths: paths,
        settings: settings,
        library: library,
        client: MockClient((request) async {
          expect(request.url.path, '/v1/info/50');
          return http.Response(
            jsonEncode({
              'data': {
                '50': {
                  'depots': {
                    '71': {
                      'manifests': {
                        'public': {'gid': '99900011122233344'},
                      },
                    },
                  },
                },
              },
            }),
            200,
          );
        }),
      );
      addTearDown(service.dispose);
      expect(await service.latestManifests(50, [71, 72]), {
        71: '99900011122233344',
      });
    },
  );
}
