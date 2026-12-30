import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/patching/goldberg_settings_page.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_config.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_page.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_service.dart';
import 'package:fl_steam_lua/features/patching/steamless_options.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

class _Settings extends SettingsStore {
  _Settings(super.paths, this.steamDirectory);

  final String steamDirectory;

  @override
  String get steamPath => steamDirectory;
}

class _Service extends OfflinePatchService {
  _Service(String root)
    : super(
        paths: AppPaths(root),
        settings: _Settings(AppPaths(root), p.join(root, 'steam')),
      );

  final packages = <OfflinePatchTool, OfflinePatchInstallation>{};
  final installations = <String, OfflineGameInstallation>{};
  final backups = <String>{};
  final executables = <String, List<String>>{};
  final requestedPages = <(OfflinePatchTool, int)>[];
  final installedVersions = <(OfflinePatchTool, String)>[];
  final deployments =
      <
        ({
          String directory,
          String appId,
          String? executable,
          OfflinePatchConfig config,
        })
      >[];
  final unpacks = <(String, String)>[];
  final unpackOptions = <SteamlessOptions>[];
  final restores = <String>[];
  OfflinePatchConfig configuration = OfflinePatchConfig();
  SteamlessOptions steamlessOptions = const SteamlessOptions();
  Object? loadError;
  int saves = 0;
  int steamlessOptionsLoads = 0;
  int steamlessOptionsSaves = 0;
  bool omitPackageSize = false;

  void setPackage(OfflinePatchTool tool, String version) {
    packages[tool] = OfflinePatchInstallation(
      version: version,
      root: toolDirectory(tool),
      executable: tool == OfflinePatchTool.steamless
          ? p.join(toolDirectory(tool), 'Steamless.CLI.exe')
          : null,
    );
  }

  OfflineGameInstallation setGame(
    String directory, {
    OfflinePatchBuild build = OfflinePatchBuild.regular,
    String version = 'fixture-installed',
    List<String>? locations,
    String? executable,
  }) {
    final settingsLocations =
        locations ?? [p.join(directory, 'steam_settings')];
    for (final location in settingsLocations) {
      Directory(location).createSync(recursive: true);
      File(p.join(location, 'configs.main.ini'))
          .writeAsStringSync('[main::general]\nsteam_deck=0\n');
    }
    backups.add(directory);
    return installations[directory] = OfflineGameInstallation(
      build: build,
      version: version,
      settingsLocations: settingsLocations,
      executable: executable,
    );
  }

  @override
  Future<OfflinePatchInstallation?> inspect({
    OfflinePatchTool tool = OfflinePatchTool.goldberg,
  }) async => packages[tool];

  @override
  Future<OfflinePatchConfig> loadConfig() async {
    if (loadError case final error?) throw error;
    return configuration.copy();
  }

  @override
  Future<void> saveConfig(OfflinePatchConfig config) async {
    configuration = config.copy();
    saves++;
  }

  @override
  Future<SteamlessOptions> loadSteamlessOptions() {
    steamlessOptionsLoads++;
    return Future.value(steamlessOptions);
  }

  @override
  Future<void> saveSteamlessOptions(SteamlessOptions options) {
    steamlessOptions = options;
    steamlessOptionsSaves++;
    return Future.value();
  }

  @override
  Future<OfflineGameInstallation?> inspectGame(String directory) async =>
      installations[directory];

  @override
  Future<bool> hasBackup(String directory) async => backups.contains(directory);

  @override
  Future<List<String>> gameExecutables(String directory) async =>
      executables[directory] ?? const [];

