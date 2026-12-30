import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_registry.dart';
import 'package:fl_steam_lua/features/tools/manifest_monitor.dart';
import 'package:fl_steam_lua/features/tools/manifest_monitor_downloads.dart';
import 'package:fl_steam_lua/features/tools/tool_pages.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _Settings extends SettingsStore {
  _Settings() : super(AppPaths('manifest-monitor-page-fixture'));

  final _values = <String, Object?>{};
  Completer<void>? writeBarrier;

  @override
  T get<T>(String key, T fallback) =>
      _values[key] is T ? _values[key] as T : fallback;

  @override
  Future<void> set(String key, Object? value) async {
    await writeBarrier?.future;
    _values[key] = value;
    notifyListeners();
  }
}

class _Registry extends ChangeNotifier implements ContentSourceRegistry {
  final definitions = <ContentSourceDefinition>[
    const ContentSourceDefinition(
      id: 'script:files',
      name: 'Manifest files',
      kind: ContentSourceKind.query,
      capabilities: {ContentCapability.manifestFiles},
    ),
    const ContentSourceDefinition(
      id: 'script:configure',
      name: 'Manifest provider requiring account configuration',
      kind: ContentSourceKind.query,
      capabilities: {ContentCapability.manifestFiles},
      configurationComplete: false,
    ),
    const ContentSourceDefinition(
      id: 'script:ids',
      name: 'Manifest IDs',
      kind: ContentSourceKind.query,
      capabilities: {ContentCapability.manifestIds},
    ),
    const ContentSourceDefinition(
      id: 'script:codes',
      name: 'Request codes',
      kind: ContentSourceKind.query,
      capabilities: {ContentCapability.manifestRequestCodes},
    ),
    const ContentSourceDefinition(
      id: 'subscription:lua',
      name: 'Lua source',
      kind: ContentSourceKind.database,
      capabilities: {ContentCapability.lua},
    ),
    const ContentSourceDefinition(
      id: 'script:disabled',
      name: 'Disabled files',
      kind: ContentSourceKind.query,
      capabilities: {ContentCapability.manifestFiles},
      enabled: false,
    ),
  ];

  @override
  List<ContentSourceDefinition> get sources => definitions;

