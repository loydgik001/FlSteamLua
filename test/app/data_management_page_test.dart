import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/app/data_management_page.dart';
import 'package:fl_steam_lua/app/data_management_service.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/lan_transfer/lan_transfer_service.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

class _StorageLanService extends LanTransferService {
  _StorageLanService({
    required super.paths,
    required super.settings,
    required super.library,
    required super.tasks,
  });

  int clears = 0;

  @override
  Future<({int bytes, int files})> chunkCacheStats() async =>
      (bytes: 0, files: 0);

  @override
  Future<void> clearChunkCache() async {
    clears++;
  }
}

class _StorageServices extends AppServices {
  _StorageServices(super.paths) {
    _lan = _StorageLanService(
      paths: paths,
      settings: settings,
      library: library,
      tasks: tasks,
    );
    _storage = DataManagementService(
      paths: paths,
      setStorageBasePath: (path) async {
        await settings.setStorageBasePath(path);
        paths.configureBasePath(path);
      },
      beforeMove: () async {
        beforeMoves++;
        if (!moveStarted.isCompleted) moveStarted.complete();
        await moveGate?.future;
      },
      afterMove: () async => afterMoves++,
      lanCacheStats: _lan.chunkCacheStats,
      clearLanCache: _lan.clearChunkCache,
      clearMemoryCache: () {},
      clearImageCache: () {},
    );
  }

  late final _StorageLanService _lan;
  late final DataManagementService _storage;
  final moveStarted = Completer<void>();
  Completer<void>? moveGate;
  int beforeMoves = 0;
  int afterMoves = 0;

  @override
  DataManagementService get dataManagement => _storage;

  @override
  _StorageLanService get lanTransfer => _lan;

  @override
  void dispose() {
    super.lanTransfer.dispose();
    super.dispose();
  }
}

