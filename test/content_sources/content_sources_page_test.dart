import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/collection_groups.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/storage_manager.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_authorization_form.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_registry.dart';
import 'package:fl_steam_lua/features/content_sources/content_sources_page.dart';
import 'package:fl_steam_lua/features/content_sources/database_source_details_sheet.dart';
import 'package:fl_steam_lua/features/content_sources/script_source_editor_page.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_parser.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:fl_steam_lua/features/manifests/manifest_source_service.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _FixtureRunner implements ManifestScriptRunner {
  const _FixtureRunner();

  @override
  Future<Object?> invoke({
    required String script,
    required String function,
    required Map<String, Object?> params,
    required ManifestRequestHandler request,
    required void Function(String) log,
    Map<String, Object?> environment = const {},
    ManifestHostHandler? host,
    TaskContext? task,
    ScriptDatabaseContext? database,
  }) async {
    if (function == 'authorization') {
      return <String, dynamic>{
        'authorized': false,
        if ((environment['input'] as Map?)?['refresh'] == true) ...{
          'link': 'https://lua.tools',
          'inputType': 'cookie',
        },
      };
    }
    throw UnsupportedError('Unexpected script invocation: $function');
  }
}

class _FixtureManifests extends ManifestSourceService {
  _FixtureManifests({required super.paths})
    : super(
        runner: const _FixtureRunner(),
        assetLoader: (asset) => File(asset).readAsString(encoding: utf8),
      );

  @override
  bool supportsTest(String sourceId) => sourceId != 'third';
}

class _DatabaseDetailsKeys extends KeyCacheService {
  _DatabaseDetailsKeys({required super.paths, required super.settings});

  final requests = <String>[];
  final reads = [
    Completer<KeyCacheDatabaseDetails>(),
    Completer<KeyCacheDatabaseDetails>(),
  ];
  int updateCalls = 0;

  @override
  Future<KeyCacheDatabaseDetails> databaseDetails(String id) {
    requests.add(id);
    return reads[requests.length - 1].future;
  }

  @override
  Future<KeyCacheUpdateResult> update(String id, {TaskContext? task}) async {
    updateCalls++;
    throw StateError('Database details must not update a source');
  }
}

class _Registry extends ContentSourceRegistry {
  _Registry({
    required super.manifests,
    required super.keyCache,
    required super.settings,
    this.showNativeSources = false,
  }) : super(assetLoader: (asset) => File(asset).readAsString(encoding: utf8));

  final bool showNativeSources;
  final templateCreated = Completer<ContentSourceDefinition>();
  final templateRemoved = Completer<void>();
  String? requestedTemplate;

  @override
  Future<ContentSourceDefinition> createFromTemplate(
    String templateAsset, {
    String? name,
  }) async {
    requestedTemplate = templateAsset;
    try {
      final source = await super.createFromTemplate(templateAsset, name: name);
      templateCreated.complete(source);
      return source;
    } catch (error, stack) {
      templateCreated.completeError(error, stack);
      rethrow;
    }
  }

  @override
  Future<void> remove(String sourceId) async {
    await super.remove(sourceId);
    templateRemoved.complete();
  }

  @override
  Future<void> initialize() async {}
  @override
  List<ContentSourceDefinition> get sources => showNativeSources
      ? super.sources
      : [
          const ContentSourceDefinition(
            id: 'subscription:first',
            name: 'Subscription One',
            kind: ContentSourceKind.database,
            capabilities: {ContentCapability.lua},
          ),
          ContentSourceDefinition(
            id: 'script:second',
            name: 'Manifest Two',
            kind: ContentSourceKind.query,
            capabilities: {ContentCapability.manifestFiles},
            description: 'Fetch Lua files and manifests for the selected game',
            lastUpdated: DateTime(2026, 12, 1),
          ),
          const ContentSourceDefinition(
            id: 'script:third',
            name: 'Disabled Three',
            kind: ContentSourceKind.query,
            capabilities: {ContentCapability.lua},
            enabled: false,
            configurationComplete: false,
          ),
          const ContentSourceDefinition(
            id: 'script:failed',
            name: 'Tested script',
            kind: ContentSourceKind.query,
            capabilities: {
              ContentCapability.lua,
              ContentCapability.manifestFiles,
            },
            lastTestSucceeded: false,
            lastTestMessage: 'Server unavailable',
          ),
        ];
}