  void removeDefinition(String id) {
    definitions.removeWhere((source) => source.id == id);
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Monitor extends ManifestMonitor {
  _Monitor(TaskCenter tasks)
    : super(
        tasks: tasks,
        download: (_, _) async {},
        localizations: () => localizationsFor('en'),
      );

  bool running = false;
  int starts = 0;

  @override
  bool get isRunning => running;

  @override
  Future<void> start(String steamPath, {bool fromBeginning = false}) async {
    starts++;
    running = true;
    notifyListeners();
  }

  @override
  void stop() {
    running = false;
    notifyListeners();
  }
}

void main() {
  final texts = localizationsFor('en');
  late _Settings settings;
  late _Registry registry;
  late TaskCenter tasks;
  late ManifestCdnDownloader cdn;
  late ManifestMonitorDownloads downloads;
  late _Monitor monitor;

  setUp(() {
    settings = _Settings();
    registry = _Registry();
    tasks = TaskCenter();
    cdn = ManifestCdnDownloader(
      localizations: () => localizationsFor('en'),
      resolveCode: ({required appId, required depotId, required gid}) async =>
          throw StateError('Widget tests must not download manifests'),
    );
    downloads = ManifestMonitorDownloads(
      registry: registry,
      settings: settings,
      cdn: cdn,
    );
    monitor = _Monitor(tasks);
  });

  tearDown(() {
    monitor.dispose();
    downloads.dispose();
    cdn.dispose();
    registry.dispose();
    tasks.dispose();
    settings.dispose();
  });

  final selector = find.byKey(const ValueKey('manifest-monitor-interface'));
  final configure = find.byKey(
    const ValueKey('manifest-monitor-configure-source'),
  );
  final toggle = find.byKey(const ValueKey('manifest-monitor-toggle'));

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(1000, 850),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        builder: (context, child) => flapp.StatusManager(child: child!),
        home: ManifestMonitorPage(
          monitor: monitor,
          downloads: downloads,
          tasks: tasks,
          steamPath: r'C:\Steam',
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(selector);
    await tester.pumpAndSettle();
    final option = find.descendant(
      of: find.byType(ui.PopupMenu),
      matching: find.text(label),
    );
    await tester.ensureVisible(option);
    await tester.tap(option);
    await tester.pumpAndSettle();
  }

  void expectControlPlacement(WidgetTester tester) {
    final status = tester.getRect(
      find.byKey(const ValueKey('manifest-monitor-status')),
    );
    final interface = tester.getRect(selector);
    final activity = tester.getRect(
      find.byKey(const ValueKey('manifest-monitor-activity')),
    );
    final title = tester.getRect(
      find.byKey(const ValueKey('manifest-monitor-activity-title')),
    );
    final count = tester.getRect(
      find.byKey(const ValueKey('manifest-monitor-count')),
    );
    final clear = tester.getRect(
      find.byKey(const ValueKey('manifest-monitor-clear')),
    );
    expect(interface.top, greaterThanOrEqualTo(status.top));
    expect(interface.bottom, lessThanOrEqualTo(status.bottom));
    expect(interface.center.dx, greaterThan(status.center.dx));
    expect(interface.right, lessThanOrEqualTo(status.right));
    expect(activity.top, closeTo(status.bottom + 12, .5));
    expect(count.center.dy, closeTo(title.center.dy, .5));
    expect(count.center.dy, greaterThan(status.bottom));
    expect(count.right, lessThan(clear.left));
  }

  testWidgets(
    'defaults to request codes and offers only enabled file sources',
    (tester) async {
      await mount(tester);
      expect(
        tester.widget<ui.TonalButton>(selector).label,
        texts.manifestMonitorDefaultInterface,
      );
      expect(configure, findsNothing);
      expect(tester.widget<IconButton>(toggle).onPressed, isNotNull);
      expectControlPlacement(tester);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
      expect(menu.items.map((item) => item.label), [
        texts.manifestMonitorDefaultInterface,
        'Manifest files',
        texts.sourceNeedsConfiguration(
          'Manifest provider requiring account configuration',
        ),
      ]);
      expect(menu.items.first.checked, isTrue);
    },
  );

  testWidgets('selects a source and locks selection while monitoring', (
    tester,
  ) async {
    await mount(tester);
    settings.writeBarrier = Completer<void>();
    await choose(tester, 'Manifest files');
    expect(downloads.sourceId, isNull);
    expect(tester.widget<ui.TonalButton>(selector).onPressed, isNull);
    expect(tester.widget<IconButton>(toggle).onPressed, isNull);
    settings.writeBarrier!.complete();
    await tester.pumpAndSettle();
    expect(downloads.sourceId, 'script:files');
    expect(tester.widget<ui.TonalButton>(selector).label, 'Manifest files');
    expectControlPlacement(tester);
    expect(
      tester.widget<flapp.DashboardIconButton>(configure).onPressed,
      isNotNull,
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(monitor.starts, 1);
    expect(monitor.isRunning, isTrue);
    expect(tester.widget<ui.TonalButton>(selector).onPressed, isNull);
    expect(
      tester.widget<flapp.DashboardIconButton>(configure).onPressed,
      isNull,
    );
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(monitor.isRunning, isFalse);
    expect(tester.widget<ui.TonalButton>(selector).onPressed, isNotNull);
    await choose(tester, texts.manifestMonitorDefaultInterface);
    expect(downloads.sourceId, isNull);
    expect(configure, findsNothing);
  });

  testWidgets(
    'unconfigured and removed sources block starting with a status hint',
    (tester) async {
      await mount(tester);
      final label = texts.sourceNeedsConfiguration(
        'Manifest provider requiring account configuration',
      );
      await choose(tester, label);
      expect(tester.widget<IconButton>(toggle).onPressed, isNull);
      expect(find.text(label), findsWidgets);
      expect(
        tester.widget<flapp.DashboardIconButton>(configure).onPressed,
        isNotNull,
      );
      expect(monitor.starts, 0);
      registry.removeDefinition('script:configure');
      await tester.pumpAndSettle();
      expect(downloads.sourceId, 'script:configure');
      expect(tester.widget<IconButton>(toggle).onPressed, isNull);
      expect(find.text(texts.manifestMonitorSourceUnavailable), findsWidgets);
      expect(configure, findsNothing);
      await choose(tester, texts.manifestMonitorDefaultInterface);
      expect(tester.widget<IconButton>(toggle).onPressed, isNotNull);
      expect(find.text(texts.manifestMonitorSourceUnavailable), findsNothing);
    },
  );

  testWidgets(
    'narrow enlarged layouts keep the source selector within the page',
    (tester) async {
      await mount(tester, size: const Size(360, 1000), textScale: 1.5);
      expect(tester.widget(selector), isA<flapp.DashboardIconButton>());
      expectControlPlacement(tester);
      expect(tester.takeException(), isNull);
      await choose(
        tester,
        texts.sourceNeedsConfiguration(
          'Manifest provider requiring account configuration',
        ),
      );
      expectControlPlacement(tester);
      expect(tester.getBottomRight(selector).dx, lessThanOrEqualTo(344));
      expect(configure, findsNothing);
      expect(
        tester.widget<flapp.DashboardIconButton>(selector).tooltip,
        contains(
          texts.sourceNeedsConfiguration(
            'Manifest provider requiring account configuration',
          ),
        ),
      );
      await tester.tap(selector);
      await tester.pumpAndSettle();
      final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
      expect(menu.items.last.label, texts.configureContentSources);
      expect(menu.items.last.onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );
}
