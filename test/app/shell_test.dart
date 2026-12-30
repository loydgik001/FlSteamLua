import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/update_release_sheet.dart'
    as appui;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/app/dashboard_page.dart';
import 'package:fl_steam_lua/app/library_page.dart';
import 'package:fl_steam_lua/app/settings_page.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/release_repository.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:fl_steam_lua/features/content_sources/content_import_dialog.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_registry.dart';
import 'package:fl_steam_lua/features/family_sharing/family_sharing_page.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/logs/logs_page.dart';
import 'package:fl_steam_lua/features/patching/game_patch_navigation_page.dart';
import 'package:fl_steam_lua/features/store/store_service.dart';
import 'package:fl_steam_lua/features/tools/tool_pages.dart';
import 'package:fl_steam_lua/features/tools/tools_page.dart';
import 'package:fl_steam_lua/main.dart';
import 'package:fl_steam_lua/platform/desktop/update_service.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _ActivationStore extends StoreService {
  final requested = <int>[];
  int? failingAppId;

  @override
  Future<StoreGameDetails> details(int appId, {Future<void>? cancelled}) async {
    requested.add(appId);
    if (appId == failingAppId) {
      throw const StoreException('Steam request timed out');
    }
    return StoreGameDetails(
      appId: appId,
      name: 'Fixture $appId',
      headerImage: '',
      type: appId == 404 ? 'dlc' : 'game',
      parentGame: appId == 404
          ? const StoreGame(appId: 101, name: 'Fixture 101', headerImage: '')
          : null,
    );
  }
}

class _FixtureSources extends ContentSourceRegistry {
  _FixtureSources({
    required super.manifests,
    required super.keyCache,
    required super.settings,
  });

  @override
  Future<void> initialize() async {}
}

class _ShellCloud extends CloudService {
  _ShellCloud({
    required super.paths,
    required super.settings,
    required super.kernelRoot,
    super.capabilityProbe,
    super.processReader,
  }) : _ioZone = Zone.current,
       super(configDirectory: paths.file('cloud-fixture'));

  final Zone _ioZone;
  var statusReads = 0;

  @override
  Future<void> refreshStatus() {
    statusReads++;
    return _ioZone.run(super.refreshStatus);
  }
}

class _ShellServices extends AppServices {
  _ShellServices(super.paths) {
    super.cloud.dispose();
  }

  @override
  CloudService get cloud => _cloud;
  late final _cloud = _ShellCloud(
    paths: paths,
    settings: settings,
    kernelRoot: () => kernel.installRoot,
  );
}

class _ColdStartServices extends AppServices {
  _ColdStartServices(super.paths)
    : super(
        libraryProcessRunner: (_, _) async => ProcessResult(0, 0, '', ''),
        libraryProcessSnapshotReader: () async => [],
      ) {
    super.cloud.dispose();
    super.contentSources.dispose();
  }

  @override
  _ShellCloud get cloud => _cloud;
  @override
  ContentSourceRegistry get contentSources => _sources;

  late final _sources = _FixtureSources(
    manifests: manifests,
    keyCache: keyCache,
    settings: settings,
  );

  late final _cloud = _ShellCloud(
    paths: paths,
    settings: settings,
    kernelRoot: () => kernel.installRoot,
    capabilityProbe: (_) async => const CloudPluginCapabilities(),
    processReader: () async => [],
  );
}

class _ConfigurationKeyCache extends KeyCacheService {
  _ConfigurationKeyCache({required super.paths, required super.settings})
    : _ioZone = Zone.current,
      super(
        assetLoader: (asset) => File(asset).readAsString(encoding: utf8),
        protect: (value) => base64Encode(utf8.encode(value)),
        unprotect: (value) => utf8.decode(base64Decode(value)),
      );

  final Zone _ioZone;
  final removal = Completer<void>();

  @override
  Future<void> removeIncompatibleConfiguration() => _ioZone.run(() async {
    try {
      await super.removeIncompatibleConfiguration();
      removal.complete();
    } catch (error, stack) {
      removal.completeError(error, stack);
      rethrow;
    }
  });
}

class _ConfigurationServices extends _ShellServices {
  _ConfigurationServices(super.paths) {
    super.keyCache.dispose();
  }

  @override
  _ConfigurationKeyCache get keyCache => _keyCache;
  late final _keyCache = _ConfigurationKeyCache(
    paths: paths,
    settings: settings,
  );
}

