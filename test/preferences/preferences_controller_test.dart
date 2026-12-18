import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_release.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/release_repository.dart';
import 'package:fl_steam_lua/core/resource_coordinator.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/library/kv1.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/preferences/preferences_controller.dart';
import 'package:fl_steam_lua/platform/desktop/startup_registration.dart';
import 'package:fl_steam_lua/platform/desktop/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

class _ManualTimer implements Timer {
  _ManualTimer(this.interval, this.callback);
  final Duration interval;
  final void Function(Timer) callback;
  bool _active = true;
  int _tick = 0;

  void fire() {
    if (!_active) return;
    _tick++;
    callback(this);
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;
}

class _ManualTimers {
  final timers = <_ManualTimer>[];

  Timer create(Duration interval, void Function(Timer) callback) {
    final timer = _ManualTimer(interval, callback);
    timers.add(timer);
    return timer;
  }

  List<_ManualTimer> get active =>
      timers.where((timer) => timer.isActive).toList();

  _ManualTimer at(Duration interval) =>
      active.singleWhere((timer) => timer.interval == interval);
}

class _ScanningLibrary extends LibraryService {
  _ScanningLibrary({required super.paths, required super.settings});

  bool _scanning = false;

  @override
  bool get isScanning => _scanning;

  void startScan() {
    _scanning = true;
    notifyListeners();
  }

  void finishScan() {
    _scanning = false;
    notifyListeners();
  }
}

class _LuaWatchingLibrary extends LibraryService {
  _LuaWatchingLibrary({required super.paths, required super.settings});

  final reconciliations = <({Set<int> appIds, Future<void> work})>[];

  @override
  Future<void> refreshLuaApps(Iterable<int> appIds) {
    final ids = appIds.toSet();
    final work = super.refreshLuaApps(ids);
    reconciliations.add((appIds: ids, work: work));
    return work;
  }
}

Future<void> _drain() => Future<void>.delayed(Duration.zero);

Future<void> _withFileEvents(
  _ManualTimers timers,
  Future<void> Function(
    StreamController<FileSystemEvent> events,
    Future<void> watching,
  )
  action, {
  void Function(String path)? onWatch,
  void Function()? onDebounce,
}) async {
  final events = StreamController<FileSystemEvent>.broadcast(sync: true);
  final watching = Completer<void>();
  try {
    await runZoned(
      () => IOOverrides.runZoned(
        () => action(events, watching.future),
        fsWatch: (path, _, _) {
          onWatch?.call(path);
          if (!watching.isCompleted) watching.complete();
          return events.stream;
        },
      ),
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, duration, callback) {
          if (duration != const Duration(milliseconds: 500)) {
            return parent.createTimer(zone, duration, callback);
          }
          late final _ManualTimer timer;
          timer = _ManualTimer(duration, (_) {
            timer.cancel();
            zone.runGuarded(callback);
          });
          timers.timers.add(timer);
          onDebounce?.call();
          return timer;
        },
      ),
    );
  } finally {
    await events.close();
  }
}

String _releaseJson([String version = 'v0.2.0']) => jsonEncode({
  'tag_name': version,
  'html_url': 'https://github.com/$appRepository/releases/tag/$version',
  'body': 'Fixture release notes',
  'assets': <Object>[],
});

CloudPluginRelease _cloudPluginRelease({
  String repository = cloudPluginDefaultRepository,
}) {
  final source = ReleaseRepository.parse(repository);
  return CloudPluginRelease(
    repository: source,
    tag: 'v2.6.11',
    dllUrl: Uri.parse(
      '${source.webUrl}/releases/download/v2.6.11/cloud_redirect.dll',
    ),
    checksumUrl: Uri.parse(
      '${source.webUrl}/releases/download/v2.6.11/cloud_redirect.dll.sha256',
    ),
  );
}

