import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/feedback.dart' as feedback;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_import_dialog.dart';
import 'package:fl_steam_lua/features/content_sources/content_import_service.dart';
import 'package:fl_steam_lua/features/content_sources/content_resolver.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_registry.dart';
import 'package:fl_steam_lua/features/content_sources/content_sources_page.dart';
import 'package:fl_steam_lua/features/content_sources/lua_structure_page.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/manifests/manifest_source_service.dart';
import 'package:fl_steam_lua/features/steam_protocol/app_info.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _KeyCache extends KeyCacheService {
  _KeyCache({required super.paths, required super.settings});

  final metadata = <int, SteamAppInfo>{
    440: SteamAppInfo.fromData(440, {
      'common': {'name': 'Test game', 'type': 'Game'},
      'extended': {'listofdlc': '441,442'},
      'depots': {
        '100': {
          'manifests': {
            'public': {'gid': '1'},
          },
        },
        '441': {
          'dlcappid': '441',
          'manifests': {
            'public': {'gid': '1'},
          },
        },
      },
    }),
    441: SteamAppInfo.fromData(441, {
      'common': {'name': 'Test DLC Alpha', 'type': 'DLC'},
      'extended': {'dlcforappid': '440'},
    }),
    442: SteamAppInfo.fromData(442, {
      'common': {'name': 'Second DLC', 'type': 'DLC'},
      'extended': {'dlcforappid': '440'},
    }),
  };
  final loaded = <int, SteamAppInfo>{};
  final requests = <int>[];
  Completer<SteamAppInfo>? pendingMain;
  bool unavailable = false;

  @override
  Future<SteamAppInfo?> cachedPublicAppMetadata(int appId) async =>
      loaded[appId];

  @override
  Future<SteamAppInfo> loadPublicAppMetadata(
    int appId, {
    TaskContext? task,
    bool forceRefresh = false,
    String? localAppInfoStamp,
  }) async {
    final cached = loaded[appId];
    if (cached != null && !forceRefresh) return cached;
    requests.add(appId);
    if (unavailable) {
      throw const FormatException('Fixture metadata unavailable');
    }
    final value = appId == 440 && pendingMain != null
        ? await pendingMain!.future
        : metadata[appId];
    if (value == null) throw const FormatException('Fixture unknown app');
    return loaded[appId] = value;
  }
}

class _Registry extends ContentSourceRegistry {
  _Registry(
    ManifestSourceService scripts,
    KeyCacheService keys,
    SettingsStore settings,
  ) : super(manifests: scripts, keyCache: keys, settings: settings);
  final definitions = <ContentSourceDefinition>[
    const ContentSourceDefinition(
      id: 'subscription:lua',
      name: 'Lua provider',
      kind: ContentSourceKind.database,
      capabilities: {ContentCapability.lua},
    ),
    const ContentSourceDefinition(
      id: 'script:both',
      name: 'Both provider',
      kind: ContentSourceKind.query,
      capabilities: {ContentCapability.lua, ContentCapability.manifestFiles},
    ),
    const ContentSourceDefinition(
      id: 'script:manifest',
      name: 'Manifest only',
      kind: ContentSourceKind.query,
      capabilities: {ContentCapability.manifestFiles},
    ),
  ];
  ContentImportSelection? _rememberedSelection;
  final keyData = <String, KeyCacheData>{
    'subscription:lua': KeyCacheData(depotKeys: {441: 'b' * 64}),
  };
  final keyReads = <String>[];
  final queriedDepotIds = <Set<int>>[];
  final pendingKeyReads = <String, Completer<KeyCacheData>>{};

  @override
  Future<void> initialize() async {}
  @override
  List<ContentSourceDefinition> get sources => definitions;

  @override
  Future<bool> hasKeyCache(String sourceId) async => true;

  @override
  Future<KeyCacheData> readKeyCache(
    String sourceId, {
    Iterable<int>? depotIds,
    Iterable<int>? appIds,
  }) async {
    keyReads.add(sourceId);
    queriedDepotIds.add({...?depotIds});
    if (pendingKeyReads[sourceId] case final pending?) return pending.future;
    final data = keyData[sourceId] ?? const KeyCacheData();
    return KeyCacheData(
      depotKeys: {
        for (final id in depotIds ?? data.depotKeys.keys)
          id: ?data.depotKeys[id],
      },
      appTokens: {
        for (final id in appIds ?? data.appTokens.keys) id: ?data.appTokens[id],
      },
    );
  }

