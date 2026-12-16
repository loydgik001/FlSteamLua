import 'dart:io';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/task_panel.dart';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/tools/lua_extraction_history_sheet.dart';
import 'package:fl_steam_lua/features/tools/lua_extraction_page.dart';
import 'package:fl_steam_lua/features/tools/lua_extraction_service.dart';
import 'package:fl_steam_lua/features/tools/extraction/extraction_activity.dart';
import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as ui;

import '../helpers/prism_test_app.dart';

class _PageExtractions extends LuaExtractionService {
  _PageExtractions({
    required super.paths,
    required super.settings,
    required super.tasks,
    required super.library,
  });
  final submissions = <({List<int> ids, String? account})>[];
  final running = <TaskContext>[];
  @override
  String get currentAccountName => 'current-user';
  @override
  List<String> get savedAccountNames => ['other-user'];
  @override
  Future<void> refreshAccounts() async {}
  @override
  Future<void> load() async {}
  @override
  int submit(
    List<int> appIds, {
    String? accountName,
    LuaExtractionOptions options = const LuaExtractionOptions(),
  }) {
    submissions.add((ids: List.of(appIds), account: accountName));
    for (final id in appIds) {
      running.add(
        tasks.begin(
          'Extract $id',
          appId: id,
          activity: ExtractionActivity(ExtractionContent.lua),
        ),
      );
    }
    return appIds.length;
  }
}

class _HistoryExtractions extends LuaExtractionService {
  _HistoryExtractions({
    required super.paths,
    required super.settings,
    required super.tasks,
    required super.library,
    required this.history,
  });

  final List<LuaExtractionRecord> history;

  @override
  List<LuaExtractionRecord> get records => history;

  @override
  Future<void> load() async {}
}

void main() {
  late Directory directory;
  late SettingsStore settings;
  late LibraryService library;
  late TaskCenter tasks;
  late _PageExtractions service;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('lua-extraction-page-');
    final paths = AppPaths(directory.path);
    settings = SettingsStore(paths);
    library = LibraryService(paths: paths, settings: settings);
    tasks = TaskCenter();
    service = _PageExtractions(
      paths: paths,
      settings: settings,
      tasks: tasks,
      library: library,
    );
  });
  tearDown(() async {
    service.dispose();
    tasks.dispose();
    library.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  testWidgets(
    'history rows keep their geometry when toggling batch management',
    (tester) async {
      tester.view.physicalSize = const Size(800, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final records = [
        for (final appId in [457140, 701160])
          LuaExtractionRecord(
            id: '$appId-0',
            appId: appId,
            appName: appId == 457140
                ? 'Oxygen Not Included'
                : 'Kingdom Two Crowns',
            accountName: 'fixture-account',
            createdAt: DateTime.utc(2026, 12, 16),
            keyCount: 6,
            files: ['$appId.lua', '${appId}_1.manifest'],
            warnings: appId == 457140
                ? List.generate(18, (index) => 'Fixture warning $index')
                : const [],
            options: const LuaExtractionOptions(),
          ),
      ];
      final history = _HistoryExtractions(
        paths: settings.paths,
        settings: settings,
        tasks: tasks,
        library: library,
        history: records,
      );
      try {
        await tester.pumpWidget(
          TestApp(
            locale: const Locale('zh'),
            home: Builder(
              builder: (context) => TestPage(
                child: ui.TextButton(
                  onPressed: () => showLuaExtractionHistory(context, history),
                  child: const Text('open history'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open history'));
        await tester.pumpAndSettle();
        Finder row(LuaExtractionRecord record) =>
            find.byKey(ValueKey('lua-extraction-record-${record.id}'));
        final original = {
          for (final record in records) record.id: tester.getRect(row(record)),
        };
        final texts = localizationsFor('zh');
        await tester.tap(find.byTooltip(texts.manage));
        await tester.pumpAndSettle();
        for (final record in records) {
          expect(tester.getRect(row(record)), original[record.id]);
        }
        await tester.tap(row(records.first));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ui.Checkbox>(
                find.descendant(
                  of: row(records.first),
                  matching: find.byType(ui.Checkbox),
                ),
              )
              .value,
          isTrue,
        );
        await tester.tap(find.byTooltip(texts.done));
        await tester.pumpAndSettle();
        for (final record in records) {
          expect(tester.getRect(row(record)), original[record.id]);
        }
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        history.dispose();
      }
    },
  );
  testWidgets(
    'batch submission stays editable during extraction and account selection and history remain available',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      try {
        await tester.pumpWidget(
          TestApp(home: LuaExtractionPage(service: service)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final field = find.descendant(
          of: find.byKey(const ValueKey('lua-extraction-app-ids')),
          matching: find.byType(EditableText),
        );
        await tester.enterText(field, '10,20\n10');
        final submit = find.byKey(const ValueKey('lua-extraction-submit'));
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pump();
        expect(service.submissions.single.ids, [10, 20]);
        expect(service.submissions.single.account, isNull);
        expect(tasks.runningCount, 2);
        expect(tester.widget<EditableText>(field).controller.text, isEmpty);
        final account = find.byKey(const ValueKey('lua-extraction-account'));
        await tester.ensureVisible(account);
        await tester.tap(account);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('other-user').last);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(field, '30');
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pump();
        expect(service.submissions.last.ids, [30]);
        expect(service.submissions.last.account, 'other-user');
        expect(tasks.runningCount, 3);
        await tester.tap(find.byKey(const ValueKey('lua-extraction-history')));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(LuaExtractionHistorySheet), findsOneWidget);
        expect(service.submissions, hasLength(2));
        expect(tester.takeException(), isNull);
      } finally {
        for (final task in service.running) {
          tasks.complete(task);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  for (final style in ['stacked', 'sidebar']) {
    testWidgets('extraction feedback opens the configured $style task panel', (
      tester,
    ) async {
      await tester.runAsync(() => settings.set('taskPanelStyle', style));
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      try {
        await tester.pumpWidget(
          TestApp(
            home: LuaExtractionPage(service: service),
            builder: (context, child) => flapp.StatusManager(child: child!),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final field = find.descendant(
          of: find.byKey(const ValueKey('lua-extraction-app-ids')),
          matching: find.byType(EditableText),
        );
        await tester.enterText(field, '10');
        final submit = find.byKey(const ValueKey('lua-extraction-submit'));
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pump(const Duration(milliseconds: 500));
        final action = tester.widget<ui.TextButton>(
          find
              .ancestor(
                of: find.text('Tasks').last,
                matching: find.byType(ui.TextButton),
              )
              .first,
        );
        action.onPressed!();
        await tester.pump(const Duration(milliseconds: 600));
        final panel = tester.widget<TaskPanel>(find.byType(TaskPanel));
        expect(panel.sidebar, style == 'sidebar');
        expect(tester.takeException(), isNull);
      } finally {
        for (final task in service.running) {
          tasks.complete(task);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  }
}
