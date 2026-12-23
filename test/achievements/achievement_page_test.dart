import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/achievements/achievement_models.dart';
import 'package:fl_steam_lua/features/achievements/achievement_service.dart';
import 'package:fl_steam_lua/features/achievements/achievements_page.dart';
import 'package:fl_steam_lua/features/achievements/achievement_icon.dart';
import 'package:fl_steam_lua/features/achievements/binary_stats_document.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/library/steam_account_picker.dart';
import 'package:fl_steam_lua/features/achievements/worker_session.dart';
import 'package:fl_steam_lua/features/network/network_cover_image.dart';
import 'package:fl_steam_lua/app/presentation/theme.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _Worker implements AchievementWorkerSession {
  _Worker(this.appId);
  final int appId;
  final states = {'first': false, 'second': true, 'server': false};
  final stats = <String, num>{'score': 10, 'time': 2.5};
  int saves = 0;
  bool failLoad = false;
  Completer<void>? loadGate;

  @override
  Future<AchievementSnapshot> load() async {
    if (failLoad) throw StateError('Fixture: Steam is not running');
    await loadGate?.future;
    return AchievementSnapshot(
      appId: appId,
      achievements: [
        Achievement(
          id: 'first',
          name: 'First steps',
          description: 'Complete the introduction',
          achieved: states['first']!,
          iconUrl: 'https://example.invalid/first-unlocked.png',
          lockedIconUrl: 'https://example.invalid/first-locked.png',
        ),
        Achievement(
          id: 'second',
          name: 'A hidden secret',
          achieved: states['second']!,
          hidden: true,
        ),
        Achievement(
          id: 'server',
          name: 'Server achievement',
          achieved: states['server']!,
          permission: 1,
        ),
      ],
      stats: [
        GameStat(
          id: 'score',
          name: 'Score',
          type: StatType.integer,
          value: stats['score']!,
          minimum: 0,
          maximum: 100,
        ),
        GameStat(
          id: 'time',
          name: 'Time played',
          type: StatType.floating,
          value: stats['time']!,
        ),
      ],
    );
  }

  @override
  Future<void> save(
    Map<String, bool> achievements,
    Map<String, num> statistics,
  ) async {
    saves++;
    states.addAll(achievements);
    stats.addAll(statistics);
  }

  @override
  Future<void> close() async {}

  @override
  Future<SteamTickets> tickets() async => throw UnimplementedError();
}

class _AccountLibrary extends LibraryService {
  _AccountLibrary({required super.paths, required super.settings});

  List<SteamLocalAccount> localAccounts = const [];
  Completer<void>? refreshGate;

  @override
  List<SteamLocalAccount> get accounts => localAccounts;

  @override
  Future<void> refreshAccounts() async {
    await refreshGate?.future;
  }

  @override
  String? avatarPath(SteamLocalAccount account) => null;

  void updateAccounts(List<SteamLocalAccount> value) {
    localAccounts = value;
    notifyListeners();
  }
}