class _ActivationServices extends _ShellServices {
  _ActivationServices(super.paths);
  final _store = _ActivationStore();
  @override
  _ActivationStore get store => _store;

  @override
  ContentSourceRegistry get contentSources => _sources;
  late final _sources = _FixtureSources(
    manifests: manifests,
    keyCache: keyCache,
    settings: settings,
  );

  @override
  void dispose() {
    super.store.dispose();
    super.contentSources.dispose();
    super.dispose();
  }
}

Finder _tooltip(String message) => find.byWidgetPredicate(
  (widget) => widget is Tooltip && widget.message == message,
);

Future<Completer<void>> _realCompleter(WidgetTester tester) async {
  late Completer<void> completer;
  await tester.runAsync(() async {
    completer = Completer<void>();
  });
  return completer;
}

Future<void> _completeInRealAsync(
  WidgetTester tester,
  Completer<void> completer, {
  Object? error,
}) async {
  await tester.runAsync(() async {
    if (!completer.isCompleted) {
      if (error case final value?) {
        completer.completeError(value);
      } else {
        completer.complete();
      }
    }
    await Future<void>.delayed(Duration.zero);
  });
}

void main() {
  late Directory root;
  late AppServices services;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fl-shell-');
    services = _ShellServices(AppPaths(root.path));
    await services.settings.set('quickStartDismissed', true);
    await services.settings.set('coverCdn', 'direct');
  });
  tearDown(() async {
    await services.shutdown();
    services.dispose();
    await root.delete(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester, {
    double width = 1280,
    double devicePixelRatio = 1,
  }) async {
    tester.view.physicalSize = Size(
      width * devicePixelRatio,
      820 * devicePixelRatio,
    );
    tester.view.devicePixelRatio = devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(services)],
        child: const FlSteamLuaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapSidebar(WidgetTester tester, String label) async {
    if (label == '家庭共享') {
      // Complete the real configuration read before the page's fake-time frame.
      await tester.runAsync(() => services.kernel.familySharing.load());
    }
    final target = find
        .descendant(
          of: find.byType(NavigationSidebar),
          matching: _tooltip(label),
        )
        .hitTestable();
    expect(target, findsOneWidget);
    await tester.tap(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
  }

  testWidgets('desktop slide setting animates the selected home page entry', (
    tester,
  ) async {
    await tester.runAsync(() => services.settings.set('tabAnimation', 'slide'));
    await mount(tester);
    final viewport = tester.getRect(find.byType(PageView).first);
    await tester.tap(
      find
          .descendant(
            of: find.byType(NavigationSidebar),
            matching: _tooltip('库'),
          )
          .hitTestable(),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    final entryLeft = tester.getTopLeft(find.byType(LibraryPage)).dx;
    expect(entryLeft - viewport.left, inExclusiveRange(0, 18));
    await tester.pump(const Duration(milliseconds: 80));
    final intermediateLeft = tester.getTopLeft(find.byType(LibraryPage)).dx;
    expect(intermediateLeft, lessThan(entryLeft));
    expect(intermediateLeft, greaterThanOrEqualTo(viewport.left));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getTopLeft(find.byType(LibraryPage)).dx, viewport.left);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('desktop slide setting applies to pushed pages and their pop', (
    tester,
  ) async {
    await tester.runAsync(() => services.settings.set('tabAnimation', 'slide'));
    await mount(tester);
    await tapSidebar(tester, '设置');
    final pageKey = UniqueKey();
    final settings = tester.widget<SettingsPage>(find.byType(SettingsPage));
    settings.onOpenPage(SizedBox.expand(key: pageKey));
    await tester.pump();
    final route = ModalRoute.of(tester.element(find.byKey(pageKey)));
    expect(route, isA<CardPageRoute<void>>());
    // CardPageRoute lays out its resizable content before the first stable
    // transition frame; let that measurement and the deferred push tick run.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    final atPush = tester.getRect(find.byKey(pageKey));
    await tester.pump(const Duration(seconds: 1));
    final atRest = tester.getRect(find.byKey(pageKey));
    expect(atPush.left, greaterThan(atRest.left));
    expect(atPush.left - atRest.left, lessThanOrEqualTo(atRest.width));
    Navigator.of(tester.element(find.byKey(pageKey))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getRect(find.byKey(pageKey)).left, greaterThan(atRest.left));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(pageKey), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('background startup failure keeps shell and exposes details', (
    tester,
  ) async {
    final initialization = await _realCompleter(tester);
    services.applicationLog.setCaptureEnabled(false);
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appServicesProvider.overrideWithValue(services)],
          child: FlSteamLuaApp(
            startupInitialization: () => initialization.future,
          ),
        ),
      );
      await _completeInRealAsync(
        tester,
        initialization,
        error: StateError('Startup fixture error'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.byType(NavigationSidebar), findsOneWidget);
      expect(find.text('启动时有 1 项配置未能完成，可查看详情。'), findsOneWidget);
      expect(find.textContaining('Startup fixture error'), findsNothing);
      await tester.tap(find.text('详情'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('Startup fixture error'), findsOneWidget);
    } finally {
      await _completeInRealAsync(tester, initialization);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
    'main shell stays navigable while background initialization is pending',
    (tester) async {
      final initialization = await _realCompleter(tester);
      var starts = 0;
      try {
        await tester.runAsync(
          () => services.settings.set('liquidGlass', 'ultra'),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [appServicesProvider.overrideWithValue(services)],
            child: FlSteamLuaApp(
              startupInitialization: () async {
                starts++;
                await initialization.future;
                services.initialized = true;
                services.notifyListeners();
              },
            ),
          ),
        );

        expect(starts, 1);
        expect(find.byType(NavigationSidebar), findsOneWidget);
        expect(find.text('正在启动 FlSteamLua…'), findsNothing);
        await tapSidebar(tester, '设置');
        expect(initialization.isCompleted, isFalse);
        expect(find.byType(SettingsPage), findsOneWidget);

        await _completeInRealAsync(tester, initialization);
        await tester.pump();
        expect(services.initialized, isTrue);
        expect(find.byType(NavigationSidebar), findsOneWidget);
        expect(find.byType(SettingsPage), findsOneWidget);
        expect(starts, 1);
      } finally {
        await _completeInRealAsync(tester, initialization);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  testWidgets(
    'startup errors use dismissible feedback instead of page layout',
    (tester) async {
      services.startupErrors.add('Startup fixture error');
      await mount(tester);
      expect(
        services.startupErrors.where(
          (error) => error.startsWith('Kernel:') || error.startsWith('Cloud:'),
        ),
        isEmpty,
      );
      expect(find.text('启动时有 1 项配置未能完成，可查看详情。'), findsOneWidget);
      expect(find.textContaining('Startup fixture error'), findsNothing);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.text('启动时有 1 项配置未能完成，可查看详情。'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'incompatible database configuration is removed only after confirmation',
    (tester) async {
      final config = File('${root.path}/data/key-cache-subscriptions.json');
      final previous = base64Encode(
        utf8.encode(jsonEncode({'sources': <Object>[]})),
      );
      final app = (await tester.runAsync(() async {
        await services.shutdown();
        services.dispose();
        final fixture = _ConfigurationServices(AppPaths(root.path));
        services = fixture;
        await fixture.settings.load();
        await config.parent.create(recursive: true);
        await config.writeAsString(previous, encoding: utf8);
        return fixture;
      }))!;
      await mount(tester);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.runAsync(
        () => expectLater(
          app.keyCache.load(),
          throwsA(isA<KeyCacheConfigurationException>()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('数据库源配置不兼容'), findsOneWidget);
      expect(
        find.textContaining('key-cache-subscriptions.json'),
        findsOneWidget,
      );
      expect(
        await tester.runAsync(() => config.readAsString(encoding: utf8)),
        previous,
      );
      await tester.tap(find.text('暂不处理'));
      await tester.pumpAndSettle();
      services.notifyListeners();
      await tester.runAsync(
        () => expectLater(
          app.keyCache.load(),
          throwsA(isA<KeyCacheConfigurationException>()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(app.keyCache.removal.isCompleted, isFalse);
      expect(
        await tester.runAsync(() => config.readAsString(encoding: utf8)),
        previous,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      final restarted = (await tester.runAsync(() async {
        await services.shutdown();
        services.dispose();
        final fixture = _ConfigurationServices(AppPaths(root.path));
        services = fixture;
        await fixture.settings.load();
        await expectLater(
          fixture.keyCache.load(),
          throwsA(isA<KeyCacheConfigurationException>()),
        );
        return fixture;
      }))!;
      await mount(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('移除旧配置'));
      await tester.pump();
      await tester.runAsync(
        () => restarted.keyCache.removal.future.timeout(
          const Duration(seconds: 5),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(await tester.runAsync(config.exists), isFalse);
      expect(restarted.keyCache.configurationError, isNull);
      expect(restarted.keyCache.subscriptions.map((source) => source.id), [
        'default',
        'steam-toolbox',
      ]);
      expect(find.text('已移除旧配置，内置数据库源已恢复。'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('store activation opens cold and queued previews in order', (
    tester,
  ) async {
    final app = await tester.runAsync(() async {
      services.dispose();
      final fixture = _ActivationServices(AppPaths(root.path));
      services = fixture;
      final steamDirectory = await Directory('${root.path}/Steam').create();
      await fixture.settings.set('quickStartDismissed', true);
      await fixture.settings.set('steamPath', steamDirectory.path);
      await fixture.settings.set('taskPanelStyle', 'sidebar');
      for (final id in [101, 202, 303]) {
        final cache = File(fixture.paths.file('cache/steam-appinfo/$id.json'));
        await cache.parent.create(recursive: true);
        await cache.writeAsString('{"common":{"type":"game"}}');
        await fixture.keyCache.cachedPublicAppMetadata(id);
      }
      return fixture;
    });

    const channel = MethodChannel('flsteamlua/store_activation');
    final messenger = tester.binding.defaultBinaryMessenger;
    final pending = Queue<int>.of([101]);
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'takePending') throw MissingPluginException();
      return pending.isEmpty ? null : pending.removeFirst();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Future<void> activate(int id) async {
      pending.add(id);
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('pending')),
        null,
      );
      await tester.pumpAndSettle();
    }

    void expectPreview(int id) {
      final dialog = find.byType(ContentImportDialog);
      expect(dialog, findsOneWidget);
      expect(tester.widget<ContentImportDialog>(dialog).appId, id);
      expect(find.text('AppID $id'), findsOneWidget);
    }

    Future<void> dismiss() async {
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
    }

    await mount(tester);
    expectPreview(101);
    await dismiss();
    expect(find.byType(ContentImportDialog), findsNothing);

    await activate(202);
    expectPreview(202);
    await activate(303);
    expectPreview(202);
    expect(app!.store.requested, isEmpty);
    await dismiss();
    expectPreview(303);
    await dismiss();
    expect(app.store.requested, isEmpty);
    expect(find.byType(ContentImportDialog), findsNothing);
    expect(
      Directory(app.settings.steamPath).listSync(recursive: true),
      isEmpty,
    );
    expect(app.tasks.tasks, isEmpty);

    await tester.tap(_tooltip('任务').hitTestable());
    await tester.pumpAndSettle();
    final taskContext = tester.element(find.byType(flapp.SideSheetScaffold));
    final taskRoute = ModalRoute.of(taskContext)!;
    expect(taskRoute.isCurrent, isTrue);
    await activate(404);
    final importDialog = find.byType(ContentImportDialog);
    expect(importDialog, findsOneWidget);
    expect(tester.widget<ContentImportDialog>(importDialog).appId, 404);
    final importContext = tester.element(importDialog);
    expect(ModalRoute.of(importContext)!.isCurrent, isTrue);
    expect(taskContext.mounted, isTrue);
    expect(taskRoute.isCurrent, isFalse);
    await dismiss();
    expect(taskRoute.isCurrent, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: !Platform.isWindows);

  testWidgets(
    'cold store activation still opens import preview when Steam details time out',
    (tester) async {
      final app = await tester.runAsync(() async {
        services.dispose();
        final fixture = _ActivationServices(AppPaths(root.path));
        services = fixture;
        final steamDirectory = await Directory('${root.path}/Steam').create();
        await fixture.settings.set('quickStartDismissed', true);
        await fixture.settings.set('steamPath', steamDirectory.path);
        fixture.store.failingAppId = 909;
        return fixture;
      });

      const channel = MethodChannel('flsteamlua/store_activation');
      final messenger = tester.binding.defaultBinaryMessenger;
      final pending = Queue<int>.of([909]);
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'takePending') throw MissingPluginException();
        return pending.isEmpty ? null : pending.removeFirst();
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await mount(tester);

      final dialog = find.byType(ContentImportDialog);
      expect(dialog, findsOneWidget);
      expect(tester.widget<ContentImportDialog>(dialog).appId, 909);
      expect(find.text('AppID 909'), findsOneWidget);
      expect(find.text('Steam request timed out'), findsNothing);
      expect(app!.store.requested, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: !Platform.isWindows,
  );

  testWidgets('six ordered primary destinations and real empty library', (
    tester,
  ) async {
    await mount(tester);
    final sidebar = tester.widget<NavigationSidebar>(
      find.byType(NavigationSidebar),
    );
    expect(sidebar.destinations.map((d) => d.label), [
      '面板主页',
      '库',
      '商店',
      '成就',
      '云存档',
      '家庭共享',
    ]);
    expect(find.byType(DashboardPage), findsOneWidget);
    await tapSidebar(tester, '家庭共享');
    expect(find.byType(FamilySharingPage), findsOneWidget);
    await tester.pumpAndSettle();
    await tapSidebar(tester, '库');
    expect(find.byType(LibraryPage), findsOneWidget);
    expect(find.text('连接你的 Steam 游戏库'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('navigation retains page state and running app task', (
    tester,
  ) async {
    await mount(tester);
    late Completer<void> release;
    late Future<void> task;
    // The task represents real background I/O, independently of widget frames.
    // Keeping its futures outside fake time also lets application teardown await it.
    await tester.runAsync(() async {
      release = Completer<void>();
      task = services.tasks.run('Long operation', (_) => release.future);
    });
    try {
      await tapSidebar(tester, '库');
      final libraryElement = tester.element(find.byType(LibraryPage));
      await tester.tap(find.byKey(const ValueKey('toolbar-search-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      final searchField = find
          .descendant(
            of: find.byType(LibraryPage),
            matching: find.byType(TextField),
          )
          .hitTestable();
      expect(searchField, findsOneWidget);
      await tester.enterText(searchField, 'query stays');
      await tester.pump();
      expect(find.text('query stays').hitTestable(), findsOneWidget);
      await tapSidebar(tester, '面板主页');
      expect(services.tasks.runningCount, 1);
      await tapSidebar(tester, '库');
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.element(find.byType(LibraryPage)), same(libraryElement));
      expect(find.text('query stays').hitTestable(), findsOneWidget);
    } finally {
      await tester.runAsync(() async {
        release.complete();
        await task;
      });
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(services.tasks.runningCount, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('restores the saved tab only when enabled', (tester) async {
    await tester.runAsync(() async {
      await services.settings.set('rememberLastTab', true);
      await services.settings.saveLastTab('unknown');
    });
    await mount(tester);
    expect(find.byType(DashboardPage), findsOneWidget);
    final sidebar = tester.widget<NavigationSidebar>(
      find.byType(NavigationSidebar),
    );
    final store = sidebar.destinations.indexWhere((item) => item.label == '商店');
    await tester.runAsync(() async {
      sidebar.onSelected(store);
      await services.settings.flush();
    });
    await tester.pumpWidget(const SizedBox.shrink());

    await tester.runAsync(() async {
      await services.shutdown();
      services.dispose();
      services = _ShellServices(AppPaths(root.path));
      await services.settings.load();
    });
    expect(services.settings.lastTab, 'store');
    await mount(tester);
    expect(
      tester
          .widget<NavigationSidebar>(find.byType(NavigationSidebar))
          .selectedIndex,
      store,
    );
    expect(
      tester.widget<PageView>(find.byType(PageView).first).controller!.page,
      store,
    );

    await tester.runAsync(
      () => services.settings.set('rememberLastTab', false),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await mount(tester);
    expect(find.byType(DashboardPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'remembered settings reads installed components on startup without update checks',
    (tester) async {
      late _ColdStartServices restarted;
      await tester.runAsync(() async {
        final steam = await Directory.fromUri(root.uri.resolve('steam/'))
            .create();
        for (final name in [
          'steam.exe',
          'OpenSteamTool.dll',
          'dwmapi.dll',
          'cloud_redirect.dll',
        ]) {
          await File.fromUri(steam.uri.resolve(name)).writeAsString('fixture');
        }
        await File.fromUri(steam.uri.resolve('opensteamtool.toml'))
            .writeAsString(
              '[cloud]\nenabled = true\nlibrary = "cloud_redirect.dll"\n',
            );
        await services.settings.set('steamPath', steam.path);
        await services.settings.set('rememberLastTab', true);
        await services.settings.saveLastTab('settings');
        await services.settings.set('autoLibraryRefresh', false);
        await services.settings.set('autoCheckUpdates', false);
        await services.settings.set('autoCheckKernelUpdate', false);
        await services.settings.set('autoCheckCloudPluginUpdate', false);
        await services.shutdown();
        services.dispose();
        restarted = _ColdStartServices(AppPaths(root.path));
        services = restarted;

        await restarted.initialize();
      });

      expect(services.settings.lastTab, 'settings');
      expect(
        services.startupErrors.where(
          (error) => error.startsWith('Kernel:') || error.startsWith('Cloud:'),
        ),
        isEmpty,
      );
      expect(services.kernel.installed.installed, isTrue);
      expect(services.kernel.installed.enabled, isTrue);
      expect(services.cloud.status.pluginInstalled, isTrue);
      expect(services.cloud.status.enabled, isTrue);
      expect(restarted.cloud.statusReads, 1);

      try {
        await mount(tester);
        expect(find.byType(SettingsPage), findsOneWidget);
        expect(find.byType(DashboardPage), findsNothing);
        final scrollable = find.descendant(
          of: find.byType(SettingsPage),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('CloudRedirect 云存档插件'),
          300,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('版本未知'), findsOneWidget);
        expect(find.text('folder'), findsOneWidget);
        expect(find.text('未安装'), findsNothing);
        expect(find.text('已禁用'), findsNothing);
        expect(restarted.cloud.statusReads, 1);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  testWidgets('compact window and English dark theme render without overflow', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await services.settings.set('language', 'en');
      await services.settings.set('theme', 'dark');
    });
    await mount(tester, width: 760);
    expect(
      tester.widget<NavigationSidebar>(find.byType(NavigationSidebar)).expanded,
      isFalse,
    );
    expect(find.byType(DashboardPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Tools and Settings are primary sidebar pages', (tester) async {
    await mount(tester);
    for (final destination in ['工具', '设置']) {
      await tapSidebar(tester, destination);
      expect(find.byType(NavigationSidebar), findsOneWidget);
      expect(_tooltip('任务'), findsOneWidget);
      expect(
        destination == '工具'
            ? find.byType(ToolsPage)
            : find.byType(SettingsPage),
        findsOneWidget,
      );
      expect(_tooltip('返回'), findsNothing);
      await tapSidebar(tester, '面板主页');
      expect(find.byType(DashboardPage), findsOneWidget);
      expect(find.byType(ToolsPage), findsNothing);
      expect(find.byType(SettingsPage), findsNothing);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'update notification opens the sheet and shows the sidebar item',
    (tester) async {
      services.preferences.updateRelease = ApplicationRelease(
        version: 'v0.1.13',
        url: Uri.parse(
          'https://gitee.com/LoyDgIk/FlSteamLua/releases/tag/v0.1.13',
        ),
        notes: 'Release notes',
        assets: [
          ReleaseAsset(
            name: 'FlSteamLua-0.1.13-windows-x64-setup.exe',
            url: Uri.parse(
              'https://gitee.com/LoyDgIk/FlSteamLua/releases/download/v0.1.13/FlSteamLua-0.1.13-windows-x64-setup.exe',
            ),
            size: 1,
          ),
        ],
      );
      services.preferences.notifyListeners();
      await mount(tester);
      expect(_tooltip('可用更新'), findsOneWidget);
      final updateCount = find
          .descendant(of: _tooltip('可用更新'), matching: find.text('1'))
          .hitTestable();
      expect(updateCount, findsOneWidget);
      final updateIcon = find.descendant(
        of: _tooltip('可用更新'),
        matching: find.byType(GlyphIcon),
      );
      expect(
        tester.getCenter(updateCount).dx,
        greaterThan(tester.getCenter(updateIcon).dx),
      );
      expect(
        tester.getCenter(updateCount).dy,
        lessThan(tester.getCenter(updateIcon).dy),
      );
      final sidebarBounds = tester.getRect(find.byType(NavigationSidebar));
      final updateCountBounds = tester.getRect(updateCount);
      expect(sidebarBounds.contains(updateCountBounds.topLeft), isTrue);
      expect(sidebarBounds.contains(updateCountBounds.bottomRight), isTrue);
      expect(find.text('FlSteamLua v0.1.13 可更新'), findsOneWidget);
      await tester.tap(find.text('应用更新'));
      await tester.pumpAndSettle();

      expect(find.byType(ReleaseSheet), findsOneWidget);
      expect(find.byType(AboutPage), findsNothing);
      final download = tester.widget<flapp.SideSheetHeaderButton>(
        find.byKey(const ValueKey('download-update-sheet')),
      );
      expect(download.selected, isTrue);
      expect(find.byType(appui.UpdateReleaseSheet), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
      await tester.pumpAndSettle();
      expect(services.tasks.tasks, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('cloud update notification opens the shared download sheet', (
    tester,
  ) async {
    await mount(tester);
    final repository = ReleaseRepository.parse(cloudPluginCommunityRepository);
    services.preferences.cloudPluginUpdateRelease = CloudPluginRelease(
      repository: repository,
      tag: 'v2.6.11',
      dllUrl: repository.webUrl.resolve(
        'releases/download/v2.6.11/cloud_redirect.dll',
      ),
      checksumUrl: repository.webUrl.resolve(
        'releases/download/v2.6.11/cloud_redirect.dll.sha256',
      ),
      notes: 'Cloud plugin release notes',
    );
    services.preferences.notifyListeners();
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('云存档插件 v2.6.11 可更新'), findsOneWidget);
    expect(_tooltip('可用更新'), findsOneWidget);
    final notificationAction = find.widgetWithText(
      TextButton,
      'CloudRedirect 云存档插件',
    );
    expect(notificationAction, findsOneWidget);
    await tester.tap(notificationAction);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(appui.UpdateReleaseSheet), findsOneWidget);
    expect(find.text('Cloud plugin release notes'), findsOneWidget);
    final download = tester.widget<flapp.SideSheetHeaderButton>(
      find.byKey(const ValueKey('download-update-sheet')),
    );
    expect(download.onPressed, isNotNull);
    await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
    await tester.pumpAndSettle();
    expect(services.tasks.tasks, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('task entry opens the shared side sheet framework', (
    tester,
  ) async {
    await tester.runAsync(
      () => services.settings.set('taskPanelStyle', 'sidebar'),
    );
    await mount(tester);
    final tasks = _tooltip('任务').hitTestable();
    expect(tasks, findsOneWidget);
    await tester.tap(tasks);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
    Navigator.of(tester.element(find.byType(flapp.SideSheetScaffold))).pop();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('sidebar shows task count on the compact icon and expanded row', (
    tester,
  ) async {
    await mount(tester);
    final tasks = await tester.runAsync(
      () async => List.generate(
        12,
        (index) => services.tasks.begin('Counted task $index'),
      ),
    );
    final taskButton = find.byWidgetPredicate(
      (widget) => widget is flapp.SidebarFooterButton && widget.label == '任务',
    );
    try {
      await tester.pump();
      expect(taskButton, findsOneWidget);
      final taskIcon = find.descendant(
        of: taskButton,
        matching: find.byType(GlyphIcon),
      );
      final count = find
          .descendant(of: taskButton, matching: find.text('12'))
          .hitTestable(at: Alignment.centerLeft);
      expect(count, findsOneWidget);
      expect(taskIcon, findsOneWidget);
      expect(
        tester.getCenter(count).dy,
        lessThan(tester.getCenter(taskIcon).dy),
      );
      expect(
        tester.getCenter(count).dx,
        greaterThan(tester.getCenter(taskIcon).dx),
      );
      final sidebarBounds = tester.getRect(find.byType(NavigationSidebar));
      final countBounds = tester.getRect(count);
      expect(sidebarBounds.contains(countBounds.topLeft), isTrue);
      expect(sidebarBounds.contains(countBounds.bottomRight), isTrue);

      await tester.runAsync(() async {
        await tester.tap(_tooltip('展开'));
        await services.settings.flush();
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(count, findsOneWidget);
      expect(
        tester.getCenter(count).dx,
        greaterThan(tester.getCenter(taskIcon).dx + 100),
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.runAsync(() async {
        for (final task in tasks!) {
          services.tasks.complete(task);
        }
      });
    }
    await tester.pump();
    expect(
      find.descendant(of: taskButton, matching: find.text('12')),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('sidebar expands continuously with account below settings', (
    tester,
  ) async {
    await mount(tester);
    final settings = find.descendant(
      of: find.byType(NavigationSidebar),
      matching: _tooltip('设置'),
    );
    final account = find.descendant(
      of: find.byType(NavigationSidebar),
      matching: _tooltip('Steam 账号'),
    );
    expect(settings, findsOneWidget);
    expect(account, findsOneWidget);
    expect(
      tester.getTopLeft(settings).dy,
      lessThan(tester.getTopLeft(account).dy),
    );

    await tester.runAsync(() async {
      await tester.tap(_tooltip('展开'));
      await services.settings.flush();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final middleWidth = tester.getSize(find.byType(NavigationSidebar)).width;
    expect(middleWidth, greaterThan(48));
    expect(middleWidth, lessThan(220));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.getSize(find.byType(NavigationSidebar)).width,
      closeTo(220, .1),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('floating blurred sidebar keeps an end-side page gap', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await services.settings.set('sidebarFloating', true);
      await services.settings.set('sidebarBlur', true);
      await services.settings.set('sidebarExpanded', true);
    });
    await mount(tester);

    final shell = tester.getRect(find.byKey(const ValueKey('sidebar-shell')));
    final sidebar = tester.getRect(find.byType(NavigationSidebar));
    expect(sidebar.left - shell.left, 8);
    expect(shell.right - sidebar.right, 8);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Tools opens standalone pages in list and grid layouts', (
    tester,
  ) async {
    await mount(tester);
    await tapSidebar(tester, '工具');
    expect(find.text('Lua 与清单'), findsOneWidget);
    expect(find.text('游戏工具'), findsOneWidget);
    await tester.tap(find.text('Lua / VDF 转换'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ToolConverterPage>(find.byType(ToolConverterPage)).game,
      isNull,
    );
    expect(_tooltip('返回'), findsOneWidget);
    await tester.tap(_tooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.byType(ToolsPage), findsOneWidget);
    final toggle = find.byKey(const ValueKey('tools-view-toggle'));
    await tester.runAsync(() async {
      await tester.tap(toggle);
      await services.settingsController.flush();
    });
    await tester.pumpAndSettle();
    expect(services.settings.get<bool>('toolsGrid', false), isTrue);
    expect(
      tester.getTopLeft(find.text('KS 转 Lua')).dy,
      tester.getTopLeft(find.text('Lua / VDF 转换')).dy,
    );
    expect(find.text('选择游戏'), findsNothing);
    expect(find.text('环境诊断'), findsNothing);
    expect(find.text('日志'), findsNothing);
    await tester.tap(find.text('游戏补丁'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<GamePatchNavigationPage>(find.byType(GamePatchNavigationPage))
          .game,
      isNull,
    );
    await tester.tap(_tooltip('返回'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(toggle);
      await services.settingsController.flush();
    });
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('KS 转 Lua')).dy,
      greaterThan(tester.getTopLeft(find.text('Lua / VDF 转换')).dy),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Settings opens logs and environment diagnostics', (
    tester,
  ) async {
    await mount(tester);
    await tapSidebar(tester, '设置');
    final scrollable = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );
    for (final (key, page) in [
      ('logs-settings', LogsPage),
      ('diagnostics-settings', DiagnosticsPage),
    ]) {
      final item = find.byKey(ValueKey(key));
      await tester.scrollUntilVisible(item, 300, scrollable: scrollable);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(page), findsOneWidget);
      await tester.tap(_tooltip('返回'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsPage), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('150 percent scaling preserves Ctrl+1 and Ctrl+2 navigation', (
    tester,
  ) async {
    await mount(tester, devicePixelRatio: 1.5);
    expect(
      MediaQuery.devicePixelRatioOf(tester.element(find.byType(DashboardPage))),
      1.5,
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byType(LibraryPage), findsOneWidget);
    expect(
      tester
          .widget<NavigationSidebar>(find.byType(NavigationSidebar))
          .selectedIndex,
      1,
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byType(DashboardPage), findsOneWidget);
    expect(
      tester
          .widget<NavigationSidebar>(find.byType(NavigationSidebar))
          .selectedIndex,
      0,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('dashboard library actions retarget the retained library page', (
    tester,
  ) async {
    await mount(tester);
    await tapSidebar(tester, '库');
    await tapSidebar(tester, '面板主页');
    await tester.runAsync(() async {
      tester.widget<DashboardPage>(find.byType(DashboardPage)).onLibraryTab!(1);
      await services.settingsController.flush();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.widget<LibraryPage>(find.byType(LibraryPage)).initialTab, 1);
    await tapSidebar(tester, '面板主页');
    await tester.runAsync(() async {
      tester.widget<DashboardPage>(find.byType(DashboardPage)).onLibraryTab!(0);
      await services.settingsController.flush();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.widget<LibraryPage>(find.byType(LibraryPage)).initialTab, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