void main() {
  testWidgets('data management shows total and percentage breakdown', (
    tester,
  ) async {
    late Directory directory;
    late AppServices services;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp('flsteam-data-ui-');
      services = AppServices(AppPaths(p.join(directory.path, 'app')));
      await services.paths.initialize();
      await services.settings.set('language', 'en');
      final cache = File(services.paths.file('cache/sample.bin'));
      await cache.parent.create(recursive: true);
      await cache.writeAsBytes(List.filled(2048, 1));
      final data = File(services.paths.file('data/sample.bin'));
      await data.writeAsBytes(List.filled(1024, 2));
      final backup = File(
        services.paths.file('kernel-packages/backup/snapshot/core.dll'),
      );
      await backup.parent.create(recursive: true);
      await backup.writeAsBytes(List.filled(1024, 3));
      final package = File(
        services.paths.file('kernel-packages/packages/core.zip'),
      );
      await package.parent.create(recursive: true);
      await package.writeAsBytes(List.filled(8192, 4));
      await services.lanTransfer.shutdown();
    });
    tester.view.physicalSize = const Size(1100, 900);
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
          theme: appui.buildAppTheme(),
          home: DataManagementPage(services: services),
        ),
      );
      for (
        var attempt = 0;
        attempt < 100 &&
            find.text('Calculating storage usage').evaluate().isNotEmpty;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Storage usage'), findsOneWidget);
      expect(find.text('Storage locations'), findsOneWidget);
      expect(find.text('50%'), findsWidgets);
      expect(find.text('25%'), findsWidgets);
      expect(find.text('4.00 KB'), findsOneWidget);
      expect(find.text('3 files'), findsOneWidget);
      expect(find.byKey(const ValueKey('storage-location-cache')), findsOne);
      expect(find.byKey(const ValueKey('storage-location-data')), findsOne);
      final backupRow = find.byKey(
        const ValueKey('storage-location-kernel-backups'),
      );
      expect(backupRow, findsOneWidget);
      expect(
        find.descendant(
          of: backupRow,
          matching: find.text(localizationsFor('en').kernelOperationBackups),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: backupRow, matching: find.byType(ui.PopupAnchor)),
        findsNothing,
      );
      expect(
        tester.widget<ui.DecorationListItem>(backupRow).onPressed,
        isNotNull,
      );
      expect(
        find.descendant(
          of: backupRow,
          matching: find.textContaining(
            services.paths.file(p.join('kernel-packages', 'backup')),
          ),
        ),
        findsOneWidget,
      );
      expect(appStorageDirectories, isNot(contains('kernel-backups')));

      void expectStorageLayout() {
        final overview = find.ancestor(
          of: find.text('Storage usage'),
          matching: find.byType(ui.Card),
        );
        final content = find.byWidget(tester.widget<ui.Card>(overview).child);
        final bar = find.byKey(const ValueKey('storage-usage-bar'));
        double valueRight(String name, String value) => tester
            .getTopRight(
              find.descendant(
                of: find.byKey(ValueKey('storage-location-$name')),
                matching: find.text(value),
              ),
            )
            .dx;
        expect(
          {
            'bar width': tester.getSize(bar).width,
            'number column offset':
                valueRight('cache', '50%') - valueRight('data', '25%'),
          },
          {
            'bar width': closeTo(tester.getSize(content).width, .01),
            'number column offset': closeTo(0, .01),
          },
        );
        expect(tester.takeException(), isNull);
      }

      expectStorageLayout();
      tester.view.physicalSize = const Size(600, 900);
      await tester.pump();
      expectStorageLayout();

      final clear = find.byKey(const ValueKey('storage-clear-cache'));
      expect(
        tester.widget<flapp.DashboardIconButton>(clear).tooltip,
        startsWith('Clear cache ·'),
      );
      await tester.scrollUntilVisible(
        find.text('Cleanup'),
        400,
        scrollable: _pageScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Cleanup'), findsOneWidget);
      await tester.tap(clear);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.textContaining(
          'Resuming these transfers will require retransmission.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      for (
        var attempt = 0;
        attempt < 50 && services.tasks.runningCount > 0;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 300));
      expect(services.tasks.tasks.first.status, TaskStatus.failed);
      expect(services.tasks.tasks.first.error.toString(), contains('closed'));
      expect(
        await tester.runAsync(
          () => File(services.paths.file('cache/sample.bin')).exists(),
        ),
        isTrue,
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      services.dispose();
      await tester.runAsync(() => directory.delete(recursive: true));
    }
  });

  testWidgets('clearing cache preserves counted kernel operation backups', (
    tester,
  ) async {
    late Directory directory;
    late _StorageServices services;
    late File backup;
    late File cache;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp(
        'flsteam-kernel-backups-',
      );
      services = _StorageServices(AppPaths(p.join(directory.path, 'app')));
      await services.paths.initialize();
      cache = File(services.paths.file('cache/temporary.bin'));
      await cache.writeAsBytes(List.filled(2048, 1));
      backup = File(
        services.paths.file('kernel-packages/backup/fixture/core.dll'),
      );
      await backup.parent.create(recursive: true);
      await backup.writeAsBytes(List.filled(1024, 2));
    });
    await tester.binding.setSurfaceSize(const Size(1100, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    try {
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme(),
          home: DataManagementPage(services: services),
        ),
      );
      for (
        var attempt = 0;
        attempt < 100 &&
            find.text('Calculating storage usage').evaluate().isNotEmpty;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      final clear = find.byKey(const ValueKey('storage-clear-cache'));
      await tester.tap(clear);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Confirm'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await _waitPageReady(tester, services);
      await tester.pumpAndSettle();
      expect(services.lanTransfer.clears, 1);
      expect(services.tasks.tasks.single.status, TaskStatus.succeeded);
      expect(await tester.runAsync(cache.exists), isFalse);
      expect(await tester.runAsync(backup.readAsBytes), List.filled(1024, 2));
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      services.dispose();
      await tester.runAsync(() => directory.delete(recursive: true));
    }
  });

  testWidgets(
    'one base path controls storage and every folder opens directly',
    (tester) async {
      final fixture = await _DataPageFixture.create(tester);
      final opened = <String>[];
      await fixture.mount(
        tester,
        folderOpener: (path) async {
          opened.add(path);
          return true;
        },
      );
      Future<void> openTarget(Finder target) async {
        await Scrollable.ensureVisible(tester.element(target), alignment: .5);
        await tester.pumpAndSettle();
        final previous = opened.length;
        await tester.tap(target);
        for (
          var attempt = 0;
          attempt < 50 && opened.length == previous;
          attempt++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        expect(opened.length, previous + 1);
      }

      final base = find.byKey(const ValueKey('storage-base-path'));
      expect(base, findsOneWidget);
      expect(
        find.descendant(of: base, matching: find.text('Base path')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: base, matching: find.text(fixture.source)),
        findsOneWidget,
      );
      expect(find.byType(ui.PopupAnchor), findsNothing);
      expect(find.byTooltip('Manage'), findsNothing);

      final root = find.byKey(const ValueKey('storage-open-root'));
      await tester.ensureVisible(root);
      await openTarget(root);
      expect(opened, [fixture.source]);
      for (final category in storageCategories) {
        final row = find.byKey(ValueKey('storage-location-$category'));
        await tester.scrollUntilVisible(row, 300, scrollable: _pageScroll);
        await tester.ensureVisible(row);
        await tester.pump();
        final open = find.descendant(
          of: row,
          matching: find.byWidgetPredicate(
            (widget) => widget is IconButton && widget.tooltip == 'Open folder',
          ),
        );
        expect(open, findsOneWidget);
        final icon = tester.widget<IconButton>(open);
        expect((icon.icon as ui.GlyphIcon).glyph, flapp.AppGlyphs.openExternal);
        expect(icon.onPressed, isNotNull);
        await openTarget(open);
        expect(
          opened.last,
          fixture.services.dataManagement.storageLocation(category),
        );
        await openTarget(row);
        expect(
          opened.last,
          fixture.services.dataManagement.storageLocation(category),
        );
        expect(
          opened.length,
          1 + (storageCategories.indexOf(category) + 1) * 2,
        );
      }
      expect(fixture.services.tasks.tasks, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final cancelPicker in [true, false]) {
    testWidgets(
      '${cancelPicker ? 'picker' : 'confirmation'} cancellation keeps the base path',
      (tester) async {
        final fixture = await _DataPageFixture.create(tester);
        String? pickedFrom;
        await fixture.mount(
          tester,
          pickBasePath: (current) async {
            pickedFrom = current;
            return cancelPicker ? null : fixture.destination;
          },
        );
        await _tapBasePath(tester);
        if (!cancelPicker) {
          expect(find.byType(ui.AlertDialog), findsOneWidget);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
        }
        expect(pickedFrom, fixture.source);
        expect(fixture.services.paths.root, fixture.source);
        expect(fixture.services.tasks.tasks, isEmpty);
        expect(fixture.services.beforeMoves, 0);
        expect(await tester.runAsync(fixture.sample.exists), isTrue);
        expect(
          await tester.runAsync(() => Directory(fixture.destination).exists()),
          isFalse,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'base path migration moves all data and refreshes every location',
    (tester) async {
      final fixture = await _DataPageFixture.create(tester);
      final services = fixture.services;
      services.moveGate = Completer<void>();
      await fixture.mount(
        tester,
        pickBasePath: (_) async => fixture.destination,
      );
      await _tapBasePath(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text('Confirm'));
        await services.moveStarted.future;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(services.tasks.runningCount, 1);
      expect(
        services.tasks.tasks.single.title,
        localizationsFor('en').moveStorageData(localizationsFor('en').appData),
      );
      var otherActionExecuted = false;
      await expectLater(
        services.tasks.run('other', (_) async {
          otherActionExecuted = true;
        }),
        throwsA(isA<TaskExclusiveException>()),
      );
      expect(otherActionExecuted, isFalse);
      expect(services.tasks.tasks, hasLength(1));
      expect(services.tasks.runningCount, 1);
      for (final key in [
        'storage-base-path',
        'storage-open-root',
        ...storageCategories.map((name) => 'storage-location-$name'),
      ]) {
        final finder = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(finder, 300, scrollable: _pageScroll);
        await tester.ensureVisible(finder);
        await tester.pump();
        final row = tester.widget<ui.DecorationListItem>(finder);
        expect(row.onPressed, isNull);
        expect(row.onPressed, isNull);
        for (final icon in tester.widgetList<IconButton>(
          find.descendant(of: finder, matching: find.byType(IconButton)),
        )) {
          expect(icon.onPressed, isNull);
        }
      }
      services.moveGate!.complete();
      await fixture.waitReady(tester);
      expect(services.tasks.tasks.single.status, TaskStatus.succeeded);
      expect(services.paths.root, fixture.destination);
      expect(services.settings.storageBasePath, fixture.destination);
      expect(services.beforeMoves, 1);
      expect(services.afterMoves, 1);
      expect(await tester.runAsync(fixture.sample.exists), isFalse);
      expect(
        await tester.runAsync(
          () =>
              File(p.join(fixture.destination, 'custom', 'keep.txt'))
                  .readAsString(),
        ),
        'fixture outside counted categories',
      );
      for (final category in storageCategories) {
        final row = find.byKey(ValueKey('storage-location-$category'));
        await tester.scrollUntilVisible(row, 300, scrollable: _pageScroll);
        final widget = tester.widget<ui.DecorationListItem>(row);
        expect(widget.onPressed, isNotNull);
        expect(
          (widget.subtitle as Text).data,
          contains(services.dataManagement.storageLocation(category)),
        );
        expect((widget.subtitle as Text).data, contains(fixture.destination));
        expect((widget.subtitle as Text).data, isNot(contains(fixture.source)));
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('cancelling a migration keeps the original root and files', (
    tester,
  ) async {
    final fixture = await _DataPageFixture.create(tester);
    final services = fixture.services;
    services.moveGate = Completer<void>();
    await fixture.mount(tester, pickBasePath: (_) async => fixture.destination);
    await _tapBasePath(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('Confirm'));
      await services.moveStarted.future;
    });
    final task = services.tasks.tasks.single;
    services.tasks.cancel(task.id);
    services.moveGate!.complete();
    await fixture.waitReady(tester);
    expect(task.status, TaskStatus.cancelled);
    expect(services.paths.root, fixture.source);
    expect(
      await tester.runAsync(fixture.sample.readAsString),
      'fixture outside counted categories',
    );
    expect(find.byKey(const ValueKey('storage-base-path')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _tapBasePath(WidgetTester tester) async {
  final row = find.byKey(const ValueKey('storage-base-path'));
  await tester.ensureVisible(row);
  await tester.runAsync(() async {
    await tester.tap(row);
    await Future<void>.delayed(const Duration(milliseconds: 40));
  });
  await tester.pumpAndSettle();
}

Finder get _pageScroll => find
    .descendant(
      of: find.byType(DataManagementPage),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _waitPageReady(WidgetTester tester, AppServices services) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    final scaffold = tester.widget<flapp.AppScaffold>(
      find.descendant(
        of: find.byType(DataManagementPage),
        matching: find.byType(flapp.AppScaffold),
      ),
    );
    if (services.tasks.runningCount == 0 && !scaffold.isLoading) {
      await tester.pump(const Duration(milliseconds: 300));
      return;
    }
  }
  fail('The data management page did not finish its storage operation.');
}

class _DataPageFixture {
  _DataPageFixture(
    this.directory,
    this.services,
    this.source,
    this.destination,
    this.sample,
  );

  final Directory directory;
  final _StorageServices services;
  final String source;
  final String destination;
  final File sample;

  static Future<_DataPageFixture> create(WidgetTester tester) async {
    late _DataPageFixture fixture;
    await tester.runAsync(() async {
      final directory = await Directory.systemTemp.createTemp(
        'storage-base-page-',
      );
      final source = p.join(directory.path, 'app');
      final services = _StorageServices(AppPaths(source));
      await services.paths.initialize();
      await services.settings.set('language', 'en');
      for (final category in appStorageDirectories) {
        await File(services.paths.file(p.join(category, 'sample.bin')))
            .writeAsBytes(List.filled(1024, 1));
      }
      final sample = File(services.paths.file('custom/keep.txt'));
      await sample.parent.create(recursive: true);
      await sample.writeAsString('fixture outside counted categories');
      fixture = _DataPageFixture(
        directory,
        services,
        source,
        p.join(directory.path, 'relocated'),
        sample,
      );
    });
    tester.view.physicalSize = const Size(1100, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() async {
      if (fixture.services.tasks.runningCount > 0) {
        fixture.services.tasks.requestCancellation();
        if (fixture.services.moveGate?.isCompleted == false) {
          fixture.services.moveGate!.complete();
        }
        await tester.pump();
        await tester.runAsync(
          () => fixture.services.tasks.cancelAndWait().timeout(
            const Duration(seconds: 3),
          ),
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
      fixture.services.dispose();
      await tester.runAsync(() => fixture.directory.delete(recursive: true));
    });
    return fixture;
  }

  Future<void> mount(
    WidgetTester tester, {
    Future<bool> Function(String)? folderOpener,
    Future<String?> Function(String)? pickBasePath,
  }) async {
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: flapp.StatusManager(
          child: DataManagementPage(
            services: services,
            folderOpener: folderOpener ?? (_) async => true,
            pickBasePath: pickBasePath,
          ),
        ),
      ),
    );
    await waitReady(tester);
  }

  Future<void> waitReady(WidgetTester tester) =>
      _waitPageReady(tester, services);
}