class _ScriptRegistry extends _Registry {
  _ScriptRegistry({
    required super.manifests,
    required super.keyCache,
    required super.settings,
    this.sourceId,
  });

  final String? sourceId;

  @override
  List<ContentSourceDefinition> get sources {
    final definition = sourceId == null
        ? manifests.sources.first
        : manifests.sources.singleWhere((source) => source.id == sourceId);
    return [
      ContentSourceDefinition(
        id: 'script:${definition.id}',
        name: definition.name,
        kind: ContentSourceKind.query,
        capabilities: const {ContentCapability.manifestFiles},
      ),
    ];
  }
}

void main() {
  late Directory directory;
  late SettingsStore settings;
  late ManifestSourceService manifests;
  late KeyCacheService keys;
  late _Registry registry;
  late TaskCenter tasks;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('content-page-test-');
    final paths = AppPaths(directory.path);
    settings = SettingsStore(paths);
    manifests = _FixtureManifests(paths: paths);
    keys = KeyCacheService(
      paths: paths,
      settings: settings,
      assetLoader: (asset) => File(asset).readAsString(encoding: utf8),
    );
    registry = _Registry(
      manifests: manifests,
      keyCache: keys,
      settings: settings,
    );
    tasks = TaskCenter();
  });
  tearDown(() async {
    registry.dispose();
    manifests.dispose();
    keys.dispose();
    settings.dispose();
    tasks.dispose();
    await directory.delete(recursive: true);
  });

  Future<void> mount(
    WidgetTester tester, {
    ContentSourceRegistry? registryOverride,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1100, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme().copyWith(platform: TargetPlatform.windows),
        scrollBehavior: const ui.BaseScrollBehavior(),
        home: ContentSourcesPage(
          registry: registryOverride ?? registry,
          tasks: tasks,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'database parameters survive script editing and save per source',
    (tester) async {
      KeyCacheSubscription? result;
      final templateScript = (await tester.runAsync(
        () =>
            File('assets/content_source_templates/key_subscription.js')
                .readAsString(encoding: utf8),
      ))!;
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          home: TestPage(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await ui.showFormSheet<KeyCacheSubscription>(
                    context: context,
                    props: ui.nestedPagedSheetProps,
                    builder: (_) => ui.NestedPagedSheet(
                      builder: (_) => SubscriptionSourceEditor(
                        source: KeyCacheSubscription(
                          id: 'default',
                          name: 'Test source',
                          script: templateScript,
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Edit'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      Finder field(String key) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(ui.TextFormField),
      );
      await tester.enterText(field('subscription-source-name'), 'My Keys');
      await tester.enterText(
        field('source-parameter-depotKeysUrl'),
        'https://example.com/depotkeys.json',
      );
      await tester.enterText(
        field('source-parameter-tokenKeysUrl'),
        'https://example.com/appaccesstokens.json',
      );
      expect(
        find.byKey(const ValueKey('subscription-source-template')),
        findsNothing,
      );
      final editDynamic = find.byKey(
        const ValueKey('dynamic-subscription-script-edit'),
      );
      tester.widget<ui.DecorationListItem>(editDynamic).onPressed!();
      await tester.pumpAndSettle();
      final dynamicEditor = tester.widget<flapp.CommonCodeEditor>(
        find.byKey(const ValueKey('dynamic-subscription-script-editor')),
      );
      expect(dynamicEditor.language, flapp.CodeEditorLanguage.javaScript);
      final editorSize = tester.getSize(
        find.byKey(const ValueKey('dynamic-subscription-script-editor')),
      );
      expect(editorSize.width, 1100);
      expect(editorSize.height, greaterThan(720));
      final saveDynamic = find.byKey(
        const ValueKey('dynamic-subscription-script-save'),
      );
      expect(
        tester.widget<flapp.DashboardIconButton>(saveDynamic).onPressed,
        isNull,
      );
      dynamicEditor.controller.requestFocus();
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isTrue);
      final editedScript =
          '${templateScript.trim()}\n'
          '// @param credential type=password label="Credential"';
      tester.testTextInput.enterText(editedScript);
      await tester.pump();
      final editorScaffold = tester.widget<flapp.AppScaffold>(
        find.descendant(
          of: find.byType(DynamicSubscriptionScriptPage),
          matching: find.byType(flapp.AppScaffold),
        ),
      );
      editorScaffold.backAction!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ui.AlertDialog), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(dynamicEditor.controller.text, editedScript);
      expect(find.byType(DynamicSubscriptionScriptPage), findsOneWidget);
      await tester.tap(saveDynamic);
      await tester.pumpAndSettle();
      expect(find.byType(DynamicSubscriptionScriptPage), findsNothing);
      expect(find.byType(SubscriptionSourceEditor), findsOneWidget);
      expect(
        tester
            .widget<ui.TextFormField>(field('source-parameter-depotKeysUrl'))
            .controller!
            .text,
        'https://example.com/depotkeys.json',
      );
      expect(
        tester
            .widget<ui.TextFormField>(field('source-parameter-tokenKeysUrl'))
            .controller!
            .text,
        'https://example.com/appaccesstokens.json',
      );
      expect(field('source-parameter-credential'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(result?.name, 'My Keys');
      expect(result?.intervalHours, 24);
      expect(result?.enabled, isTrue);
      expect(result?.script, editedScript);
      expect(result?.values, {
        'depotKeysUrl': 'https://example.com/depotkeys.json',
        'tokenKeysUrl': 'https://example.com/appaccesstokens.json',
        'credential': '',
      });
      expect(find.text('Active'), findsNothing);
    },
  );

  testWidgets(
    'repository query name survives editing and updates the card and stored metadata',
    (tester) async {
      await tester.runAsync(() async {
        await manifests.initialize();
        await keys.load();
      });
      final repositoryRegistry = (await tester.runAsync(
        () async => _Registry(
          manifests: manifests,
          keyCache: keys,
          settings: settings,
          showNativeSources: true,
        ),
      ))!;
      addTearDown(repositoryRegistry.dispose);
      await mount(tester, registryOverride: repositoryRegistry);
      final labels = tester.element(find.byType(ContentSourcesPage)).l10n;
      final add = find.byKey(const ValueKey('content-source-add'));
      final menu =
          tester.widget<ui.PopupAnchor>(add).popupBuilder(tester.element(add))
              as ui.PopupMenu;
      final templates = menu.items.singleWhere(
        (item) => item.label == labels.createSourceFromTemplate,
      );
      final created = (await tester.runAsync(() async {
        templates.subItems
            .singleWhere((item) => item.label == labels.repositoryContentSource)
            .onPressed!();
        return repositoryRegistry.templateCreated.future.timeout(
          const Duration(seconds: 5),
        );
      }))!;
      await tester.pumpAndSettle();
      Finder field(String key) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(ui.TextFormField),
      );
      final name = field('query-source-name');
      expect(
        tester.widget<ui.TextFormField>(name).controller!.text,
        created.name,
      );
      const renamed = 'My repository';
      await tester.enterText(name, '  My repository  ');
      await tester.enterText(
        field('source-parameter-repository'),
        'fixture/repository',
      );
      tester
          .widget<ui.DecorationListItem>(
            find.byKey(const ValueKey('query-source-script-edit')),
          )
          .onPressed!();
      await tester.pumpAndSettle();
      final editorScaffold = tester.widget<flapp.AppScaffold>(
        find.descendant(
          of: find.byType(ScriptSourceEditorPage),
          matching: find.byType(flapp.AppScaffold),
        ),
      );
      editorScaffold.backAction!();
      await tester.pumpAndSettle();
      expect(
        tester.widget<ui.TextFormField>(name).controller!.text,
        '  My repository  ',
      );
      final nativeId = created.id.substring(created.id.indexOf(':') + 1);
      final form = tester.widget<flapp.FormPage>(
        find.descendant(
          of: find.byType(ScriptSourceEditor),
          matching: find.byType(flapp.FormPage),
        ),
      );
      await tester.runAsync(() async {
        final saved = Completer<void>();
        void nameSaved() {
          if (!saved.isCompleted &&
              manifests.sources.any(
                (source) => source.id == nativeId && source.name == renamed,
              )) {
            saved.complete();
          }
        }

        manifests.addListener(nameSaved);
        try {
          form.onSave();
          await saved.future.timeout(const Duration(seconds: 5));
        } finally {
          manifests.removeListener(nameSaved);
        }
      });
      await tester.pumpAndSettle();
      expect(find.byType(ScriptSourceEditor), findsNothing);
      expect(repositoryRegistry.source(created.id).name, renamed);
      final card = find.byKey(ValueKey('content-source-${created.id}'));
      expect(
        find.descendant(of: card, matching: find.text(renamed)),
        findsOneWidget,
      );
      final script = (await tester.runAsync(
        () => manifests.scriptFileFor(nativeId).readAsString(encoding: utf8),
      ))!;
      expect(ManifestScriptParser.parse(script).name, renamed);
      expect(
        manifests.configFor(nativeId).values['repository'],
        'fixture/repository',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final kind in ContentSourceKind.values) {
    testWidgets(
      '${kind.name} creation opens settings and cancellation removes only the new source',
      (tester) async {
        await tester.runAsync(() async {
          await manifests.initialize();
          await keys.load();
        });
        final repositoryRegistry = (await tester.runAsync(
          () async => _Registry(
            manifests: manifests,
            keyCache: keys,
            settings: settings,
            showNativeSources: true,
          ),
        ))!;
        addTearDown(repositoryRegistry.dispose);
        final subscriptionIds = keys.subscriptions
            .map((source) => source.id)
            .toList();
        await mount(tester, registryOverride: repositoryRegistry);
        final labels = tester.element(find.byType(ContentSourcesPage)).l10n;
        if (kind == ContentSourceKind.database) {
          final builtIn = repositoryRegistry.sources.firstWhere(
            (source) =>
                source.kind == ContentSourceKind.database && source.builtIn,
          );
          final card = find.byKey(ValueKey('content-source-${builtIn.id}'));
          final region = find.ancestor(
            of: card,
            matching: find.byType(ui.ContextMenuRegion),
          );
          final actions = tester
              .widget<ui.ContextMenuRegion>(region)
              .menuBuilder!(tester.element(region));
          expect(
            actions.map((item) => item.label),
            contains(labels.restoreBuiltInScript),
          );
          expect(
            actions.map((item) => item.label),
            isNot(contains(labels.deleteSource)),
          );
        }
        final add = find.byKey(const ValueKey('content-source-add'));
        final menu =
            tester.widget<ui.PopupAnchor>(add).popupBuilder(tester.element(add))
                as ui.PopupMenu;
        expect(
          menu.items.map((item) => item.label),
          containsAll([
            labels.newContentSource,
            labels.createSourceFromTemplate,
            labels.importScriptSource,
            labels.importScriptFromUrl,
          ]),
        );
        expect(
          menu.items
              .expand((item) => [item, ...item.subItems])
              .every((item) => item.glyph != null),
          isTrue,
        );
        final parent = menu.items.singleWhere(
          (item) =>
              item.label ==
              (kind == ContentSourceKind.database
                  ? labels.newContentSource
                  : labels.createSourceFromTemplate),
        );
        final definition = (await tester.runAsync(() async {
          parent.subItems
              .singleWhere(
                (item) =>
                    item.label ==
                    (kind == ContentSourceKind.database
                        ? labels.newDatabaseSource
                        : labels.repositoryContentSource),
              )
              .onPressed!();
          return repositoryRegistry.templateCreated.future.timeout(
            const Duration(seconds: 5),
          );
        }))!;
        await tester.pumpAndSettle();

        expect(
          repositoryRegistry.requestedTemplate,
          kind == ContentSourceKind.database
              ? 'assets/content_source_templates/database.js'
              : 'assets/content_source_templates/repository.js',
        );
        expect(repositoryRegistry.source(definition.id).kind, kind);
        final editor = kind == ContentSourceKind.database
            ? find.byType(SubscriptionSourceEditor)
            : find.byType(ScriptSourceEditor);
        expect(editor, findsOneWidget);
        if (kind == ContentSourceKind.query) {
          expect(
            keys.subscriptions.map((source) => source.id),
            subscriptionIds,
          );
          expect(
            find.byKey(const ValueKey('source-parameter-repository')),
            findsOneWidget,
          );
        } else {
          expect(keys.subscriptions.length, subscriptionIds.length + 1);
        }
        expect(
          find.byKey(const ValueKey('source-parameter-appid')),
          findsNothing,
        );
        Navigator.of(tester.element(editor)).pop();
        await tester.pump();
        await tester.runAsync(
          () => repositoryRegistry.templateRemoved.future.timeout(
            const Duration(seconds: 5),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          repositoryRegistry.sources.where(
            (source) => source.id == definition.id,
          ),
          isEmpty,
        );
        if (kind == ContentSourceKind.query) {
          final nativeId = definition.id.substring(
            definition.id.indexOf(':') + 1,
          );
          expect(
            await tester.runAsync(
              () => manifests.scriptFileFor(nativeId).exists(),
            ),
            isFalse,
          );
        }
        expect(keys.subscriptions.map((source) => source.id), subscriptionIds);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'source cards show update state only for databases and preserve script actions',
    (tester) async {
      await mount(tester);
      final scriptCard = find.byKey(
        const ValueKey('content-source-script:second'),
      );
      expect(tester.widget<ui.Card>(scriptCard).isError, isFalse);
      final texts = tester.element(scriptCard).l10n;
      expect(
        find.descendant(
          of: scriptCard,
          matching: find.text(texts.sourceNeverUpdated),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: scriptCard,
          matching: find.text(texts.sourceUpdateComplete),
        ),
        findsNothing,
      );
      final script = registry.source('script:second');
      final card = tester.getRect(scriptCard);
      final top = tester.getTopLeft(find.text(script.name)).dy;
      final bottom = tester.getBottomLeft(find.text(script.description)).dy;
      expect((top + bottom) / 2, closeTo(card.center.dy, 1));
      expect(
        find.descendant(
          of: scriptCard,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ui.GlyphIcon && widget.glyph == flapp.AppGlyphs.clock,
          ),
        ),
        findsNothing,
      );
      final subscription = find.byKey(
        const ValueKey('content-source-subscription:first'),
      );
      expect(
        find.descendant(
          of: subscription,
          matching: find.text(texts.sourceNeverUpdated),
        ),
        findsOneWidget,
      );
      final disabled = find.byKey(
        const ValueKey('content-source-script:third'),
      );
      expect(tester.widget<ui.Card>(disabled).isError, isFalse);
      expect(
        find.descendant(of: disabled, matching: find.text(texts.disabled2)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: disabled,
          matching: find.text(texts.sourceConfigurationRequired),
        ),
        findsNothing,
      );
      final failed = find.byKey(const ValueKey('content-source-script:failed'));
      expect(
        find.descendant(
          of: failed,
          matching: find.text(texts.sourceTestFailed),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: failed,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ui.Tooltip && widget.message == 'Server unavailable',
          ),
        ),
        findsOneWidget,
      );

      final region = find.ancestor(
        of: scriptCard,
        matching: find.byType(ui.ContextMenuRegion),
      );
      final items = tester.widget<ui.ContextMenuRegion>(region).menuBuilder!(
        tester.element(region),
      );
      expect(
        items.map((item) => item.label),
        containsAll(['Edit script', 'Configure source', 'Validate script']),
      );
      expect(
        find.descendant(of: scriptCard, matching: find.byType(ui.PopupAnchor)),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'database details stay read-only and preserve statistics after refresh failure',
    (tester) async {
      final detailsKeys = _DatabaseDetailsKeys(
        paths: AppPaths(directory.path),
        settings: settings,
      );
      final detailsRegistry = _Registry(
        manifests: manifests,
        keyCache: detailsKeys,
        settings: settings,
      );
      addTearDown(() {
        detailsRegistry.dispose();
        detailsKeys.dispose();
      });
      await tester.binding.setSurfaceSize(const Size(1000, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          theme: appui.buildAppTheme().copyWith(
            platform: TargetPlatform.windows,
          ),
          textScale: 1.6,
          builder: (_, child) => flapp.StatusManager(child: child!),
          home: ContentSourcesPage(registry: detailsRegistry, tasks: tasks),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byKey(
        const ValueKey('content-source-subscription:first'),
      );
      final labels = tester.element(card).l10n;
      final region = find.ancestor(
        of: card,
        matching: find.byType(ui.ContextMenuRegion),
      );
      tester
          .widget<ui.ContextMenuRegion>(region)
          .menuBuilder!(tester.element(region))
          .singleWhere((item) => item.label == labels.databaseDetails)
          .onPressed!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(DatabaseSourceDetailsSheet), findsOneWidget);
      expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
      expect(detailsKeys.requests, ['first']);
      const privateValue = 'private-database-content-sentinel';
      final details = KeyCacheDatabaseDetails(
        source: const KeyCacheSubscription(
          id: 'first',
          name: 'Subscription One',
          script: '// @type database\nconst privateValue = "$privateValue";',
          values: {'credential': privateValue},
          enabled: false,
          builtIn: true,
        ),
        path: 'fixture/shared.sqlite3',
        fileBytes: 8 * 1024 * 1024,
        updatedAt: DateTime.utc(2026, 12, 29, 12),
        revision: 7,
        collections: const [
          ScriptDatabaseCollectionInfo(
            name: 'depotKeys',
            recordCount: 3,
            valueBytes: 120,
          ),
          ScriptDatabaseCollectionInfo(
            name: 'appTokens',
            recordCount: 2,
            valueBytes: 80,
          ),
        ],
        lastUpdate: const KeyCacheUpdateResult(
          sourceId: 'first',
          sourceName: 'Subscription One',
          depotKeys: KeyCacheChanges(
            total: 3,
            added: 1,
            removed: 1,
            changed: 1,
            skipped: 0,
          ),
          appTokens: KeyCacheChanges(
            total: 2,
            added: 1,
            removed: 0,
            changed: 0,
            skipped: 1234567,
          ),
        ),
      );
      detailsKeys.reads.first.complete(details);
      await tester.pump();
      await tester.pumpAndSettle();
      Finder figure(Key key, String value) => find.descendant(
        of: find.byKey(key),
        matching: find.byWidgetPredicate(
          (widget) => widget is Text && widget.textSpan?.toPlainText() == value,
        ),
      );
      final recordCount = find.byKey(
        const ValueKey('database-details-record-count'),
      );
      expect(
        figure(const ValueKey('database-details-record-count'), '5 records'),
        findsOneWidget,
      );
      expect(
        figure(const ValueKey('database-details-value-size'), '200 B'),
        findsOneWidget,
      );
      expect(find.textContaining(privateValue), findsNothing);
      final collectionStat = find.byKey(
        const ValueKey('database-details-collection-count'),
      );
      final valueStat = find.byKey(
        const ValueKey('database-details-value-size'),
      );
      final narrowCollection = tester.getRect(collectionStat);
      final narrowValue = tester.getRect(valueStat);
      expect(narrowValue.left, closeTo(narrowCollection.left, 1));
      expect(narrowValue.top, greaterThanOrEqualTo(narrowCollection.bottom));
      expect(
        figure(const ValueKey('database-details-skipped'), '1,234,567'),
        findsOneWidget,
      );
      final addedStat = find.byKey(const ValueKey('database-details-added'));
      final removedStat = find.byKey(
        const ValueKey('database-details-removed'),
      );
      final narrowAdded = tester.getRect(addedStat);
      final narrowRemoved = tester.getRect(removedStat);
      expect(narrowRemoved.left, closeTo(narrowAdded.left, 1));
      expect(narrowRemoved.top, greaterThanOrEqualTo(narrowAdded.bottom));
      await tester.binding.setSurfaceSize(const Size(1600, 1100));
      await tester.pumpAndSettle();
      final wideCollection = tester.getRect(collectionStat);
      final wideValue = tester.getRect(valueStat);
      expect(wideValue.left, closeTo(wideCollection.left, 1));
      expect(wideValue.top, greaterThanOrEqualTo(wideCollection.bottom));
      final wideAdded = tester.getRect(addedStat);
      final wideRemoved = tester.getRect(removedStat);
      expect(wideRemoved.left, closeTo(wideAdded.left, 1));
      expect(wideRemoved.top, greaterThanOrEqualTo(wideAdded.bottom));
      final fileSize = find.byKey(const ValueKey('database-details-file-size'));
      final scrollable = find
          .descendant(
            of: find.byKey(const ValueKey('database-details-scroll')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(fileSize, 400, scrollable: scrollable);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: fileSize,
          matching: find.text(labels.databaseSharedFileSize),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: fileSize,
          matching: find.text(formatStorageBytes(details.fileBytes)),
        ),
        findsOneWidget,
      );
      expect(find.text(labels.databaseSharedFileDescription), findsOneWidget);
      await tester.scrollUntilVisible(
        recordCount,
        -400,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      tester
          .widget<flapp.SideSheetHeaderButton>(
            find.byKey(const ValueKey('database-details-refresh')),
          )
          .onPressed!();
      await tester.pump();
      expect(
        figure(const ValueKey('database-details-record-count'), '5 records'),
        findsOneWidget,
      );
      detailsKeys.reads.last.completeError(
        StateError('Fixture local database read failure'),
      );
      await tester.pumpAndSettle();
      expect(
        figure(const ValueKey('database-details-record-count'), '5 records'),
        findsOneWidget,
      );
      expect(find.text(labels.operationFailedDetails), findsOneWidget);
      expect(detailsKeys.requests, ['first', 'first']);
      expect(detailsKeys.updateCalls, 0);
      expect(find.textContaining(privateValue), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('source context menu adds and removes group membership', (
    tester,
  ) async {
    await mount(tester);
    final labels = tester.element(find.byType(ContentSourcesPage)).l10n;
    final card = find.byKey(
      const ValueKey('content-source-subscription:first'),
    );
    List<ui.PopupMenuItem> groupItems() {
      final region = find.ancestor(
        of: card,
        matching: find.byType(ui.ContextMenuRegion),
      );
      final menu = tester.widget<ui.ContextMenuRegion>(region);
      return menu.menuBuilder!(tester.element(region))
          .where((item) => item.label == labels.addToGroup)
          .toList();
    }

    expect(groupItems(), isEmpty);
    await tester.runAsync(
      () => settings.updateGroups(
        GroupScope.contentSources,
        (groups) => groups.create('Local test'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Manifest Two'), findsOneWidget);
    Future<void> toggle() async {
      await tester.runAsync(() async {
        groupItems().single.subItems.single.onPressed!();
        await settings.flush();
      });
      await tester.pumpAndSettle();
    }

    await toggle();
    await tester.tap(find.text('Local test'));
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
    expect(find.text('Manifest Two'), findsNothing);
    expect(groupItems().single.subItems.single.checked, isTrue);
    await toggle();
    expect(card, findsNothing);
    expect(find.text(labels.emptyGroup), findsOneWidget);
    await tester.runAsync(
      () => settings.updateGroups(
        GroupScope.contentSources,
        (groups) => groups.delete('Local test'),
      ),
    );
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);
    expect(find.text('Manifest Two'), findsOneWidget);
    expect(find.text('Local test'), findsNothing);
    expect(groupItems(), isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'blank online query configuration keeps content below its title',
    (tester) async {
      final source = (await tester.runAsync(
        () => manifests.createFromTemplate(
          'assets/content_source_templates/query.js',
        ),
      ))!;
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme().copyWith(
            platform: TargetPlatform.windows,
          ),
          home: TestPage(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => ui.showFormSheet<bool>(
                  context: context,
                  builder: (_) =>
                      ScriptSourceEditor(service: manifests, source: source),
                ),
                child: const Text('Configure query'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Configure query'));
      await tester.pumpAndSettle();
      final title = find.descendant(
        of: find.byType(ui.AppBar),
        matching: find.text(source.name),
      );
      final edit = find.byKey(const ValueKey('query-source-script-edit'));
      final description = find.text(source.description);
      expect(title, findsOneWidget);
      expect(description, findsOneWidget);
      final titleBottom = tester.getBottomLeft(title).dy;
      expect(tester.getTopLeft(edit).dy, greaterThanOrEqualTo(titleBottom));
      expect(
        tester.getTopLeft(description).dy,
        greaterThanOrEqualTo(titleBottom),
      );
      expect(
        tester.getTopLeft(description).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(edit).dy),
      );
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(find.byType(ScriptSourceEditor))).pop();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('script card click opens source configuration', (tester) async {
    await tester.runAsync(manifests.initialize);
    final definition = manifests.sources.first;
    final scriptRegistry = _ScriptRegistry(
      manifests: manifests,
      keyCache: keys,
      settings: settings,
    );
    addTearDown(scriptRegistry.dispose);
    await mount(tester, registryOverride: scriptRegistry);

    await tester.tap(
      find.byKey(ValueKey('content-source-script:${definition.id}')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ScriptSourceEditor), findsOneWidget);
    expect(find.byType(ScriptSourceEditorPage), findsNothing);
    final edit = find.byKey(const ValueKey('query-source-script-edit'));
    expect(edit, findsOneWidget);
    tester.widget<ui.DecorationListItem>(edit).onPressed!();
    await tester.pumpAndSettle();
    expect(find.byType(ScriptSourceEditorPage), findsOneWidget);
    final editorScaffold = tester.widget<flapp.AppScaffold>(
      find.descendant(
        of: find.byType(ScriptSourceEditorPage),
        matching: find.byType(flapp.AppScaffold),
      ),
    );
    editorScaffold.backAction!();
    await tester.pumpAndSettle();
    expect(find.byType(ScriptSourceEditorPage), findsNothing);
    expect(find.byType(ScriptSourceEditor), findsOneWidget);
    Navigator.of(tester.element(find.byType(ScriptSourceEditor))).pop();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'LuaTools keeps provider settings while opening Cookie authorization',
    (tester) async {
      await tester.runAsync(manifests.initialize);
      final scriptRegistry = _ScriptRegistry(
        manifests: manifests,
        keyCache: keys,
        settings: settings,
        sourceId: 'luatools',
      );
      addTearDown(scriptRegistry.dispose);
      await mount(tester, registryOverride: scriptRegistry);
      await tester.tap(
        find.byKey(const ValueKey('content-source-script:luatools')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ScriptSourceEditor), findsOneWidget);
      final provider = find.byType(flapp.FormRowSelect<String>);
      expect(
        tester.widget<flapp.FormRowSelect<String>>(provider).value,
        'Luie',
      );
      tester.widget<flapp.FormRowSelect<String>>(provider).onChanged!('Ryuu');
      await tester.pump();
      final gameName = find.descendant(
        of: find.byType(ScriptSourceEditor),
        matching: find.byType(ui.TextFormField),
      );
      await tester.enterText(gameName, 'Fixture Game');
      final authorization = find.byKey(
        const ValueKey('script-source-authorization'),
      );
      await Scrollable.ensureVisible(
        tester.element(authorization),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      tester.widget<ui.DecorationListItem>(authorization).onPressed!();
      await tester.pumpAndSettle();

      expect(find.byType(ContentSourceAuthorizationForm), findsOneWidget);
      expect(
        find.byKey(const ValueKey('source-verification-qr')),
        findsNothing,
      );
      expect(find.text('Open authorization website'), findsOneWidget);
      final cookie = find.descendant(
        of: find.byKey(const ValueKey('source-authorization-cookie')),
        matching: find.byType(ui.TextFormField),
      );
      await tester.enterText(cookie, 'sb-db-auth-token=fixture-cookie');
      final cookieField = find.descendant(
        of: cookie,
        matching: find.byType(ui.TextField),
      );
      expect(tester.widget<ui.TextField>(cookieField).obscureText, isTrue);
      Navigator.of(tester.element(find.byType(ContentSourceAuthorizationForm)))
          .pop();
      await tester.pumpAndSettle();

      expect(find.byType(ContentSourceAuthorizationForm), findsNothing);
      expect(
        tester.widget<flapp.FormRowSelect<String>>(provider).value,
        'Ryuu',
      );
      expect(
        tester.widget<ui.TextFormField>(gameName).controller!.text,
        'Fixture Game',
      );
      expect(manifests.authorizationFor('luatools')!.authorized, isFalse);
      Navigator.of(tester.element(find.byType(ScriptSourceEditor))).pop();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'script editor keeps save at the trailing edge and tools in overflow',
    (tester) async {
      await tester.runAsync(manifests.initialize);
      final source = manifests.sources.first;
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme(),
          home: ScriptSourceEditorPage(
            service: manifests,
            sourceId: source.id,
            title: source.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tools = find.byKey(const ValueKey('script-tools'));
      final save = find.byKey(const ValueKey('script-save'));
      expect(tools, findsOneWidget);
      expect(save, findsOneWidget);
      expect(
        tester.getCenter(save).dx,
        greaterThan(tester.getCenter(tools).dx),
      );
      expect(tester.widget<IconButton>(save).onPressed, isNull);

      final editor = tester.widget<flapp.CommonCodeEditor>(
        find.byKey(const ValueKey('script-editor-content')),
      );
      editor.controller.replaceRange(
        editor.controller.text.length,
        editor.controller.text.length,
        '\n// changed',
      );
      await tester.pump();
      expect(tester.widget<IconButton>(save).onPressed, isNotNull);

      await tester.tap(tools);
      await tester.pumpAndSettle();
      expect(find.text('Validate script'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