  @override
  ContentImportSelection? importSelection() => _rememberedSelection;

  @override
  Future<void> rememberImportSelection(ContentImportSelection selection) async {
    _rememberedSelection = selection;
  }
}

class _LocalResolver extends ContentResolver {
  _LocalResolver(super.registry, {this.cancelSecond = false});
  final bool cancelSecond;
  @override
  Future<List<int>> discoverLocalGames(
    List<String> paths, {
    TaskContext? task,
  }) async => [10, 20];
  @override
  Future<ContentBundle> resolveLocal(
    int appId,
    List<String> paths, {
    TaskContext? task,
  }) async {
    if (cancelSecond && appId == 20) throw const TaskCancelled();
    return ContentBundle(
      appId: appId,
      lua: ContentArtifact(
        filename: '$appId.lua',
        bytes: [1],
        capability: ContentCapability.lua,
      ),
    );
  }
}

class _FailingResolver extends ContentResolver {
  _FailingResolver(super.registry);

  @override
  Future<ContentBundle> resolve(
    int appId,
    ContentPlan plan, {
    bool pinManifests = false,
    bool refreshMetadata = true,
    TaskContext? task,
  }) async => throw const FormatException('Fixture preview failure');
}

class _CapturingResolver extends ContentResolver {
  _CapturingResolver(super.registry);

  final plans = <ContentPlan>[];
  String? source;

  @override
  Future<ContentBundle> resolve(
    int appId,
    ContentPlan plan, {
    bool pinManifests = false,
    bool refreshMetadata = true,
    TaskContext? task,
  }) async {
    plans.add(plan);
    return ContentBundle(
      appId: appId,
      lua: ContentArtifact(
        filename: '$appId.lua',
        bytes: utf8.encode(
          source ??
              '''
addappid(440, 1, "${'a' * 64}")
addappid(441, 1, "${'b' * 64}")
addappid(100)
addtoken(440, "token-440")
setManifestid(100, "123456789", 42)
''',
        ),
        capability: ContentCapability.lua,
      ),
      manifestFiles: [
        ContentArtifact(
          filename: '100_$appId.manifest',
          bytes: [1, 2, 3],
          capability: ContentCapability.manifestFiles,
          depotId: 100,
          manifestId: '123456789',
        ),
      ],
    );
  }
}

class _PreviewingImporter extends ContentImportService {
  _PreviewingImporter(LibraryService library) : super(library: library);

  final result = ContentImportResult(
    written: [],
    skipped: ['fixture/440.lua'],
    backups: {},
    wroteLua: false,
  );
  var commitCount = 0;
  final dlcPlans = <DlcAttachmentPlan>[];

  @override
  Future<ContentImportPreview> preview(
    ContentBundle bundle, {
    DlcAttachmentPlan dlcPlan = const DlcAttachmentPlan.empty(
      appId: 0,
      sourceId: '',
    ),
  }) async {
    dlcPlans.add(dlcPlan);
    return ContentImportPreview(
      bundle: bundle,
      dlcPlan: dlcPlan,
      entries: [
        ContentImportEntry(
          path: 'fixture/${bundle.appId}.lua',
          artifact: bundle.lua!,
          exists: false,
        ),
        for (final manifest in bundle.manifestFiles)
          ContentImportEntry(
            path: 'fixture/${manifest.filename}',
            artifact: manifest,
            exists: false,
          ),
      ],
    );
  }

  @override
  Future<ContentImportResult> commit(
    ContentImportPreview preview, {
    bool overwrite = false,
    TaskContext? task,
  }) async {
    commitCount++;
    return result;
  }
}

