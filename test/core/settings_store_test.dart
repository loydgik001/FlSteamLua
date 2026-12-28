import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/collection_groups.dart';
import 'package:fl_steam_lua/core/game_launch_mode.dart';
import 'package:fl_steam_lua/core/resource_coordinator.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory directory;
  late AppPaths paths;
  late SettingsStore store;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('settings-contract-');
    paths = AppPaths(directory.path);
    store = SettingsStore(paths);
  });
  tearDown(() async {
    await store.flush();
    await ResourceCoordinator.shared.idle;
    store.dispose();
    await directory.delete(recursive: true);
  });

  File getSettings() => File(p.join(paths.defaultRoot, 'settings.json'));

  test('group edits merge by scope and survive a reload', () async {
    final other = SettingsStore(paths);
    addTearDown(other.dispose);
    const library = GroupScope.library;
    const sources = GroupScope.contentSources;
    await store.updateGroups(library, (groups) => groups.create('Co-op'));
    await Future.wait([
      store.updateGroups(
        library,
        (groups) => groups.setMember('Co-op', '10', true),
      ),
      other.updateGroups(
        library,
        (groups) => groups.setMember('Co-op', '20', true),
      ),
      store.updateGroups(sources, (groups) => groups.create('Co-op')),
    ]);
    await other.updateGroups(
      library,
      (groups) => groups.rename('Co-op', 'Party'),
    );
    await store.load();
    expect(store.groups(library).names, ['Party']);
    expect(store.groups(library).contains('Party', '10'), isTrue);
    expect(store.groups(library).contains('Party', '20'), isTrue);
    expect(store.groups(sources).names, ['Co-op']);
    expect(store.groups(sources).contains('Co-op', '10'), isFalse);
  });

  test('two stores sharing a file preserve independent updates', () async {
    final second = SettingsStore(paths);
    addTearDown(second.dispose);
    await Future.wait([
      store.set('first', 1),
      second.set('second', 2),
      store.set('third', 3),
    ]);
    expect(jsonDecode(await getSettings().readAsString()), {
      'first': 1,
      'second': 2,
      'third': 3,
    });
    expect(store.get<int>('second', 0), 2);
  });

  test('confirmed values and notifications wait for the file commit', () async {
    final release = Completer<void>();
    final active = ResourceCoordinator.shared.run([
      ResourceAccess.write(ResourceScope.file(getSettings().path)),
    ], () => release.future);
    var notifications = 0;
    store.addListener(() => notifications++);
    final saved = store.set('enabled', true);
    expect(store.get('enabled', false), isFalse);
    expect(notifications, 0);
    release.complete();
    await Future.wait([active, saved]);
    expect(store.get('enabled', false), isTrue);
    expect(notifications, 1);
  });

  test(
    'predeclared file commits do not deadlock behind an existing write',
    () async {
      final first = store.set('first', 1);
      final second = ResourceCoordinator.shared.run([
        ResourceAccess.write(ResourceScope.file(getSettings().path)),
      ], () => store.set('second', 2));
      await Future.wait([first, second]);
      expect(jsonDecode(await getSettings().readAsString()), {
        'first': 1,
        'second': 2,
      });
    },
  );

  test('a failed commit leaves confirmed state intact and does not poison the next write', () async {
    await store.set('enabled', false);
    final temp = await Directory(p.join(paths.defaultRoot, 'settings.json.tmp'))
        .create();
    await expectLater(
      store.set('enabled', true),
      throwsA(isA<FileSystemException>()),
    );
    expect(store.get('enabled', false), isFalse);
    await temp.delete();
    await store.set('other', 7);
    expect(store.get('enabled', true), isFalse);
    expect(store.get('other', 0), 7);
  });

  test(
    'dashboard transforms merge with the latest shared-file state',
    () async {
      final second = SettingsStore(paths);
      addTearDown(second.dispose);
      await Future.wait([
        store.toggleDashboardPanel('a'),
        second.toggleDashboardPanel('b'),
      ]);
      expect(
        (jsonDecode(await getSettings().readAsString())
            as Map)['hiddenDashboardPanels'],
        ['a', 'b'],
      );
    },
  );

  test('game launch mode defaults safely and follows stored values', () async {
    expect(store.gameLaunchMode, GameLaunchMode.steamReadyExecutable);
    await store.set('gameLaunchMode', 'executableOnly');
    expect(store.gameLaunchMode, GameLaunchMode.executableOnly);
    await store.set('gameLaunchMode', 'unknown');
    expect(store.gameLaunchMode, GameLaunchMode.steamReadyExecutable);
  });
}