  @override
  Future<OfflinePatchReleasePage> releases({
    int page = 1,
    OfflinePatchTool tool = OfflinePatchTool.goldberg,
  }) async {
    requestedPages.add((tool, page));
    final version = page == 1 ? 'fixture-new' : 'fixture-old';
    final name = tool == OfflinePatchTool.goldberg
        ? 'emu-win-release-fixture.zip'
        : 'Steamless-fixture.zip';
    return OfflinePatchReleasePage(
      releases: [
        OfflinePatchRelease(
          version: version,
          name: version,
          notes: 'Fixture release notes',
          assets: [
            OfflinePatchAsset(
              name: name,
              size: omitPackageSize ? null : 120000,
              tool: tool,
              url: Uri.parse('https://example.invalid/$version/$name'),
            ),
          ],
        ),
      ],
      hasMore: page == 1,
    );
  }

  @override
  Future<void> install(
    OfflinePatchRelease release,
    OfflinePatchAsset asset, {
    OfflinePatchTool tool = OfflinePatchTool.goldberg,
    TaskContext? task,
  }) async {
    installedVersions.add((tool, release.version));
    setPackage(tool, release.version);
  }

  @override
  Future<void> deploy(
    String directory,
    OfflinePatchConfig config, {
    required String appId,
    String? executable,
    TaskContext? task,
  }) async {
    deployments.add((
      directory: directory,
      appId: appId,
      executable: executable,
      config: config.copy(),
    ));
    setGame(
      directory,
      build: config.build,
      version: packages[OfflinePatchTool.goldberg]!.version,
      executable: executable,
      locations: [
        p.join(directory, 'steam_settings'),
        p.join(directory, 'plugins', 'steam_settings'),
      ],
    );
    task?.log('Fixture deployment output');
  }

  @override
  Future<void> unpack(
    String directory,
    String executable, {
    SteamlessOptions options = const SteamlessOptions(),
    TaskContext? task,
  }) async {
    unpacks.add((directory, executable));
    unpackOptions.add(options);
    backups.add(directory);
  }

  @override
  Future<void> restore(String directory, {TaskContext? task}) async {
    restores.add(directory);
    installations.remove(directory);
    backups.remove(directory);
  }
}

Widget _app(
  _Service service,
  TaskCenter tasks, {
  GameEntry? game,
  List<GameEntry> games = const [],
  Future<List<SteamLocalAccount>> Function()? loadSteamAccounts,
  Future<String?> Function(GameEntry game)? loadGameSteamLanguage,
}) => TestApp(
  theme: appui.buildAppTheme(),
  locale: const Locale('en'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: appLocalizationsDelegates,
  builder: (_, child) => flapp.StatusManager(
    topOffset: appui.windowHeaderHeight + ui.pageToolbarHeight,
    child: child!,
  ),
  home: OfflinePatchPage(
    service: service,
    tasks: tasks,
    game: game,
    games: games,
    loadSteamAccounts: loadSteamAccounts,
    loadGameSteamLanguage: loadGameSteamLanguage,
  ),
);

Finder _key(String key) => find.byKey(ValueKey(key));
Finder _input(String key) =>
    find.descendant(of: _key(key), matching: find.byType(TextField));
String _text(WidgetTester tester, String key) =>
    tester.widget<TextField>(_input(key)).controller!.text;

// The page deliberately uses the real settings-file reader after deployment.
// Let those local IO futures complete outside the test's fake timer zone.
Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  await _waitUntil(tester, () => finder.evaluate().isNotEmpty);
  expect(finder, findsOneWidget);
}

