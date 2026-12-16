import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;

import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/achievements/achievement_service.dart';
import 'package:fl_steam_lua/features/patching/ticket_page.dart';
import 'package:fl_steam_lua/features/tools/steam_extraction_pages.dart';
import 'package:fl_steam_lua/features/tools/denuvo_extraction_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/recording_library.dart';
import '../helpers/prism_test_app.dart';

void main() {
  testWidgets('standalone extraction page opens authorization tickets', (
    tester,
  ) async {
    late Directory directory;
    late AppPaths paths;
    late SettingsStore settings;
    late RecordingLibrary library;
    final tasks = TaskCenter();
    final achievements = AchievementService();
    late DenuvoExtractionService extractions;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp('flsteam-ticket-ui-');
      paths = AppPaths(p.join(directory.path, 'app'));
      await paths.initialize();
      settings = SettingsStore(paths);
      library = RecordingLibrary(paths: paths, settings: settings);
      extractions = DenuvoExtractionService(
        paths: paths,
        settings: settings,
        tasks: tasks,
        library: library,
        extractTickets: achievements.extractTickets,
      );
    });
    tester.view.physicalSize = const Size(1100, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    try {
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          home: DenuvoExtractionPage(
            service: extractions,
            games: const [GameEntry(appId: 480, name: 'Spacewar')],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Denuvo ticket extraction'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ticket-extraction-format')),
        findsOneWidget,
      );
      expect(find.text('TXT plaintext'), findsOneWidget);
      expect(find.text('CW encrypted'), findsOneWidget);
      await tester.tap(find.byTooltip('Open authorization page'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TicketPage), findsOneWidget);
      expect(find.text('Authorization'), findsWidgets);
      expect(find.byKey(const ValueKey('empty-import-ticket')), findsOneWidget);
      expect(find.text('Import ticket file'), findsOneWidget);
      final empty = tester.getRect(
        find.byKey(const ValueKey('ticket-empty-content')),
      );
      final body = tester.getRect(
        find.byKey(const ValueKey('ticket-empty-state')),
      );
      expect((empty.center.dx - body.center.dx).abs(), lessThan(1));
      final contentCenter = body.center.dy + flapp.pageContentTopInset / 2;
      expect((empty.center.dy - contentCenter).abs(), lessThan(1));
      final drop = tester.widget<DropTarget>(find.byType(DropTarget));
      drop.onDragEntered!(
        DropEventDetails(
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
      await tester.pump();
      expect(find.text('Drop to import an authorization file'), findsOneWidget);
      drop.onDragExited!(
        DropEventDetails(
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
      await tester.pump();
      expect(find.text('Drop to import an authorization file'), findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox());
      achievements.dispose();
      extractions.dispose();
      library.dispose();
      tasks.dispose();
      settings.dispose();
      await tester.runAsync(() => directory.delete(recursive: true));
    }
  });
}
