import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/cloud/cloud_page.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

const _save = CloudSave(
  appId: 440,
  accountId: '123',
  path: '123/440',
  location: CloudSaveLocation.remote,
);

class _StatusCloudService extends CloudService {
  _StatusCloudService({
    required super.paths,
    required super.settings,
    required super.configDirectory,
  }) : super(processReader: () async => []);

  List<CloudSave> items = [];
  Object? failure;
  Completer<void>? refreshGate;
  int refreshCalls = 0;

  @override
  List<CloudSave> get saves => items;

  @override
  Future<void> refreshIfNeeded({int? appId, TaskContext? context}) =>
      refresh(appId: appId, context: context);

  @override
  Future<void> refresh({
    int? appId,
    TaskContext? context,
    bool includeRemote = true,
  }) async {
    refreshCalls++;
    loading = true;
    lastError = null;
    notifyListeners();
    try {
      final gate = refreshGate;
      refreshGate = null;
      if (gate != null) await gate.future;
      if (failure case final error?) throw error;
    } catch (error) {
      lastError = error.toString();
      rethrow;
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}

class _Fixture {
  const _Fixture(this.directory, this.settings, this.service);

  final Directory directory;
  final SettingsStore settings;
  final _StatusCloudService service;
}

Future<_Fixture> _mount(
  WidgetTester tester, {
  List<CloudSave> saves = const [],
  Object? failure,
}) async {
  late _Fixture fixture;
  await tester.runAsync(() async {
    final directory = await Directory.systemTemp.createTemp(
      'cloud-page-status-',
    );
    final paths = AppPaths(p.join(directory.path, 'app'));
    await paths.initialize();
    final settings = SettingsStore(paths);
    await settings.set('language', 'en');
    final service =
        _StatusCloudService(
            paths: paths,
            settings: settings,
            configDirectory: p.join(directory.path, 'config'),
          )
          ..items = saves
          ..failure = failure;
    fixture = _Fixture(directory, settings, service);
  });
  await tester.pumpWidget(
    TestApp(
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      theme: appui.buildAppTheme(),
      home: flapp.StatusManager(
        child: CloudPage(
          service: fixture.service,
          games: const [GameEntry(appId: 440, name: 'Fixture Game')],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

Future<void> _dispose(WidgetTester tester, _Fixture fixture) async {
  await tester.pumpWidget(const SizedBox());
  await tester.runAsync(() async {
    await fixture.service.shutdown();
    fixture.service.dispose();
    fixture.settings.dispose();
    await fixture.directory.delete(recursive: true);
  });
}

Finder get _inlineErrorCard =>
    find.byWidgetPredicate((widget) => widget is ui.Card && widget.isError);

void main() {
  testWidgets('empty failure uses one status and retry clears it', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 768);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final fixture = await _mount(
      tester,
      failure: StateError(
        'Fixture refresh failed.\n'
        'The provider did not return a file listing.\n'
        'Additional diagnostic information remains part of this status.',
      ),
    );
    try {
      expect(find.byType(ui.NullStatus), findsOneWidget);
      final viewport = tester.getRect(find.byType(CustomScrollView));
      final bodyStart = tester
          .getBottomLeft(find.byType(ui.ListSectionGap).last)
          .dy;
      expect(
        tester.getCenter(find.byType(ui.NullStatus)).dy,
        closeTo((bodyStart + viewport.bottom - 24) / 2, 1),
      );
      expect(find.byType(Scrollable), findsOneWidget);
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position
            .maxScrollExtent,
        0,
      );
      final status = tester.widget<ui.NullStatus>(find.byType(ui.NullStatus));
      expect(status.label, 'Could not load cloud saves');
      expect(status.description, fixture.service.lastError);
      expect(status.illustration, flapp.AppIllustration.error);
      expect(
        find.descendant(
          of: find.byType(ui.NullStatus),
          matching: find.text(fixture.service.lastError!),
        ),
        findsOneWidget,
      );
      expect(find.text('No redirected saves found'), findsNothing);
      expect(
        find.text('Refresh failed; previous results retained'),
        findsNothing,
      );
      expect(_inlineErrorCard, findsNothing);
      expect(find.text('Details'), findsNothing);
      expect(
        find.text(localizationsFor('en').operationFailedDetails),
        findsNothing,
      );
      expect(tester.takeException(), isNull);

      fixture.service.failure = null;
      final gate = Completer<void>();
      fixture.service.refreshGate = gate;
      await tester.ensureVisible(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Retry').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(fixture.service.loading, isTrue);
      expect(find.byType(ui.NullStatus), findsNothing);
      expect(_inlineErrorCard, findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(fixture.service.refreshCalls, 2);
      expect(fixture.service.lastError, isNull);
      expect(find.text('No redirected saves found'), findsOneWidget);
      expect(find.text('Could not load cloud saves'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(
        tester.widget<ui.NullStatus>(find.byType(ui.NullStatus)).description,
        isNull,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await _dispose(tester, fixture);
    }
  });

  testWidgets('failed refresh retains rows and uses shared feedback', (
    tester,
  ) async {
    final fixture = await _mount(tester, saves: const [_save]);
    try {
      final row = find.byKey(const ValueKey('cloud-game-440-123')).last;
      final top = tester.getTopLeft(row).dy;
      fixture.service.failure = StateError('Fixture refresh failure');
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.text('Fixture Game'), findsOneWidget);
      expect(tester.getTopLeft(row).dy, top);
      expect(find.byType(ui.NullStatus), findsNothing);
      expect(_inlineErrorCard, findsNothing);
      expect(find.text(fixture.service.lastError!), findsNothing);
      expect(
        find.text(localizationsFor('en').operationFailedDetails),
        findsOneWidget,
      );
      expect(find.text('Details'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await _dispose(tester, fixture);
    }
  });

  testWidgets('successful search with no rows keeps the normal search status', (
    tester,
  ) async {
    final fixture = await _mount(tester, saves: const [_save]);
    try {
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.pumpAndSettle();

      final status = tester.widget<ui.NullStatus>(find.byType(ui.NullStatus));
      expect(status.label, 'No matching results');
      expect(status.description, isNull);
      expect(status.illustration, flapp.AppIllustration.search);
      expect(find.text('Could not load cloud saves'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(_inlineErrorCard, findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      await _dispose(tester, fixture);
    }
  });
}
