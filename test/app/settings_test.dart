import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/license_page.dart' as appui;
import 'package:fl_steam_lua/app/presentation/update_release_sheet.dart'
    as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/app/data_management_page.dart';
import 'package:fl_steam_lua/app/kernel_installation_page.dart';
import 'package:fl_steam_lua/app/settings_page.dart';
import 'package:fl_steam_lua/app/theme_settings_page.dart';
import 'package:fl_steam_lua/app/task_panel.dart';
import 'package:fl_steam_lua/core/app_release.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_launch_mode.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/cloud/cloud_redirect_plugin_page.dart';
import 'package:fl_steam_lua/features/cloud/cloud_models.dart';
import 'package:fl_steam_lua/features/kernel/kernel_models.dart';
import 'package:fl_steam_lua/features/kernel/kernel_settings_page.dart';
import 'package:fl_steam_lua/features/library/lua_directories.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/preferences/preferences_controller.dart';
import 'package:fl_steam_lua/features/store/steam_store_integration_page.dart';
import 'package:fl_steam_lua/platform/desktop/update_service.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

class _UpdateServices extends AppServices {
  _UpdateServices(
    super.paths, {
    required String releaseVersion,
    PreferencesUpdateFactory? updateFactory,
  }) {
    _preferences = PreferencesController(
      paths: paths,
      settings: settings,
      library: library,
      tasks: tasks,
      updateFactory:
          updateFactory ??
          (repository) => UpdateService(
            repository: repository,
            closeClient: true,
            client: MockClient((request) async {
              requests++;
              return http.Response(
                jsonEncode([
                  {
                    'tag_name': releaseVersion,
                    'body': 'Application release notes',
                    'created_at': '2026-11-27T00:00:00Z',
                    'assets': [
                      {
                        'name': 'FlSteamLua-windows-x64.zip',
                        'size': 4,
                        'browser_download_url':
                            '$appGiteeRepository/releases/download/$releaseVersion/FlSteamLua-windows-x64.zip',
                      },
                    ],
                  },
                ]),
                200,
              );
            }),
          ),
    );
  }

  late final PreferencesController _preferences;
  var requests = 0;

  @override
  PreferencesController get preferences => _preferences;

  @override
  void dispose() {
    super.preferences.dispose();
    super.dispose();
  }
}

class _PendingUpdate extends UpdateService {
  _PendingUpdate(this.package) : super(repository: appGiteeRepository);

  final Future<File> package;

  @override
  Future<File> downloadRelease(
    ApplicationRelease release,
    Directory directory, {
    TaskContext? task,
  }) => package;
}

class _ConsoleServices extends AppServices {
  _ConsoleServices(super.paths) {
    _consoleLibrary = LibraryService(
      paths: paths,
      settings: settings,
      uriOpener: (uri) async {
        openedUris.add(uri);
        return true;
      },
    );
  }

  LibraryService? _consoleLibrary;
  final openedUris = <Uri>[];

  @override
  LibraryService get library => _consoleLibrary ?? super.library;

  @override
  void dispose() {
    super.library.dispose();
    super.dispose();
  }
}

