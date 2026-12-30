import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_resolver.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_registry.dart';
import 'package:fl_steam_lua/features/dlc_management/lua_dlc_page.dart';
import 'package:fl_steam_lua/features/dlc_management/lua_dlc_service.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/manifests/manifest_source_service.dart';
import 'package:fl_steam_lua/features/steam_protocol/app_info.dart';
import 'package:fl_steam_lua/features/store/store_service.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _Library extends LibraryService {
  _Library(AppPaths paths, SettingsStore settings)
    : super(paths: paths, settings: settings);

  final List<GameEntry> entries = [];
  String lua = '';
  final saved = <String>[];
  bool failSave = false;
  @override
  List<GameEntry> get games => List.unmodifiable(entries);
  @override
  Future<String> readLua(int appId) async => lua;
  @override
  Future<LuaValidationResult> saveLua(int appId, String content) async {
    if (failSave) throw const FileSystemException('Fixture save failure');
    saved.add(content);
    lua = content;
    return const LuaValidationResult(LuaValidationStatus.notNeeded);
  }
}

class _Store extends StoreService {
  final detailRequests = <int>[];

  @override
  Future<StoreGameDetails> details(int appId, {Future<void>? cancelled}) async {
    detailRequests.add(appId);
    return switch (appId) {
      100 => const StoreGameDetails(
        appId: 100,
        name: 'Fixture game',
        headerImage: '',
        dlcIds: [200, 201, 202, 203],
      ),
      200 => const StoreGameDetails(
        appId: 200,
        name: 'Fixture DLC A',
        headerImage: '',
        type: 'dlc',
      ),
      201 => const StoreGameDetails(
        appId: 201,
        name: 'Fixture DLC B',
        headerImage: '',
        type: 'dlc',
      ),
      202 => const StoreGameDetails(
        appId: 202,
        name: 'Fixture DLC C',
        headerImage: '',
        type: 'dlc',
      ),
      203 => const StoreGameDetails(
        appId: 203,
        name: 'Fixture DLC D',
        headerImage: '',
        type: 'dlc',
      ),
      _ => throw StoreException('Unknown fixture AppID $appId'),
    };
  }
}

class _DlcService extends LuaDlcService {
  _DlcService({
    required super.library,
    required super.store,
    required super.sources,
    required super.resolver,
  });

  final requestedSources = <String?>[];
  final candidateSnapshots = <LuaDlcSnapshot>[];
  LuaDlcSnapshot? latestSnapshot;
  final additions = <(List<LuaDlcEntry>, bool)>[];
  var supplementCalls = 0;
  Completer<void>? supplementGate;
  Completer<void>? metadataGate;
  Completer<void>? candidatesGate;
  final metadataSnapshots = <LuaDlcSnapshot>[];
  final loadRefreshes = <bool>[];
  final metadataRefreshes = <bool>[];
  final infos = <int, SteamDlcInfo>{
    for (final (index, name) in ['A', 'B', 'C', 'D'].indexed)
      200 + index: SteamDlcInfo(
        appId: 200 + index,
        name: 'Fixture DLC $name',
        depotKind: DlcDepotKind.shared,
        metadataResolved: true,
      ),
  };
  List<LuaDlcEntry>? sourceEntries;

  SteamDlcCatalog get catalog => SteamDlcCatalog(
    main: const SteamAppInfo(
      appId: 100,
      name: 'Fixture game',
      depots: [],
      dlcAppIds: [200, 201, 202, 203],
      data: {},
    ),
    dlcIds: infos.keys,
    dlcs: infos,
    baseDepotIds: const {101},
  );

  @override
  Future<LuaDlcSnapshot> load(
    GameEntry game, {
    Future<void>? cancelled,
    bool forceRefresh = false,
  }) async {
    loadRefreshes.add(forceRefresh);
    final source = await library.readLua(game.appId);
    final metadata = catalog;
    return latestSnapshot = LuaDlcSnapshot(
      game: game,
      source: source,
      officialDlcIds: metadata.dlcIds,
      document: LuaDlcDocument.parse(
        source: source,
        targetAppId: game.appId,
        knownDlcIds: metadata.dlcIds,
        dlcDepotIds: metadata.dlcDepotIds,
      ),
      canEdit: true,
      dlcDepotIds: metadata.dlcDepotIds,
      catalog: metadata,
    );
  }

