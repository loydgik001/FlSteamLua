import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/achievements/achievement_service.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_registry.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/manifests/manifest_source_service.dart';
import 'package:fl_steam_lua/features/patching/ticket_page.dart';
import 'package:fl_steam_lua/features/preferences/settings_controller.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:fl_steam_lua/features/tools/steam_extraction_pages.dart';
import 'package:fl_steam_lua/features/tools/tools_page.dart';
import 'package:fl_steam_lua/features/tools/denuvo_extraction_service.dart';
import 'package:fl_steam_lua/features/tools/conversion_page.dart';
import 'package:fl_steam_lua/features/tools/shortcut_icon_page.dart';
import 'package:fl_steam_lua/features/tools/custom_status_sheet.dart';
import 'package:fl_steam_lua/features/steam_protocol/steam_protocol_service.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/steam_versions/steam_versions_page.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

void main() {
  testWidgets('tools open without preselecting a library game', (tester) async {
    late Directory directory;
    late AppPaths paths;
    late SettingsStore settings;
    final tasks = TaskCenter();
    final achievements = AchievementService();
    late ToolsController controller;
    late DenuvoExtractionService extractions;
    late LibraryService library;
    late SteamProtocolService steam;
    late ContentSourceRegistry contentSources;
    late ManifestSourceService manifests;
    late KeyCacheService keyCache;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp('flsteam-tools-ui-');
      paths = AppPaths(p.join(directory.path, 'app'));
      await paths.initialize();
      settings = SettingsStore(paths);
      await settings.set('language', 'en');
      library = LibraryService(paths: paths, settings: settings);
      extractions = DenuvoExtractionService(
        paths: paths,
        settings: settings,
        tasks: tasks,
        library: library,
        extractTickets: achievements.extractTickets,
      );
      steam = SteamProtocolService(paths: paths, settings: settings);
      manifests = ManifestSourceService(paths: paths, settings: settings);
      keyCache = KeyCacheService(paths: paths, settings: settings);
      contentSources = ContentSourceRegistry(
        manifests: manifests,
        keyCache: keyCache,
        settings: settings,
      );
      controller = ToolsController(
        library: library,
        contentSources: contentSources,
        appPaths: paths,
        settings: settings,
        tasks: tasks,
        kernel: KernelService(paths: paths, settings: settings),
        steam: steam,
      );
    });
    tester.view.physicalSize = const Size(1100, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    Future<void> revealTool(String label) async {
      await Scrollable.ensureVisible(
        tester.element(find.text(label)),
        alignment: 0.5,
      );
      await tester.pump();
    }

    try {
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          home: ToolsPage(
            appPaths: paths,
            settings: settings,
            tasks: tasks,
            controller: controller,
            games: const [GameEntry(appId: 440, name: 'Fixture game')],
            denuvoExtractions: extractions,
            steam: steam,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(localizationsFor('en').ticketTools), findsOneWidget);
      expect(
        find.text(localizationsFor('en').applicationFolders),
        findsNothing,
      );
      expect(find.text('Denuvo authorization'), findsOneWidget);
      expect(find.text('Denuvo ticket extraction'), findsOneWidget);
      expect(find.text('KS to Lua'), findsOneWidget);
      expect(find.text(localizationsFor('en').convertAFolder), findsNothing);
      expect(
        find.text(
          localizationsFor('en')
              .convertLuaVdfAndAcfFilesToASeparateOutputFolder,
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('KS to Lua'));
      await tester.pumpAndSettle();
      expect(find.byType(KsLuaConverterPage), findsOneWidget);
      Navigator.of(tester.element(find.byType(KsLuaConverterPage))).pop();
      await tester.pumpAndSettle();
      await revealTool('Custom status');
      await tester.tap(find.text('Custom status'));
      await tester.pumpAndSettle();
      expect(find.byType(CustomStatusSheet), findsOneWidget);
      expect(steam.isLoggedOn, isFalse);
      expect(steam.customStatus, isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await revealTool('Repair blank icons');
      await tester.tap(find.text('Repair blank icons'));
      await tester.pumpAndSettle();
      expect(find.byType(ShortcutIconPage), findsOneWidget);
      Navigator.of(tester.element(find.byType(ShortcutIconPage))).pop();
      await tester.pumpAndSettle();

      await revealTool('Denuvo authorization');
      await tester.tap(find.text('Denuvo authorization'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.widget<TicketPage>(find.byType(TicketPage)).game, isNull);

      Navigator.of(tester.element(find.byType(TicketPage))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await revealTool('Denuvo ticket extraction');
      await tester.tap(find.text('Denuvo ticket extraction'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final extraction = tester.widget<DenuvoExtractionPage>(
        find.byType(DenuvoExtractionPage),
      );
      expect(extraction.game, isNull);
      expect(extraction.games.single.appId, 440);
      Navigator.of(tester.element(find.byType(DenuvoExtractionPage))).pop();
      await tester.pumpAndSettle();
      await revealTool('Steam client versions');
      await tester.runAsync(() async {
        await tester.tap(find.text('Steam client versions'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(find.byType(SteamVersionsPage), findsOneWidget);
      expect(find.text('No cached versions'), findsNothing);
      expect(controller.versions.versions.length, greaterThan(50));
      expect(find.text('1792618285 · win64'), findsOneWidget);
      expect(find.text('Block automatic client updates'), findsNothing);
      await tester.tap(find.byTooltip('Update history index'));
      await tester.pumpAndSettle();
      expect(find.text('Client architecture'), findsOneWidget);
      expect(find.text('Force refresh history index'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Wayback and cache'));
      await tester.pumpAndSettle();
      expect(find.text('https://web.archive.org'), findsOneWidget);
      final waybackHint = tester.getRect(
        find.text(localizationsFor('en').steamVersionWaybackHint),
      );
      final cacheHint = tester.getRect(
        find.text(localizationsFor('en').steamVersionCacheHint),
      );
      expect(cacheHint.top, greaterThanOrEqualTo(waybackHint.bottom));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    } finally {
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      contentSources.dispose();
      manifests.dispose();
      keyCache.dispose();
      steam.dispose();
      library.dispose();
      achievements.dispose();
      extractions.dispose();
      tasks.dispose();
      SettingsController.disposeForStore(settings);
      settings.dispose();
      await tester.runAsync(() => directory.delete(recursive: true));
    }
  });
}
