import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/app/dashboard_page.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/game_launch_mode.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/library/game_versions.dart';
import 'package:fl_steam_lua/features/network/cover_cache.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../helpers/prism_test_app.dart';

class _Library extends LibraryService {
  _Library(AppPaths paths, SettingsStore settings)
    : super(paths: paths, settings: settings);
  List<GameEntry> entries = [];
  final List<int> launched = [];
  final List<int> stopped = [];
  bool steamRunning = false;
  int steamReads = 0;
  int steamStarts = 0;
  int steamStops = 0;

  @override
  List<GameEntry> get games => entries;
  @override
  String? get steamPath => 'C:/FixtureSteam';
  @override
  Future<void> launch(
    int appId, {
    List<String> launchArguments = const [],
    GameLaunchMode? mode,
    int? steamLaunchOption,
    GameLaunch? gameLaunchOption,
    TaskContext? task,
  }) async => launched.add(appId);
  @override
  Future<void> stop(int appId) async => stopped.add(appId);

  @override
  Future<bool> isSteamRunning() async {
    steamReads++;
    return steamRunning;
  }

  @override
  Future<void> startSteam() async {
    steamStarts++;
    steamRunning = true;
  }

  @override
  Future<void> stopSteam() async {
    steamStops++;
    steamRunning = false;
  }
}

class _Cloud extends CloudService {
  _Cloud(AppPaths paths, SettingsStore settings)
    : super(
        paths: paths,
        settings: settings,
        configDirectory: paths.file('cloud-fixture'),
        processReader: () async => [],
      ) {
    _setEnabled(false);
  }

  final List<String> operations = [];
  TaskContext? enableTask;
  var statusReads = 0;
  Future<void>? statusGate;
  VoidCallback? onStatusRead;

  @override
  String get kernelRoot => paths.file('Steam');

  void _setEnabled(bool enabled) {
    status = CloudStatus(
      enabled: enabled,
      syncPath: paths.file('saves'),
      provider: 'folder',
      configured: true,
      pluginInstalled: true,
    );
  }

  @override
  Future<void> refreshStatus() async {
    statusReads++;
    onStatusRead?.call();
    await statusGate;
    notifyListeners();
  }

  @override
  Future<CloudPluginStatus> inspectPlugin() async => CloudPluginStatus(
    installed: status.pluginInstalled,
    enabled: status.enabled,
    path: '$kernelRoot/cloud_redirect.dll',
  );

  @override
  Future<void> enableRedirect({TaskContext? context}) async {
    expect(busy, isTrue, reason: 'Cloud changes must use runMutation');
    enableTask = context;
    operations.add('enable');
    _setEnabled(true);
    notifyListeners();
  }

  @override
  Future<void> disableRedirect() async {
    expect(busy, isTrue, reason: 'Cloud changes must use runMutation');
    operations.add('disable');
    _setEnabled(false);
    notifyListeners();
  }
}

class _Kernel extends KernelService {
  _Kernel(AppPaths paths, SettingsStore settings)
    : super(paths: paths, settings: settings);

  var localReads = 0;

  @override
  Future<void> loadLocal() {
    localReads++;
    return super.loadLocal();
  }
}

class _Services extends AppServices {
  _Services(super.paths)
    : fixtureLibrary = _Library(paths, SettingsStore(paths)),
      fixtureKernel = _Kernel(paths, SettingsStore(paths)),
      fixtureCloud = _Cloud(paths, SettingsStore(paths));
  final _Library fixtureLibrary;
  final _Kernel fixtureKernel;
  final _Cloud fixtureCloud;
  @override
  LibraryService get library => fixtureLibrary;
  @override
  KernelService get kernel => fixtureKernel;
  @override
  CloudService get cloud => fixtureCloud;
  @override
  void dispose() {
    final fixtureSettings = fixtureLibrary.settings;
    final fixtureKernelSettings = fixtureKernel.settings;
    final fixtureCloudSettings = fixtureCloud.settings;
    super.library.dispose();
    super.kernel.dispose();
    super.cloud.dispose();
    super.dispose();
    fixtureSettings.dispose();
    fixtureKernelSettings.dispose();
    fixtureCloudSettings.dispose();
  }
}