Future<void> _waitUntil(WidgetTester tester, bool Function() completed) async {
  for (var attempt = 0; attempt < 200; attempt++) {
    await tester.pump();
    if (completed()) {
      await tester.pumpAndSettle();
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(completed(), isTrue);
}

Future<void> _open(
  WidgetTester tester,
  Widget app, {
  bool installed = false,
}) async {
  tester.view.physicalSize = const Size(1280, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(app);
  await _waitFor(
    tester,
    _key(installed ? 'goldberg-file-choose' : 'offline-deployment-content'),
  );
}

Future<void> _closeTaskPanel(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Close'));
  await tester.pumpAndSettle();
}

Future<void> _openUtilities(WidgetTester tester) async {
  await tester.tap(_key('offline-utilities-button'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory fixture;
  late Directory gameDirectory;
  late _Service service;
  late TaskCenter tasks;
  late GameEntry game;

  setUp(() {
    final parent = Directory(
      p.join(Directory.current.path, '.temp', 'offline-native', 'page-tests'),
    )..createSync(recursive: true);
    fixture = parent.createTempSync('case-');
    gameDirectory = Directory(p.join(fixture.path, 'game'))..createSync();
    game = GameEntry(
      appId: 440,
      name: 'Fixture game',
      installPath: gameDirectory.path,
      isInstalled: true,
    );
    service = _Service(p.join(fixture.path, 'app'));
    tasks = TaskCenter();
  });
  tearDown(() {
    service.close();
    service.settings.dispose();
    tasks.dispose();
    fixture.deleteSync(recursive: true);
  });

  testWidgets(
    'missing package keeps the full form and installs only the selected historical version',
    (tester) async {
      const account = SteamLocalAccount(
        steamId: '76561198000000000',
        accountName: 'fixture_user',
        personaName: 'Fixture Persona',
        mostRecent: true,
      );
      service.executables[gameDirectory.path] = [
        p.join(gameDirectory.path, 'game.exe'),
      ];
      await _open(
        tester,
        _app(
          service,
          tasks,
          game: const GameEntry(appId: 440, name: 'Fixture game'),
          games: [game],
          loadSteamAccounts: () async => const [account],
          loadGameSteamLanguage: (_) async => 'schinese',
        ),
      );

      expect(_key('offline-tool-status'), findsOneWidget);
      expect(_key('offline-install-toolbar'), findsOneWidget);
      expect(_text(tester, 'offline-target-directory'), gameDirectory.path);
      expect(_text(tester, 'offline-target-app-id'), '440');
      expect(
        _text(tester, 'offline-executable'),
        p.join(gameDirectory.path, 'game.exe'),
      );
      expect(_text(tester, 'offline-account-name'), account.personaName);
      expect(_text(tester, 'offline-steam-id'), account.steamId);
      expect(
        _text(tester, 'offline-steam-save-path'),
        p.join(
          service.settings.steamPath,
          'userdata',
          account.accountId,
          '440',
          'remote',
        ),
      );
      expect(
        tester
            .widget<flapp.FormRowSelect<String>>(_key('offline-language'))
            .value,
        'schinese',
      );
      expect(
        tester.widget<ui.TonalButton>(_key('offline-deploy')).onPressed,
        isNull,
      );
      expect(service.requestedPages, isEmpty);
      expect(find.byType(GoldbergGameSettingsPage), findsNothing);

      await tester.tap(_key('offline-install-empty'));
      await tester.pumpAndSettle();
      expect(service.requestedPages, [(OfflinePatchTool.goldberg, 1)]);
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      final older = _key(
        'offline-release-fixture-old-emu-win-release-fixture.zip',
      );
      await tester.ensureVisible(older);
      await tester.tap(older);
      await tester.pumpAndSettle();
      expect(service.installedVersions, [
        (OfflinePatchTool.goldberg, 'fixture-old'),
      ]);
      await _closeTaskPanel(tester);
      expect(_key('offline-deployment-content'), findsOneWidget);
      expect(_key('offline-install-toolbar'), findsNothing);
      expect(
        tester.widget<ui.TonalButton>(_key('offline-deploy')).onPressed,
        isNotNull,
      );
      expect(service.deployments, isEmpty);
      expect(service.unpacks, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'release rows omit package size when the fallback did not provide it',
    (tester) async {
      service.omitPackageSize = true;
      await _open(tester, _app(service, tasks, game: game));

      await tester.tap(_key('offline-install-empty'));
      await tester.pumpAndSettle();

      expect(find.text('emu-win-release-fixture.zip'), findsOneWidget);
      expect(find.text('0.1 MiB'), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'deployment uses edited basic values and embeds the installed editor with actual locations',
    (tester) async {
      service.setPackage(OfflinePatchTool.goldberg, 'fixture-v1');
      service.setPackage(OfflinePatchTool.steamless, 'fixture-steamless');
      final executable = p.join(gameDirectory.path, 'game.exe');
      final alternate = p.join(gameDirectory.path, 'bin', 'client.exe');
      service.executables[gameDirectory.path] = [executable, alternate];
      await _open(tester, _app(service, tasks, game: game));
      expect(_text(tester, 'offline-executable'), isEmpty);
      await tester.tap(_key('offline-executable-browse'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ui.PopupMenu>(find.byType(ui.PopupMenu))
            .items
            .where((item) => item.subtitle == p.join('bin', 'client.exe')),
        hasLength(1),
      );
      await tester.tap(find.text('client.exe'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'offline-executable'), alternate);
      await tester.tap(
        find.descendant(
          of: _key('offline-build'),
          matching: find.byType(TextButton),
        ),
      );
      await tester.pumpAndSettle();
      final modes = tester
          .widget<ui.PopupMenu>(find.byType(ui.PopupMenu))
          .items;
      expect(modes, hasLength(4));
      expect(modes[0].checked, isTrue);
      expect(
        find.text('LAN multiplayer · OnlineFix compatible'),
        findsOneWidget,
      );
      await tester.tap(find.text('LAN multiplayer · Steam API'));
      await tester.pumpAndSettle();
      await tester.enterText(_input('offline-account-name'), 'Edited player');
      await tester.enterText(_input('offline-steam-id'), '76561198000000001');
      await tester.enterText(
        _input('offline-steam-save-path'),
        p.join(fixture.path, 'custom-saves'),
      );
      await tester.tap(
        find.descendant(
          of: _key('offline-use-steam-save-path'),
          matching: find.byType(ui.Switch),
        ),
      );
      await tester.pump();
      await tester.tap(_key('offline-deploy'));
      await _waitFor(tester, _key('goldberg-file-choose'));
      await _closeTaskPanel(tester);

      final call = service.deployments.single;
      expect(call.directory, gameDirectory.path);
      expect(call.appId, '440');
      expect(call.executable, alternate);
      expect(call.config.build, OfflinePatchBuild.experimental);
      expect(call.config.accountName, 'Edited player');
      expect(call.config.steamId, '76561198000000001');
      expect(call.config.useSteamSavePath, isTrue);
      expect(call.config.steamSavePath, p.join(fixture.path, 'custom-saves'));
      expect(service.saves, 1);
      expect(service.unpacks, isEmpty);
      final editorFinder = find.byType(GoldbergGameSettingsPage);
      expect(
        find.descendant(
          of: find.byType(OfflinePatchPage),
          matching: editorFinder,
        ),
        findsOneWidget,
      );
      final editor = tester.widget<GoldbergGameSettingsPage>(editorFinder);
      expect(
        editor.key,
        ValueKey((
          gameDirectory.path,
          'fixture-v1',
          OfflinePatchBuild.experimental,
        )),
      );
      expect(editor.configurationLocations, [
        gameDirectory.path,
        p.join(gameDirectory.path, 'plugins'),
      ]);
      expect(editor.capabilities.singlePlayer, isFalse);
      expect(editor.toolbarActionsBuilder, isNotNull);
      expect(_key('goldberg-manager-save'), findsOneWidget);
      expect(_key('offline-deployment-content'), findsNothing);
      expect(tasks.tasks.single.status, TaskStatus.succeeded);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'installed editor survives missing package and protects drafts before restore and redeploy',
    (tester) async {
      service.setGame(gameDirectory.path);
      await _open(tester, _app(service, tasks, game: game), installed: true);
      final editor = tester.widget<GoldbergGameSettingsPage>(
        find.byType(GoldbergGameSettingsPage),
      );
      expect(editor.capabilities.singlePlayer, isTrue);
      expect(service.packages, isEmpty);
      expect(
        tester.widget<IconButton>(_key('offline-restore-toolbar')).onPressed,
        isNotNull,
      );
      await tester.tap(find.text('Text'));
      await tester.pumpAndSettle();
      final controller = tester
          .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
          .controller;
      const draft = '[main::general]\nsteam_deck=1\n';
      controller.text = draft;
      await tester.pump();

      await tester.tap(_key('offline-restore-toolbar'));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(service.restores, isEmpty);
      expect(controller.text, draft);
      await _openUtilities(tester);
      await tester.tap(find.text('Redeploy'));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(GoldbergGameSettingsPage), findsOneWidget);
      expect(controller.text, draft);

      await _openUtilities(tester);
      await tester.tap(find.text('Redeploy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard and continue'));
      await tester.pumpAndSettle();
      expect(_key('offline-deployment-content'), findsOneWidget);
      expect(find.byType(GoldbergGameSettingsPage), findsNothing);
      expect(
        tester
            .widget<flapp.FormRowSelect<OfflinePatchBuild>>(
              _key('offline-build'),
            )
            .value,
        OfflinePatchBuild.regular,
      );
      expect(service.deployments, isEmpty);
      expect(service.restores, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'game and account shortcuts update target metadata and original Steam save path',
    (tester) async {
      const accounts = [
        SteamLocalAccount(
          steamId: '76561198000000000',
          accountName: 'first',
          personaName: 'First player',
          mostRecent: true,
        ),
        SteamLocalAccount(
          steamId: '76561198000000001',
          accountName: 'second',
          personaName: 'Second player',
        ),
      ];
      final secondDirectory = Directory(p.join(fixture.path, 'other-game'))
        ..createSync();
      final secondGame = GameEntry(
        appId: 570,
        name: 'Another fixture game',
        installPath: secondDirectory.path,
        isInstalled: true,
      );
      final languages = <int>[];
      await _open(
        tester,
        _app(
          service,
          tasks,
          game: game,
          games: [game, secondGame],
          loadSteamAccounts: () async => accounts,
          loadGameSteamLanguage: (target) async {
            languages.add(target.appId);
            return target.appId == 440 ? 'schinese' : 'japanese';
          },
        ),
      );
      await tester.tap(_key('offline-select-game'));
      await tester.pumpAndSettle();
      await tester.tap(_key('game-picker-570'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'offline-target-directory'), secondDirectory.path);
      expect(_text(tester, 'offline-target-app-id'), '570');
      expect(
        tester
            .widget<flapp.FormRowSelect<String>>(_key('offline-language'))
            .value,
        'japanese',
      );
      expect(languages, [440, 570]);
      await tester.tap(_key('offline-account-shortcut-steamId'));
      await tester.pumpAndSettle();
      await tester.tap(_key('steam-account-option-${accounts[1].accountId}'));
      await tester.pumpAndSettle();
      expect(_text(tester, 'offline-account-name'), 'Second player');
      expect(_text(tester, 'offline-steam-id'), accounts[1].steamId);
      expect(
        _text(tester, 'offline-steam-save-path'),
        p.join(
          service.settings.steamPath,
          'userdata',
          accounts[1].accountId,
          '570',
          'remote',
        ),
      );
      expect(service.saves, 0);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'configuration load failure requires retry and never deploys defaults',
    (tester) async {
      service.setPackage(OfflinePatchTool.goldberg, 'fixture-v1');
      service.loadError = const OfflinePatchException('invalidInstallation');
      tester.view.physicalSize = const Size(1280, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_app(service, tasks, game: game));
      await tester.pumpAndSettle();
      expect(_key('offline-load-retry'), findsOneWidget);
      expect(
        tester.widget<ui.TonalButton>(_key('offline-deploy')).onPressed,
        isNull,
      );
      expect(service.saves, 0);
      expect(service.deployments, isEmpty);
      service.loadError = null;
      await tester.tap(_key('offline-load-retry'));
      await _waitFor(tester, _key('offline-deployment-content'));
      expect(
        tester.widget<ui.TonalButton>(_key('offline-deploy')).onPressed,
        isNotNull,
      );
      expect(service.deployments, isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