  @override
  Future<void> resolveMetadata(
    LuaDlcSnapshot snapshot, {
    Iterable<int>? ids,
    TaskContext? task,
    bool forceRefresh = false,
  }) async {
    metadataRefreshes.add(forceRefresh);
    metadataSnapshots.add(snapshot);
    await metadataGate?.future;
    final metadata = catalog;
    snapshot.catalog = metadata;
    snapshot.dlcDepotIds
      ..clear()
      ..addAll(metadata.dlcDepotIds);
    snapshot.document = LuaDlcDocument.parse(
      source: snapshot.document.source,
      targetAppId: snapshot.appId,
      knownDlcIds: metadata.dlcIds,
      dlcDepotIds: metadata.dlcDepotIds,
    );
  }

  @override
  Future<List<DlcAttachmentCandidate>> candidates(
    LuaDlcSnapshot snapshot, {
    String? sourceId,
    TaskContext? task,
  }) async {
    requestedSources.add(sourceId);
    candidateSnapshots.add(snapshot);
    await candidatesGate?.future;
    return [
      for (final entry
          in sourceEntries ??
              [LuaDlcEntry(appId: 201, key: List.filled(64, 'a').join())])
        DlcAttachmentCandidate(
          info: snapshot.infoFor(entry.appId),
          luaEntry: entry,
        ),
    ];
  }

  @override
  Future<void> supplementKeys(
    LuaDlcSnapshot snapshot, {
    TaskContext? task,
  }) async {
    supplementCalls++;
    await supplementGate?.future;
  }

  @override
  int stageAddCandidates(
    LuaDlcSnapshot snapshot,
    Iterable<DlcAttachmentCandidate> candidates, {
    bool manual = false,
  }) {
    additions.add((
      candidates
          .where((candidate) => candidate.canAdd)
          .map((candidate) => candidate.luaEntry)
          .toList(),
      manual,
    ));
    latestSnapshot = snapshot;
    return super.stageAddCandidates(snapshot, candidates, manual: manual);
  }
}

class _Sources extends ContentSourceRegistry {
  _Sources({
    required super.manifests,
    required super.keyCache,
    required super.settings,
  });

  bool includeScript = false;

  @override
  List<ContentSourceDefinition> get sources => [
    ...super.sources,
    if (includeScript)
      const ContentSourceDefinition(
        id: 'script:fixture',
        name: 'Lua source',
        kind: ContentSourceKind.query,
        capabilities: {ContentCapability.lua},
      ),
  ];
}

