import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_steam760_page.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

void main() {
  testWidgets('760 connection status centers in the page and uses one scroll', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    late Directory directory;
    late SettingsStore settings;
    late CloudService service;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp('cloud-status-scroll-');
      final paths = AppPaths(p.join(directory.path, 'app'));
      await paths.initialize();
      settings = SettingsStore(paths);
      await settings.set('language', 'en');
      await settings.set('steamPath', p.join(directory.path, 'Steam'));
      final dll = File(p.join(settings.steamPath, 'cloud_redirect.dll'));
      await dll.parent.create(recursive: true);
      await dll.writeAsBytes([77, 90]);
      service = CloudService(
        paths: paths,
        settings: settings,
        configDirectory: p.join(directory.path, 'config'),
        processReader: () async => [],
        capabilityProbe: (_) async =>
            const CloudPluginCapabilities(steam760: true),
      );
      await service.refreshPluginCapabilities(force: true);
    });
    try {
      await tester.pumpWidget(
        TestApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: appui.buildAppTheme().copyWith(
            platform: TargetPlatform.windows,
          ),
          scrollBehavior: const ui.BaseScrollBehavior(),
          home: CloudSteam760Page(service: service),
        ),
      );
      await tester.pumpAndSettle();

      final status = find.byType(ui.NullStatus);
      expect(status, findsOneWidget);
      expect(
        find.descendant(of: status, matching: find.byType(Scrollable)),
        findsNothing,
      );
      expect(find.byType(Scrollable), findsOneWidget);
      final viewport = tester.getRect(find.byType(CustomScrollView));
      expect(
        tester.getCenter(status).dy,
        closeTo(
          (viewport.top + flapp.pageContentTopInset + viewport.bottom - 24) / 2,
          1,
        ),
      );
      expect(tester.getCenter(status).dx, closeTo(viewport.center.dx, 1));
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position
            .maxScrollExtent,
        0,
      );
      final connect = find.descendant(
        of: status,
        matching: find.byType(ui.TonalButton),
      );
      expect(tester.widget<ui.TonalButton>(connect).onPressed, isNotNull);
      expect(connect.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(800, 360);
      await tester.pumpAndSettle();
      await tester.ensureVisible(connect);
      await tester.pumpAndSettle();
      expect(connect.hitTestable(), findsOneWidget);
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0),
      );
      expect(
        find.descendant(of: status, matching: find.byType(Scrollable)),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await service.shutdown();
        service.dispose();
        settings.dispose();
        await directory.delete(recursive: true);
      });
    }
  });
}
