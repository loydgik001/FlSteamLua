import 'dart:async';
import 'dart:io';
import 'dart:ui' as painting;

import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/app/dashboard_page.dart';
import 'package:fl_steam_lua/app/game_detail_page.dart';
import 'package:fl_steam_lua/app/library_game_detail_page.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/game_launch_mode.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/library/game_versions.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/library/local_steam_data.dart';
import 'package:fl_steam_lua/features/steam_protocol/app_info.dart';
import 'package:fl_steam_lua/features/store/store_service.dart';
import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as ui;

import '../helpers/prism_test_app.dart';

class _LocalData extends LocalSteamDataReader {
  LocalSteamGameData data = const LocalSteamGameData(
    assets: LocalSteamLibraryAssets(),
  );

  @override
  Future<LocalSteamGameData> read(
    String steamPath,
    int appId, {
    required String language,
  }) async => data;
}

class _Library extends LibraryService {
  _Library(AppPaths paths, SettingsStore settings)
    : super(paths: paths, settings: settings);

  List<GameEntry> entries = [];
  bool connected = true;
  final _localData = _LocalData();
  @override
  _LocalData get localSteamData => _localData;
  int? lanAppId;

  @override
  Future<void> launchGoldbergLan(int appId, {TaskContext? task}) async {
    lanAppId = appId;
  }

  final launches =
      <
        ({
          int appId,
          List<String> launchArguments,
          GameLaunchMode? mode,
          int? steamLaunchOption,
          GameLaunch? gameLaunchOption,
        })
      >[];

  @override
  Future<void> launch(
    int appId, {
    List<String> launchArguments = const [],
    GameLaunchMode? mode,
    int? steamLaunchOption,
    GameLaunch? gameLaunchOption,
    TaskContext? task,
  }) async {
    launches.add((
      appId: appId,
      launchArguments: launchArguments,
      mode: mode,
      steamLaunchOption: steamLaunchOption,
      gameLaunchOption: gameLaunchOption,
    ));
  }

  @override
  List<GameEntry> get games => List.unmodifiable(entries);

  @override
  String? get steamPath => connected ? 'C:/FixtureSteam' : null;

  @override
  List<String> get warnings => [];

  @override
  bool get isScanning => false;
}

class _Metadata extends KeyCacheService {
  _Metadata({required super.paths, required super.settings});

  late Completer<SteamAppInfo> current = Completer<SteamAppInfo>();
  SteamAppInfo? cached;
  DateTime? updatedAt;
  bool hasCache = true;
  final refreshes = <bool>[];

  @override
  Future<SteamAppInfoCacheRecord?> cachedPublicAppMetadataRecord(
    int appId,
  ) async {
    if (!hasCache) return null;
    final info =
        cached ??
        SteamAppInfo.fromData(appId, {
          'depots': {
            'branches': {
              'public': {'buildid': '390'},
            },
          },
        });
    return SteamAppInfoCacheRecord(
      appId: appId,
      info: info,
      source: SteamAppInfoSource.pics,
      updatedAt:
          updatedAt ?? DateTime.now().toUtc().subtract(const Duration(days: 2)),
    );
  }

  @override
  Future<SteamAppInfo> loadPublicAppMetadata(
    int appId, {
    TaskContext? task,
    bool forceRefresh = false,
    String? localAppInfoStamp,
  }) {
    expect(forceRefresh, isTrue);
    refreshes.add(forceRefresh);
    return current.future;
  }
}

class _Store extends StoreService {
  bool fail = false;
  Completer<StoreGameDetails>? pending;
  final detailsById = <int, StoreGameDetails>{};
  final detailRequests = <int>[];
  final nameRequests = <List<int>>[];

  @override
  Future<StoreGameDetails> details(int appId, {Future<void>? cancelled}) async {
    detailRequests.add(appId);
    if (fail) throw const StoreException('Fixture: offline');
    if (pending case final request?) {
      return cancelled == null
          ? request.future
          : Future.any([
              request.future,
              cancelled.then<StoreGameDetails>(
                (_) => throw const StoreRequestCancelled(),
              ),
            ]);
    }
    return detailsById[appId] ??
        StoreGameDetails(
          appId: appId,
          name: appId == 441 ? 'Fixture DLC' : 'Fixture Adventure',
          headerImage: 'https://example.invalid/header.jpg',
          description: 'A real fixture description.',
          dlcIds: appId == 440 ? [441, 442] : const [],
          type: appId == 441 ? 'dlc' : 'game',
          parentGame: appId == 441
              ? const StoreGame(
                  appId: 440,
                  name: 'Fixture Adventure',
                  headerImage: 'https://example.invalid/header.jpg',
                  type: 'game',
                )
              : null,
          developers: const ['Fixture Studio'],
        );
  }