void main() {
  const games = [
    GameEntry(appId: 10, name: 'Alpha Adventure'),
    GameEntry(appId: 20, name: 'Beta Builder'),
  ];
  late AchievementService service;
  late List<_Worker> workers;
  late Directory temp;
  late SettingsStore settings;
  bool failFirstLoad = false;
  Completer<void>? nextLoadGate;

  setUp(() async {
    workers = [];
    failFirstLoad = false;
    nextLoadGate = null;
    temp = await Directory.systemTemp.createTemp('fl-achievements-');
    final paths = AppPaths(temp.path);
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('coverCdn', 'direct');
    await settings.set('language', 'en');
    final image = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAAXNSR0'
      'IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAADsMAAA7DAcdvqGQAAAAN'
      'SURBVBhXY/jPwPAfAAUAAf+mXJtdAAAAAElFTkSuQmCC',
    );
    for (final url in [
      ...games.map((game) => game.imageUrl),
      'https://example.invalid/first-unlocked.png',
      'https://example.invalid/first-locked.png',
    ]) {
      final digest = sha256.convert(utf8.encode(url)).toString();
      final file = File(paths.file('cache/covers/network-$digest.img'));
      await file.parent.create(recursive: true);
      await file.writeAsBytes(image, flush: true);
    }
    service = AchievementService(
      accountReader: () async => const [
        SteamLocalAccount(
          steamId: '76561197960265770',
          accountName: 'fixture42',
          personaName: 'Local account 42',
          mostRecent: true,
        ),
        SteamLocalAccount(
          steamId: '76561197960265771',
          accountName: 'fixture43',
          personaName: 'Local account 43',
        ),
      ],
      sessionFactory: (appId, steamPath) async {
        final worker = _Worker(appId);
        worker.failLoad = failFirstLoad && workers.isEmpty;
        worker.loadGate = nextLoadGate;
        nextLoadGate = null;
        workers.add(worker);
        return worker;
      },
    );
  });

  tearDown(() async {
    await service.close();
    service.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester, {
    GameEntry? selectedGame,
    double width = 1100,
    double height = 820,
    bool settle = true,
    String steamPath = 'C:/FixtureSteam',
    Future<bool> Function()? steamRunningReader,
    LibraryService? library,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TestApp(
        theme: buildAppTheme(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        builder: (_, child) =>
            flapp.StatusManager(topOffset: pageToolbarHeight, child: child!),
        home: TestPage(
          child: AchievementsPage(
            service: service,
            games: games,
            steamPath: steamPath,
            settings: settings,
            selectedGame: selectedGame,
            language: 'en',
            steamRunningReader: steamRunningReader,
            library: library,
          ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Finder imageUrl(String url) => find.byWidgetPredicate(
    (widget) => widget is AchievementIcon && widget.url == url,
  );

  Finder gameCover(String url) => find.byWidgetPredicate(
    (widget) => widget is NetworkCoverImage && widget.url == url,
  );

  Future<void> search(WidgetTester tester, String value) async {
    await tester.tap(find.byKey(const ValueKey('toolbar-search-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, value);
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.runAsync(() async {
      var decoded = false;
      final images = Future.wait(
        find
            .byType(Image)
            .evaluate()
            .map(
              (element) =>
                  precacheImage((element.widget as Image).image, element),
            ),
      ).whenComplete(() => decoded = true);
      for (var pump = 0; pump < 100 && !decoded; pump++) {
        await tester.pump();
        await Future<void>(() {});
      }
      expect(
        decoded,
        isTrue,
        reason: 'Images must finish before fixture cleanup',
      );
      await images;
    });
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets(
    'game browser restores covers, sorting, list view and AppID search',
    (tester) async {
      await mount(tester);
      expect(find.byType(GridView), findsOneWidget);
      final grid = tester.widget<GridView>(find.byType(GridView));
      expect(
        grid.padding!.resolve(TextDirection.ltr).top,
        flapp.pageContentTopInset,
      );
      expect(gameCover(games.first.imageUrl), findsOneWidget);
      await tester.tap(find.byTooltip('List view'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Sort'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AppID descending'));
      await tester.pumpAndSettle();
      final firstRow = find.byKey(const ValueKey('achievement-game-20'));
      expect(firstRow, findsOneWidget);
      expect(
        find.descendant(of: firstRow, matching: find.text('Beta Builder')),
        findsOneWidget,
      );
      await search(tester, '20');
      expect(find.text('Alpha Adventure'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('achievement-game-20')));
      await tester.pumpAndSettle();
      expect(service.game!.appId, 20);
      expect(find.text('First steps'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('achievement-list-fade')),
        findsOneWidget,
      );
      final achievementList = tester.widget<ListView>(
        find
            .descendant(
              of: find.byKey(const ValueKey('achievement-list-fade')),
              matching: find.byType(ListView),
            )
            .first,
      );
      expect(achievementList.padding!.resolve(TextDirection.ltr).top, 24);
      final save = tester.widget<flapp.DashboardIconButton>(
        find.byKey(const ValueKey('achievement-save')),
      );
      expect(save.onPressed, isNull);
      expect(workers.single.saves, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'bulk changes stage, invert and discard without changing protected achievements',
    (tester) async {
      await mount(tester, selectedGame: games.first);
      final protected = tester.widget<ui.DecorationListItem>(
        find.byKey(const ValueKey('achievement-toggle-server')),
      );
      expect((protected.trailing! as ui.Switch).onChanged, isNull);
      expect(
        imageUrl('https://example.invalid/first-locked.png'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('achievement-unlock-all')));
      await tester.pumpAndSettle();
      expect(service.pending, {'first': true});
      expect(
        imageUrl('https://example.invalid/first-unlocked.png'),
        findsOneWidget,
      );
      expect(find.text('Pending'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('achievement-lock-all')));
      await tester.pumpAndSettle();
      expect(service.pending, {'second': false});
      await tester.tap(find.byKey(const ValueKey('achievement-invert')));
      await tester.pumpAndSettle();
      expect(service.pending, {'first': true});
      expect(workers.single.states['server'], false);
      expect(workers.single.saves, 0);
      await tester.tap(find.byKey(const ValueKey('achievement-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(service.hasChanges, false);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'statistics and achievement changes only write after explicit save confirmation',
    (tester) async {
      await mount(tester, selectedGame: games.first);
      await tester.tap(find.byKey(const ValueKey('achievement-toggle-first')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Statistics (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Score'));
      await tester.pumpAndSettle();
      expect(find.byType(flapp.FormPage), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.enterText(statEditorField(), '22');
      await tester.tap(find.text('Stage change'));
      await tester.pumpAndSettle();
      expect(service.pendingStats, {'score': 22});
      expect(find.text('Pending'), findsOneWidget);
      expect(workers.single.saves, 0);
      await tester.tap(find.byKey(const ValueKey('achievement-save')));
      await tester.pumpAndSettle();
      expect(find.text('10 → 22'), findsOneWidget);
      expect(workers.single.saves, 0);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(service.hasChanges, true);
      await tester.tap(find.byKey(const ValueKey('achievement-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save to Steam'));
      await tester.pumpAndSettle();
      expect(workers.single.saves, 1);
      expect(workers.single.states['first'], true);
      expect(workers.single.stats['score'], 22);
      expect(service.hasChanges, false);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'statistic dialog retains its field through dismissal and can reopen',
    (tester) async {
      await mount(tester, selectedGame: games.first);
      await tester.tap(find.text('Statistics (2)'));
      await tester.pumpAndSettle();
      await search(tester, 'score');
      await tester.tap(find.byTooltip('Edit statistic'));
      await tester.pumpAndSettle();
      final dialogField = statEditorField();
      await tester.enterText(dialogField, '35');
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(service.pendingStats, isEmpty);
      await tester.tap(find.byTooltip('Edit statistic'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(dialogField).controller!.text, '10');
      await tester.enterText(dialogField, '35');
      await tester.tap(find.text('Stage change'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(service.pendingStats, {'score': 35});
      expect(workers.single.saves, 0);
    },
  );

  testWidgets(
    'browsing preserves edits and switching games asks before discarding',
    (tester) async {
      await mount(tester);
      await tester.tap(find.byKey(const ValueKey('achievement-game-10')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      final editorRoute = ui.routeOf(
        tester.element(find.byType(AchievementsPage).last),
      )!;
      expect(editorRoute.isFirst, isFalse);
      expect(editorRoute.animation!.value, lessThan(1));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('achievement-unlock-all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(
        ui.routeOf(tester.element(find.byType(AchievementsPage)))!.isFirst,
        isTrue,
      );
      expect(find.text('Continue editing Alpha Adventure'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('achievement-continue-editing')),
          matching: find.byType(ui.ItemPositionProvider),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('achievement-game-list-fade')),
        findsOneWidget,
      );
      await tester.tap(find.text('Continue editing Alpha Adventure'));
      await tester.pumpAndSettle();
      expect(service.pending, {'first': true});
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('achievement-game-20')));
      await tester.pumpAndSettle();
      expect(find.text('Discard pending changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(service.game!.appId, 10);
      expect(service.pending, {'first': true});
      await tester.tap(find.byKey(const ValueKey('achievement-game-20')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard and continue'));
      await tester.pumpAndSettle();
      expect(service.game!.appId, 20);
      expect(service.hasChanges, false);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('achievement-continue-editing')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'failed first load leaves reload available and retries the same AppID',
    (tester) async {
      failFirstLoad = true;
      await mount(tester, selectedGame: games.first);
      expect(service.data, isNull);
      expect(
        find.textContaining('Fixture: Steam is not running'),
        findsNothing,
      );
      final reload = tester.widget<flapp.DashboardIconButton>(
        find.byKey(const ValueKey('achievement-reload')),
      );
      expect(reload.onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey('achievement-reload')));
      await tester.pumpAndSettle();
      expect(workers.length, 2);
      expect(service.data!.appId, 10);
      expect(find.text('First steps'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('editor shows a loading skeleton while achievements load', (
    tester,
  ) async {
    final gate = Completer<void>();
    nextLoadGate = gate;
    await mount(tester, selectedGame: games.first, settle: false);
    await tester.pump();
    expect(find.byType(ui.SkeletonPill), findsWidgets);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('First steps'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Future<void> offlineFiles({bool withCache = true}) async {
    List<int> text(String value) => [...utf8.encode(value), 0];
    List<int> string(String key, String value) => [
      1,
      ...text(key),
      ...text(value),
    ];
    List<int> object(String key, List<int> values) => [
      0,
      ...text(key),
      ...values,
      8,
    ];
    final stats = Directory('${temp.path}/appcache/stats');
    await stats.create(recursive: true);
    await File('${stats.path}/UserGameStatsSchema_10.bin').writeAsBytes([
      ...object(
        '10',
        object('stats', [
          ...object('5', [
            ...string('type', 'ACHIEVEMENTS'),
            ...object('bits', [
              ...object('0', [
                ...string('name', 'first'),
                ...object(
                  'display',
                  string('name', 'First offline achievement'),
                ),
              ]),
              ...object('1', [
                ...string('name', 'second'),
                ...object(
                  'display',
                  string('name', 'Second offline achievement'),
                ),
              ]),
            ]),
          ]),
          ...object('6', [
            ...string('type', 'INT'),
            ...string('name', 'score'),
          ]),
        ]),
      ),
      8,
    ]);
    if (withCache) {
      final document = BinaryStatsDocument(
        BinaryStatsNode.object('', [
          BinaryStatsNode.object('cache', [
            BinaryStatsNode.integer('crc', 0),
            BinaryStatsNode.integer('PendingChanges', 0),
            BinaryStatsNode.object('5', [
              BinaryStatsNode.integer('data', 1),
              BinaryStatsNode.object('AchievementTimes', [
                BinaryStatsNode.integer('0', 1700000000),
              ]),
            ]),
          ]),
        ]),
      );
      await File('${stats.path}/UserGameStats_42_10.bin')
          .writeAsBytes(document.encode());
    }
  }

  Future<void> waitForLoad(WidgetTester tester) async {
    for (var i = 0; i < 100 && service.isLoading; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(service.isLoading, isFalse);
    await tester.pumpAndSettle();
  }

  Future<void> chooseMode(WidgetTester tester, AchievementEditMode mode) async {
    await tester.tap(find.byKey(const ValueKey('scaffold-title-menu')));
    await tester.pumpAndSettle();
    final text = lookupAppLocalizations(const Locale('en'));
    final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
    final option = menu.items.singleWhere(
      (item) =>
          item.label ==
          (mode == AchievementEditMode.offline
              ? text.achievementOfflineMode
              : text.achievementOnlineMode),
    );
    Navigator.of(tester.element(find.byType(ui.PopupMenu))).pop();
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      option.onPressed!();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump(const Duration(milliseconds: 600));
    await waitForLoad(tester);
  }

  testWidgets(
    'account loading blocks game entry and library updates refresh the selector',
    (tester) async {
      final library = _AccountLibrary(
        paths: settings.paths,
        settings: settings,
      );
      addTearDown(library.dispose);
      library.localAccounts = const [
        SteamLocalAccount(
          steamId: '76561197960265770',
          accountName: 'fixture42',
          personaName: 'Library account 42',
          mostRecent: true,
        ),
      ];
      final gate = Completer<void>();
      library.refreshGate = gate;
      await mount(
        tester,
        steamRunningReader: () async => false,
        library: library,
        settle: false,
      );
      await tester.pump();
      expect(
        tester
            .widget<SteamAccountSelectorButton>(
              find.byKey(const ValueKey('achievement-account-menu')),
            )
            .enabled,
        isFalse,
      );
      await tester.tap(find.text('Alpha Adventure'));
      await tester.pump();
      expect(service.game, isNull);
      gate.complete();
      await tester.pumpAndSettle();
      library.updateAccounts(const [
        SteamLocalAccount(
          steamId: '76561197960265770',
          accountName: 'fixture42',
          personaName: 'Renamed library account 42',
          mostRecent: true,
        ),
        SteamLocalAccount(
          steamId: '76561197960265772',
          accountName: 'fixture44',
          personaName: 'New library account 44',
        ),
      ]);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('achievement-account-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Renamed library account 42'), findsOneWidget);
      expect(find.text('New library account 44'), findsOneWidget);
      expect(find.text('Local account 43'), findsNothing);
      expect(service.game, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'offline browser selects another account before opening and writes only its cache',
    (tester) async {
      await tester.runAsync(() => offlineFiles());
      final currentCache = File(
        '${temp.path}/appcache/stats/UserGameStats_42_10.bin',
      );
      final selectedCache = File(
        '${temp.path}/appcache/stats/UserGameStats_43_10.bin',
      );
      final original = await tester.runAsync(currentCache.readAsBytes);
      await tester.runAsync(
        () => mount(
          tester,
          steamPath: temp.path,
          steamRunningReader: () async => false,
          settle: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(service.game, isNull);
      await tester.tap(find.byKey(const ValueKey('achievement-account-menu')));
      await tester.pumpAndSettle();
      expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
      expect(find.text('All accounts'), findsNothing);
      await tester.tap(find.text('Local account 43'));
      await tester.pumpAndSettle();
      expect(service.game, isNull);
      await tester.runAsync(() async {
        await tester.tap(find.text('Alpha Adventure'));
        await tester.pump();
      });
      await waitForLoad(tester);
      expect(service.mode, AchievementEditMode.offline);
      expect(service.accountId, '43');
      expect(workers, isEmpty);
      expect(
        service.data!.achievements.every((item) => !item.stateKnown),
        isTrue,
      );
      expect(
        find.byKey(const ValueKey('achievement-account-menu')),
        findsOneWidget,
      );
      service.setAchievement('first', true);
      await tester.runAsync(service.save);
      await tester.pumpAndSettle();
      expect(await tester.runAsync(selectedCache.exists), isTrue);
      expect(await tester.runAsync(currentCache.readAsBytes), original);
      await chooseMode(tester, AchievementEditMode.online);
      expect(service.mode, AchievementEditMode.online);
      await chooseMode(tester, AchievementEditMode.offline);
      await waitForLoad(tester);
      expect(service.accountId, '43');
      expect(service.data!.achievements.first.achieved, isTrue);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    },
  );

  testWidgets(
    'offline time-only changes use strict local time and save confirmation',
    (tester) async {
      await tester.runAsync(() => offlineFiles());
      await tester.runAsync(
        () => mount(
          tester,
          selectedGame: games.first,
          steamPath: temp.path,
          steamRunningReader: () async => false,
          settle: false,
        ),
      );
      await waitForLoad(tester);
      expect(service.mode, AchievementEditMode.offline);
      expect(service.accountId, '42');
      expect(workers, isEmpty);
      expect(
        find.byKey(const ValueKey('achievement-account-menu')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('achievement-time-first')));
      await tester.pumpAndSettle();
      Finder field(String key) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(TextField),
      );
      await tester.enterText(field('achievement-time-date'), '2026-02-30');
      await tester.enterText(field('achievement-time-clock'), '12:30:00');
      await tester.tap(find.text('Stage change'));
      await tester.pumpAndSettle();
      final texts = lookupAppLocalizations(const Locale('en'));
      expect(find.text(texts.achievementInvalidTime), findsOneWidget);
      expect(service.hasChanges, isFalse);
      await tester.enterText(field('achievement-time-date'), '2200-02-28');
      await tester.tap(find.text('Stage change'));
      await tester.pumpAndSettle();
      expect(find.byType(flapp.FormPage), findsOneWidget);
      expect(find.text(texts.achievementInvalidTime), findsOneWidget);
      await tester.enterText(field('achievement-time-date'), '2026-02-28');
      await tester.tap(find.text('Stage change'));
      await tester.pumpAndSettle();
      final expected = DateTime(2026, 2, 28, 12, 30).toUtc();
      expect(service.pendingTimes, {'first': expected});
      expect(service.pending, isEmpty);
      expect(service.changeCount, 1);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('achievement-save')));
      });
      await tester.pumpAndSettle();
      expect(find.text(texts.achievementSaveLocal), findsOneWidget);
      expect(find.text('Save to Steam'), findsNothing);
      expect(find.textContaining('2026-02-28 12:30:00'), findsWidgets);
      await tester.runAsync(() async {
        await tester.tap(find.text(texts.achievementSaveLocal));
        for (var i = 0; i < 100 && service.isSaving; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(service.isSaving, isFalse);
      expect(service.hasChanges, isFalse);
      expect(service.data!.achievements.first.unlockedAt, expected);
      expect(workers, isEmpty);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    },
  );

  testWidgets(
    'mode remains switchable after online failure and unknown states are not locked',
    (tester) async {
      failFirstLoad = true;
      await tester.runAsync(() => offlineFiles(withCache: false));
      await mount(tester, selectedGame: games.first, steamPath: temp.path);
      expect(service.data, isNull);
      await tester.drag(
        find.text(
          lookupAppLocalizations(const Locale('en')).operationFailedDetails,
        ),
        const Offset(500, 0),
      );
      await tester.pumpAndSettle();
      await chooseMode(tester, AchievementEditMode.offline);
      await waitForLoad(tester);
      expect(service.mode, AchievementEditMode.offline);
      expect(
        service.data!.achievements.every((item) => !item.stateKnown),
        isTrue,
      );
      expect(find.byType(ui.Switch), findsNothing);
      await tester.tap(find.byTooltip('Filter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Locked'));
      await tester.pumpAndSettle();
      expect(find.text('First offline achievement'), findsNothing);
      expect(find.text('Second offline achievement'), findsNothing);
      expect(service.hasChanges, isFalse);
      await unmount(tester);
    },
  );

  testWidgets(
    'offline mode and account switches both confirm pending changes',
    (tester) async {
      await tester.runAsync(() => offlineFiles());
      await tester.runAsync(
        () => mount(
          tester,
          selectedGame: games.first,
          steamPath: temp.path,
          steamRunningReader: () async => false,
          settle: false,
        ),
      );
      await waitForLoad(tester);
      await tester.tap(find.byKey(const ValueKey('achievement-toggle-second')));
      await tester.pumpAndSettle();
      await chooseMode(tester, AchievementEditMode.online);
      expect(find.text('Discard pending changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(service.mode, AchievementEditMode.offline);
      expect(service.hasChanges, isTrue);
      await tester.tap(find.byKey(const ValueKey('achievement-account-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Local account 43'));
      await tester.pumpAndSettle();
      expect(find.text('Discard pending changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(service.accountId, '42');
      expect(service.hasChanges, isTrue);
      await unmount(tester);
    },
  );

  testWidgets(
    'compact editor keeps bulk tools and save action visible without overflow',
    (tester) async {
      await mount(tester, selectedGame: games.first, width: 700, height: 720);
      await tester.tap(find.byKey(const ValueKey('achievement-unlock-all')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('achievement-save')).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('achievement-lock-all')).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('achievement-invert')).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('achievement-bulk-toolbar')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

Finder statEditorField() => find.descendant(
  of: find.byType(flapp.FormPage),
  matching: find.byType(TextField),
);
