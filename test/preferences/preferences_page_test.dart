import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/preferences/preferences_controller.dart';
import 'package:fl_steam_lua/features/preferences/preferences_page.dart';
import 'package:fl_steam_lua/platform/desktop/startup_registration.dart';
import 'package:fl_steam_lua/platform/desktop/update_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _IdleTimer implements Timer {
  bool _active = true;
  @override
  void cancel() => _active = false;
  @override
  bool get isActive => _active;
  @override
  int get tick => 0;
}

class _BlockingSettings extends SettingsStore {
  _BlockingSettings(super.paths);

  Completer<void>? gate;
  String? failNextKey;

  @override
  Future<void> set(String key, Object? value) async {
    await gate?.future;
    if (failNextKey == key) {
      failNextKey = null;
      throw const FileSystemException('Preference write failed');
    }
    await super.set(key, value);
  }
}

void main() {
  late Directory directory;
  late AppPaths paths;
  late _BlockingSettings settings;
  late LibraryService library;
  late TaskCenter tasks;
  late PreferencesController controller;
  late List<List<String>> commands;
  Object? startupReadError;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('flsl-preferences-page-');
    paths = AppPaths(directory.path);
    await paths.initialize();
    settings = _BlockingSettings(paths);
    library = LibraryService(paths: paths, settings: settings);
    tasks = TaskCenter();
    commands = [];
    startupReadError = null;
    var startupEnabled = false;
    const executable = r'C:\Fixture\FlSteamLua.exe';
    controller = PreferencesController(
      paths: paths,
      settings: settings,
      library: library,
      tasks: tasks,
      periodicTimer: (_, callback) => _IdleTimer(),
      libraryRefresh: () async {},
      keyCacheUpdateDue: () async {},
      watchFiles: false,
      supportsStartup: true,
      startup: StartupRegistration(
        executable: executable,
        runner: (command, arguments) async {
          expect(command, 'reg.exe');
          commands.add(List.of(arguments));
          if (arguments.first == 'query' && startupReadError != null) {
            throw startupReadError!;
          }
          if (arguments.first == 'add') startupEnabled = true;
          if (arguments.first == 'delete') startupEnabled = false;
          return ProcessResult(
            1,
            arguments.first == 'query' && !startupEnabled ? 1 : 0,
            startupEnabled ? 'FlSteamLua    REG_SZ    "$executable"' : '',
            '',
          );
        },
      ),
      updateFactory: (_) =>
          throw StateError('No release repository is configured'),
    );
    await controller.initialize();
  });

  tearDown(() async {
    await controller.shutdown();
    controller.dispose();
    library.dispose();
    settings.dispose();
    tasks.dispose();
    await directory.delete(recursive: true);
  });

  Future<void> render(WidgetTester tester, Size size) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: settings,
        builder: (_, _) => TestApp(
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: resolveAppLocale(settings.language),
          builder: (_, child) => flapp.StatusManager(child: child!),
          home: PreferencesPage(controller: controller, settings: settings),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
    } else {
      await tester.ensureVisible(finder);
    }
    await tester.pumpAndSettle();
  }

  Future<void> changeSwitch(WidgetTester tester, String key, bool value) async {
    final finder = find.byKey(ValueKey(key));
    await reveal(tester, finder);
    final toggle = tester.widget<ui.Switch>(
      find.descendant(of: finder, matching: find.byType(ui.Switch)),
    );
    await tester.runAsync(() async {
      await (toggle.onChanged as dynamic)(value);
    });
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets(
    'pending settings animate their targets and leave unrelated rows usable',
    (tester) async {
      await render(tester, const Size(1100, 1100));
      final gate = Completer<void>();
      settings.gate = gate;
      settings.failNextKey = 'autoLibraryRefresh';
      ui.Switch toggle(String key) => tester.widget<ui.Switch>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(ui.Switch),
        ),
      );
      final control = toggle('auto-library-refresh');
      final operations = <Future<void>>[];
      try {
        await tester.runAsync(() async {
          operations.add((control.onChanged as dynamic)(false) as Future<void>);
        });
        await tester.pump();
        await tester.runAsync(() async {
          operations.add(
            (toggle('auto-key-cache-update').onChanged as dynamic)(true)
                as Future<void>,
          );
        });
        await tester.pump(const Duration(milliseconds: 100));

        expect(toggle('auto-library-refresh').value, isFalse);
        expect(toggle('auto-key-cache-update').value, isTrue);
        expect(controller.autoRefresh, isTrue);
        expect(controller.autoKeyCacheUpdate, isFalse);
        expect(toggle('auto-update-check').onChanged, isNotNull);
        expect(find.byType(ui.LinearProgressIndicator), findsNothing);
      } finally {
        await tester.runAsync(() async {
          if (!gate.isCompleted) gate.complete();
          await Future.wait(operations);
        });
      }
      await tester.pumpAndSettle();
      expect(toggle('auto-library-refresh').value, isTrue);
      expect(toggle('auto-key-cache-update').value, isTrue);
      expect(controller.autoKeyCacheUpdate, isTrue);
      expect(
        find.text(localizationsFor('zh').fileOperationFailedHint),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'preference switches save real settings and use the injected startup action',
    (tester) async {
      await render(tester, const Size(1000, 1000));
      expect(find.text('后台与启动'), findsOneWidget);
      expect(commands.map((arguments) => arguments.first), ['query']);
      expect(tasks.tasks, isEmpty);
      await changeSwitch(tester, 'auto-library-refresh', false);
      await changeSwitch(tester, 'auto-update-check', false);
      expect(find.byKey(const ValueKey('app-update-interval')), findsOneWidget);
      await changeSwitch(tester, 'auto-kernel-update-check', false);
      await changeSwitch(tester, 'auto-steam-signature-update-check', false);
      expect(
        find.byKey(const ValueKey('kernel-update-interval')),
        findsOneWidget,
      );
      await changeSwitch(tester, 'auto-cloud-plugin-update-check', false);
      expect(
        find.byKey(const ValueKey('cloud-plugin-update-interval')),
        findsOneWidget,
      );
      await changeSwitch(tester, 'auto-key-cache-update', true);
      expect(settings.minimizeToTray, isTrue);
      await changeSwitch(tester, 'tray-switch', false);
      expect(settings.minimizeToTray, isFalse);
      await changeSwitch(tester, 'startup-switch', true);
      expect(settings.rememberLastTab, isFalse);
      await changeSwitch(tester, 'remember-last-tab', true);
      final loaded = SettingsStore(paths);
      await tester.runAsync(loaded.load);
      expect(loaded.get<bool>('autoLibraryRefresh', true), isFalse);
      expect(loaded.get<bool>('autoCheckUpdates', true), isFalse);
      expect(loaded.get<bool>('autoCheckKernelUpdate', true), isFalse);
      expect(loaded.get<bool>('autoCheckSteamSignatureUpdate', true), isFalse);
      expect(loaded.get<bool>('autoCheckCloudPluginUpdate', true), isFalse);
      expect(loaded.get<bool>('autoUpdateKeyCache', false), isTrue);
      expect(loaded.minimizeToTray, isFalse);
      expect(loaded.rememberLastTab, isTrue);
      loaded.dispose();
      expect(controller.startupEnabled, isTrue);
      expect(
        commands.where((arguments) => arguments.first == 'add'),
        hasLength(1),
      );
      expect(tasks.tasks.single.status, TaskStatus.succeeded);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('English compact layout keeps automatic tasks reachable', (
    tester,
  ) async {
    await tester.runAsync(() => settings.set('language', 'en'));
    await render(tester, const Size(600, 700));
    expect(find.text('Background and startup'), findsOneWidget);
    expect(find.text('Refresh the library automatically'), findsOneWidget);
    await reveal(
      tester,
      find.byKey(const ValueKey('auto-cloud-plugin-update-check')),
    );
    expect(
      find.text(localizationsFor('en').checkForCloudPluginUpdatesAutomatically),
      findsOneWidget,
    );
    await reveal(
      tester,
      find.byKey(const ValueKey('cloud-plugin-update-interval')),
    );
    expect(
      find.text(localizationsFor('en').cloudPluginUpdateCheckInterval),
      findsOneWidget,
    );
    await reveal(tester, find.byKey(const ValueKey('auto-key-cache-update')));
    expect(find.text('Update key subscriptions automatically'), findsOneWidget);
    expect(find.byKey(const ValueKey('steam-offline-switch')), findsNothing);
    expect(commands.map((arguments) => arguments.first), ['query']);
    expect(tasks.tasks, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'cloud plugin interval persists independently and is disabled when checks are off',
    (tester) async {
      await render(tester, const Size(1000, 1000));
      final interval = find.byKey(
        const ValueKey('cloud-plugin-update-interval'),
      );
      await reveal(tester, interval);
      await tester.tap(interval);
      await tester.pumpAndSettle();
      final menuFinder = find.byType(ui.PopupMenu);
      final menu = tester.widget<ui.PopupMenu>(menuFinder);
      final choice = menu.items.singleWhere(
        (item) => item.label == localizationsFor('zh').everyHours('6'),
      );
      Navigator.of(tester.element(menuFinder)).pop();
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final saved = Completer<void>();
        void onSaved() => saved.complete();
        settings.addListener(onSaved);
        try {
          choice.onPressed!();
          await saved.future.timeout(const Duration(seconds: 10));
        } finally {
          settings.removeListener(onSaved);
        }
      });
      await tester.pumpAndSettle();
      expect(controller.cloudPluginUpdateIntervalSeconds, 21600);
      expect(controller.appUpdateIntervalSeconds, 86400);
      expect(controller.kernelUpdateIntervalSeconds, 86400);

      await changeSwitch(tester, 'auto-cloud-plugin-update-check', false);
      await reveal(tester, interval);
      final row = find.descendant(
        of: interval,
        matching: find.byType(ui.DecorationListItem),
      );
      expect(tester.widget<ui.DecorationListItem>(row).onPressed, isNull);
      await tester.tap(interval);
      await tester.pumpAndSettle();
      expect(find.byType(ui.PopupMenu), findsNothing);

      final loaded = SettingsStore(paths);
      await tester.runAsync(loaded.load);
      expect(loaded.get<bool>('autoCheckCloudPluginUpdate', true), isFalse);
      expect(loaded.get<int>('cloudPluginUpdateIntervalSeconds', 0), 21600);
      expect(loaded.get<int>('appUpdateIntervalSeconds', 86400), 86400);
      expect(loaded.get<int>('kernelUpdateIntervalSeconds', 86400), 86400);
      loaded.dispose();

      await changeSwitch(tester, 'auto-cloud-plugin-update-check', true);
      expect(controller.cloudPluginUpdateIntervalSeconds, 21600);
      await reveal(tester, interval);
      expect(tester.widget<ui.DecorationListItem>(row).onPressed, isNotNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('available app updates do not add an automatic-task row', (
    tester,
  ) async {
    controller.updateRelease = ApplicationRelease(
      version: 'v99.0.0',
      url: Uri.parse('https://example.invalid/releases/v99.0.0'),
      notes: 'Fixture release',
      assets: const [],
    );
    await render(tester, const Size(1100, 1000));
    final lastRow = find.byKey(const ValueKey('auto-key-cache-update'));
    await reveal(tester, lastRow);
    expect(
      find.text(localizationsFor('zh').newVersion('v99.0.0')),
      findsNothing,
    );
    expect(
      ui.ItemPositionProvider.of(tester.element(lastRow))?.position,
      ui.ItemPosition.end,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'recorded errors do not add inline feedback to background preferences',
    (tester) async {
      controller.updateError = const HttpException('Update unavailable');
      controller.platformError = 'Startup state unavailable';
      controller.backgroundError = 'Background refresh unavailable';
      await render(tester, const Size(1100, 1000));
      final lastRow = find.byKey(const ValueKey('auto-key-cache-update'));
      await reveal(tester, lastRow);
      expect(
        ui.ItemPositionProvider.of(tester.element(lastRow))?.position,
        ui.ItemPosition.end,
      );
      expect(find.textContaining('Update unavailable'), findsNothing);
      await reveal(tester, find.byKey(const ValueKey('remember-last-tab')));
      expect(find.textContaining('Startup state unavailable'), findsNothing);
      expect(
        find.textContaining('Background refresh unavailable'),
        findsNothing,
      );

      startupReadError = const FileSystemException('Startup state unavailable');
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey('refresh-preference-state')),
        );
        await controller.refreshPlatformState();
      });
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Startup state unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