void main() {
  late Directory directory;
  late AppPaths paths;
  late SettingsStore settings;
  late _Library library;
  late _Store store;
  late KeyCacheService keyCache;
  late ManifestSourceService manifests;
  late _Sources sources;
  late ContentResolver resolver;
  late _DlcService service;
  late TaskCenter tasks;

  const game = GameEntry(
    appId: 100,
    name: 'Fixture game',
    luaPath: 'fixture/100.lua',
  );

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fl-lua-dlc-page-');
    paths = AppPaths(directory.path);
    await paths.initialize();
    settings = SettingsStore(paths);
    library = _Library(paths, settings)
      ..entries.add(game)
      ..lua = 'addappid(100)\n';
    store = _Store();
    keyCache = KeyCacheService(paths: paths, settings: settings);
    await keyCache.upsert(
      KeyCacheSubscription(
        id: 'fixture',
        name: 'Fixture source',
        script: await File(
          'assets/content_source_templates/key_subscription.js',
        ).readAsString(encoding: utf8),
        values: const {
          'depotKeysUrl': 'https://fixture.invalid/depotkeys.json',
          'tokenKeysUrl': 'https://fixture.invalid/tokens.json',
        },
      ),
    );
    manifests = ManifestSourceService(paths: paths, settings: settings);
    sources = _Sources(
      manifests: manifests,
      keyCache: keyCache,
      settings: settings,
    );
    resolver = ContentResolver(sources);
    tasks = TaskCenter();
    service = _DlcService(
      library: library,
      store: store,
      sources: sources,
      resolver: resolver,
    );
  });

  tearDown(() async {
    tasks.dispose();
    sources.dispose();
    manifests.dispose();
    keyCache.dispose();
    store.dispose();
    library.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(1280, 900),
    bool pushed = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TestApp(
        theme: appui.buildAppTheme(),
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            final page = LuaDlcPage(
              game: game,
              library: library,
              store: store,
              sources: sources,
              resolver: resolver,
              tasks: tasks,
              service: service,
            );
            return pushed
                ? TestPage(
                    child: ui.TonalButton(
                      label: 'Open DLC',
                      onPressed: () =>
                          Navigator.of(context)
                              .push(FadePageRoute<void>(builder: (_) => page)),
                    ),
                  )
                : page;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (pushed) {
      await tester.tap(find.text('Open DLC'));
      await tester.pumpAndSettle();
    }
  }

  Finder candidate(int appId) =>
      find.byKey(ValueKey('lua-dlc-candidate-$appId'));

  flapp.DashboardIconButton candidateAction(WidgetTester tester, int appId) =>
      tester.widget<flapp.DashboardIconButton>(
        find.byKey(ValueKey('lua-dlc-add-$appId')),
      );

  void expectCandidateOrder(WidgetTester tester, List<int> appIds) {
    for (var index = 1; index < appIds.length; index++) {
      expect(
        tester.getTopLeft(candidate(appIds[index - 1])).dy,
        lessThan(tester.getTopLeft(candidate(appIds[index])).dy),
        reason: 'DLC ${appIds[index - 1]} should precede ${appIds[index]}',
      );
    }
  }

  testWidgets(
    'shows SteamCMD DLC beside current Lua and source switching adds manually',
    (tester) async {
      await mount(tester);

      expect(service.requestedSources, isEmpty);
      expect(find.text('Current Lua'), findsOneWidget);
      final sourceButton = find.descendant(
        of: find.byKey(const ValueKey('lua-dlc-source')),
        matching: find.byType(ui.TonalButton),
      );
      expect(sourceButton, findsOneWidget);
      expect(find.text('SteamCMD'), findsNWidgets(2));
      expect(find.text('Fixture DLC A'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('lua-dlc-current-count')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('lua-dlc-source-count')),
        findsOneWidget,
      );

      await tester.tap(sourceButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture source').last);
      await tester.pumpAndSettle();
      expect(service.requestedSources, ['subscription:fixture']);
      expect(find.text('Fixture DLC B'), findsOneWidget);
      expect(find.text('Key included'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('lua-dlc-add-all')));
      await tester.pumpAndSettle();
      expect(service.additions.last.$1.single.appId, 201);
      expect(service.additions.last.$2, isFalse);
      expect(find.byKey(const ValueKey('lua-dlc-current-201')), findsOneWidget);
      expect(candidateAction(tester, 201).selected, isTrue);

      await tester.tap(find.byKey(const ValueKey('lua-dlc-add-201')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(service.additions.last.$1.single.appId, 201);
      expect(service.additions.last.$2, isTrue);

      final card = candidate(201);
      final additionsBeforeDoubleTap = service.additions.length;
      await tester.tap(card);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(service.additions, hasLength(additionsBeforeDoubleTap + 1));
      expect(service.additions.last.$1.single.appId, 201);
      expect(service.additions.last.$2, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'explicit key supplementation keeps actions available and reloads current Lua',
    (tester) async {
      await mount(tester);
      final supplementButton = find.byKey(
        const ValueKey('lua-dlc-supplement-keys'),
      );
      expect(supplementButton, findsNothing);
      final initialDetails = List<int>.of(store.detailRequests);
      expect(initialDetails, isEmpty);
      final sourceButton = find.descendant(
        of: find.byKey(const ValueKey('lua-dlc-source')),
        matching: find.byType(ui.TonalButton),
      );

      await tester.tap(sourceButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture source').last);
      await tester.pumpAndSettle();

      expect(supplementButton, findsOneWidget);
      expect(
        tester.widget<flapp.DashboardIconButton>(supplementButton).tooltip,
        'Find DLC keys',
      );
      expect(service.supplementCalls, 0);
      expect(service.requestedSources, ['subscription:fixture']);
      expect(store.detailRequests, initialDetails);
      final supplement = Completer<void>();
      service.supplementGate = supplement;
      addTearDown(() {
        if (!supplement.isCompleted) supplement.complete();
      });

      await tester.tap(supplementButton);
      await tester.pump(const Duration(milliseconds: 350));

      expect(service.supplementCalls, 1);
      expect(candidate(201), findsOneWidget);
      expect(find.text('Fixture DLC B'), findsOneWidget);
      expect(
        tester.widget<flapp.DashboardIconButton>(supplementButton).onPressed,
        isNull,
      );
      expect(
        tester
            .widget<flapp.DashboardIconButton>(
              find.byKey(const ValueKey('lua-dlc-refresh')),
            )
            .onPressed,
        isNull,
      );
      expect(tester.widget<ui.TonalButton>(sourceButton).onPressed, isNotNull);
      expect(
        tester
            .widget<ui.TonalButton>(
              find.byKey(const ValueKey('lua-dlc-add-all')),
            )
            .onPressed,
        isNotNull,
      );
      expect(candidateAction(tester, 201).onPressed, isNotNull);

      await tester.tap(find.byKey(const ValueKey('lua-dlc-add-201')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();

      expect(find.byKey(const ValueKey('lua-dlc-current-201')), findsOneWidget);
      expect(service.additions.last.$2, isTrue);
      expect(candidateAction(tester, 201).selected, isTrue);
      expect(service.requestedSources, ['subscription:fixture']);

      supplement.complete();
      await tester.pumpAndSettle();

      expect(service.requestedSources, [
        'subscription:fixture',
        'subscription:fixture',
      ]);
      expect(
        service.candidateSnapshots.last.document.entries.map(
          (entry) => entry.appId,
        ),
        contains(201),
      );
      expect(
        tester.widget<flapp.DashboardIconButton>(supplementButton).onPressed,
        isNotNull,
      );
      expect(store.detailRequests, initialDetails);
      expect(candidateAction(tester, 201).selected, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'finishing key supplementation after a source switch preserves SteamCMD DLC',
    (tester) async {
      await mount(tester);
      final sourceButton = find.descendant(
        of: find.byKey(const ValueKey('lua-dlc-source')),
        matching: find.byType(ui.TonalButton),
      );
      await tester.tap(sourceButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture source').last);
      await tester.pumpAndSettle();
      final supplement = Completer<void>();
      service.supplementGate = supplement;
      addTearDown(() {
        if (!supplement.isCompleted) supplement.complete();
      });

      await tester.tap(find.byKey(const ValueKey('lua-dlc-supplement-keys')));
      await tester.pump(const Duration(milliseconds: 350));
      expect(service.supplementCalls, 1);

      await tester.tap(sourceButton);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('SteamCMD').last);
      // Popup actions run once the shared return animation has completed.
      // The lookup's progress bar keeps pumpAndSettle from becoming idle.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(
        find.byKey(const ValueKey('lua-dlc-supplement-keys')),
        findsNothing,
      );
      expectCandidateOrder(tester, [200, 201, 202, 203]);
      supplement.complete();
      await tester.pumpAndSettle();

      expectCandidateOrder(tester, [200, 201, 202, 203]);
      expect(find.text('SteamCMD'), findsNWidgets(2));
      expect(service.requestedSources, ['subscription:fixture']);
      expect(
        tester
            .widget<ui.MetaChip>(
              find.byKey(const ValueKey('lua-dlc-source-count')),
            )
            .label,
        '4',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('keeps existing DLC last in stable source order', (tester) async {
    library.lua = 'addappid(100)\naddappid(203)\naddappid(201)\n';
    await mount(tester);

    expectCandidateOrder(tester, [200, 202, 201, 203]);
    for (final appId in [201, 203]) {
      final button = candidateAction(tester, appId);
      expect(button.glyph, flapp.AppGlyphs.check);
      expect(button.selected, isTrue);
      expect(button.onPressed, isNotNull);
      expect(button.tooltip, 'Already in Lua. Apply this source again');
      expect(
        find.descendant(
          of: candidate(appId),
          matching: find.byType(ui.MetaChip),
        ),
        findsOneWidget,
      );
    }
    for (final appId in [200, 202]) {
      final button = candidateAction(tester, appId);
      expect(button.glyph, flapp.AppGlyphs.add);
      expect(button.selected, isFalse);
    }
    expect(find.text('Already in Lua'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('adding and removing DLC reorders compact source cards', (
    tester,
  ) async {
    library.lua = 'addappid(100)\naddappid(201)\naddappid(203)\n';
    await mount(tester);
    expectCandidateOrder(tester, [200, 202, 201, 203]);
    final heightBeforeAdding = tester.getSize(candidate(200)).height;

    await tester.tap(find.byKey(const ValueKey('lua-dlc-add-200')));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expectCandidateOrder(tester, [202, 200, 201, 203]);
    expect(service.latestSnapshot!.document.source, contains('addappid(200)'));
    expect(library.saved, isEmpty);
    expect(
      tester.getSize(candidate(200)).height,
      closeTo(heightBeforeAdding, .01),
    );
    expect(candidateAction(tester, 200).glyph, flapp.AppGlyphs.check);
    expect(candidateAction(tester, 200).selected, isTrue);
    final keyStatus = find.descendant(
      of: candidate(200),
      matching: find.byType(ui.MetaChip),
    );
    expect(keyStatus, findsOneWidget);
    final appIdLabel = find.descendant(
      of: candidate(200),
      matching: find.text('AppID 200'),
    );
    expect(
      tester.getCenter(keyStatus).dy,
      closeTo(tester.getCenter(appIdLabel).dy, 1),
    );
    expect(
      tester.getTopLeft(keyStatus).dx,
      greaterThan(tester.getTopRight(appIdLabel).dx),
    );
    expect(
      tester
          .widget<ui.MetaChip>(
            find.byKey(const ValueKey('lua-dlc-current-count')),
          )
          .label,
      '3',
    );

    await tester.tap(find.byKey(const ValueKey('lua-dlc-remove-201')));
    await tester.pumpAndSettle();

    expectCandidateOrder(tester, [201, 202, 200, 203]);
    expect(
      service.latestSnapshot!.document.source,
      isNot(contains('addappid(201)')),
    );
    expect(library.saved, isEmpty);
    expect(find.byKey(const ValueKey('lua-dlc-current-201')), findsNothing);
    expect(candidateAction(tester, 201).glyph, flapp.AppGlyphs.add);
    expect(candidateAction(tester, 201).selected, isFalse);
    expect(
      tester
          .widget<ui.MetaChip>(
            find.byKey(const ValueKey('lua-dlc-current-count')),
          )
          .label,
      '2',
    );
    expect(
      tester
          .widget<ui.MetaChip>(
            find.byKey(const ValueKey('lua-dlc-source-count')),
          )
          .label,
      '4',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'groups separate depots, disables their SteamCMD actions and marks missing keys',
    (tester) async {
      final key = List.filled(64, 'a').join();
      library.lua = 'addappid(100)\naddappid(201)\naddappid(2101, 1, "$key")\n';
      service.infos[201] = const SteamDlcInfo(
        appId: 201,
        name: 'Separate DLC',
        depotKind: DlcDepotKind.separate,
        depotIds: {2101, 2102},
        metadataResolved: true,
      );
      service.infos[202] = const SteamDlcInfo(
        appId: 202,
        name: 'Other depot DLC',
        depotKind: DlcDepotKind.separate,
        depotIds: {2201},
        metadataResolved: true,
      );
      service.infos[203] = const SteamDlcInfo(
        appId: 203,
        name: 'Unconfirmed DLC',
      );
      await mount(tester);

      expect(find.text('Base-game content'), findsOneWidget);
      expect(find.text('Separate depots: 2101, 2102'), findsOneWidget);
      expect(find.text('Separate depots: 2201'), findsOneWidget);
      expect(find.text('Depot not confirmed'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('lua-dlc-missing-keys-201')),
        findsOneWidget,
      );
      expect(find.text('Missing keys: 1'), findsOneWidget);
      for (final id in [201, 202, 203]) {
        expect(candidateAction(tester, id).onPressed, isNull);
        expect(
          tester.widget<GestureDetector>(candidate(id)).onDoubleTap,
          isNull,
        );
        expect(
          tester
              .widget<Opacity>(
                find.byKey(ValueKey('lua-dlc-opacity-candidate-$id')),
              )
              .opacity,
          .38,
        );
      }
      expect(candidateAction(tester, 200).onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey('lua-dlc-add-all')));
      await tester.pumpAndSettle();
      expect(service.additions.last.$1.map((item) => item.appId), [200]);
      expect(library.lua, contains('addappid(2101, 1, "$key")'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'key source adds only eligible candidates and clears the warning',
    (tester) async {
      final key = List.filled(64, 'a').join();
      library.lua = 'addappid(100)\naddappid(201)\n';
      for (final id in [201, 202]) {
        service.infos[id] = SteamDlcInfo(
          appId: id,
          name: 'Separate DLC $id',
          depotKind: DlcDepotKind.separate,
          depotIds: {id + 1000},
          metadataResolved: true,
        );
      }
      service.sourceEntries = [
        LuaDlcEntry(appId: 201, depotKeys: {1201: key}),
        const LuaDlcEntry(appId: 202),
      ];
      await mount(tester);
      expect(
        find.byKey(const ValueKey('lua-dlc-missing-keys-201')),
        findsOneWidget,
      );
      final sourceButton = find.descendant(
        of: find.byKey(const ValueKey('lua-dlc-source')),
        matching: find.byType(ui.TonalButton),
      );
      await tester.tap(sourceButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture source').last);
      await tester.pumpAndSettle();

      expect(candidateAction(tester, 201).onPressed, isNotNull);
      expect(candidateAction(tester, 202).onPressed, isNull);
      expect(candidateAction(tester, 202).tooltip, 'Missing keys: 1202');
      await tester.tap(find.byKey(const ValueKey('lua-dlc-add-all')));
      await tester.pumpAndSettle();
      expect(service.additions.last.$1.map((item) => item.appId), [201]);
      expect(
        service.latestSnapshot!.document.source,
        contains('addappid(1201, 1, "$key")'),
      );
      expect(library.saved, isEmpty);
      expect(
        find.byKey(const ValueKey('lua-dlc-missing-keys-201')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'unused separate depots remain addable and show a neutral Lua marker',
    (tester) async {
      service.infos[201] = const SteamDlcInfo(
        appId: 201,
        name: 'Unused depot DLC',
        depotKind: DlcDepotKind.shared,
        unusedDepotIds: {1708680},
        metadataResolved: true,
      );
      await mount(tester);

      expect(find.text('Unused separate depots: 1708680'), findsOneWidget);
      expect(candidateAction(tester, 201).onPressed, isNotNull);
      expect(
        tester.widget<GestureDetector>(candidate(201)).onDoubleTap,
        isNotNull,
      );
      expect(
        tester
            .widget<Opacity>(
              find.byKey(const ValueKey('lua-dlc-opacity-candidate-201')),
            )
            .opacity,
        1,
      );
      candidateAction(tester, 201).onPressed!();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('lua-dlc-current-201')), findsOneWidget);
      expect(
        tester
            .widget<ui.MetaChip>(
              find.byKey(const ValueKey('lua-dlc-unused-depots-201')),
            )
            .label,
        'Separate depot unused',
      );
      expect(
        find.byKey(const ValueKey('lua-dlc-missing-keys-201')),
        findsNothing,
      );
      expect(
        service.latestSnapshot!.document.source,
        contains('addappid(201)'),
      );
      expect(
        service.latestSnapshot!.document.source,
        isNot(contains('addappid(1708680')),
      );
      expect(library.saved, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Lua sources refuse AppID-only additions for separate depots', (
    tester,
  ) async {
    sources.includeScript = true;
    service.infos[201] = const SteamDlcInfo(
      appId: 201,
      name: 'Separate DLC',
      depotKind: DlcDepotKind.separate,
      depotIds: {2101},
      metadataResolved: true,
    );
    service.sourceEntries = const [LuaDlcEntry(appId: 201)];
    await mount(tester);
    final sourceButton = find.descendant(
      of: find.byKey(const ValueKey('lua-dlc-source')),
      matching: find.byType(ui.TonalButton),
    );
    await tester.tap(sourceButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lua source').last);
    await tester.pumpAndSettle();

    expect(find.text('Separate depots: 2101'), findsNothing);
    expect(candidateAction(tester, 201).onPressed, isNull);
    expect(candidateAction(tester, 201).tooltip, 'Missing keys: 2101');
    expect(service.requestedSources, ['script:fixture']);
    expect(service.additions, isEmpty);
    expect(
      service.latestSnapshot!.document.source,
      isNot(contains('addappid(201)')),
    );
    expect(library.saved, isEmpty);
    expect(
      find.byKey(const ValueKey('lua-dlc-missing-keys-201')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'late SteamCMD metadata preserves the Lua draft and another selected source',
    (tester) async {
      service.infos[202] = const SteamDlcInfo(appId: 202, name: 'Pending DLC');
      final metadata = Completer<void>();
      service.metadataGate = metadata;
      addTearDown(() {
        if (!metadata.isCompleted) metadata.complete();
      });
      await mount(tester);
      expect(candidateAction(tester, 202).onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('lua-dlc-add-200')));
      await tester.pumpAndSettle();
      final sourceButton = find.descendant(
        of: find.byKey(const ValueKey('lua-dlc-source')),
        matching: find.byType(ui.TonalButton),
      );
      await tester.tap(sourceButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture source').last);
      await tester.pumpAndSettle();
      service.infos[202] = const SteamDlcInfo(
        appId: 202,
        name: 'Resolved DLC',
        depotKind: DlcDepotKind.shared,
        metadataResolved: true,
      );
      metadata.complete();
      await tester.pumpAndSettle();

      expect(find.text('Fixture source'), findsNWidgets(2));
      expect(
        service.metadataSnapshots.last.document.source,
        contains('addappid(200)'),
      );
      expect(library.saved, isEmpty);
      expect(find.byKey(const ValueKey('lua-dlc-current-200')), findsOneWidget);
      expect(candidate(201), findsOneWidget);
      expect(candidate(202), findsNothing);
      expect(store.detailRequests, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'blocks stale key candidates while newly discovered depots are matched',
    (tester) async {
      final key = List.filled(64, 'a').join();
      library.lua = 'addappid(100)\naddappid(200)\n';
      service.infos[201] = const SteamDlcInfo(
        appId: 201,
        name: 'Separate DLC',
        depotKind: DlcDepotKind.separate,
        depotIds: {2101},
      );
      service.sourceEntries = [
        LuaDlcEntry(appId: 201, depotKeys: {2101: key}),
      ];
      final metadata = Completer<void>();
      service.metadataGate = metadata;
      final matching = Completer<void>();
      addTearDown(() {
        if (!metadata.isCompleted) metadata.complete();
        if (!matching.isCompleted) matching.complete();
      });
      await mount(tester);
      final sourceButton = find.descendant(
        of: find.byKey(const ValueKey('lua-dlc-source')),
        matching: find.byType(ui.TonalButton),
      );
      await tester.tap(sourceButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fixture source').last);
      await tester.pumpAndSettle();
      expect(candidateAction(tester, 201).onPressed, isNotNull);

      service.candidatesGate = matching;
      service.infos[201] = const SteamDlcInfo(
        appId: 201,
        name: 'Separate DLC',
        depotKind: DlcDepotKind.separate,
        depotIds: {2101, 2102},
        metadataResolved: true,
      );
      metadata.complete();
      await tester.pumpAndSettle();

      expect(find.text('Separate depots: 2101, 2102'), findsOneWidget);
      expect(candidateAction(tester, 201).onPressed, isNull);
      expect(
        tester.widget<GestureDetector>(candidate(201)).onDoubleTap,
        isNull,
      );
      expect(
        tester
            .widget<ui.TonalButton>(
              find.byKey(const ValueKey('lua-dlc-add-all')),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<flapp.DashboardIconButton>(
              find.byKey(const ValueKey('lua-dlc-remove-200')),
            )
            .onPressed,
        isNotNull,
      );
      expect(service.additions, isEmpty);

      service.sourceEntries = [
        LuaDlcEntry(appId: 201, depotKeys: {2101: key}),
      ];
      matching.complete();
      await tester.pumpAndSettle();
      expect(candidateAction(tester, 201).onPressed, isNull);
      expect(candidateAction(tester, 201).tooltip, 'Missing keys: 2102');
      expect(service.additions, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('stages several edits and saves the Lua once from the app bar', (
    tester,
  ) async {
    await mount(tester);
    final save = find.byKey(const ValueKey('lua-dlc-save'));
    expect(tester.widget<ui.TonalButton>(save).onPressed, isNull);
    for (final id in [200, 201]) {
      candidateAction(tester, id).onPressed!();
      await tester.pumpAndSettle();
    }
    tester
        .widget<flapp.DashboardIconButton>(
          find.byKey(const ValueKey('lua-dlc-remove-200')),
        )
        .onPressed!();
    await tester.pumpAndSettle();

    expect(library.saved, isEmpty);
    expect(library.lua, 'addappid(100)\n');
    expect(find.byKey(const ValueKey('lua-dlc-current-201')), findsOneWidget);
    expect(find.byKey(const ValueKey('lua-dlc-current-200')), findsNothing);
    expect(tester.widget<ui.TonalButton>(save).onPressed, isNotNull);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(library.saved, hasLength(1));
    expect(library.lua, contains('addappid(201)'));
    expect(library.lua, isNot(contains('addappid(200)')));
    expect(tester.widget<ui.TonalButton>(save).onPressed, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final decision in ['keep-editing', 'discard', 'save-and-continue']) {
    testWidgets('unsaved back navigation handles $decision', (tester) async {
      await mount(tester, pushed: true);
      candidateAction(tester, 200).onPressed!();
      await tester.pumpAndSettle();
      expect(library.saved, isEmpty);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(ui.AlertDialog), findsOneWidget);
      expect(find.text('Save DLC changes?'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('lua-dlc-$decision')));
      await tester.pumpAndSettle();

      if (decision == 'keep-editing') {
        expect(find.byType(LuaDlcPage), findsOneWidget);
        expect(
          find.byKey(const ValueKey('lua-dlc-current-200')),
          findsOneWidget,
        );
        expect(library.saved, isEmpty);
      } else {
        expect(find.byType(LuaDlcPage), findsNothing);
        expect(library.saved, hasLength(decision == 'discard' ? 0 : 1));
        expect(library.lua.contains('addappid(200)'), decision != 'discard');
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('failed save on exit keeps the draft and the page open', (
    tester,
  ) async {
    library.failSave = true;
    await mount(tester, pushed: true);
    candidateAction(tester, 200).onPressed!();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lua-dlc-save-and-continue')));
    await tester.pumpAndSettle();

    expect(find.byType(LuaDlcPage), findsOneWidget);
    expect(find.byKey(const ValueKey('lua-dlc-current-200')), findsOneWidget);
    expect(library.lua, 'addappid(100)\n');
    expect(library.saved, isEmpty);
    expect(
      tester
          .widget<ui.TonalButton>(find.byKey(const ValueKey('lua-dlc-save')))
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'refresh asks about the draft and applies cancel discard and save',
    (tester) async {
      await mount(tester);
      final refresh = find.byKey(const ValueKey('lua-dlc-refresh'));
      candidateAction(tester, 200).onPressed!();
      await tester.pumpAndSettle();
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      expect(find.text('Save and reload'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('lua-dlc-keep-editing')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lua-dlc-current-200')), findsOneWidget);
      expect(library.saved, isEmpty);
      expect(service.loadRefreshes, [false]);

      await tester.tap(refresh);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lua-dlc-discard')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lua-dlc-current-200')), findsNothing);
      expect(library.saved, isEmpty);
      expect(service.loadRefreshes, [false, true]);
      expect(service.metadataRefreshes.last, isTrue);

      candidateAction(tester, 201).onPressed!();
      await tester.pumpAndSettle();
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('lua-dlc-save-and-continue')));
      await tester.pumpAndSettle();
      expect(library.saved, hasLength(1));
      expect(find.byKey(const ValueKey('lua-dlc-current-201')), findsOneWidget);
      expect(service.loadRefreshes, [false, true, true]);
      expect(service.metadataRefreshes.last, isTrue);
      expect(
        tester
            .widget<ui.TonalButton>(find.byKey(const ValueKey('lua-dlc-save')))
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