void main() {
  late Directory directory;
  late AppServices services;
  final opened = <Widget>[];

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('flsteamlua-settings-');
    services = AppServices(AppPaths(p.join(directory.path, 'app')));
    await services.paths.initialize();
    opened.clear();
  });

  tearDown(() async {
    if (services is _UpdateServices) await services.preferences.shutdown();
    await services.applicationLog.close();
    services.dispose();
    await directory.delete(recursive: true);
  });

  Future<void> render(WidgetTester tester) async {
    tester.view.resetPhysicalSize();
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: services.settings,
        builder: (_, _) => TestApp(
          locale: resolveAppLocale(services.settings.language),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (_, child) => flapp.StatusManager(child: child!),
          home: Builder(
            builder: (context) => SettingsPage(
              services: services,
              onOpenPage: (page) {
                opened.add(page);
                Navigator.of(context)
                    .push(FadePageRoute<void>(builder: (_) => page));
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> renderTheme(WidgetTester tester) async {
    tester.view.resetPhysicalSize();
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: services.settings,
        builder: (_, _) => TestApp(
          locale: resolveAppLocale(services.settings.language),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ThemeSettingsPage(settings: services.settings),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> renderUpdate(
    WidgetTester tester, {
    required String releaseVersion,
  }) async {
    // Keep SettingsStore's write queue in the same async zone as the check.
    await tester.runAsync(() async {
      services.dispose();
      services = _UpdateServices(
        AppPaths(p.join(directory.path, 'app')),
        releaseVersion: releaseVersion,
      );
    });
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('zh'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (_, child) => flapp.StatusManager(child: child!),
        home: AboutPage(services: services),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> checkApplicationUpdate(WidgetTester tester) async {
    final preferences = services.preferences;
    await tester.runAsync(() async {
      final completed = Completer<void>();
      void updateStateChanged() {
        if (!preferences.isCheckingUpdate) completed.complete();
      }

      preferences.addListener(updateStateChanged);
      try {
        final row = tester.widget<ui.DecorationListItem>(
          find.byKey(const ValueKey('check-update')),
        );
        row.onPressed!();
        expect(preferences.isCheckingUpdate, isTrue);
        await completed.future.timeout(const Duration(seconds: 10));
      } finally {
        preferences.removeListener(updateStateChanged);
      }
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(preferences.isCheckingUpdate, isFalse);
    expect(preferences.updateError, isNull);
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        300,
        scrollable: find.byType(Scrollable).first,
      );
    } else {
      await tester.ensureVisible(finder);
    }
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, Finder finder) async {
    final widget = tester.widget(finder);
    if (widget is ui.IconButton ||
        widget is ui.TextButton ||
        widget is ui.FilledButton ||
        widget is ui.OutlinedButton) {
      final callback = switch (widget) {
        ui.IconButton(:final onPressed) => onPressed,
        ui.TextButton(:final onPressed) => onPressed,
        ui.FilledButton(:final onPressed) => onPressed,
        ui.OutlinedButton(:final onPressed) => onPressed,
        _ => null,
      };
      await tester.runAsync(() async {
        callback?.call();
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
    } else if (widget is flapp.ListItem) {
      final row = tester.widget<ui.DecorationListItem>(
        find.descendant(
          of: finder,
          matching: find.byType(ui.DecorationListItem),
        ),
      );
      await tester.runAsync(() async {
        row.onPressed?.call();
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
    } else if (widget is ui.DecorationListItem) {
      await tester.runAsync(() async {
        widget.onPressed?.call();
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
    } else {
      await tester.tap(finder);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> editPath(
    WidgetTester tester,
    String fieldKey,
    String value,
  ) async {
    await tester.tap(find.byKey(ValueKey(fieldKey)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), value);
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();
  }

  Future<void> popFrom(WidgetTester tester, Finder finder) async {
    Navigator.of(tester.element(finder)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('rejects invalid Steam paths before changing saved settings', (
    tester,
  ) async {
    await render(tester);
    await tester.tap(find.byKey(const ValueKey('steam-file-settings')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('disable-steam-update-check')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('disable-steam-forced-update')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('steam-offline-switch')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('lua-directories-settings')),
      findsNothing,
    );
    await editPath(
      tester,
      'steam-path-field',
      p.join(directory.path, 'missing'),
    );
    await press(tester, find.byKey(const ValueKey('save-paths')));
    expect(
      find.text(
        localizationsFor('zh')
            .chooseTheSteamInstallationFolderContainingSteamExe,
      ),
      findsNWidgets(2),
    );
    expect(services.settings.steamPath, isEmpty);
    expect(services.tasks.tasks, isEmpty);
  });

  testWidgets(
    'saves explicit paths and refreshes only the fixture Steam library',
    (tester) async {
      final steam = Directory(p.join(directory.path, 'Steam'));
      final lua = Directory(p.join(directory.path, 'Lua'));
      await tester.runAsync(() async {
        await steam.create();
        await File(p.join(steam.path, 'steam.exe')).writeAsBytes([]);
        await lua.create();
        await File(p.join(lua.path, '42.lua')).writeAsString('addappid(42)');
      });
      await render(tester);
      await tester.tap(find.byKey(const ValueKey('steam-file-settings')));
      await tester.pumpAndSettle();
      await editPath(tester, 'steam-path-field', steam.path);
      await press(tester, find.byKey(const ValueKey('save-paths')));
      expect(services.settings.steamPath, steam.path);
      expect(find.byKey(const ValueKey('lua-path-field')), findsNothing);
      await tester.runAsync(() async {
        await LuaDirectories(steam.path).save([lua.path]);
        await services.library.scan();
      });
      expect(services.library.games.single.appId, 42);
      expect(services.tasks.tasks.single.status.name, 'succeeded');
    },
  );

  testWidgets('Steam client settings opens the Steam console URI', (
    tester,
  ) async {
    late _ConsoleServices consoleServices;
    await tester.runAsync(() async {
      services.dispose();
      consoleServices = _ConsoleServices(
        AppPaths(p.join(directory.path, 'app')),
      );
      services = consoleServices;
      final steam = await Directory(p.join(directory.path, 'Steam')).create();
      await File(p.join(steam.path, 'steam.exe')).writeAsBytes([]);
      await services.settings.set('steamPath', steam.path);
    });

    await render(tester);
    await tester.tap(find.byKey(const ValueKey('steam-file-settings')));
    await tester.pumpAndSettle();
    expect(opened.last, isA<SteamFilesPage>());
    final console = find.byKey(const ValueKey('open-steam-console'));
    await reveal(tester, console);
    expect(tester.widget<ui.DecorationListItem>(console).onPressed, isNotNull);
    await press(tester, console);

    expect(consoleServices.openedUris, [Uri.parse('steam://open/console')]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'installation mode settings show shortcut only for the dedicated mode',
    (tester) async {
      await tester.runAsync(
        () => services.settings.set(
          'kernelInstallMode',
          KernelInstallMode.dedicatedDirectory.name,
        ),
      );
      await render(tester);
      final row = find.byKey(const ValueKey('kernel-installation-settings'));
      await reveal(tester, row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(opened.last, isA<KernelInstallationPage>());
      expect(find.text('Steam 目录安装'), findsOneWidget);
      expect(find.text('FlSteamLua 专用目录安装'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('create-kernel-launch-shortcut')),
        findsOneWidget,
      );
      await popFrom(tester, find.byType(KernelInstallationPage));
      await tester.runAsync(
        () => services.settings.set(
          'kernelInstallMode',
          KernelInstallMode.steamDirectory.name,
        ),
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('create-kernel-launch-shortcut')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'appearance controls persist and language immediately changes labels',
    (tester) async {
      await tester.runAsync(() async {
        await services.settings.set('sidebarExpanded', true);
        await services.settings.set('minimizeToTray', true);
      });
      await render(tester);
      expect(find.text('常规'), findsOneWidget);
      expect(find.text('通用'), findsNothing);
      expect(find.text('Steam 客户端'), findsOneWidget);
      expect(find.text('后台与启动'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('lua-directories-settings')),
        findsOneWidget,
      );
      expect(find.textContaining('自动刷新、更新检查、开机启动'), findsNothing);
      await reveal(tester, find.text('主题'));
      await tester.tap(find.text('主题'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(opened.last, isA<ThemeSettingsPage>());
      await popFrom(tester, find.byType(ThemeSettingsPage));
      await reveal(
        tester,
        find.byKey(const ValueKey('background-startup-settings')),
      );
      await tester.tap(
        find.byKey(const ValueKey('background-startup-settings')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await reveal(tester, find.byKey(const ValueKey('tray-switch')));
      final tray = tester.widget<ui.Switch>(
        find.descendant(
          of: find.byKey(const ValueKey('tray-switch')),
          matching: find.byType(ui.Switch),
        ),
      );
      expect(tray.value, isTrue);
      await tester.runAsync(
        () => services.settings.set('minimizeToTray', false),
      );
      await tester.pump();
      expect(services.settings.minimizeToTray, isFalse);
      await popFrom(tester, find.byKey(const ValueKey('tray-switch')));
      await reveal(tester, find.byKey(const ValueKey('language-selector')));
      await tester.runAsync(() => services.settings.set('language', 'en'));
      await tester.pump();
      expect(services.settings.language, 'en');
      expect(find.text('Settings'), findsWidgets);
      final loaded = SettingsStore(services.paths);
      await tester.runAsync(loaded.load);
      expect(loaded.sidebarExpanded, isTrue);
      expect(loaded.minimizeToTray, isFalse);
      expect(loaded.language, 'en');
      loaded.dispose();
    },
  );

  testWidgets('language menu keeps its settings row visible', (tester) async {
    await render(tester);
    await tester.tap(find.byKey(const ValueKey('language-selector')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('显示语言'), findsOneWidget);
    expect(find.text('中文'), findsWidgets);
    expect(find.text('English'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('default game launch mode is selected and persisted', (
    tester,
  ) async {
    await render(tester);
    expect(
      services.settings.gameLaunchMode,
      GameLaunchMode.steamReadyExecutable,
    );
    final selector = find.byKey(const ValueKey('game-launch-mode-selector'));
    await reveal(tester, selector);
    expect(find.text('Steam 就绪后启动程序'), findsWidgets);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    expect(find.text('仅启动程序'), findsOneWidget);
    expect(find.text('Goldberg 局域网联机'), findsNothing);
    final option = tester
        .widget<ui.PopupMenu>(find.byType(ui.PopupMenu))
        .items
        .singleWhere((item) => item.label == '仅启动程序');
    await tester.runAsync(() async {
      option.onPressed!.call();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(services.settings.gameLaunchMode, GameLaunchMode.executableOnly);
    final loaded = SettingsStore(services.paths);
    await tester.runAsync(loaded.load);
    expect(loaded.gameLaunchMode, GameLaunchMode.executableOnly);
    loaded.dispose();
    expect(find.text('仅启动程序'), findsWidgets);
  });

  testWidgets('settings rows omit redundant path and source subtitles', (
    tester,
  ) async {
    final zh = localizationsFor('zh');
    await render(tester);

    expect(find.text(zh.followSystem), findsOneWidget);
    expect(find.text(services.paths.root), findsNothing);
    expect(find.text(zh.heyboxApi), findsNothing);
    expect(find.text(zh.notConfigured), findsNothing);

    expect(find.text(zh.general), findsNothing);
    expect(find.text(zh.expandedSidebar), findsNothing);
    expect(find.text(zh.keepRunningInTheTray), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('data management opens from settings', (tester) async {
    await render(tester);
    final row = find.byKey(const ValueKey('data-management-settings'));
    await reveal(tester, row);
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(opened.last, isA<DataManagementPage>());
    expect(find.text('数据管理'), findsWidgets);
  });

  testWidgets('theme page exposes the FlClash appearance controls', (
    tester,
  ) async {
    await renderTheme(tester);
    expect(find.byKey(const ValueKey('theme-preview')), findsOneWidget);
    expect(find.byKey(const ValueKey('theme-mode-dark')), findsOneWidget);
    for (final key in [
      'theme-pure-black',
      'navigation-floating',
      'tab-animation-slide',
      'liquid-glass-ultra',
      'sidebar-blur',
      'font-family',
      'text-scale-mode',
      'text-scale',
    ]) {
      await reveal(tester, find.byKey(ValueKey(key)));
      expect(find.byKey(ValueKey(key)), findsOneWidget);
    }
  });

  testWidgets('theme preview uses desktop proportions and left navigation', (
    tester,
  ) async {
    await renderTheme(tester);
    final desktop = find.byKey(const ValueKey('theme-preview-desktop'));
    final bounds = tester.getRect(desktop);
    expect(bounds.width / bounds.height, closeTo(16 / 10, .001));
    expect(bounds.width, lessThanOrEqualTo(560));

    final dashboard = find.byKey(const ValueKey('theme-preview-destination-0'));
    final library = find.byKey(const ValueKey('theme-preview-destination-1'));
    final cloud = find.byKey(const ValueKey('theme-preview-destination-2'));
    expect(tester.getCenter(library).dx, tester.getCenter(dashboard).dx);
    expect(tester.getCenter(cloud).dx, tester.getCenter(dashboard).dx);
    expect(
      tester.getCenter(library).dy,
      greaterThan(tester.getCenter(dashboard).dy),
    );
    expect(
      tester.getCenter(cloud).dy,
      greaterThan(tester.getCenter(library).dy),
    );
    expect(
      tester.getCenter(library).dx,
      lessThan(bounds.left + bounds.width / 4),
    );
    await tester.tap(library);
    await tester.pumpAndSettle();
    final interactiveScreen = tester.widget<flapp.MiniScreen>(
      find.descendant(of: desktop, matching: find.byType(flapp.MiniScreen)),
    );
    expect(interactiveScreen.selected, 1);
    expect(interactiveScreen.previous, isNull);

    await tester.binding.setSurfaceSize(const Size(420, 900));
    await tester.pumpAndSettle();
    final narrow = tester.getRect(desktop);
    expect(narrow.width / narrow.height, closeTo(16 / 10, .001));
    expect(narrow.width, lessThan(bounds.width));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'task center style and activity count persist through theme controls',
    (tester) async {
      await renderTheme(tester);
      final style = find.byKey(const ValueKey('task-panel-style'));
      await reveal(tester, style);
      expect(services.settings.taskPanelStyle, 'stacked');
      expect(services.settings.expandedActivityCount, 3);
      expect(
        tester.widget<flapp.PreviewChoiceGroup<String>>(style).value,
        'stacked',
      );

      final sidebar = find.byKey(const ValueKey('task-panel-style-sidebar'));
      await reveal(tester, sidebar);
      await tester.runAsync(() async {
        tester.widget<ui.DecorationListItem>(sidebar).onPressed!();
        await services.settingsController.flush();
      });
      await tester.pumpAndSettle();
      expect(services.settings.taskPanelStyle, 'sidebar');
      expect(
        tester.widget<flapp.PreviewChoiceGroup<String>>(style).value,
        'sidebar',
      );

      final blur = find.byKey(const ValueKey('modal-backdrop-blur'));
      await reveal(tester, blur);
      final toggle = find.descendant(
        of: blur,
        matching: find.byType(ui.Switch),
      );
      expect(services.settings.modalBackdropBlur, isTrue);
      await tester.runAsync(() async {
        tester.widget<ui.Switch>(toggle).onChanged!(false);
        await services.settingsController.flush();
      });
      await tester.pumpAndSettle();
      expect(tester.widget<ui.Switch>(toggle).value, isFalse);

      final count = find.byKey(const ValueKey('expanded-activity-count'));
      await reveal(tester, count);
      await tester.runAsync(() async {
        tester.widget<ui.Slider>(count).onChangeEnd!(4);
        await services.settingsController.flush();
      });
      await tester.pumpAndSettle();
      expect(tester.widget<ui.Slider>(count).value, 4);
      final saved = SettingsStore(services.paths);
      addTearDown(saved.dispose);
      await tester.runAsync(saved.load);
      expect(saved.taskPanelStyle, 'sidebar');
      expect(saved.expandedActivityCount, 4);
      expect(saved.modalBackdropBlur, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('theme glass choices persist and remember their selection', (
    tester,
  ) async {
    await tester.runAsync(() => services.settings.set('liquidGlass', 'ultra'));
    await renderTheme(tester);
    final standard = find.byKey(const ValueKey('liquid-glass-standard'));
    final ultra = find.byKey(const ValueKey('liquid-glass-ultra'));
    final none = find.byKey(const ValueKey('liquid-glass-none'));
    await reveal(tester, none);
    expect(standard, findsOneWidget);
    expect(ultra, findsOneWidget);
    expect(services.settings.liquidGlass, 'ultra');

    await tester.runAsync(() async {
      tester.widget<ui.DecorationListItem>(standard).onPressed!();
      await services.settingsController.flush();
    });
    await tester.pumpAndSettle();
    expect(services.settings.liquidGlass, 'standard');
    expect(tester.widget<ui.DecorationListItem>(standard).isSelected, isTrue);
    final saved = SettingsStore(services.paths);
    await tester.runAsync(saved.load);
    expect(saved.liquidGlass, 'standard');
    saved.dispose();

    await tester.runAsync(() async {
      tester.widget<ui.DecorationListItem>(none).onPressed!();
      await services.settingsController.flush();
    });
    await tester.pumpAndSettle();
    expect(services.settings.liquidGlass, 'none');
    expect(tester.widget<ui.DecorationListItem>(none).isSelected, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('theme editors use FlClash sheets instead of native dialogs', (
    tester,
  ) async {
    await renderTheme(tester);
    await reveal(tester, find.byKey(const ValueKey('theme-color-add')));
    await tester.tap(find.byKey(const ValueKey('theme-color-add')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(flapp.Palette), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    Navigator.of(tester.element(find.byType(flapp.Palette))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await reveal(tester, find.byKey(const ValueKey('font-family')));
    await tester.tap(find.byKey(const ValueKey('font-family')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('默认'), findsWidgets);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('settings opens the Steam store integration guide', (
    tester,
  ) async {
    Widget? destination;
    await tester.binding.setSurfaceSize(const Size(1000, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('zh'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsPage(
          services: services,
          onOpenPage: (page) => destination = page,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final entry = find.byKey(
      const ValueKey('steam-store-integration-settings'),
    );
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    expect(destination, isA<SteamStoreIntegrationPage>());
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('settings leaves sidebar roots out and shares kernel services', (
    tester,
  ) async {
    await render(tester);
    expect(find.text('内容源'), findsNothing);
    expect(find.text('Steam 账号与提取'), findsNothing);
    await reveal(tester, find.text('OpenSteamTool 内核'));
    await tester.tap(find.text('OpenSteamTool 内核'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final kernel = opened.last as KernelSettingsPage;
    expect(kernel.service, same(services.kernel));
    expect(kernel.tasks, same(services.tasks));
    expect(kernel.settings, same(services.settings));
    expect(kernel.steamProcess, same(services.library.processActions));
    await popFrom(tester, find.byType(KernelSettingsPage));
    await reveal(tester, find.text('CloudRedirect 云存档插件'));
    await tester.tap(find.text('CloudRedirect 云存档插件'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final cloudPlugin = opened.last as CloudRedirectPluginPage;
    expect(identical(cloudPlugin.service, services.cloud), isTrue);
    await popFrom(tester, find.byType(CloudRedirectPluginPage));
  });

  testWidgets('settings updates core and plugin rows after startup reads', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final steam = Directory(p.join(directory.path, 'steam'));
      await steam.create();
      await services.settings.set('steamPath', steam.path);
      await File(p.join(steam.path, 'OpenSteamTool.dll'))
          .writeAsString('fixture');
      await File(p.join(steam.path, 'dwmapi.dll')).writeAsString('fixture');
    });
    await render(tester);
    await reveal(tester, find.text('OpenSteamTool 内核'));
    expect(find.text('未安装'), findsOneWidget);

    await tester.runAsync(services.kernel.refreshInstallation);
    await tester.pump();
    expect(find.text(localizationsFor('zh').unknownVersion), findsOneWidget);
    expect(find.text('未安装'), findsNothing);

    await reveal(tester, find.text('CloudRedirect 云存档插件'));
    expect(find.text('已禁用'), findsOneWidget);
    services.cloud.status = const CloudStatus(
      enabled: true,
      pluginInstalled: true,
      configured: true,
      syncPath: '',
      provider: 'folder',
    );
    services.cloud.notifyListeners();
    await tester.pump();
    expect(find.text('folder'), findsOneWidget);
    expect(find.text('已禁用'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('About keeps a fixed repository with a selectable update host', (
    tester,
  ) async {
    // Create the platform asset future in the real async zone.
    await tester.runAsync(() => rootBundle.loadString('CHANGELOG.md'));
    await render(tester);
    await reveal(tester, find.byKey(const ValueKey('about-settings')));
    await tester.tap(find.byKey(const ValueKey('about-settings')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('check-update')));
    expect(find.text(appRepository), findsNothing);
    expect(
      find.byKey(const ValueKey('release-repository-field')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('save-release-repository')), findsNothing);
    expect(find.byKey(const ValueKey('check-update')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('view-changelog-history')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('app-changelog')), findsNothing);
    expect(services.settings.releaseRepository, appGiteeRepository);
    expect(find.byKey(const ValueKey('app-update-source')), findsOneWidget);
    // Settle the asset future after About has subscribed to it. pumpAndSettle
    // only drains fake frame time, not the platform asset callback's zone.
    await tester.runAsync(() => rootBundle.loadString('CHANGELOG.md'));
    await tester.pump();
    final history = find.byKey(const ValueKey('view-changelog-history'));
    expect(tester.widget<ui.DecorationListItem>(history).onPressed, isNotNull);
    await tester.tap(history);
    await tester.pumpAndSettle();
    expect(find.byType(ChangelogHistorySheet), findsOneWidget);
  });

  for (final releaseVersion in ['v$appVersion', 'v0.0.1']) {
    testWidgets(
      'application update $releaseVersion shows feedback without a release sheet',
      (tester) async {
        await renderUpdate(tester, releaseVersion: releaseVersion);
        await checkApplicationUpdate(tester);

        expect((services as _UpdateServices).requests, 1);
        expect(find.byType(ReleaseSheet), findsNothing);
        expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
        expect(
          find.text(
            localizationsFor('zh').youAreUsingTheLatestPublishedVersion,
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('view-available-update')),
          findsNothing,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('application update opens details without adding an update row', (
    tester,
  ) async {
    await renderUpdate(tester, releaseVersion: 'v99.0.0');
    await checkApplicationUpdate(tester);

    expect((services as _UpdateServices).requests, 1);
    expect(find.byType(ReleaseSheet), findsOneWidget);
    expect(find.byType(appui.UpdateReleaseSheet), findsOneWidget);
    expect(find.text('Application release notes'), findsOneWidget);
    final download = find.byKey(const ValueKey('download-update-sheet'));
    expect(download, findsOneWidget);
    expect(
      tester.widget<flapp.SideSheetHeaderButton>(download).onPressed,
      isNotNull,
    );
    expect(find.byKey(const ValueKey('view-available-update')), findsNothing);

    await popFrom(tester, find.byType(ReleaseSheet));
    expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
    expect(find.byKey(const ValueKey('check-update')), findsOneWidget);
    expect(find.byKey(const ValueKey('view-available-update')), findsNothing);
    expect((services as _UpdateServices).requests, 1);
  });

  testWidgets(
    'installer prompt survives leaving About and appears once above Tasks',
    (tester) async {
      final download = Completer<File>();
      await tester.runAsync(() async {
        services.dispose();
        services = _UpdateServices(
          services.paths,
          releaseVersion: 'v99.0.0',
          updateFactory: (_) => _PendingUpdate(download.future),
        );
      });
      final release = ApplicationRelease(
        version: 'v99.0.0',
        notes: '',
        url: Uri.parse('https://example.invalid/release'),
        assets: [
          ReleaseAsset(
            name: 'FlSteamLua-windows-x64-setup.exe',
            url: Uri.parse('https://example.invalid/setup.exe'),
            size: 4,
          ),
        ],
      );
      final texts = localizationsFor('zh');
      final aboutVisible = ValueNotifier(true);
      addTearDown(aboutVisible.dispose);
      final root = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        TestApp(
          navigatorKey: root,
          locale: const Locale('zh'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (_, child) => flapp.StatusManager(child: child!),
          home: ValueListenableBuilder<bool>(
            valueListenable: aboutVisible,
            builder: (_, visible, _) => visible
                ? Navigator(
                    onGenerateRoute: (_) => FadePageRoute<void>(
                      builder: (_) => AboutPage(services: services),
                    ),
                  )
                : const TestPage(child: SizedBox.expand()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> showUpdate(BuildContext context) =>
          showApplicationUpdateFlow(
            context: context,
            services: services,
            release: release,
          );
      final about = tester.element(find.byType(AboutPage));
      final flow = showUpdate(about);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('download-update-sheet')));
      await tester.pumpAndSettle();
      expect(services.tasks.runningCount, 1);
      aboutVisible.value = false;
      await tester.pumpAndSettle();
      expect(about.mounted, isFalse);

      final host = root.currentState!.overlay!.context;
      unawaited(showUpdate(host));
      unawaited(
        ui.showModalSideSheet<void>(
          context: host,
          builder: (_) => TaskPanel(tasks: services.tasks),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ReleaseSheet), findsNothing);
      expect(find.byType(TaskPanel), findsOneWidget);
      final package = File(p.join(directory.path, release.windowsAsset!.name));
      download.complete(package);
      await tester.pumpAndSettle();
      final prompt = tester.element(find.byType(ui.AlertDialog));
      expect(ModalRoute.of(prompt)!.navigator, same(root.currentState));
      expect(ModalRoute.of(prompt)!.isCurrent, isTrue);
      expect(find.text(texts.installUpdateNow).hitTestable(), findsOneWidget);
      await tester.tap(find.text(texts.later));
      await tester.pumpAndSettle();
      await flow;
      expect(find.byType(ui.AlertDialog), findsNothing);
      expect(
        ModalRoute.of(tester.element(find.byType(TaskPanel)))!.isCurrent,
        isTrue,
      );
      expect(find.text(texts.updateDownloaded(package.path)), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: !Platform.isWindows,
  );

  testWidgets('About does not repeat a recorded update failure inline', (
    tester,
  ) async {
    services.preferences.updateError = const HttpException(
      'Release check failed: HTTP 403',
    );
    await render(tester);
    await reveal(tester, find.byKey(const ValueKey('about-settings')));
    await tester.tap(find.byKey(const ValueKey('about-settings')));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('check-update'));
    await reveal(tester, row);
    expect(
      ui.ItemPositionProvider.of(tester.element(row))?.position,
      ui.ItemPosition.middle,
    );
    expect(find.textContaining('Release check failed: HTTP 403'), findsNothing);
  });

  testWidgets('open-source licenses are reachable from About', (tester) async {
    await render(tester);
    await reveal(tester, find.byKey(const ValueKey('about-settings')));
    await reveal(tester, find.byKey(const ValueKey('about-settings')));
    await tester.tap(find.byKey(const ValueKey('about-settings')));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('open-licenses'));
    await reveal(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(appui.AppLicensePage), findsOneWidget);
    expect(find.text('开源许可'), findsOneWidget);
    await popFrom(tester, find.byType(appui.AppLicensePage));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == 'assets/branding/app.png',
      ),
      findsOneWidget,
    );
    expect(find.text(services.paths.root), findsNothing);
    expect(
      find.text(
        localizationsFor(
          'zh',
        ).uiComponentsAndMotionAreAdaptedFromFlclashFeaturesAreBasedOnFluentSteamLuaAndReimplem,
      ),
      findsNothing,
    );
  });

  testWidgets('About groups FlClash and links the project repositories', (
    tester,
  ) async {
    await render(tester);
    await reveal(tester, find.byKey(const ValueKey('about-settings')));
    await tester.tap(find.byKey(const ValueKey('about-settings')));
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('project-thanks-flclash'));
    await reveal(tester, row);
    expect(
      ui.ItemPositionProvider.of(tester.element(row))?.position,
      ui.ItemPosition.startAndEnd,
    );
    expect(find.text(localizationsFor('zh').projectThanks), findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.text('FlClash')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: row,
        matching: find.text('github.com/chen08209/FlClash'),
      ),
      findsOneWidget,
    );

    final github = find.byKey(const ValueKey('project-github-entry'));
    await reveal(tester, github);
    expect(
      find.descendant(of: github, matching: find.text('GitHub')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: github,
        matching: find.text('github.com/loydgik001/FlSteamLua'),
      ),
      findsOneWidget,
    );

    final gitee = find.byKey(const ValueKey('project-gitee-entry'));
    await reveal(tester, gitee);
    expect(
      find.descendant(of: gitee, matching: find.text('Gitee')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: gitee,
        matching: find.text('gitee.com/LoyDgIk/FlSteamLua'),
      ),
      findsOneWidget,
    );
    expect(
      ui.ItemPositionProvider.of(tester.element(gitee))?.position,
      ui.ItemPosition.end,
    );
    expect(find.text('Fluent-Steam-Lua'), findsNothing);
  });
}
