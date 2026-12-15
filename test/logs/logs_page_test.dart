import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/logs/app_log_service.dart';
import 'package:fl_steam_lua/features/logs/log_entry.dart';
import 'package:fl_steam_lua/features/logs/log_service.dart';
import 'package:fl_steam_lua/features/logs/logs_page.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

const _applicationMessage = 'Application startup ready';
const _kernelMessage = 'Kernel manifest ready';
const _warningMessage = 'Kernel retry pending';
const _cloudMessage = '[CloudStorage] Cloud upload complete';
const _detailMessage =
    'Import failed while reading the selected archive\n'
    'The full diagnostic continues on a second line.\n'
    'Final detail: keep every line when copying.';

class _CountingLogEntry extends LogEntry {
  _CountingLogEntry(int index)
    : super(
        id: 'counting-$index',
        source: LogSource.application,
        time: '2026-12-05T00:00:00Z',
        level: index == 1999 ? LogLevel.error : LogLevel.info,
        module: 'fixture',
        message: index == 1999 ? 'unique needle' : 'routine event $index',
        filePath: 'fixture.log',
      );

  int textReads = 0;

  @override
  String get text {
    textReads++;
    return super.text;
  }
}

class _CountingLogService extends LogService {
  _CountingLogService({
    required super.application,
    required super.kernelRoot,
    required super.steamRoot,
    required List<LogEntry> entries,
  }) : _entries = List.unmodifiable(entries);

  List<LogEntry> _entries;

  @override
  List<LogEntry> get entries => _entries;

  @override
  void start() {}

  @override
  void stop() {}

  void emitChanged() => notifyListeners();

  void append(LogEntry entry) {
    _entries = List.unmodifiable([..._entries, entry]);
    notifyListeners();
  }
}

class _LogsFixture {
  _LogsFixture(this.root, this.application, this.logs, this.kernel, this.cloud);

  final Directory root;
  final AppLogService application;
  final LogService logs;
  final File kernel;
  final File cloud;

  File get applicationFile =>
      File(application.paths.file('logs/application.jsonl'));

  static Future<_LogsFixture> create() async {
    final root = await Directory.systemTemp.createTemp('fl-logs-page-');
    final steam = Directory(p.join(root.path, 'Steam'));
    final kernel = File(p.join(steam.path, 'opensteamtool', 'main.log'));
    await kernel.parent.create(recursive: true);
    await kernel.writeAsString(
      '[2026-11-29 12:00:00] [info] $_kernelMessage\n'
      '[2026-11-29 12:00:01] [warn] $_warningMessage\n',
      flush: true,
    );
    final cloud = File(p.join(steam.path, 'cloud_redirect.log'));
    await cloud.writeAsString(
      '[12:00:02] [info] $_cloudMessage\n',
      flush: true,
    );
    final application = AppLogService(
      paths: AppPaths(p.join(root.path, 'app')),
    );
    await application.initialize();
    application.record(LogLevel.info, 'startup', _applicationMessage);
    application.record(LogLevel.error, 'archive-import', _detailMessage);
    await application.flush();
    final logs = LogService(
      application: application,
      kernelRoot: () => steam.path,
      steamRoot: () => steam.path,
    );
    await logs.refresh();
    return _LogsFixture(root, application, logs, kernel, cloud);
  }

  Future<void> close() async {
    logs.stop();
    await logs.refresh();
    logs.dispose();
    await application.flush();
    await application.close();
    application.dispose();
    await root.delete(recursive: true);
  }
}