class _FailingImporter extends ContentImportService {
  _FailingImporter(LibraryService library) : super(library: library);
  @override
  Future<ContentImportPreview> preview(
    ContentBundle bundle, {
    DlcAttachmentPlan dlcPlan = const DlcAttachmentPlan.empty(
      appId: 0,
      sourceId: '',
    ),
  }) async => ContentImportPreview(
    bundle: bundle,
    dlcPlan: dlcPlan,
    entries: [
      ContentImportEntry(
        path: 'fixture/${bundle.appId}.lua',
        artifact: bundle.lua!,
        exists: false,
      ),
    ],
  );
  @override
  Future<ContentImportResult> commit(
    ContentImportPreview preview, {
    bool overwrite = false,
    TaskContext? task,
  }) async => throw StateError('Fixture commit failure');
}

void main() {
  late Directory directory;
  late SettingsStore settings;
  late ManifestSourceService scripts;
  late _KeyCache keys;
  late _Registry registry;
  late LibraryService library;
  late TaskCenter tasks;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('content-dialog-test-');
    final paths = AppPaths(directory.path);
    settings = SettingsStore(paths);
    scripts = ManifestSourceService(paths: paths);
    keys = _KeyCache(paths: paths, settings: settings);
    registry = _Registry(scripts, keys, settings);
    library = LibraryService(paths: paths, settings: settings);
    tasks = TaskCenter();
  });
  tearDown(() async {
    registry.dispose();
    scripts.dispose();
    keys.dispose();
    library.dispose();
    tasks.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester, {
    ContentResolver? resolver,
    ContentImportService? importer,
    String? initialLuaSourceId,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: TestPage(
          child: flapp.StatusManager(
            child: ContentImportDialog(
              registry: registry,
              resolver: resolver ?? ContentResolver(registry),
              importer: importer ?? ContentImportService(library: library),
              tasks: tasks,
              appId: 440,
              gameName: 'Test game',
              initialLuaSourceId: initialLuaSourceId,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> mountPublicDialog(
    WidgetTester tester, {
    required _CapturingResolver resolver,
    required _PreviewingImporter importer,
    required ValueChanged<ContentImportResult?> onResult,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: flapp.StatusManager(
          key: feedback.appFeedbackKey,
          child: TestPage(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () async => onResult(
                  await showContentImportDialog(
                    context,
                    registry: registry,
                    resolver: resolver,
                    importer: importer,
                    tasks: tasks,
                    appId: 440,
                    gameName: 'Test game',
                    initialLuaSourceId: 'subscription:lua',
                  ),
                ),
                child: const Text('Open public import'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open public import'));
    await tester.pumpAndSettle();
  }

  testWidgets('Lua selection is required and only compatible sources appear', (
    tester,
  ) async {
    await mount(tester);
    final fields = tester
        .widgetList<flapp.FormRowSelect<String>>(
          find.byType(flapp.FormRowSelect<String>),
        )
        .toList();
    expect(fields, hasLength(2));
    expect(fields.first.options.map((item) => item.$1), [
      'subscription:lua',
      'script:both',
    ]);
    expect(fields.last.options.map((item) => item.$1), ['', 'script:manifest']);
    final preview = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Preview content'),
    );
    expect(preview.onPressed, isNull);
    expect(tasks.tasks, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('global import selection is restored in the dialog', (
    tester,
  ) async {
    await tester.runAsync(
      () => registry.rememberImportSelection(
        const ContentImportSelection(
          luaSourceId: 'script:both',
          manifestSourceId: 'script:both',
        ),
      ),
    );
    await mount(tester);

    final fields = tester
        .widgetList<flapp.FormRowSelect<String>>(
          find.byType(flapp.FormRowSelect<String>),
        )
        .toList();
    expect(fields.first.value, 'script:both');
    expect(fields.last.value, 'script:both');
    expect(fields.last.enabled, isTrue);
    expect(fields.last.onChanged, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('direct entry source overrides remembered import selection', (
    tester,
  ) async {
    registry.definitions.add(
      const ContentSourceDefinition(
        id: 'script:other-lua',
        name: 'Other Lua provider',
        kind: ContentSourceKind.query,
        capabilities: {ContentCapability.lua},
      ),
    );
    await tester.runAsync(
      () => registry.rememberImportSelection(
        const ContentImportSelection(
          luaSourceId: 'subscription:lua',
          manifestSourceId: 'script:manifest',
        ),
      ),
    );
    await mount(tester, initialLuaSourceId: 'script:other-lua');

    final lua = tester.widget<flapp.FormRowSelect<String>>(
      find.byKey(const ValueKey('content-import-lua-source')),
    );
    expect(lua.value, 'script:other-lua');
    final manifest = tester.widget<flapp.FormRowSelect<String>>(
      find.byKey(const ValueKey('content-import-manifest-source')),
    );
    expect(manifest.value, '');
    expect(manifest.options.map((item) => item.$1), ['', 'script:manifest']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('combined source can omit manifests in preview and remember it', (
    tester,
  ) async {
    await tester.runAsync(
      () => registry.rememberImportSelection(
        const ContentImportSelection(
          luaSourceId: 'script:both',
          manifestSourceId: 'script:both',
        ),
      ),
    );
    final resolver = _CapturingResolver(registry);
    await mount(
      tester,
      resolver: resolver,
      importer: _PreviewingImporter(library),
      initialLuaSourceId: 'script:both',
    );
    await tester.tap(
      find.byKey(const ValueKey('content-import-manifest-source')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(localizationsFor('en').noManifestSource).last);
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Preview content'));
    await tester.pumpAndSettle();
    expect(resolver.plans.single.luaSourceId, 'script:both');
    expect(resolver.plans.single.manifestSourceId, isNull);
    expect(tasks.tasks.single.status, TaskStatus.succeeded);
    expect(registry.importSelection()!.manifestSourceId, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await mount(tester, initialLuaSourceId: 'script:both');
    final manifest = tester.widget<flapp.FormRowSelect<String>>(
      find.byKey(const ValueKey('content-import-manifest-source')),
    );
    expect(manifest.value, '');
    expect(manifest.enabled, isTrue);
    expect(manifest.options.map((item) => item.$1), ['', 'script:both']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'combined sources allow no manifests or same source while Lua-only keeps manifest-only providers',
    (tester) async {
      await mount(tester);
      final lua = find.byKey(const ValueKey('content-import-lua-source'));
      await tester.tap(lua);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Both provider').last);
      await tester.pumpAndSettle();
      var fields = tester
          .widgetList<flapp.FormRowSelect<String>>(
            find.byType(flapp.FormRowSelect<String>),
          )
          .toList();
      expect(fields.first.value, 'script:both');
      expect(fields.last.value, '');
      expect(fields.last.enabled, isTrue);
      expect(fields.last.options.map((item) => item.$1), ['', 'script:both']);
      await tester.tap(
        find.byKey(const ValueKey('content-import-manifest-source')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Both provider').last);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<flapp.FormRowSelect<String>>(
              find.byKey(const ValueKey('content-import-manifest-source')),
            )
            .value,
        'script:both',
      );
      await tester.tap(lua);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lua provider').last);
      await tester.pumpAndSettle();
      fields = tester
          .widgetList<flapp.FormRowSelect<String>>(
            find.byType(flapp.FormRowSelect<String>),
          )
          .toList();
      expect(fields.last.value, '');
      expect(fields.last.enabled, isTrue);
      expect(fields.last.options.map((item) => item.$1), [
        '',
        'script:manifest',
      ]);
      await tester.tap(
        find.byKey(const ValueKey('content-import-manifest-source')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Manifest only').last);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<flapp.FormRowSelect<String>>(
              find.byKey(const ValueKey('content-import-manifest-source')),
            )
            .value,
        'script:manifest',
      );
      expect(tasks.tasks, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  for (final luaSource in ['subscription:lua', 'script:both']) {
    testWidgets('stored manifest choice respects capabilities for $luaSource', (
      tester,
    ) async {
      await tester.runAsync(
        () => registry.rememberImportSelection(
          ContentImportSelection(
            luaSourceId: luaSource,
            manifestSourceId: luaSource == 'script:both'
                ? 'script:manifest'
                : 'script:both',
          ),
        ),
      );
      await mount(tester);
      final field = tester.widget<flapp.FormRowSelect<String>>(
        find.byKey(const ValueKey('content-import-manifest-source')),
      );
      expect(field.value, '');
      expect(field.enabled, isTrue);
    });
  }

  testWidgets(
    'preview errors use one notification with details and allow retry',
    (tester) async {
      await tester.runAsync(
        () => registry.rememberImportSelection(
          const ContentImportSelection(luaSourceId: 'subscription:lua'),
        ),
      );
      await mount(tester, resolver: _FailingResolver(registry));
      await tester.tap(find.widgetWithText(TextButton, 'Preview content'));
      await tester.pumpAndSettle();
      final form = tester.widget<flapp.FormPage>(find.byType(flapp.FormPage));
      expect(form.canSave, isTrue);
      expect(find.textContaining('invalid'), findsOneWidget);
      expect(find.text('Details'), findsOneWidget);
      expect(tasks.tasks.single.status, TaskStatus.failed);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'public import keeps its preview and source while detail pages are opened and closed',
    (tester) async {
      final resolver = _CapturingResolver(registry);
      final importer = _PreviewingImporter(library);
      var completed = false;
      await mountPublicDialog(
        tester,
        resolver: resolver,
        importer: importer,
        onResult: (_) => completed = true,
      );

      final header = tester.getRect(find.byType(ui.SheetToolBar));
      expect(
        tester.getTopLeft(find.text('Game').first).dy,
        greaterThanOrEqualTo(header.bottom),
      );

      await tester.tap(find.widgetWithText(TextButton, 'Preview content'));
      await tester.pumpAndSettle();
      expect(
        tasks.tasks.first.status,
        TaskStatus.succeeded,
        reason: '${tasks.tasks.first.error}',
      );
      expect(resolver.plans, hasLength(1));
      final form = tester.widget<flapp.FormPage>(find.byType(flapp.FormPage));
      expect(form.saveLabel, 'Import');

      String? selectedSource() => tester
          .widget<flapp.FormRowSelect<String>>(
            find.byKey(const ValueKey('content-import-lua-source')),
          )
          .value;

      expect(selectedSource(), 'subscription:lua');

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('content-import-files')),
        300,
        scrollable: find.descendant(
          of: find.byType(flapp.FormPage),
          matching: find.byType(Scrollable),
        ),
      );
      expect(
        find.byKey(const ValueKey('content-import-files')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('content-import-files')));
      await tester.pumpAndSettle();
      expect(find.text('fixture/440.lua'), findsOneWidget);
      expect(find.text('fixture/100_440.manifest'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('content-import-lua-structure')),
      );
      await tester.pumpAndSettle();
      final analysis = find.byType(LuaStructurePage);
      expect(analysis, findsOneWidget);
      expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
      final analysisScroll = find.descendant(
        of: find.byKey(const ValueKey('lua-structure-scroll')),
        matching: find.byType(Scrollable),
      );
      expect(
        find.byKey(const ValueKey('lua-structure-dlc-441')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('lua-structure-target-440')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('lua-structure-depot-100')),
        findsOneWidget,
      );
      expect(find.text('Test DLC Alpha'), findsOneWidget);
      expect(find.text('AppID 441'), findsOneWidget);
      expect(
        tester
            .widgetList<flapp.AppImage>(find.byType(flapp.AppImage))
            .any((image) => image.url.contains('/441/header.jpg')),
        isTrue,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lua-structure-dlc-441')),
          matching: find.text('Key included'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lua-structure-depot-100')),
          matching: find.text('AppID only'),
        ),
        findsOneWidget,
      );
      final missingDlc = find.byKey(
        const ValueKey('lua-structure-missing-dlc-442'),
      );
      expect(missingDlc, findsOneWidget);
      expect(find.text('Unconfigured DLC'), findsOneWidget);
      expect(
        find.descendant(of: missingDlc, matching: find.text('Second DLC')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<flapp.AppImage>(
              find.descendant(
                of: missingDlc,
                matching: find.byType(flapp.AppImage),
              ),
            )
            .url,
        contains('/442/header.jpg'),
      );
      final tokenRecord = find.byWidgetPredicate(
        (widget) =>
            widget is ui.DecorationListItem &&
            widget.title is Text &&
            (widget.title as Text).data == 'AppID 440',
      );
      await tester.scrollUntilVisible(
        tokenRecord,
        200,
        scrollable: analysisScroll,
      );
      expect(tokenRecord, findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Depot 100 · Manifest 123456789'),
        200,
        scrollable: analysisScroll,
      );
      expect(find.text('Depot 100 · Manifest 123456789'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
      await tester.pumpAndSettle();
      expect(find.byType(LuaStructurePage), findsNothing);
      expect(
        find.byKey(const ValueKey('content-import-lua-structure')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('content-import-lua-raw')));
      await tester.pumpAndSettle();
      expect(find.textContaining('addappid(440, 1'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(SelectableText)).dy,
        greaterThanOrEqualTo(
          tester.getBottomRight(find.byType(ui.SheetToolBar)).dy,
        ),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('content-import-manifest-cache')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Depot 100 · Manifest 123456789'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('content-import-lua-structure')),
        findsOneWidget,
      );
      expect(completed, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('pending SteamCMD lookup does not block import preview', (
    tester,
  ) async {
    keys.pendingMain = Completer<SteamAppInfo>();
    final resolver = _CapturingResolver(registry);
    await mountPublicDialog(
      tester,
      resolver: resolver,
      importer: _PreviewingImporter(library),
      onResult: (_) {},
    );
    expect(
      find.byKey(const ValueKey('content-import-dlc-selection')),
      findsNothing,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Preview content'));
    await tester.pumpAndSettle();
    expect(resolver.plans, hasLength(1));
    expect(
      tester.widget<flapp.FormPage>(find.byType(flapp.FormPage)).canSave,
      isTrue,
    );

    keys.pendingMain!.complete(keys.metadata[440]!);
    await tester.pumpAndSettle();
    expect(find.text('0/2 selected'), findsOneWidget);
    expect(resolver.plans, hasLength(1));
    expect(keys.requests.where((id) => id == 440), hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('SteamCMD analysis marks a missing key on a separate depot', (
    tester,
  ) async {
    final resolver = _CapturingResolver(registry)
      ..source = 'addappid(440)\naddappid(441)\naddappid(100)\n';
    await mountPublicDialog(
      tester,
      resolver: resolver,
      importer: _PreviewingImporter(library),
      onResult: (_) {},
    );
    await tester.tap(find.widgetWithText(TextButton, 'Preview content'));
    await tester.pumpAndSettle();
    final structure = find.byKey(
      const ValueKey('content-import-lua-structure'),
    );
    await tester.scrollUntilVisible(
      structure,
      300,
      scrollable: find.descendant(
        of: find.byType(flapp.FormPage),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(
      tester.element(structure),
      alignment: .5,
      duration: const Duration(milliseconds: 200),
    );
    await tester.pumpAndSettle();
    expect(structure.hitTestable(), findsOneWidget);
    await tester.tap(structure);
    await tester.pumpAndSettle();

    expect(find.byType(LuaStructurePage), findsOneWidget);
    expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
    final dlc = find.byKey(const ValueKey('lua-structure-dlc-441'));
    expect(dlc, findsOneWidget);
    final context = tester.element(dlc);
    expect(
      find.descendant(
        of: dlc,
        matching: find.text(context.l10n.luaDlcMissingKeyCount(1)),
      ),
      findsOneWidget,
    );
    expect(
      find.byTooltip(context.l10n.luaDlcMissingDepotKeys('441')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('lua-structure-depot-100')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('lua-structure-other-100')), findsNothing);
    expect(keys.requests, [440, 441, 442]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('content source management opens outside the form sheet', (
    tester,
  ) async {
    // This test focuses on leaving the nested form sheet. The synthetic script
    // entries have no matching ManifestSourceService definitions in this
    // fixture, so remove them before building the real source-management page.
    registry.definitions.removeWhere(
      (source) => source.kind == ContentSourceKind.query,
    );
    await mountPublicDialog(
      tester,
      resolver: _CapturingResolver(registry),
      importer: _PreviewingImporter(library),
      onResult: (_) {},
    );

    await tester.tap(find.byKey(const ValueKey('import-configure-source')));
    await tester.pumpAndSettle();

    final page = find.byType(ContentSourcesPage);
    expect(page, findsOneWidget);
    expect(ui.isSheetPage(tester.element(page)), isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ui.NestedPagedSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'DLC selection blocks incomplete entries and selects only ready DLCs',
    (tester) async {
      final base = keys.metadata[440]!;
      keys.metadata[440] = SteamAppInfo.fromData(440, {
        ...base.data,
        'extended': {'listofdlc': '441,442,443,444'},
        'depots': {
          ...(base.data['depots'] as Map),
          '503': {
            'dlcappid': '443',
            'manifests': {
              'public': {'gid': '1'},
            },
          },
        },
      });
      keys.metadata[443] = SteamAppInfo.fromData(443, {
        'common': {'name': 'Missing depot key', 'type': 'DLC'},
        'extended': {'dlcforappid': '440'},
      });
      final resolver = _CapturingResolver(registry);
      final importer = _PreviewingImporter(library);
      await mountPublicDialog(
        tester,
        resolver: resolver,
        importer: importer,
        onResult: (_) {},
      );
      await tester.tap(
        find.byKey(const ValueKey('content-import-dlc-selection')),
      );
      await tester.pumpAndSettle();

      Finder row(int id) => find.byKey(ValueKey('content-import-dlc-$id'));
      ui.Checkbox checkbox(int id) => tester.widget<ui.Checkbox>(
        find.descendant(of: row(id), matching: find.byType(ui.Checkbox)),
      );
      final labels = tester.element(row(443)).l10n;
      expect(tester.widget<ui.DecorationListItem>(row(443)).onPressed, isNull);
      expect(checkbox(443).onChanged, isNull);
      expect(
        find.descendant(
          of: row(443),
          matching: find.textContaining(labels.luaDlcMissingDepotKeys('503')),
        ),
        findsOneWidget,
      );
      expect(tester.widget<ui.DecorationListItem>(row(444)).onPressed, isNull);
      expect(checkbox(444).onChanged, isNull);
      expect(
        find.descendant(
          of: row(444),
          matching: find.textContaining(labels.luaDlcDepotUnknown),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('content-import-dlc-select-all')),
      );
      await tester.pumpAndSettle();
      expect(checkbox(441).value, isTrue);
      expect(checkbox(442).value, isTrue);
      expect(checkbox(443).value, isFalse);
      expect(checkbox(444).value, isFalse);
      await tester.tap(find.widgetWithText(TextButton, 'Done'));
      await tester.pumpAndSettle();
      expect(
        find.text(labels.contentImportDlcSelectionSummary(2, 4)),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Preview content'));
      await tester.pumpAndSettle();
      expect(resolver.plans.single.dlcIds, {441, 442});
      expect(importer.dlcPlans.single.selectedAppIds, {441, 442});
      expect(registry.queriedDepotIds.last, {441, 503});

      final lua = find.byKey(const ValueKey('content-import-lua-source'));
      tester.widget<flapp.FormRowSelect<String>>(lua).onChanged!('script:both');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('content-import-files')), findsNothing);
      tester.widget<flapp.FormRowSelect<String>>(lua).onChanged!(
        'subscription:lua',
      );
      await tester.pumpAndSettle();
      expect(
        find.text(labels.contentImportDlcSelectionSummary(0, 4)),
        findsOneWidget,
      );
      expect(resolver.plans, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('changing the Lua source discards a pending DLC lookup', (
    tester,
  ) async {
    registry.definitions.add(
      const ContentSourceDefinition(
        id: 'subscription:other',
        name: 'Other database',
        kind: ContentSourceKind.database,
        capabilities: {ContentCapability.lua},
      ),
    );
    final pending = Completer<KeyCacheData>();
    registry.pendingKeyReads['subscription:lua'] = pending;
    await mountPublicDialog(
      tester,
      resolver: _CapturingResolver(registry),
      importer: _PreviewingImporter(library),
      onResult: (_) {},
    );
    final lua = tester.widget<flapp.FormRowSelect<String>>(
      find.byKey(const ValueKey('content-import-lua-source')),
    );
    await tester.tap(
      find.byKey(const ValueKey('content-import-dlc-selection')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(registry.keyReads, ['subscription:lua']);
    lua.onChanged!('subscription:other');
    await tester.pump();
    pending.complete(KeyCacheData(depotKeys: {441: 'b' * 64}));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<flapp.FormRowSelect<String>>(
            find.byKey(const ValueKey('content-import-lua-source')),
          )
          .value,
      'subscription:other',
    );
    expect(find.byKey(const ValueKey('content-import-dlc-441')), findsNothing);
    expect(find.text('0/2 selected'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'DLC selection reaches the resolver and commit closes the public import with its result',
    (tester) async {
      final resolver = _CapturingResolver(registry);
      final importer = _PreviewingImporter(library);
      ContentImportResult? result;
      var completed = false;
      await mountPublicDialog(
        tester,
        resolver: resolver,
        importer: importer,
        onResult: (value) {
          result = value;
          completed = true;
        },
      );

      await tester.tap(
        find.byKey(const ValueKey('content-import-dlc-selection')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Test DLC Alpha'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('0/2 selected'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('content-import-dlc-selection')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Test DLC Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Done'));
      await tester.pumpAndSettle();
      expect(find.text('1/2 selected'), findsOneWidget);

      registry.keyData['subscription:lua'] = const KeyCacheData();
      await tester.tap(find.widgetWithText(TextButton, 'Preview content'));
      await tester.pumpAndSettle();
      expect(resolver.plans, isEmpty);
      expect(importer.dlcPlans, isEmpty);
      expect(find.text('0/2 selected'), findsOneWidget);
      final labels = tester.element(find.byType(ContentImportDialog)).l10n;
      expect(
        find.textContaining(labels.contentImportDlcReconfirm),
        findsOneWidget,
      );
      expect(importer.commitCount, 0);
      registry.keyData['subscription:lua'] = KeyCacheData(
        depotKeys: {441: 'b' * 64},
      );
      await tester.tap(
        find.byKey(const ValueKey('content-import-dlc-selection')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Test DLC Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Done'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(TextButton, 'Preview content'));
      await tester.pumpAndSettle();
      expect(resolver.plans, hasLength(1));
      expect(resolver.plans.single.dlcIds, {441});
      expect(importer.dlcPlans.single.sourceId, 'subscription:lua');
      expect(importer.dlcPlans.single.selectedAppIds, {441});
      expect(importer.dlcPlans.single.requiredDepotKeys, {
        441: {441: 'b' * 64},
      });

      await tester.tap(find.widgetWithText(TextButton, 'Import'));
      await tester.pumpAndSettle();
      expect(completed, isTrue);
      expect(result, same(importer.result));
      expect(importer.commitCount, 1);
      expect(find.byType(ContentImportDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  Future<void> mountLocal(
    WidgetTester tester, {
    bool cancelSecond = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: TestPage(
          child: flapp.StatusManager(
            child: LocalContentImportDialog(
              resolver: _LocalResolver(registry, cancelSecond: cancelSecond),
              importer: _FailingImporter(library),
              tasks: tasks,
              paths: const ['fixture.zip'],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('cancelled local preparation clears previously prepared games', (
    tester,
  ) async {
    await mountLocal(tester, cancelSecond: true);
    expect(find.text('AppID 10'), findsNothing);
    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Import'),
    );
    expect(button.onPressed, isNull);
    expect(tasks.tasks.single.status, TaskStatus.cancelled);
  });

  testWidgets(
    'per-game commit failures retain details and fail the global task',
    (tester) async {
      await mountLocal(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Import'));
      await tester.pumpAndSettle();
      expect(tasks.tasks.first.status, TaskStatus.failed);
      expect(find.byType(LocalContentImportDialog), findsOneWidget);
      expect(
        tasks.tasks.first.error.toString(),
        contains('Fixture commit failure'),
      );
      expect(
        find.textContaining('The operation could not finish'),
        findsOneWidget,
      );
      final form = tester.widget<flapp.FormPage>(find.byType(flapp.FormPage));
      expect(form.canSave, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