void main() {
  late Directory directory;
  late AppPaths paths;
  late SettingsStore settings;
  late _ScanningLibrary library;
  late TaskCenter tasks;
  late _ManualTimers timers;
  PreferencesController? controller;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('flsl-preferences-');
    paths = AppPaths(p.join(directory.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('autoCheckUpdates', false);
    await settings.set('appUpdateSource', 'github');
    library = _ScanningLibrary(paths: paths, settings: settings);
    tasks = TaskCenter();
    timers = _ManualTimers();
  });

  tearDown(() async {
    await controller?.shutdown();
    controller?.dispose();
    controller = null;
    library.dispose();
    tasks.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  PreferencesController create({
    Future<void> Function()? refresh,
    Future<void> Function()? keyCacheUpdate,
    Future<void> Function()? kernelUpdate,
    Future<void> Function()? steamSignatureUpdate,
    Future<CloudPluginRelease?> Function()? cloudPluginUpdate,
    PreferencesUpdateFactory? updates,
    StartupRegistration? startup,
    bool supportsStartup = false,
    bool watchFiles = false,
  }) {
    final value = PreferencesController(
      paths: paths,
      settings: settings,
      library: library,
      tasks: tasks,
      periodicTimer: timers.create,
      libraryRefresh: refresh ?? () async {},
      keyCacheUpdateDue: keyCacheUpdate,
      kernelUpdateCheck: kernelUpdate,
      steamSignatureUpdateCheck: steamSignatureUpdate,
      cloudPluginUpdateCheck: cloudPluginUpdate,
      updateFactory: updates,
      startup: startup,
      supportsStartup: supportsStartup,
      watchFiles: watchFiles,
    );
    controller = value;
    return value;
  }

  test('Steam signature checks run at startup, follow source changes and respect the toggle', () async {
    var checks = 0;
    final preferences = create(
      steamSignatureUpdate: () async {
        checks++;
      },
    );
    await preferences.initialize();
    await _drain();
    expect(checks, 1);
    await settings.set('kernelTomlRepository', 'fixture/steam-monitor');
    await _drain();
    expect(checks, 2);
    await preferences.setAutoSteamSignatureUpdateCheck(false);
    await settings.set('kernelTomlChannel', 'other');
    await _drain();
    expect(checks, 2);
    await preferences.setAutoSteamSignatureUpdateCheck(true);
    await _drain();
    expect(checks, 3);
    await preferences.pauseForStorageMove();
    await preferences.resumeAfterStorageMove();
    await _drain();
    expect(checks, 3);
  });

  test('update checks always use the official repository', () async {
    await settings.set('releaseRepository', 'example/replacement');
    String? requestedRepository;
    final preferences = create(
      updates: (repository) {
        requestedRepository = repository;
        return UpdateService(
          repository: repository,
          client: MockClient((request) async {
            expect(request.url.path, '/repos/$appRepository/releases/latest');
            return http.Response(_releaseJson(), 200);
          }),
        );
      },
    );
    await preferences.initialize();
    expect(preferences.autoUpdateCheck, isFalse);
    expect(settings.releaseRepository, appRepository);
    expect(requestedRepository, isNull);
    final release = await preferences.checkUpdates();
    expect(requestedRepository, appRepository);
    expect(release?.version, 'v0.2.0');
  });

  test('storage migration pauses and restores periodic refreshes', () async {
    var refreshes = 0;
    final preferences = create(refresh: () async => refreshes++);
    await preferences.initialize();
    final old = timers.at(const Duration(minutes: 5));
    await preferences.pauseForStorageMove();
    expect(timers.active, isEmpty);
    old.fire();
    await _drain();
    expect(refreshes, 0);
    await preferences.resumeAfterStorageMove();
    final resumed = timers.at(const Duration(minutes: 5));
    expect(resumed, isNot(same(old)));
    resumed.fire();
    await _drain();
    expect(refreshes, 1);
  });

  test(
    'library refresh uses the saved interval and cancels when disabled',
    () async {
      var refreshes = 0;
      final preferences = create(
        refresh: () async {
          refreshes++;
        },
      );
      await preferences.initialize();
      final original = timers.at(const Duration(minutes: 5));
      original.fire();
      await _drain();
      expect(refreshes, 1);
      await preferences.setRefreshSeconds(60);
      expect(original.isActive, isFalse);
      final replacement = timers.at(const Duration(seconds: 60));
      replacement.fire();
      await _drain();
      expect(refreshes, 2);
      await preferences.setAutoRefresh(false);
      expect(replacement.isActive, isFalse);
      expect(timers.active, isEmpty);
      replacement.fire();
      await _drain();
      expect(refreshes, 2);
      expect(settings.get<int>('libraryRefreshSeconds', 0), 60);
      expect(settings.get<bool>('autoLibraryRefresh', true), isFalse);
    },
  );

  test(
    'switching update hosts clears the old result and uses Gitee directly',
    () async {
      final requests = <Uri>[];
      final preferences = create(
        updates: (repository) => UpdateService(
          repository: repository,
          client: MockClient((request) async {
            requests.add(request.url);
            return request.url.host == 'gitee.com'
                ? http.Response('[${_releaseJson('v0.3.0')}]', 200)
                : http.Response(_releaseJson(), 200);
          }),
        ),
      );
      await preferences.initialize();
      await preferences.checkUpdates();
      expect(preferences.updateRelease?.version, 'v0.2.0');
      await settings.set('appUpdateSource', 'gitee');
      expect(settings.releaseRepository, appGiteeRepository);
      expect(preferences.updateRelease, isNull);
      expect(preferences.updateCheckedAt, isNull);
      await preferences.checkUpdates();
      expect(preferences.updateRelease?.version, 'v0.3.0');
      expect(requests.map((url) => url.host), ['api.github.com', 'gitee.com']);
    },
  );

  test(
    'refresh is not reentered and shutdown waits for in-flight work',
    () async {
      final pending = Completer<void>();
      var refreshes = 0;
      final preferences = create(
        refresh: () {
          refreshes++;
          return pending.future;
        },
      );
      await preferences.initialize();
      final timer = timers.at(const Duration(minutes: 5));
      timer.fire();
      timer.fire();
      expect(refreshes, 1);
      var stopped = false;
      final shutdown = preferences.shutdown().then((_) {
        stopped = true;
      });
      await _drain();
      expect(stopped, isFalse);
      expect(timers.active, isEmpty);
      pending.complete();
      await shutdown;
      timer.fire();
      await preferences.setAutoRefresh(true);
      await _drain();
      expect(refreshes, 1);
      expect(timers.active, isEmpty);
    },
  );

  test('a disabled refresh preference never starts a timer', () async {
    await settings.set('autoLibraryRefresh', false);
    final preferences = create();
    await preferences.initialize();
    expect(timers.active, isEmpty);
    await preferences.setAutoRefresh(true);
    expect(timers.at(const Duration(minutes: 5)).isActive, isTrue);
  });

  test(
    'library reconciliation defaults to five minutes and keeps saved values',
    () async {
      final preferences = create();
      expect(preferences.refreshSeconds, 300);
      await settings.set('libraryRefreshSeconds', 30);
      await preferences.initialize();
      expect(preferences.refreshSeconds, 30);
      expect(timers.at(const Duration(seconds: 30)).isActive, isTrue);
    },
  );

  test(
    'hidden windows pause reconciliation and refresh once when restored',
    () async {
      var refreshes = 0;
      final preferences = create(refresh: () async => refreshes++);
      await preferences.initialize();
      final old = timers.at(const Duration(minutes: 5));

      preferences.setForeground(false);
      preferences.setForeground(false);
      expect(old.isActive, isFalse);
      old.fire();
      await _drain();
      expect(refreshes, 0);
      expect(timers.active, isEmpty);

      preferences.setForeground(true);
      preferences.setForeground(true);
      await _drain();
      expect(refreshes, 1);
      final restored = timers.at(const Duration(minutes: 5));
      expect(restored, isNot(same(old)));
      restored.fire();
      await _drain();
      expect(refreshes, 2);
    },
  );

  test(
    'a hidden startup waits until the window is shown to reconcile',
    () async {
      var refreshes = 0;
      final preferences = create(refresh: () async => refreshes++);
      preferences.setForeground(false);
      await preferences.initialize();
      expect(timers.active, isEmpty);
      expect(refreshes, 0);

      preferences.setForeground(true);
      await _drain();
      expect(refreshes, 1);
      expect(timers.at(const Duration(minutes: 5)).isActive, isTrue);
    },
  );

  test(
    'restoring a window does not override disabled automatic refresh',
    () async {
      var refreshes = 0;
      final preferences = create(refresh: () async => refreshes++);
      await preferences.initialize();
      preferences.setForeground(false);
      await preferences.setAutoRefresh(false);
      preferences.setForeground(true);
      await _drain();
      expect(refreshes, 0);
      expect(timers.active, isEmpty);

      await preferences.setAutoRefresh(true);
      expect(timers.at(const Duration(minutes: 5)).isActive, isTrue);
      expect(refreshes, 0);
    },
  );

  test(
    'one restore reconciliation follows an in-flight refresh without overlap',
    () async {
      final pending = Completer<void>();
      var refreshes = 0;
      var active = 0;
      var peakActive = 0;
      final preferences = create(
        refresh: () async {
          refreshes++;
          active++;
          peakActive = active > peakActive ? active : peakActive;
          if (refreshes == 1) await pending.future;
          active--;
        },
      );
      await preferences.initialize();
      timers.at(const Duration(minutes: 5)).fire();
      preferences.setForeground(false);
      preferences.setForeground(true);
      preferences.setForeground(false);
      preferences.setForeground(true);
      expect(refreshes, 1);
      pending.complete();
      await _drain();
      expect(refreshes, 2);
      expect(peakActive, 1);
      await _drain();
      expect(refreshes, 2);
    },
  );

  test('restore waits for an external library scan to finish', () async {
    var refreshes = 0;
    final preferences = create(refresh: () async => refreshes++);
    await preferences.initialize();
    preferences.setForeground(false);
    library.startScan();
    preferences.setForeground(true);
    await _drain();
    expect(refreshes, 0);
    library.finishScan();
    await _drain();
    expect(refreshes, 1);
  });

  test('storage moves keep hidden reconciliation paused', () async {
    var refreshes = 0;
    final preferences = create(refresh: () async => refreshes++);
    await preferences.initialize();
    preferences.setForeground(false);
    await preferences.pauseForStorageMove();
    await preferences.resumeAfterStorageMove();
    expect(timers.active, isEmpty);
    expect(refreshes, 0);
    preferences.setForeground(true);
    await _drain();
    expect(refreshes, 1);
  });

  test(
    'background windows continue opted-in key subscription updates',
    () async {
      await settings.set('autoUpdateKeyCache', true);
      var updates = 0;
      var refreshes = 0;
      final preferences = create(
        refresh: () async => refreshes++,
        keyCacheUpdate: () async => updates++,
      );
      await preferences.initialize();
      await _drain();
      expect(updates, 1);
      preferences.setForeground(false);
      timers.at(const Duration(hours: 1)).fire();
      await _drain();
      expect(updates, 2);
      expect(refreshes, 0);
      expect(timers.active.map((timer) => timer.interval), [
        const Duration(hours: 1),
      ]);
    },
  );

  test(
    'automatic refresh enabled in background reconciles when restored',
    () async {
      await settings.set('autoLibraryRefresh', false);
      var refreshes = 0;
      final preferences = create(refresh: () async => refreshes++);
      await preferences.initialize();
      preferences.setForeground(false);
      await preferences.setAutoRefresh(true);
      expect(timers.active, isEmpty);
      preferences.setForeground(true);
      await _drain();
      expect(refreshes, 1);
    },
  );

  test(
    'file events debounce in foreground and coalesce while hidden',
    () async {
      final steam = await Directory(p.join(directory.path, 'steam')).create();
      await settings.set('steamPath', steam.path);
      var refreshes = 0;
      final preferences = create(
        watchFiles: true,
        refresh: () async => refreshes++,
      );
      await _withFileEvents(timers, (events, watching) async {
        await preferences.initialize();
        await watching.timeout(const Duration(seconds: 5));
        await _drain();
        final event = FileSystemModifyEvent(
          p.join(steam.path, 'steamapps', 'appmanifest_10.acf'),
          false,
          true,
        );
        events.add(event);
        final first = timers.at(const Duration(milliseconds: 500));
        events.add(event);
        expect(first.isActive, isFalse);
        expect(refreshes, 0);
        timers.at(const Duration(milliseconds: 500)).fire();
        await _drain();
        expect(refreshes, 1);

        preferences.setForeground(false);
        events.add(event);
        events.add(event);
        await _drain();
        expect(refreshes, 1);
        expect(timers.active, isEmpty);
        preferences.setForeground(true);
        await _drain();
        expect(refreshes, 2);
        preferences.setForeground(true);
        await _drain();
        expect(refreshes, 2);
        await preferences.shutdown();
      });
    },
  );

  test('Lua watcher reconciles only affected AppIDs and stays silent after local writes', () async {
    final steam = Directory(p.join(directory.path, 'steam'));
    final source = File(p.join(steam.path, 'config', 'lua', '10.lua'));
    final disabled = File(
      p.join(steam.path, 'config', 'lua', 'Disable', '10.lua'),
    );
    const content = '-- keep this Lua\naddappid(10)\n';
    await source.parent.create(recursive: true);
    await source.writeAsString(content);
    await settings.set('steamPath', steam.path);
    final actualLibrary = _LuaWatchingLibrary(paths: paths, settings: settings);
    final watcherRefreshes = <Future<void>>[];
    final preferences = PreferencesController(
      paths: paths,
      settings: settings,
      library: actualLibrary,
      tasks: tasks,
      periodicTimer: timers.create,
      libraryRefresh: () {
        final refresh = actualLibrary.refresh();
        watcherRefreshes.add(refresh);
        return refresh;
      },
      supportsStartup: false,
    );
    var scanStarts = 0;
    var wasScanning = false;
    var notifications = 0;
    actualLibrary.addListener(() {
      notifications++;
      final scanning = actualLibrary.isScanning;
      if (scanning && !wasScanning) scanStarts++;
      wasScanning = scanning;
    });
    try {
      await actualLibrary.scan();
      scanStarts = 0;
      await _withFileEvents(timers, (events, watching) async {
        Future<void> sendFileEvent(FileSystemEvent event) async {
          if (!events.hasListener) {
            final listening = Completer<void>();
            events.onListen = () {
              if (!listening.isCompleted) listening.complete();
            };
            await listening.future.timeout(const Duration(seconds: 5));
            events.onListen = null;
          }
          events.add(event);
        }

        try {
          await preferences.initialize(runDueChecks: false);
          await watching.timeout(const Duration(seconds: 5));
          await actualLibrary.toggleLua(10, false);
          expect(await source.exists(), isFalse);
          expect(await disabled.readAsString(), content);
          expect(actualLibrary.games.single.luaEnabled, isFalse);
          expect(actualLibrary.games.single.luaPath, disabled.path);
          final locallySaved = actualLibrary.games.single;
          actualLibrary.reconciliations.clear();
          notifications = 0;

          await sendFileEvent(
            FileSystemCreateEvent(disabled.parent.path, true),
          );
          await sendFileEvent(
            FileSystemMoveEvent(source.path, false, disabled.path),
          );
          await sendFileEvent(
            FileSystemModifyEvent(disabled.path, false, true),
          );
          timers.at(const Duration(milliseconds: 500)).fire();
          expect(actualLibrary.reconciliations, hasLength(1));
          expect(actualLibrary.reconciliations.single.appIds, {10});
          await actualLibrary.reconciliations.single.work;
          await _drain();
          expect(
            scanStarts,
            0,
            reason: 'An internal Lua move only needs a local state check.',
          );
          expect(watcherRefreshes, isEmpty);
          expect(notifications, 0);
          expect(actualLibrary.games.single, same(locallySaved));
          expect(actualLibrary.games.single.luaEnabled, isFalse);
          expect(actualLibrary.games.single.luaPath, disabled.path);
          expect(actualLibrary.games.single.versionPinned, isFalse);

          await disabled.writeAsString(
            '${content}setManifestid(11,"123456789",0)\n',
          );
          await sendFileEvent(
            FileSystemModifyEvent(disabled.path, false, true),
          );
          timers.at(const Duration(milliseconds: 500)).fire();
          expect(actualLibrary.reconciliations, hasLength(2));
          await actualLibrary.reconciliations.last.work;
          await _drain();
          expect(scanStarts, 0);
          expect(watcherRefreshes, isEmpty);
          expect(notifications, 1);
          expect(actualLibrary.games.single.versionPinned, isTrue);
          expect(actualLibrary.games.single.luaEnabled, isFalse);

          final renamed = await disabled.rename(
            p.join(disabled.parent.path, '20.lua'),
          );
          await sendFileEvent(
            FileSystemMoveEvent(disabled.path, false, renamed.path),
          );
          timers.at(const Duration(milliseconds: 500)).fire();
          expect(actualLibrary.reconciliations, hasLength(3));
          expect(actualLibrary.reconciliations.last.appIds, {10, 20});
          await actualLibrary.reconciliations.last.work;
          await _drain();
          expect(actualLibrary.games.single.appId, 20);
          expect(actualLibrary.games.single.luaPath, renamed.path);
          expect(scanStarts, 0);
          expect(watcherRefreshes, isEmpty);

          final temporary = File(p.join(source.parent.path, 'editor.tmp'));
          await temporary.writeAsString('addappid(30)');
          final added = await temporary.rename(
            p.join(source.parent.path, '0030.LUA'),
          );
          await sendFileEvent(
            FileSystemMoveEvent(temporary.path, false, added.path),
          );
          timers.at(const Duration(milliseconds: 500)).fire();
          expect(actualLibrary.reconciliations, hasLength(4));
          expect(actualLibrary.reconciliations.last.appIds, {30});
          await actualLibrary.reconciliations.last.work;
          await _drain();
          expect(actualLibrary.games.map((game) => game.appId).toSet(), {
            20,
            30,
          });

          await renamed.delete();
          await sendFileEvent(FileSystemDeleteEvent(renamed.path, false));
          timers.at(const Duration(milliseconds: 500)).fire();
          expect(actualLibrary.reconciliations, hasLength(5));
          expect(actualLibrary.reconciliations.last.appIds, {20});
          await actualLibrary.reconciliations.last.work;
          await _drain();
          expect(actualLibrary.games.single.appId, 30);
          expect(scanStarts, 0);
          expect(watcherRefreshes, isEmpty);

          timers.at(const Duration(minutes: 5)).fire();
          expect(watcherRefreshes, hasLength(1));
          await watcherRefreshes.single;
          expect(scanStarts, 1);
          expect(preferences.backgroundError, isNull);
        } finally {
          await preferences.shutdown();
        }
      });
    } finally {
      preferences.dispose();
      actualLibrary.dispose();
    }
  });

  test(
    'a Lua root created after startup is watched without repeated rebinding',
    () async {
      final steam = Directory(p.join(directory.path, 'steam'));
      final config = await Directory(p.join(steam.path, 'config'))
          .create(recursive: true);
      final lua = Directory(p.join(config.path, 'lua'));
      await settings.set('steamPath', steam.path);
      final actualLibrary = _LuaWatchingLibrary(
        paths: paths,
        settings: settings,
      );
      var fullRefreshes = 0;
      final preferences = PreferencesController(
        paths: paths,
        settings: settings,
        library: actualLibrary,
        tasks: tasks,
        periodicTimer: timers.create,
        libraryRefresh: () async {
          fullRefreshes++;
        },
        supportsStartup: false,
      );
      final startupWatching = Completer<void>();
      final rootWatching = Completer<void>();
      final debounceReady = Completer<void>();
      final watchedPaths = <String>[];
      try {
        await actualLibrary.scan();
        await _withFileEvents(
          timers,
          (events, _) async {
            try {
              await preferences.initialize(runDueChecks: false);
              await startupWatching.future.timeout(const Duration(seconds: 5));
              await lua.create();
              final source = File(p.join(lua.path, '10.lua'));
              await source.writeAsString('addappid(10)');
              events.add(FileSystemCreateEvent(lua.path, true));
              await rootWatching.future.timeout(const Duration(seconds: 5));
              await debounceReady.future.timeout(const Duration(seconds: 5));
              timers.at(const Duration(milliseconds: 500)).fire();
              await actualLibrary.reconciliations.single.work;
              await _drain();
              expect(actualLibrary.games.single.luaPath, source.path);
              expect(fullRefreshes, 0);
              final installedWatchers = watchedPaths.length;

              await actualLibrary.toggleLua(10, false);
              final disabledPath = p.join(lua.path, 'Disable', '10.lua');
              events.add(
                FileSystemCreateEvent(p.join(lua.path, 'Disable'), true),
              );
              events.add(FileSystemMoveEvent(source.path, false, disabledPath));
              timers.at(const Duration(milliseconds: 500)).fire();
              await actualLibrary.reconciliations.last.work;
              await _drain();
              expect(actualLibrary.games.single.luaEnabled, isFalse);
              expect(watchedPaths, hasLength(installedWatchers));
              expect(fullRefreshes, 0);
            } finally {
              await preferences.shutdown();
            }
          },
          onWatch: (path) {
            watchedPaths.add(path);
            if (p.equals(path, steam.path) && !startupWatching.isCompleted) {
              startupWatching.complete();
            }
            if (p.equals(path, lua.path) && !rootWatching.isCompleted) {
              rootWatching.complete();
            }
          },
          onDebounce: () {
            if (!debounceReady.isCompleted) debounceReady.complete();
          },
        );
      } finally {
        preferences.dispose();
        actualLibrary.dispose();
      }
    },
  );

  test(
    'events during a scan wait for debounce and reconcile only once',
    () async {
      final steam = await Directory(p.join(directory.path, 'steam')).create();
      await settings.set('steamPath', steam.path);
      final pending = Completer<void>();
      var refreshes = 0;
      final preferences = create(
        watchFiles: true,
        refresh: () async {
          refreshes++;
          if (refreshes == 1) await pending.future;
        },
      );
      await _withFileEvents(timers, (events, watching) async {
        await preferences.initialize();
        await watching.timeout(const Duration(seconds: 5));
        await _drain();
        timers.at(const Duration(minutes: 5)).fire();
        expect(refreshes, 1);
        events.add(
          FileSystemModifyEvent(
            p.join(steam.path, 'steamapps', 'appmanifest_10.acf'),
            false,
            true,
          ),
        );
        pending.complete();
        await _drain();
        expect(refreshes, 1);
        timers.at(const Duration(milliseconds: 500)).fire();
        await _drain();
        expect(refreshes, 2);
        expect(
          timers.active.where(
            (timer) => timer.interval == const Duration(milliseconds: 500),
          ),
          isEmpty,
        );
        await preferences.shutdown();
      });
    },
  );

  test(
    'watcher failures while hidden are surfaced and reconciled on restore',
    () async {
      final steam = await Directory(p.join(directory.path, 'steam')).create();
      await settings.set('steamPath', steam.path);
      var refreshes = 0;
      final preferences = create(
        watchFiles: true,
        refresh: () async => refreshes++,
      );
      await _withFileEvents(timers, (events, watching) async {
        await preferences.initialize();
        await watching.timeout(const Duration(seconds: 5));
        await _drain();
        preferences.setForeground(false);
        final error = FileSystemException('Fixture watcher failure');
        events.addError(error);
        await _drain();
        expect(preferences.backgroundError, same(error));
        expect(refreshes, 0);
        expect(timers.active, isEmpty);
        preferences.setForeground(true);
        await _drain();
        expect(refreshes, 1);
        await preferences.shutdown();
      });
    },
  );

  test('automatic update intervals default to one day', () {
    final preferences = create();
    expect(preferences.appUpdateIntervalSeconds, 86400);
    expect(preferences.kernelUpdateIntervalSeconds, 86400);
    expect(preferences.cloudPluginUpdateIntervalSeconds, 86400);
    expect(preferences.autoCloudPluginUpdateCheck, isTrue);
  });

  test('automatic update intervals can be configured independently', () async {
    final preferences = create();
    await preferences.setAppUpdateIntervalSeconds(3600);
    await preferences.setKernelUpdateIntervalSeconds(604800);
    await preferences.setCloudPluginUpdateIntervalSeconds(43200);
    expect(preferences.appUpdateIntervalSeconds, 3600);
    expect(preferences.kernelUpdateIntervalSeconds, 604800);
    expect(preferences.cloudPluginUpdateIntervalSeconds, 43200);
  });

  test('cloud plugin interval rejects values outside the settings range', () {
    final preferences = create();
    expect(
      () => preferences.setCloudPluginUpdateIntervalSeconds(3599),
      throwsArgumentError,
    );
    expect(
      () => preferences.setCloudPluginUpdateIntervalSeconds(30 * 86400 + 1),
      throwsArgumentError,
    );
    expect(preferences.cloudPluginUpdateIntervalSeconds, 86400);
  });

  test(
    'application update checks honor the persisted interval and default day',
    () async {
      await settings.set('autoLibraryRefresh', false);
      await settings.set('autoCheckUpdates', true);
      await settings.set('appUpdateIntervalSeconds', 21600);
      await settings.set(
        'appUpdateLastCheckAt',
        DateTime.now().toUtc().toIso8601String(),
      );
      var requests = 0;
      final preferences = create(
        updates: (repository) => UpdateService(
          repository: repository,
          client: MockClient((_) async {
            requests++;
            return http.Response(_releaseJson(), 200);
          }),
        ),
      );
      await preferences.initialize();
      await _drain();
      expect(requests, 0);
      final timer = timers.at(const Duration(hours: 6));
      timer.fire();
      await _drain();
      expect(requests, 0);

      await settings.set(
        'appUpdateLastCheckAt',
        DateTime.now()
            .toUtc()
            .subtract(const Duration(hours: 7))
            .toIso8601String(),
      );
      timer.fire();
      await _drain();
      expect(requests, 1);
      expect(preferences.appUpdateIntervalSeconds, 21600);
    },
  );

  test(
    'kernel update checks use their own interval and can be disabled',
    () async {
      await settings.set('autoLibraryRefresh', false);
      await settings.set('autoCheckUpdates', false);
      await settings.set('autoCheckKernelUpdate', true);
      await settings.set('kernelUpdateIntervalSeconds', 21600);
      await settings.set(
        'kernelUpdateLastCheckAt',
        DateTime.now().toUtc().toIso8601String(),
      );
      var checks = 0;
      final preferences = create(
        kernelUpdate: () async {
          checks++;
        },
      );
      await preferences.initialize();
      await _drain();
      expect(checks, 0);
      final timer = timers.at(const Duration(hours: 6));
      await settings.set(
        'kernelUpdateLastCheckAt',
        DateTime.now()
            .toUtc()
            .subtract(const Duration(hours: 7))
            .toIso8601String(),
      );
      timer.fire();
      await _drain();
      expect(checks, 1);
      await preferences.setAutoKernelUpdateCheck(false);
      expect(timer.isActive, isFalse);
    },
  );

  test('cloud plugin checks honor their saved interval and reschedule independently', () async {
    await settings.set('autoLibraryRefresh', false);
    await settings.set('cloudPluginUpdateIntervalSeconds', 21600);
    await settings.set(
      'cloudPluginUpdateLastCheckAt',
      DateTime.now().toUtc().toIso8601String(),
    );
    var checks = 0;
    final preferences = create(
      cloudPluginUpdate: () async {
        checks++;
        return null;
      },
    );
    await preferences.initialize();
    final timer = timers.at(const Duration(hours: 6));
    timer.fire();
    await _drain();
    expect(checks, 0);

    final oldCheck = DateTime.now()
        .toUtc()
        .subtract(const Duration(hours: 7))
        .toIso8601String();
    await settings.set('cloudPluginUpdateLastCheckAt', oldCheck);
    final recorded = Completer<void>();
    void recordChanged() {
      if (!recorded.isCompleted &&
          settings.get<String>('cloudPluginUpdateLastCheckAt', '') !=
              oldCheck) {
        recorded.complete();
      }
    }

    settings.addListener(recordChanged);
    try {
      timer.fire();
      await recorded.future.timeout(const Duration(seconds: 5));
    } finally {
      settings.removeListener(recordChanged);
    }
    expect(checks, 1);
    expect(preferences.cloudPluginUpdateRelease, isNull);
    expect(
      DateTime.tryParse(
        settings.get<String>('cloudPluginUpdateLastCheckAt', ''),
      ),
      isNotNull,
    );
    timer.fire();
    await _drain();
    expect(checks, 1);

    await preferences.setCloudPluginUpdateIntervalSeconds(43200);
    expect(timer.isActive, isFalse);
    final replacement = timers.at(const Duration(hours: 12));
    expect(preferences.appUpdateIntervalSeconds, 86400);
    expect(preferences.kernelUpdateIntervalSeconds, 86400);
    await preferences.setAutoCloudPluginUpdateCheck(false);
    expect(replacement.isActive, isFalse);
    replacement.fire();
    await _drain();
    expect(checks, 1);
    expect(settings.get<bool>('autoCheckCloudPluginUpdate', true), isFalse);
  });

  test('cloud plugin checks do not start when disabled, do not overlap and finish before shutdown', () async {
    await settings.set('autoLibraryRefresh', false);
    await settings.set('autoCheckCloudPluginUpdate', false);
    final pending = Completer<CloudPluginRelease?>();
    var checks = 0;
    final preferences = create(
      cloudPluginUpdate: () {
        checks++;
        return pending.future;
      },
    );
    await preferences.initialize();
    expect(timers.active, isEmpty);
    expect(checks, 0);
    await preferences.setAutoCloudPluginUpdateCheck(true);
    final timer = timers.at(const Duration(days: 1));
    timer.fire();
    timer.fire();
    expect(checks, 1);
    await preferences.setAutoCloudPluginUpdateCheck(false);
    expect(timer.isActive, isFalse);
    var stopped = false;
    final shutdown = preferences.shutdown().then((_) {
      stopped = true;
    });
    await _drain();
    expect(stopped, isFalse);
    expect(timers.active, isEmpty);
    pending.complete(_cloudPluginRelease());
    await shutdown;
    expect(stopped, isTrue);
    expect(preferences.cloudPluginUpdateRelease, isNull);
    expect(
      DateTime.tryParse(
        settings.get<String>('cloudPluginUpdateLastCheckAt', ''),
      ),
      isNotNull,
    );
    timer.fire();
    await preferences.setAutoCloudPluginUpdateCheck(true);
    await _drain();
    expect(checks, 1);
    expect(timers.active, isEmpty);
  });

  test('cloud plugin candidates notify listeners and remain when automatic checks stop', () async {
    await settings.set('autoLibraryRefresh', false);
    final release = _cloudPluginRelease();
    final pending = Completer<CloudPluginRelease?>();
    final preferences = create(cloudPluginUpdate: () => pending.future);
    var candidateNotifications = 0;
    preferences.addListener(() {
      if (identical(preferences.cloudPluginUpdateRelease, release)) {
        candidateNotifications++;
      }
    });
    await preferences.initialize();
    expect(preferences.cloudPluginUpdateRelease, isNull);
    pending.complete(release);
    await _drain();
    expect(preferences.cloudPluginUpdateRelease, same(release));
    expect(candidateNotifications, greaterThan(0));
    await preferences.setAutoCloudPluginUpdateCheck(false);
    expect(preferences.cloudPluginUpdateRelease, same(release));
    expect(timers.active, isEmpty);
  });

  test('changing cloud plugin source clears the candidate and bypasses the last check interval', () async {
    await settings.set('autoLibraryRefresh', false);
    final oldRelease = _cloudPluginRelease();
    final newRelease = _cloudPluginRelease(
      repository: cloudPluginUpstreamRepository,
    );
    final pending = Completer<CloudPluginRelease?>();
    addTearDown(() {
      if (!pending.isCompleted) pending.complete();
    });
    final requested = <String>[];
    final preferences = create(
      cloudPluginUpdate: () async {
        final repository = settings.get<String>(
          'cloudPluginRepository',
          cloudPluginDefaultRepository,
        );
        requested.add(repository);
        return repository == cloudPluginDefaultRepository
            ? oldRelease
            : await pending.future;
      },
    );
    await preferences.initialize();
    await _drain();
    await settings.set(
      'cloudPluginUpdateLastCheckAt',
      DateTime.now().toUtc().toIso8601String(),
    );
    expect(preferences.cloudPluginUpdateRelease, same(oldRelease));
    await settings.set('cloudPluginRepository', cloudPluginUpstreamRepository);
    expect(preferences.cloudPluginUpdateRelease, isNull);
    expect(requested, [
      cloudPluginDefaultRepository,
      cloudPluginUpstreamRepository,
    ]);
    pending.complete(newRelease);
    await _drain();
    expect(preferences.cloudPluginUpdateRelease, same(newRelease));
  });

  test(
    'changing cloud plugin source waits for old work and rejects its candidate',
    () async {
      await settings.set('autoLibraryRefresh', false);
      final oldRelease = _cloudPluginRelease();
      final newRelease = _cloudPluginRelease(
        repository: cloudPluginUpstreamRepository,
      );
      final oldWork = Completer<CloudPluginRelease?>();
      final newWork = Completer<CloudPluginRelease?>();
      addTearDown(() {
        if (!oldWork.isCompleted) oldWork.complete();
        if (!newWork.isCompleted) newWork.complete();
      });
      final requested = <String>[];
      final preferences = create(
        cloudPluginUpdate: () {
          final repository = settings.get<String>(
            'cloudPluginRepository',
            cloudPluginDefaultRepository,
          );
          requested.add(repository);
          return repository == cloudPluginDefaultRepository
              ? oldWork.future
              : newWork.future;
        },
      );
      var staleCandidatePublished = false;
      preferences.addListener(() {
        if (identical(preferences.cloudPluginUpdateRelease, oldRelease)) {
          staleCandidatePublished = true;
        }
      });
      await preferences.initialize();
      await settings.set(
        'cloudPluginUpdateLastCheckAt',
        DateTime.now().toUtc().toIso8601String(),
      );
      await settings.set(
        'cloudPluginRepository',
        cloudPluginUpstreamRepository,
      );
      expect(requested, [cloudPluginDefaultRepository]);
      oldWork.complete(oldRelease);
      await _drain();
      expect(preferences.cloudPluginUpdateRelease, isNull);
      expect(staleCandidatePublished, isFalse);
      expect(requested, [
        cloudPluginDefaultRepository,
        cloudPluginUpstreamRepository,
      ]);
      newWork.complete(newRelease);
      await _drain();
      expect(preferences.cloudPluginUpdateRelease, same(newRelease));
    },
  );

  test(
    'cloud plugin failures retain the error and last attempt time',
    () async {
      await settings.set('autoLibraryRefresh', false);
      final failure = StateError('Plugin release unavailable');
      final preferences = create(cloudPluginUpdate: () async => throw failure);
      await preferences.initialize();
      await preferences.shutdown();
      expect(preferences.backgroundError, same(failure));
      expect(
        DateTime.tryParse(
          settings.get<String>('cloudPluginUpdateLastCheckAt', ''),
        ),
        isNotNull,
      );
    },
  );

  test(
    'automatic and manual update checks share one in-flight request',
    () async {
      await settings.set('autoCheckUpdates', true);
      final response = Completer<http.Response>();
      var requests = 0;
      final client = MockClient((request) {
        requests++;
        expect(request.url.host, 'api.github.com');
        expect(request.url.path, '/repos/$appRepository/releases/latest');
        return response.future;
      });
      addTearDown(client.close);
      final preferences = create(
        updates: (repository) =>
            UpdateService(repository: repository, client: client),
      );
      await preferences.initialize();
      final first = preferences.checkUpdates();
      final second = preferences.checkUpdates();
      expect(identical(first, second), isTrue);
      expect(preferences.isCheckingUpdate, isTrue);
      response.complete(http.Response(_releaseJson(), 200));
      final release = await first;
      await second;
      expect(requests, 1);
      expect(release?.version, 'v0.2.0');
      expect(identical(preferences.updateRelease, release), isTrue);
      expect(preferences.updateCheckedAt, isNotNull);
      expect(preferences.updateError, isNull);
      expect(preferences.isCheckingUpdate, isFalse);
      expect(tasks.tasks.single.status, TaskStatus.succeeded);
      final timer = timers.at(const Duration(hours: 24));
      await preferences.setAutoUpdateCheck(false);
      expect(timer.isActive, isFalse);
      expect(
        timers.active.any(
          (timer) => timer.interval == const Duration(hours: 24),
        ),
        isFalse,
      );
    },
  );

  test(
    'update failures remain failures in controller state and task history',
    () async {
      await settings.set('autoCheckUpdates', false);
      final client = MockClient((_) async => http.Response('{}', 403));
      addTearDown(client.close);
      final preferences = create(
        updates: (repository) =>
            UpdateService(repository: repository, client: client),
      );
      await preferences.initialize();
      await expectLater(
        preferences.checkUpdates(),
        throwsA(isA<HttpException>()),
      );
      expect(preferences.updateError, isA<HttpException>());
      expect(preferences.updateRelease, isNull);
      expect(preferences.updateCheckedAt, isNull);
      expect(preferences.isCheckingUpdate, isFalse);
      expect(tasks.tasks.single.status, TaskStatus.failed);
      expect(tasks.tasks.single.error, isA<HttpException>());
    },
  );

  test(
    'an automatic update failure is surfaced without an unhandled future',
    () async {
      await settings.set('autoCheckUpdates', true);
      final client = MockClient((_) async => http.Response('{}', 503));
      addTearDown(client.close);
      final preferences = create(
        updates: (repository) =>
            UpdateService(repository: repository, client: client),
      );
      await preferences.initialize();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(preferences.updateError, isA<HttpException>());
      expect(preferences.backgroundError, isA<HttpException>());
      expect(tasks.tasks.single.status, TaskStatus.failed);
    },
  );

  test(
    'key subscriptions only update after opt-in and stop when disabled',
    () async {
      var updates = 0;
      final preferences = create(
        keyCacheUpdate: () async {
          updates++;
        },
      );
      await preferences.initialize();
      await _drain();
      expect(updates, 0);
      expect(preferences.autoKeyCacheUpdate, isFalse);
      expect(
        timers.active.any(
          (timer) => timer.interval == const Duration(hours: 1),
        ),
        isFalse,
      );
      await preferences.setAutoKeyCacheUpdate(true);
      await _drain();
      expect(updates, 1);
      final timer = timers.at(const Duration(hours: 1));
      timer.fire();
      await _drain();
      expect(updates, 2);
      await preferences.setAutoKeyCacheUpdate(false);
      expect(timer.isActive, isFalse);
      timer.fire();
      await _drain();
      expect(updates, 2);
      expect(settings.get<bool>('autoUpdateKeyCache', true), isFalse);
    },
  );

  test(
    'startup registration is read separately and written only on a toggle',
    () async {
      final commands = <List<String>>[];
      var enabled = false;
      const executable = r'C:\Fixture\FlSteamLua.exe';
      final startup = StartupRegistration(
        executable: executable,
        runner: (command, args) async {
          expect(command, 'reg.exe');
          commands.add(List.of(args));
          switch (args.first) {
            case 'query':
              return ProcessResult(
                1,
                enabled ? 0 : 1,
                enabled ? 'FlSteamLua    REG_SZ    "$executable"' : '',
                '',
              );
            case 'add':
              enabled = true;
              return ProcessResult(1, 0, '', '');
            case 'delete':
              enabled = false;
              return ProcessResult(1, 0, '', '');
            default:
              throw StateError('Unexpected registry command');
          }
        },
      );
      final preferences = create(startup: startup, supportsStartup: true);
      await preferences.initialize();
      expect(preferences.startupEnabled, isFalse);
      expect(commands.map((args) => args.first), ['query']);
      await preferences.setStartupEnabled(true);
      expect(preferences.startupEnabled, isTrue);
      final registration = commands.singleWhere((args) => args.first == 'add');
      expect(registration[registration.indexOf('/d') + 1], '"$executable"');
      await preferences.setStartupEnabled(false);
      expect(preferences.startupEnabled, isFalse);
      expect(commands.where((args) => args.first == 'delete'), hasLength(1));
      expect(
        tasks.tasks.map((task) => task.status),
        everyElement(TaskStatus.succeeded),
      );
    },
  );

  test('offline preference edits only the recent fixture account without historical backups', () async {
    final steam = await Directory(p.join(directory.path, 'steam')).create();
    await settings.set('steamPath', steam.path);
    final file = File(p.join(steam.path, 'config', 'loginusers.vdf'));
    await file.parent.create(recursive: true);
    final original = Kv1.stringify({
      'users': {
        '111': {
          'AccountName': 'older-account',
          'MostRecent': '0',
          'WantsOfflineMode': '0',
          'SkipOfflineModeWarning': '0',
        },
        '222': {
          'AccountName': 'recent-account',
          'MostRecent': '1',
          'WantsOfflineMode': '0',
          'SkipOfflineModeWarning': '0',
          'RememberPassword': '1',
        },
      },
    });
    await file.writeAsString(original);
    final preferences = create();
    await preferences.initialize();
    expect(preferences.offlineEnabled, isFalse);
    await preferences.setOfflineMode(true);
    expect(preferences.offlineEnabled, isTrue);
    expect(settings.get<bool>('offlineMode', false), isTrue);
    final users = Kv1.parse(await file.readAsString())['users'] as Map;
    final older = users['111'] as Map;
    final recent = users['222'] as Map;
    expect(older['WantsOfflineMode'], '0');
    expect(older['SkipOfflineModeWarning'], '0');
    expect(recent['WantsOfflineMode'], '1');
    expect(recent['SkipOfflineModeWarning'], '1');
    expect(recent['RememberPassword'], '1');
    expect(await paths.directory('backups/library').exists(), isFalse);
    await preferences.refreshPlatformState();
    expect(preferences.offlineEnabled, isTrue);
    expect(preferences.platformError, isNull);
    expect(tasks.tasks.single.status, TaskStatus.succeeded);
  });

  test('startup target changes immediately and registry failure keeps a later choice', () async {
    final gate = Completer<void>();
    final entered = Completer<void>();
    final preferences = create(
      supportsStartup: true,
      startup: StartupRegistration(
        runner: (_, args) async {
          if (args.first == 'add') {
            entered.complete();
            await gate.future;
            return ProcessResult(1, 5, '', 'Registry access denied');
          }
          return ProcessResult(1, 1, '', '');
        },
      ),
    );
    await preferences.initialize();
    final failed = expectLater(
      preferences.setStartupEnabled(true),
      throwsA(isA<ProcessException>()),
    );
    expect(preferences.startupSetting.value, isTrue);
    expect(preferences.startupEnabled, isFalse);
    await entered.future;
    final latest = preferences.setStartupEnabled(false);
    expect(preferences.startupSetting.value, isFalse);
    await preferences.setAutoRefresh(false);
    expect(preferences.autoRefresh, isFalse);
    expect(gate.isCompleted, isFalse);
    gate.complete();
    await failed;
    await latest;
    expect(preferences.startupEnabled, isFalse);
    expect(preferences.startupSetting.isPending, isFalse);
  });

  test('offline calls from every entry point share one queued target and confirmation', () async {
    final steam = await Directory(p.join(directory.path, 'steam-offline'))
        .create();
    await settings.set('steamPath', steam.path);
    final file = File(p.join(steam.path, 'config', 'loginusers.vdf'));
    await file.parent.create(recursive: true);
    await file.writeAsString(
      Kv1.stringify({
        'users': {
          '222': {'MostRecent': '1', 'WantsOfflineMode': '0'},
        },
      }),
    );
    final preferences = create();
    await preferences.initialize();
    expect(preferences.offlineSetting, same(library.offlineSetting));
    final gate = Completer<void>();
    final held = ResourceCoordinator.shared.run([
      ResourceAccess.write(ResourceScope.file(file.path)),
    ], () => gate.future);
    final first = preferences.setOfflineMode(true);
    expect(library.offlineSetting.value, isTrue);
    expect(preferences.offlineEnabled, isFalse);
    expect(library.offlineSetting.phase, OperationPhase.waiting);
    final later = library.setOfflineMode(false);
    expect(preferences.offlineSetting.value, isFalse);
    expect(
      (Kv1.parse(await file.readAsString())['users']
          as Map)['222']['WantsOfflineMode'],
      '0',
    );
    gate.complete();
    await Future.wait([held, first, later]);
    expect(library.offlineSetting.confirmed, isFalse);
    expect(library.offlineSetting.isPending, isFalse);
    expect(settings.get<bool>('offlineMode', true), isFalse);
  });
}