  @override
  Future<Map<int, String>> namesForIds(
    Iterable<int> appIds, {
    Future<void>? cancelled,
  }) async {
    final ids = appIds.toList(growable: false);
    nameRequests.add(ids);
    return {for (final id in ids) id: 'Fixture DLC $id'};
  }
}

class _Services extends AppServices {
  _Services(super.paths)
    : fakeLibrary = _Library(paths, SettingsStore(paths)),
      fakeStore = _Store() {
    _metadata = _Metadata(paths: paths, settings: settings);
  }

  _Metadata? _metadata;

  @override
  KeyCacheService get keyCache => _metadata ?? super.keyCache;

  final _Library fakeLibrary;
  final _Store fakeStore;

  @override
  LibraryService get library => fakeLibrary;

  @override
  StoreService get store => fakeStore;

  @override
  void dispose() {
    final settings = fakeLibrary.settings;
    super.library.dispose();
    super.store.dispose();
    super.keyCache.dispose();
    super.dispose();
    settings.dispose();
  }
}

void main() {
  late Directory temp;
  late _Services services;
  const game = GameEntry(appId: 440, name: 'Fixture Adventure');

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('flsteamlua-detail-test-');
    services = _Services(AppPaths(temp.path));
    services.fakeLibrary.entries = [game];
  });

  tearDown(() async {
    services.dispose();
    await temp.delete(recursive: true);
  });

  Widget app(Widget page, {String language = 'en'}) => TestApp(
    locale: Locale(language),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: appLocalizationsDelegates,
    builder: (_, child) => flapp.StatusManager(child: child!),
    home: page,
  );

  void largeView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 1050);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  GameDetailPage detail({
    GameEntry selected = game,
    void Function(BuildContext, GameEntry)? onOpenGame,
    Future<void> Function(GameEntry)? onAddGame,
  }) => GameDetailPage(
    store: services.fakeStore,
    game: selected,
    onOpenGame: onOpenGame ?? (_, _) {},
    onAddGame: onAddGame,
  );

  testWidgets(
    'library keeps local actions while refreshing and pins tabs below the revealed title',
    (tester) async {
      largeView(tester);
      await tester.pumpWidget(
        app(
          LibraryGameDetailPage(
            services: services,
            game: game,
            onDestination: (_, _) {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Install with Steam'), findsOneWidget);
      expect(find.byKey(const ValueKey('online-launch-440')), findsNothing);
      expect(find.text('Installed'), findsNothing);
      expect(find.text('390'), findsOneWidget);
      expect(find.byType(ui.FloatingHeader), findsNothing);
      final title = find.descendant(
        of: find.byType(flapp.ToolbarSearchBar),
        matching: find.text(game.name),
      );
      expect(title, findsNothing);
      services._metadata!.current.complete(
        SteamAppInfo.fromData(440, {
          'depots': {
            'branches': {
              'public': {'buildid': '412'},
            },
            '441': {
              'manifests': {
                'public': {'gid': '18446744073709551615'},
              },
            },
          },
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('412'), findsOneWidget);
      expect(find.text('390'), findsNothing);
      await tester.drag(
        find.byKey(const ValueKey('library-game-scroll')),
        const Offset(0, -580),
      );
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);
      final tabs = find.byKey(const ValueKey('library-game-tabs'));
      final pinned = tester.getTopLeft(tabs).dy;
      expect(pinned, greaterThanOrEqualTo(ui.pageToolbarHeight));
      await tester.tap(find.text('Depots'));
      await tester.pumpAndSettle();
      expect(find.text('18446744073709551615'), findsOneWidget);
      expect(tester.getTopLeft(tabs).dy, closeTo(pinned, .5));
      expect(services.fakeStore.detailRequests, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'fresh metadata avoids a remote load until refresh and survives an offline refresh',
    (tester) async {
      largeView(tester);
      final metadata = services._metadata!;
      metadata.updatedAt = DateTime.now().toUtc();
      await tester.pumpWidget(
        app(
          LibraryGameDetailPage(
            services: services,
            game: game,
            onDestination: (_, _) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('390'), findsOneWidget);
      expect(metadata.refreshes, isEmpty);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      expect(metadata.refreshes, [true]);
      expect(find.text('390'), findsOneWidget);
      metadata.current.completeError(const FormatException('Fixture: offline'));
      await tester.pumpAndSettle();
      expect(find.text('390'), findsOneWidget);
      expect(
        find.text(localizationsFor('en').gameLocalMetadataError),
        findsNothing,
      );

      metadata.current = Completer<SteamAppInfo>();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      metadata.current.complete(
        SteamAppInfo.fromData(game.appId, {
          'depots': {
            'branches': {
              'public': {'buildid': '412'},
            },
          },
        }),
      );
      await tester.pumpAndSettle();
      expect(metadata.refreshes, [true, true]);
      expect(find.text('412'), findsOneWidget);
      expect(find.text('390'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'local app info supplies launch options before the network and stays visible offline',
    (tester) async {
      largeView(tester);
      final installed = game.copyWith(isInstalled: true);
      services.fakeLibrary.entries = [installed];
      services._metadata!.hasCache = false;
      services.fakeLibrary.localSteamData.data = LocalSteamGameData(
        appInfo: LocalSteamAppInfoSnapshot(
          info: SteamAppInfo.fromData(game.appId, {
            'depots': {
              'branches': {
                'public': {'buildid': '401'},
              },
            },
            'config': {
              'launch': {
                '0': {
                  'executable': 'Game.exe',
                  'description': 'Local safe mode',
                  'type': 'option1',
                  'config': {'oslist': 'windows', 'osarch': '64'},
                },
              },
            },
          }),
          stamp: 'fixture-local-stamp',
          readAt: DateTime.now().toUtc(),
        ),
        assets: const LocalSteamLibraryAssets(),
      );
      await tester.pumpWidget(
        app(
          LibraryGameDetailPage(
            services: services,
            game: installed,
            onDestination: (_, _) {},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('401'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('game-launch-options-440')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Local safe mode'), findsOneWidget);
      services._metadata!.current.completeError(
        const FormatException('Fixture: offline'),
      );
      await tester.pumpAndSettle();
      expect(find.text('401'), findsOneWidget);
      expect(find.text('Local safe mode'), findsOneWidget);
      expect(
        find.text(localizationsFor('en').gameLocalMetadataError),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'local artwork is shown without app info and retained across metadata refresh',
    (tester) async {
      largeView(tester);
      final hero = await tester.runAsync(() async {
        final recorder = painting.PictureRecorder();
        painting.Canvas(recorder)
            .drawColor(const Color(0xff244b75), painting.BlendMode.src);
        final picture = recorder.endRecording();
        final image = await picture.toImage(4, 4);
        picture.dispose();
        final bytes = await image.toByteData(
          format: painting.ImageByteFormat.png,
        );
        image.dispose();
        return File('${temp.path}/hero.png').writeAsBytes(
          bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
      });
      final metadata = services._metadata!..hasCache = false;
      services.fakeLibrary.localSteamData.data = LocalSteamGameData(
        assets: LocalSteamLibraryAssets(heroFile: hero!.path),
      );
      await tester.pumpWidget(
        app(
          LibraryGameDetailPage(
            services: services,
            game: game,
            onDestination: (_, _) {},
          ),
        ),
      );
      await tester.pump();
      final background = find.byKey(const ValueKey('library-game-background'));
      expect(tester.widget<flapp.AppImage>(background).file?.path, hero.path);
      metadata.current.completeError(const FormatException('Fixture: offline'));
      await tester.pumpAndSettle();
      expect(
        find.text(localizationsFor('en').gameLocalMetadataError),
        findsNothing,
      );

      services.fakeLibrary.localSteamData.data = const LocalSteamGameData(
        assets: LocalSteamLibraryAssets(),
      );
      metadata.current = Completer<SteamAppInfo>();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pump();
      metadata.current.complete(
        SteamAppInfo.fromData(game.appId, {
          'depots': {
            'branches': {
              'public': {'buildid': '412'},
            },
          },
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('412'), findsOneWidget);
      expect(tester.widget<flapp.AppImage>(background).file?.path, hero.path);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'launch methods combine built-in modes, online options and game metadata',
    (tester) async {
      largeView(tester);
      final installed = game.copyWith(
        isInstalled: true,
        installPath: 'Games/Fixture',
      );
      services.fakeLibrary.entries = [installed];
      await tester.pumpWidget(
        app(
          LibraryGameDetailPage(
            services: services,
            game: installed,
            onDestination: (_, _) {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final launch = find.byKey(const ValueKey('game-launch-options-440'));
      final play = tester.getRect(find.text('Play'));
      final online = tester.getRect(launch);
      expect(online.left, greaterThan(play.right));
      expect(online.center.dy, closeTo(play.center.dy, 1));

      for (final mode in GameLaunchMode.values) {
        await tester.tap(launch);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await tester.tap(
          find.text(switch (mode) {
            GameLaunchMode.steam => 'Steam launch',
            GameLaunchMode.steamReadyExecutable =>
              'Steam ready, then launch program',
            GameLaunchMode.executableOnly => 'Program only',
          }),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(services.fakeLibrary.launches.last.appId, game.appId);
        expect(services.fakeLibrary.launches.last.mode, mode);
      }

      await tester.tap(launch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('Goldberg LAN play'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(services.fakeLibrary.lanAppId, game.appId);

      for (final args in [
        const ['-onlinefix'],
        const ['-onlinefix', '-realappid'],
      ]) {
        await tester.tap(launch);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        final item = find.text('Online launch (${args.join(' ')})');
        await tester.ensureVisible(item);
        await tester.pump();
        await tester.tap(item);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(services.fakeLibrary.launches.last.appId, game.appId);
        expect(services.fakeLibrary.launches.last.launchArguments, args);
      }

      await tester.tap(launch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      services._metadata!.current.complete(
        SteamAppInfo.fromData(game.appId, {
          'common': {'name': game.name},
          'config': {
            'launch': {
              '0': {
                'executable': 'Game.exe',
                'description': 'Launch',
                'type': 'default',
                'config': {'oslist': 'windows', 'osarch': '64'},
              },
              '3': {
                'executable': 'Game.exe',
                'arguments': '-safemode',
                'description': 'Safe mode',
                'type': 'option1',
                'config': {'oslist': 'windows', 'osarch': '64'},
              },
              '4': {
                'executable': 'Legacy.exe',
                'arguments': '-legacy',
                'description': 'Legacy mode',
                'config': {'oslist': 'windows', 'osarch': '32'},
              },
              '5': {
                'executable': 'GameLinux',
                'description': 'Linux mode',
                'type': 'option2',
                'config': {'oslist': 'linux'},
              },
            },
          },
        }),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Safe mode'), findsOneWidget);
      expect(find.text('Legacy mode'), findsOneWidget);
      expect(find.text('Linux mode'), findsNothing);

      await tester.ensureVisible(find.text('Safe mode'));
      await tester.pump();
      await tester.tap(find.text('Safe mode'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(services.fakeLibrary.launches.last.steamLaunchOption, 1);
      expect(services.fakeLibrary.launches.last.gameLaunchOption, isNull);

      await tester.tap(launch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.ensureVisible(find.text('Legacy mode'));
      await tester.pump();
      await tester.tap(find.text('Legacy mode'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(services.fakeLibrary.launches.last.steamLaunchOption, isNull);
      expect(
        services.fakeLibrary.launches.last.gameLaunchOption?.executable,
        'Legacy.exe',
      );
      expect(
        services.fakeLibrary.launches.last.gameLaunchOption?.arguments,
        '-legacy',
      );
      expect(services.fakeLibrary.launches, hasLength(7));
      expect(services.fakeStore.detailRequests, isEmpty);
    },
  );

  testWidgets('store details show official metadata and optional actions', (
    tester,
  ) async {
    largeView(tester);
    services.fakeStore.detailsById[440] = const StoreGameDetails(
      appId: 440,
      name: 'Fixture Adventure',
      headerImage: 'https://example.invalid/header.jpg',
      description: 'Official store description.',
      contentBlocks: [StoreParagraph('Official detailed description.')],
      type: 'game',
      releaseDate: '1 Jan, 2026',
      developers: ['Fixture Studio'],
      publishers: ['Fixture Publisher'],
      genres: ['Action'],
      platforms: ['Windows'],
    );
    var opened = 0;
    await tester.pumpWidget(
      app(
        detail(
          onAddGame: (_) async {
            opened++;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Official store description.'), findsOneWidget);
    expect(find.text('Official detailed description.'), findsOneWidget);
    expect(find.text('Fixture Publisher'), findsOneWidget);
    expect(find.text('Action'), findsOneWidget);
    expect(find.byTooltip('Open Steam Store'), findsOneWidget);
    await tester.tap(find.text('Add to library'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(services.fakeLibrary.games.single.name, game.name);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DLC opens its official base game relationship', (tester) async {
    largeView(tester);
    services.fakeStore.detailsById[441] = const StoreGameDetails(
      appId: 441,
      name: 'Fixture DLC',
      headerImage: 'https://example.invalid/header.jpg',
      type: 'dlc',
      parentGame: StoreGame(
        appId: 440,
        name: 'Fixture Adventure',
        headerImage: 'https://example.invalid/header.jpg',
        type: 'game',
      ),
    );
    final opened = <int>[];
    await tester.pumpWidget(
      app(
        detail(
          selected: const GameEntry(appId: 441, name: 'Fixture DLC'),
          onOpenGame: (_, parent) => opened.add(parent.appId),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('game-detail-view-base-game')));
    expect(opened, [440]);
    expect(services.fakeStore.detailRequests, [441]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DLC names load on the editions tab and open by AppID', (
    tester,
  ) async {
    largeView(tester);
    final opened = <int>[];
    await tester.pumpWidget(
      app(detail(onOpenGame: (_, dlc) => opened.add(dlc.appId))),
    );
    await tester.pumpAndSettle();
    expect(services.fakeStore.nameRequests, isEmpty);

    final section = find.text('DLC');
    await tester.ensureVisible(section);
    await tester.tap(section);
    await tester.pumpAndSettle();
    expect(services.fakeStore.nameRequests, [
      [441, 442],
    ]);
    expect(find.text('Fixture DLC 441'), findsOneWidget);
    await tester.tap(find.text('Fixture DLC 441'));
    expect(opened, [441]);
    expect(services.fakeStore.detailRequests, [440]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unavailable Store data can be retried', (tester) async {
    largeView(tester);
    services.fakeStore.fail = true;
    await tester.pumpWidget(app(detail()));
    await tester.pumpAndSettle();
    expect(find.text('Store unavailable'), findsOneWidget);
    expect(
      find.text('Steam has no store details for this app right now.'),
      findsOneWidget,
    );

    services.fakeStore.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('A real fixture description.'), findsOneWidget);
    expect(services.fakeStore.detailRequests, [440, 440]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending Store lookup is cancelled when the page leaves', (
    tester,
  ) async {
    largeView(tester);
    services.fakeStore.pending = Completer<StoreGameDetails>();
    await tester.pumpWidget(app(detail()));
    await tester.pump();
    await tester.pumpWidget(app(const SizedBox.shrink()));
    services.fakeStore.pending!.complete(
      const StoreGameDetails(appId: 440, name: 'Late data', headerImage: ''),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard has meaningful empty state without invented games', (
    tester,
  ) async {
    largeView(tester);
    services.fakeLibrary.entries = [];
    services.fakeLibrary.connected = false;
    var settingsOpened = 0;
    await tester.pumpWidget(
      app(
        TestPage(
          child: DashboardPage(
            services: services,
            onNavigate: (_) {},
            detailBuilder: (_) => const SizedBox(),
            onSettings: () => settingsOpened++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Fixture Adventure'), findsNothing);
    expect(find.byTooltip('Choose Steam folder'), findsOneWidget);
    await tester.tap(find.byTooltip('Choose Steam folder'));
    expect(settingsOpened, 1);
    expect(tester.takeException(), isNull);
  });
}