void main() {
  final texts = localizationsFor('en');

  Future<void> withFixture(
    WidgetTester tester,
    Future<void> Function(_LogsFixture fixture) body, {
    Size size = const Size(1280, 900),
    double textScale = 1,
    Locale locale = const Locale('en'),
  }) async {
    late _LogsFixture fixture;
    await tester.runAsync(() async => fixture = await _LogsFixture.create());
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    try {
      // Start and finish the page's initial file poll in the real async zone.
      // Later file changes are refreshed explicitly, keeping UI time deterministic.
      await tester.runAsync(() async {
        await tester.pumpWidget(
          TestApp(
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: appLocalizationsDelegates,
            theme: appui.buildAppTheme().copyWith(
              platform: TargetPlatform.windows,
            ),
            builder: (context, child) => flapp.StatusManager(child: child!),
            home: LogsPage(service: fixture.logs),
          ),
        );
        fixture.logs.stop();
        await fixture.logs.refresh();
      });
      await tester.pumpAndSettle();
      await body(fixture);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(fixture.close);
    }
  }

  Finder entriesView() => find.byKey(const ValueKey('log-entries'));

  void expectTableAligned(WidgetTester tester) {
    final header = tester.getRect(
      find.descendant(
        of: find.byType(ui.TableColumnResizer),
        matching: find.byType(ui.TableCells),
      ),
    );
    final firstRow = find.byType(flapp.RecordTableRow).first;
    final row = tester.getRect(
      find.descendant(of: firstRow, matching: find.byType(ui.TableCells)),
    );
    expect(row.left, closeTo(header.left, .01));
    expect(row.right, closeTo(header.right, .01));
    final bar = tester.getRect(
      find.ancestor(of: entriesView(), matching: find.byType(ui.Scrollbar)),
    );
    expect(bar.right, greaterThanOrEqualTo(row.right));
  }

  Future<void> chooseFilter(WidgetTester tester, String label) async {
    await tester.tap(find.byKey(const ValueKey('log-filter-overflow')));
    await tester.pumpAndSettle();
    final action = find.descendant(
      of: find.byType(ui.PopupMenu),
      matching: find.text(label),
    );
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
  }

  testWidgets('desktop combines real sources and searches log contents', (
    tester,
  ) async {
    await withFixture(tester, (fixture) async {
      expect(fixture.logs.issues, isEmpty);
      expect(find.byType(flapp.RecordTableRow), findsNWidgets(5));
      for (final message in [
        _applicationMessage,
        _kernelMessage,
        _cloudMessage,
      ]) {
        expect(find.text(message), findsOneWidget);
      }
      expect(
        tester.getTopLeft(find.byType(ui.TableColumnResizer)).dy,
        greaterThanOrEqualTo(flapp.pageContentTopInset),
      );
      expectTableAligned(tester);

      await tester.tap(find.byKey(const ValueKey('toolbar-search-button')));
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byType(ui.SearchField),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, 'kernel retry');
      await tester.pumpAndSettle();
      expect(find.byType(flapp.RecordTableRow), findsOneWidget);
      expect(find.text(_warningMessage), findsOneWidget);
      await tester.enterText(field, 'absent-event-9384');
      await tester.pumpAndSettle();
      expect(find.text(texts.logsNoMatches), findsOneWidget);
      await tester.enterText(field, '');
      await tester.pumpAndSettle();
      expect(find.byType(flapp.RecordTableRow), findsNWidgets(5));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets(
    'large unfiltered logs skip text access and cached searches survive rebuilds',
    (tester) async {
      late Directory root;
      late AppLogService application;
      late SettingsStore settings;
      late _CountingLogService logs;
      final records = List.generate(2000, _CountingLogEntry.new);
      await tester.runAsync(() async {
        root = await Directory.systemTemp.createTemp('fl-large-logs-');
        application = AppLogService(paths: AppPaths(p.join(root.path, 'app')));
        settings = SettingsStore(application.paths);
        logs = _CountingLogService(
          application: application,
          kernelRoot: () => '',
          steamRoot: () => '',
          entries: records,
        );
      });
      addTearDown(() async {
        logs.dispose();
        settings.dispose();
        application.dispose();
        await root.delete(recursive: true);
      });
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme().copyWith(
            platform: TargetPlatform.windows,
          ),
          home: LogsPage(service: logs, settings: settings),
        ),
      );
      await tester.pumpAndSettle();

      int textReads() => records.fold(0, (sum, entry) => sum + entry.textReads);

      expect(textReads(), 0);
      expect(find.byType(flapp.RecordTableRow).evaluate().length, lessThan(80));
      expect(
        identical(
          tester
              .widget<flapp.RecordTableFrame<LogEntry>>(
                find.byType(flapp.RecordTableFrame<LogEntry>),
              )
              .items,
          logs.entries,
        ),
        isTrue,
      );

      final scaffold = tester.widget<flapp.AppScaffold>(
        find.byType(flapp.AppScaffold),
      );
      scaffold.searchState!.onSearch('unique needle');
      await tester.pumpAndSettle();
      expect(textReads(), 2000);
      expect(find.byType(flapp.RecordTableRow), findsOneWidget);

      await tester.runAsync(() => settings.set('theme', 'dark'));
      await tester.pumpAndSettle();
      expect(textReads(), 2000);

      await tester.tap(find.text(texts.logFilterCount(texts.logsError, 1)));
      await tester.pumpAndSettle();
      expect(textReads(), 2001);
      expect(find.byType(flapp.RecordTableRow), findsOneWidget);

      logs.emitChanged();
      await tester.pumpAndSettle();
      expect(textReads(), 2001);

      await tester.tap(find.text(texts.logsSource));
      await tester.pumpAndSettle();
      final pausedTable = tester.widget<flapp.RecordTableFrame<LogEntry>>(
        find.byType(flapp.RecordTableFrame<LogEntry>),
      );
      logs.append(_CountingLogEntry(2000));
      await tester.pumpAndSettle();
      expect(
        identical(
          tester.widget<flapp.RecordTableFrame<LogEntry>>(
            find.byType(flapp.RecordTableFrame<LogEntry>),
          ),
          pausedTable,
        ),
        isTrue,
      );
      expect(textReads(), 2001);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('level tabs combine with source and multi-level filters', (
    tester,
  ) async {
    final zh = localizationsFor('zh');
    await withFixture(
      tester,
      (_) async {
        final tabs = find.byKey(const ValueKey('log-level-tabs'));
        expect(
          tester.getTopLeft(tabs).dy,
          greaterThanOrEqualTo(flapp.pageContentTopInset),
        );
        final all = find.text(zh.logFilterCount(zh.all, 5));
        expect(all, findsOneWidget);
        await chooseFilter(tester, zh.kernel);
        expect(find.byType(flapp.RecordTableRow), findsNWidgets(2));
        expect(find.text(_applicationMessage), findsNothing);
        expect(find.text(_cloudMessage), findsNothing);
        await tester.tap(find.text(zh.logFilterCount(zh.logsWarning, 1)));
        await tester.pumpAndSettle();
        expect(find.byType(flapp.RecordTableRow), findsOneWidget);
        expect(find.text(_warningMessage), findsOneWidget);
        expect(find.text(_kernelMessage), findsNothing);

        await chooseFilter(tester, zh.logsInfo);
        expect(find.byType(flapp.RecordTableRow), findsNWidgets(2));
        await chooseFilter(tester, zh.logsInfo);
        expect(find.byType(flapp.RecordTableRow), findsOneWidget);
        await tester.tap(all);
        await tester.pumpAndSettle();
        expect(find.text(_kernelMessage), findsOneWidget);
        await chooseFilter(tester, zh.kernel);
        expect(find.byType(flapp.RecordTableRow), findsNWidgets(5));
        expect(tester.takeException(), isNull);
      },
      size: const Size(1000, 900),
      locale: const Locale('zh'),
    );
  });

  testWidgets('row details preserve multiline text and copy the full record', (
    tester,
  ) async {
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await withFixture(tester, (fixture) async {
      final entry = fixture.logs.entries.singleWhere(
        (entry) => entry.message == _detailMessage,
      );
      await tester.tap(find.byKey(ValueKey(entry.id)));
      await tester.pumpAndSettle();
      final sheet = find.byType(flapp.SideSheetScaffold);
      expect(sheet, findsOneWidget);
      expect(
        find.descendant(of: sheet, matching: find.text(_detailMessage)),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: sheet,
          matching: find.byTooltip(
            ui.UiLocalizations.of(tester.element(sheet)).copy,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(copied, entry.text);
      expect(find.text(texts.logsCopied), findsOneWidget);
    });
  });

  testWidgets(
    'clearing sorted logs preserves files and follows later records',
    (tester) async {
      await withFixture(tester, (fixture) async {
        final originals = <String, List<int>>{};
        await tester.runAsync(() async {
          for (final file in [
            fixture.applicationFile,
            fixture.kernel,
            fixture.cloud,
          ]) {
            originals[file.path] = await file.readAsBytes();
          }
        });
        await tester.tap(find.text(texts.logsTime));
        await tester.pumpAndSettle();
        expect(find.byTooltip(texts.logsFollow), findsOneWidget);
        await tester.tap(find.byTooltip(texts.logsClearView));
        await tester.pumpAndSettle();
        expect(find.text(texts.logsEmpty), findsOneWidget);

        await tester.runAsync(() async {
          await fixture.logs.refresh();
          for (final original in originals.entries) {
            expect(await File(original.key).readAsBytes(), original.value);
          }
        });
        await tester.pumpAndSettle();
        expect(find.text(texts.logsEmpty), findsOneWidget);

        await tester.runAsync(() async {
          await fixture.kernel.writeAsString(
            '[2026-11-29 12:00:03] [info] New kernel entry\n',
            mode: FileMode.append,
            flush: true,
          );
          fixture.application.record(LogLevel.info, 'later', 'New app entry');
          await fixture.application.flush();
          await fixture.logs.refresh();
        });
        await tester.pumpAndSettle();
        expect(find.text('New kernel entry'), findsOneWidget);
        expect(find.text('New app entry'), findsOneWidget);
        expect(find.text(_kernelMessage), findsNothing);
        expect(find.text(_applicationMessage), findsNothing);
      });
    },
  );

  testWidgets(
    'pause keeps the displayed snapshot and resume follows new logs',
    (tester) async {
      await withFixture(tester, (fixture) async {
        await tester.runAsync(() async {
          for (var index = 0; index < 40; index++) {
            fixture.application.record(
              LogLevel.info,
              'stream',
              'Stream $index',
            );
          }
          await fixture.application.flush();
        });
        await tester.pumpAndSettle();
        final controller = tester.widget<ListView>(entriesView()).controller!;
        expect(controller.position.maxScrollExtent, greaterThan(0));
        expect(find.text('Stream 39'), findsOneWidget);
        await tester.tap(find.byTooltip(texts.logsPause));
        await tester.pumpAndSettle();
        final pausedOffset = controller.offset;

        await tester.runAsync(() async {
          fixture.application.record(
            LogLevel.info,
            'stream',
            'Arrived while paused',
          );
          await fixture.application.flush();
          await fixture.logs.refresh();
        });
        await tester.pumpAndSettle();
        expect(fixture.logs.entries.last.message, 'Arrived while paused');
        expect(find.text('Arrived while paused'), findsNothing);
        expect(controller.offset, pausedOffset);
        await tester.tap(find.byTooltip(texts.logsFollow));
        await tester.pumpAndSettle();
        expect(find.text('Arrived while paused'), findsOneWidget);
        expect(
          controller.offset,
          closeTo(controller.position.maxScrollExtent, 0.5),
        );
        await tester.tap(find.text(texts.logsSource));
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          fixture.application.record(
            LogLevel.info,
            'stream',
            'Arrived while sorted',
          );
          await fixture.application.flush();
        });
        await tester.pumpAndSettle();
        expect(find.text('Arrived while sorted'), findsNothing);
        await tester.tap(find.byTooltip(texts.logsFollow));
        await tester.pumpAndSettle();
        expect(find.text('Arrived while sorted'), findsOneWidget);
      });
    },
  );

  testWidgets(
    'narrow and enlarged text layouts keep records below the toolbar',
    (tester) async {
      await withFixture(
        tester,
        (_) async {
          expect(find.byType(flapp.RecordTableRow), findsNothing);
          expect(find.byType(flapp.RecordListItem), findsWidgets);
          expect(
            tester.getTopLeft(entriesView()).dy,
            greaterThanOrEqualTo(flapp.pageContentTopInset),
          );
          final picker = find.byKey(const ValueKey('log-level-picker'));
          expect(
            tester.getTopLeft(picker).dy,
            greaterThanOrEqualTo(flapp.pageContentTopInset),
          );
          expect(tester.getBottomRight(picker).dx, lessThanOrEqualTo(520));
          await tester.tap(picker);
          await tester.pumpAndSettle();
          final warning = find.descendant(
            of: find.byType(ui.PopupMenu),
            matching: find.text(texts.logsWarning),
          );
          await tester.ensureVisible(warning);
          await tester.tap(warning);
          await tester.pumpAndSettle();
          expect(find.byType(flapp.RecordListItem), findsOneWidget);
          expect(find.text(_warningMessage), findsOneWidget);
          expect(tester.takeException(), isNull);

          tester.view.physicalSize = const Size(900, 1000);
          await tester.pumpAndSettle();
          expect(find.byType(flapp.RecordTableRow), findsOneWidget);
          expectTableAligned(tester);
          expect(picker, findsOneWidget);
          tester.platformDispatcher.textScaleFactorTestValue = 1;
          await tester.pumpAndSettle();
          expect(picker, findsNothing);
          final tabs = tester.widget<ui.SegmentedControl<LogLevel?>>(
            find.byKey(const ValueKey('log-level-tabs')),
          );
          expect(tabs.value, LogLevel.warning);
          await tester.tap(find.text(texts.logFilterCount(texts.all, 5)));
          await tester.pumpAndSettle();
          expect(find.byType(flapp.RecordTableRow), findsNWidgets(5));
          expectTableAligned(tester);
          expect(tester.takeException(), isNull);
        },
        size: const Size(520, 1000),
        textScale: 1.8,
      );
    },
  );
}