void main() {
  late Directory temp;
  late _Services services;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('fl-dashboard-');
    services = _Services(AppPaths(temp.path));
  });

  tearDown(() async {
    await services.shutdown();
    services.dispose();
    CoverCache.clearMemoryForTest();
    await temp.delete(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester, {
    double width = 1280,
    double height = 1100,
    double textScale = 1,
    void Function(int)? onLibraryTab,
    void Function(String)? onOpenFeature,
    VoidCallback? onShowTasks,
    VoidCallback? onSettings,
    bool initializeComponents = true,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      if (services.fixtureLibrary.entries.isNotEmpty) {
        const coverUrl = 'https://fixtures.example.test/dashboard-cover.png';
        final client = MockClient((request) async {
          expect(request.url.toString(), coverUrl);
          return http.Response.bytes(
            base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAAXNSR0'
              'IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAAN'
              'SURBVBhXY/jPwPAfAAUAAf+mXJtdAAAAAElFTkSuQmCC',
            ),
            200,
          );
        });
        try {
          await CoverCache(services.settings, client: client).fileFor(coverUrl);
        } finally {
          client.close();
        }
        services.fixtureLibrary.entries = services.fixtureLibrary.entries
            .map((game) => game.copyWith(coverUrl: coverUrl))
            .toList();
      }
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: TestPage(
            child: DashboardPage(
              services: services,
              onNavigate: (_) {},
              detailBuilder: (game) => Text('Details ${game.appId}'),
              onSettings: onSettings ?? () {},
              onLibraryTab: onLibraryTab,
              onOpenFeature: onOpenFeature,
              onShowTasks: onShowTasks,
            ),
          ),
        ),
      );
      if (initializeComponents) await services.initializeInstalledComponents();
      // Finish the real cached-image reads before a test can tear down its files.
      await Future.wait(
        tester
            .widgetList<FutureBuilder<CachedCover?>>(
              find.byWidgetPredicate(
                (widget) => widget is FutureBuilder<CachedCover?>,
              ),
            )
            .map((widget) => widget.future!),
      );
    });
    await tester.pump();
  }

  void expectContained(Rect child, Rect parent) {
    expect(child.left, greaterThanOrEqualTo(parent.left - .1));
    expect(child.top, greaterThanOrEqualTo(parent.top - .1));
    expect(child.right, lessThanOrEqualTo(parent.right + .1));
    expect(child.bottom, lessThanOrEqualTo(parent.bottom + .1));
  }

  Future<void> expectToolsVisible(WidgetTester tester) async {
    final tools = find.byKey(const ValueKey('dashboard-tools'));
    await tester.ensureVisible(tools);
    final bounds = tester.getRect(tools);
    for (final key in [
      'dashboard-trainers',
      'dashboard-onlinefix',
      'dashboard-achievements',
      'dashboard-tool-settings',
    ]) {
      final button = find.byKey(ValueKey(key));
      expect(button.hitTestable(), findsOneWidget);
      expectContained(tester.getRect(button), bounds);
    }
  }

  Future<void> activateSteamButton(
    WidgetTester tester,
    Finder card,
    String label,
  ) async {
    final button = find.descendant(
      of: card,
      matching: find.widgetWithText(ui.TonalButton, label),
    );
    expect(button.hitTestable(), findsOneWidget);
    expect(tester.getCenter(button).dy, closeTo(tester.getCenter(card).dy, .1));
    expect(
      tester.getCenter(find.byKey(const ValueKey('dashboard-settings'))).dy,
      closeTo(tester.getCenter(card).dy, .1),
    );
    final action =
        tester.widget<ui.TonalButton>(button).onPressed!
            as Future<void> Function();
    // Await the actual callback, including its post-operation status refresh.
    await tester.runAsync(action);
    await tester.pump();
  }

  testWidgets('component status updates without dashboard rereading it', (
    tester,
  ) async {
    final texts = localizationsFor('en');
    final kernel = find.byKey(const ValueKey('dashboard-kernel'));
    final cloudSwitch = find.descendant(
      of: find.byKey(const ValueKey('dashboard-cloud')),
      matching: find.byType(ui.Switch),
    );
    await mount(tester, initializeComponents: false);
    expect(
      find.descendant(of: kernel, matching: find.text(texts.detectingKernel)),
      findsOneWidget,
    );
    expect(services.fixtureKernel.localReads, 0);
    expect(services.fixtureCloud.statusReads, 0);
    expect(tester.widget<ui.Switch>(cloudSwitch).onChanged, isNull);

    late Completer<void> cloudGate;
    late Future<void> initialization;
    try {
      await tester.runAsync(() async {
        final cloudStarted = Completer<void>();
        cloudGate = Completer<void>();
        services.fixtureCloud
          ..statusGate = cloudGate.future
          ..onStatusRead = cloudStarted.complete;
        initialization = services.initializeInstalledComponents();
        await cloudStarted.future.timeout(const Duration(seconds: 5));
      });
      await tester.pump();
      expect(services.kernelStatusLoaded, isTrue);
      expect(services.cloudStatusLoaded, isFalse);
      expect(
        find.descendant(of: kernel, matching: find.text(texts.notInstalled)),
        findsOneWidget,
      );
      expect(tester.widget<ui.Switch>(cloudSwitch).onChanged, isNull);

      await tester.runAsync(() async {
        cloudGate.complete();
        await initialization.timeout(const Duration(seconds: 5));
      });
      await tester.pump();
      expect(services.cloudStatusLoaded, isTrue);
      expect(tester.widget<ui.Switch>(cloudSwitch).onChanged, isNotNull);
      expect(services.fixtureKernel.localReads, 1);
      expect(services.fixtureCloud.statusReads, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await mount(tester, initializeComponents: false);
      expect(services.fixtureKernel.localReads, 1);
      expect(services.fixtureCloud.statusReads, 1);
      expect(tester.widget<ui.Switch>(cloudSwitch).onChanged, isNotNull);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.runAsync(() async {
        if (!cloudGate.isCompleted) cloudGate.complete();
        await initialization.timeout(const Duration(seconds: 5));
      });
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('kernel read failure survives consumed startup feedback', (
    tester,
  ) async {
    await mount(tester, initializeComponents: false);
    await tester.runAsync(() async {
      await File(services.paths.file('kernel-packages'))
          .writeAsString('A file blocks the kernel package directory');
      await services.initializeInstalledComponents();
    });
    await tester.pump();
    final failure = find.descendant(
      of: find.byKey(const ValueKey('dashboard-kernel')),
      matching: find.text(localizationsFor('en').couldNotReadKernel),
    );
    expect(failure, findsOneWidget);
    expect(services.kernelStatusError, isNotNull);
    expect(
      services.startupErrors.where((error) => error.startsWith('Kernel:')),
      hasLength(1),
    );
    expect(services.cloudStatusLoaded, isTrue);

    services.startupErrors.clear();
    await tester.pumpWidget(const SizedBox.shrink());
    await mount(tester, initializeComponents: false);
    expect(failure, findsOneWidget);
    expect(services.fixtureKernel.localReads, 1);
    expect(services.fixtureCloud.statusReads, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('library tabs and Steam controls keep their actions', (
    tester,
  ) async {
    services.fixtureLibrary.entries = const [
      GameEntry(appId: 1, name: 'Lua only', luaPath: '1.lua'),
      GameEntry(appId: 2, name: 'Installed', isInstalled: true),
    ];
    final selected = <int>[];
    var settingsOpened = 0;
    await mount(
      tester,
      onLibraryTab: selected.add,
      onSettings: () => settingsOpened++,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('dashboard-library-overview')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('dashboard-lua-library')));
    await tester.tap(find.byKey(const ValueKey('dashboard-steam-library')));
    expect(selected, [0, 1]);
    expect(find.byType(flapp.DashboardCard), findsNWidgets(9));
    expect(find.text(localizationsFor('en').manifestMonitoring), findsNothing);
    final steamLauncher = find.byKey(
      const ValueKey('dashboard-steam-launcher'),
    );
    expect(steamLauncher, findsOneWidget);
    await activateSteamButton(tester, steamLauncher, 'Start Steam');
    expect(services.fixtureLibrary.steamStarts, 1);
    expect(services.fixtureLibrary.steamRunning, isTrue);
    await activateSteamButton(
      tester,
      steamLauncher,
      localizationsFor('en').stopSteam,
    );
    expect(services.fixtureLibrary.steamStops, 1);
    expect(services.fixtureLibrary.steamRunning, isFalse);
    await tester.tap(find.byKey(const ValueKey('dashboard-settings')));
    expect(settingsOpened, 1);
    expect(find.text('Your games. Your progress.'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Steam card follows shared background monitoring without a second timer',
    (tester) async {
      await mount(tester);
      services.steamStatus.start();
      await services.steamStatus.refresh();
      await tester.pump();
      final launcher = find.byKey(const ValueKey('dashboard-steam-launcher'));
      Finder action(String label) => find.descendant(
        of: launcher,
        matching: find.widgetWithText(ui.TonalButton, label),
      );
      final texts = localizationsFor('en');
      try {
        expect(action(texts.startSteam), findsOneWidget);
        services.steamStatus.setForeground(false);
        final before = services.fixtureLibrary.steamReads;
        services.fixtureLibrary.steamRunning = true;
        await tester.pump(const Duration(seconds: 29));
        expect(services.fixtureLibrary.steamReads, before);
        expect(action(texts.startSteam), findsOneWidget);

        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(services.fixtureLibrary.steamReads, before + 1);
        expect(action(texts.stopSteam), findsOneWidget);

        services.fixtureLibrary.steamRunning = false;
        services.steamStatus.setForeground(true);
        await tester.pump();
        await tester.pump();
        expect(services.fixtureLibrary.steamReads, before + 2);
        expect(action(texts.startSteam), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        expect(services.fixtureLibrary.steamReads, before + 3);
        expect(services.fixtureLibrary.steamStarts, 0);
        expect(services.fixtureLibrary.steamStops, 0);
        expect(tester.takeException(), isNull);
      } finally {
        services.steamStatus.stop();
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  testWidgets('content and game tools use their real feature destinations', (
    tester,
  ) async {
    final opened = <String>[];
    var tasksOpened = 0;
    await mount(
      tester,
      onOpenFeature: opened.add,
      onShowTasks: () => tasksOpened++,
    );
    for (final key in [
      'dashboard-content-sources',
      'dashboard-trainers',
      'dashboard-onlinefix',
      'dashboard-achievements',
      'dashboard-tool-settings',
      'dashboard-cloud',
    ]) {
      final target = find.byKey(ValueKey(key));
      await tester.ensureVisible(target);
      await tester.tap(target);
    }
    final tasks = find.byKey(const ValueKey('dashboard-tasks'));
    await tester.ensureVisible(tasks);
    await tester.tap(tasks);
    expect(opened, [
      'content_sources',
      'trainers',
      'onlinefix',
      'achievements',
      'settings',
      'cloud',
    ]);
    expect(tasksOpened, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('game start and stop use the correct game identity', (
    tester,
  ) async {
    services.fixtureLibrary.entries = [
      const GameEntry(
        appId: 10,
        name: 'Running fixture',
        isInstalled: true,
        isRunning: true,
      ),
      GameEntry(
        appId: 20,
        name: 'Recent fixture',
        isInstalled: true,
        lastPlayed: DateTime(2026, 4),
      ),
      for (final id in [30, 40, 50])
        GameEntry(
          appId: id,
          name: 'Older fixture $id',
          isInstalled: true,
          lastPlayed: DateTime(2026, 6 - id ~/ 10),
        ),
    ];
    await mount(tester);
    expect(
      find.byKey(const ValueKey('dashboard-recent-game-10')),
      findsNothing,
    );
    for (final id in [20, 30, 40]) {
      expect(find.byKey(ValueKey('dashboard-recent-game-$id')), findsOneWidget);
    }
    expect(
      find.byKey(const ValueKey('dashboard-recent-game-50')),
      findsNothing,
    );
    for (final entry in [
      (id: 10, key: 'dashboard-game-10'),
      (id: 20, key: 'dashboard-recent-game-20'),
    ]) {
      final button = find.byKey(ValueKey(entry.key));
      await tester.ensureVisible(button);
      // Tasks created by this callback are awaited by real asynchronous teardown.
      await tester.runAsync(() => tester.tap(button));
      await tester.pump();
      expect(services.tasks.runningCount, 0);
    }
    expect(services.fixtureLibrary.stopped, [10]);
    expect(services.fixtureLibrary.launched, [20]);
    expect(
      services.tasks.tasks.map((task) => task.appId),
      containsAll([10, 20]),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('cloud switch confirms, stops Steam and changes redirection', (
    tester,
  ) async {
    Future<void> settle() async {
      await tester.pumpAndSettle(
        const Duration(milliseconds: 50),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 8),
      );
    }

    Future<void> tapInRealAsync(Finder target) async {
      await tester.runAsync(() => tester.tap(target));
    }

    services.fixtureLibrary.steamRunning = true;
    final cloud = services.fixtureCloud;
    final texts = localizationsFor('en');
    await mount(tester);
    await settle();
    final toggle = find.descendant(
      of: find.byKey(const ValueKey('dashboard-cloud')),
      matching: find.byType(ui.Switch),
    );
    expect(tester.widget<ui.Switch>(toggle).value, isFalse);
    // Start and resume the callback in the real zone, so TaskCenter's idle
    // completion can also be awaited by the real asynchronous tearDown.
    await tapInRealAsync(toggle);
    await settle();
    expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
    expect(find.text(texts.cloudStopAndContinue), findsOneWidget);
    expect(cloud.operations, isEmpty);
    await tapInRealAsync(find.text(texts.cancel));
    await settle();
    expect(cloud.operations, isEmpty);
    expect(services.fixtureLibrary.steamStops, 0);
    expect(services.tasks.tasks, isEmpty);

    await tapInRealAsync(toggle);
    await settle();
    await tapInRealAsync(find.byKey(const ValueKey('cloud-confirm-operation')));
    await settle();
    expect(services.fixtureLibrary.steamStops, 1);
    expect(cloud.operations, ['enable']);
    expect(cloud.enableTask, isNotNull);
    expect(cloud.enableTask!.task.status, TaskStatus.succeeded);
    expect(cloud.busy, isFalse);
    expect(tester.widget<ui.Switch>(toggle).value, isTrue);

    await tapInRealAsync(toggle);
    await settle();
    expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
    expect(cloud.operations, ['enable']);
    await tapInRealAsync(find.byKey(const ValueKey('cloud-confirm-operation')));
    await settle();
    expect(cloud.operations, ['enable', 'disable']);
    expect(services.fixtureLibrary.steamStops, 1);
    expect(tester.widget<ui.Switch>(toggle).value, isFalse);
    expect(
      services.tasks.tasks.map((task) => task.status),
      everyElement(TaskStatus.succeeded),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a running task exposes progress and requests cancellation', (
    tester,
  ) async {
    final finish = Completer<void>();
    late Future<void> operation;
    await tester.runAsync(() async {
      operation = services.tasks.run('Fixture import', (task) async {
        task.report('Importing 1/4', .25);
        await finish.future;
        task.checkCancelled();
      });
      // Observe the cancellation exception without hiding it from TaskCenter.
      operation = operation.catchError((Object error) {
        if (error is! TaskCancelled) throw error;
      });
    });
    try {
      var tasksOpened = 0;
      await mount(tester, onShowTasks: () => tasksOpened++);
      final cancel = find.text('Cancel task');
      await tester.ensureVisible(cancel);
      expect(
        tester
            .widget<flapp.WavyProgressIndicator>(
              find.byKey(const ValueKey('dashboard-task-progress')),
            )
            .value,
        .25,
      );
      await tester.tap(cancel);
      await tester.pump();
      expect(services.tasks.tasks.single.cancellationRequested, isTrue);
      expect(find.text('Cancelling'), findsOneWidget);
      expect(tasksOpened, 0);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.runAsync(() async {
        finish.complete();
        await operation;
      });
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('desktop dashboard keeps groups separate and tools on screen', (
    tester,
  ) async {
    await mount(tester, height: 800);
    await tester.pumpAndSettle();
    final overview = [
      'dashboard-status',
      'dashboard-library-overview',
      'dashboard-content-sources',
    ].map((key) => tester.getRect(find.byKey(ValueKey(key)))).toList();
    for (final key in [
      'dashboard-steam-launcher',
      'dashboard-kernel',
      'dashboard-cloud',
    ]) {
      final controls = tester.getRect(find.byKey(ValueKey(key)));
      for (final bounds in overview) {
        expect(controls.top, greaterThanOrEqualTo(bounds.bottom + 8));
      }
    }
    final titleBottom = tester.getBottomLeft(find.text('Dashboard')).dy;
    for (final bounds in overview) {
      expect(bounds.top, greaterThan(titleBottom));
    }
    final tools = find.byKey(const ValueKey('dashboard-tools'));
    final recentBounds = tester.getRect(
      find.byKey(const ValueKey('dashboard-recent')),
    );
    final taskBounds = tester.getRect(
      find.byKey(const ValueKey('dashboard-tasks')),
    );
    final toolBounds = tester.getRect(tools);
    expect(recentBounds.right, lessThan(taskBounds.left));
    expect(taskBounds.bottom, lessThan(toolBounds.top));
    expect(toolBounds.left, closeTo(taskBounds.left, .1));
    expect(tester.getRect(tools).bottom, lessThanOrEqualTo(800));
    expect(tools.hitTestable(), findsOneWidget);
    await expectToolsVisible(tester);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final width in [520.0, 900.0]) {
    testWidgets('dashboard at $width fits larger text and every tool', (
      tester,
    ) async {
      services.fixtureLibrary.entries = [
        const GameEntry(
          appId: 10,
          name: 'A running game with a long title that needs to wrap safely',
          isInstalled: true,
          isRunning: true,
        ),
        GameEntry(
          appId: 20,
          name: 'A recently played game with another long display name',
          isInstalled: true,
          lastPlayed: DateTime(2026),
        ),
      ];
      await mount(tester, width: width, height: 800, textScale: 1.5);
      await tester.pumpAndSettle();
      expect(find.text('Dashboard'), findsOneWidget);
      await expectToolsVisible(tester);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('panel visibility and group layout survive a restart', (
    tester,
  ) async {
    Future<void> toggleLibrary() async {
      await tester.runAsync(() async {
        final saved = Completer<void>();
        services.settings.addListener(saved.complete);
        try {
          await tester.tap(
            find.byKey(const ValueKey('dashboard-panel-toggle-library')),
          );
          await saved.future.timeout(const Duration(seconds: 3));
        } finally {
          services.settings.removeListener(saved.complete);
        }
      });
    }

    Future<void> restartDashboard() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await services.shutdown();
        services.dispose();
        services = _Services(AppPaths(temp.path));
        await services.settings.load();
      });
      await mount(tester);
      await tester.pumpAndSettle();
    }

    await mount(tester);
    final status = find.byKey(const ValueKey('dashboard-status'));
    final sources = find.byKey(const ValueKey('dashboard-content-sources'));
    final widthBefore =
        tester.getSize(status).width + tester.getSize(sources).width;
    final settings = find.byTooltip('Customize dashboard');
    expect(settings, findsOneWidget);
    await tester.tap(settings);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('dashboard-panel-toggle-status')),
      findsOneWidget,
    );
    expect(find.byTooltip('Done'), findsOneWidget);

    await toggleLibrary();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('Done'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('dashboard-library-overview')),
      findsNothing,
    );
    final widthAfter =
        tester.getSize(status).width + tester.getSize(sources).width;
    expect(widthAfter, greaterThan(widthBefore));
    expect(
      tester.getRect(status).top,
      closeTo(tester.getRect(sources).top, .1),
    );
    await restartDashboard();
    expect(
      find.byKey(const ValueKey('dashboard-library-overview')),
      findsNothing,
    );
    await tester.tap(find.byTooltip('Customize dashboard'));
    await tester.pumpAndSettle();
    await toggleLibrary();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('Done'));
    await tester.pumpAndSettle();
    await restartDashboard();
    expect(
      find.byKey(const ValueKey('dashboard-library-overview')),
      findsOneWidget,
    );
    expect(
      tester.getSize(status).width + tester.getSize(sources).width,
      closeTo(widthBefore, .1),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
