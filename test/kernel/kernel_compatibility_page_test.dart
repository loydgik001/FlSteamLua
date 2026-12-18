import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/kernel/kernel_config.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:fl_steam_lua/features/kernel/kernel_settings_page.dart';
import 'package:fl_steam_lua/features/kernel/kernel_toml_channel_page.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

class _CompatibilityKernel extends KernelService {
  _CompatibilityKernel({required super.paths, required super.settings})
    : super(
        isSteamRunning: () async => false,
        client: MockClient((_) async => throw StateError('Unexpected network')),
      );

  static const info = SteamDllTomlInfo(
    clientSha: 'client-fixture-sha',
    uiSha: 'ui-fixture-sha',
    clientSize: 1024,
    uiSize: 2048,
    buildId: '12345',
  );
  static const results = [
    TomlFetchResult(
      relativePath: 'opensteamtool/pattern/steamclient/client-fixture-sha.toml',
      success: true,
    ),
  ];

  int savedSources = 0;
  int fetches = 0;
  int deletions = 0;
  int detections = 0;
  TaskContext? fetchContext;
  SteamDllTomlInfo? fetchedInfo;
  String? fetchedTemplate;
  Completer<List<TomlFetchResult>>? pendingFetch;
  Future<void>? sourceSave;

  @override
  Future<void> loadLocal() async {}

  @override
  Future<SteamDllTomlInfo?> detectSteamDllInfo() async {
    detections++;
    return info;
  }

  @override
  Future<void> saveTomlChannelSettings(KernelTomlChannelSettings value) {
    return sourceSave = super.saveTomlChannelSettings(value).then((_) {
      savedSources++;
    });
  }

  @override
  Future<List<TomlFetchResult>> fetchTomlFiles({
    TaskContext? context,
    SteamDllTomlInfo? info,
  }) async {
    fetches++;
    fetchContext = context;
    fetchedInfo = info;
    fetchedTemplate = tomlChannelSettings.urlTemplate;
    context?.report('Fetching compatibility fixture');
    return pendingFetch == null ? results : pendingFetch!.future;
  }

  @override
  Future<int> clearSteamSignatures({TaskContext? context}) async {
    deletions++;
    return 3;
  }
}

void main() {
  late Directory temporary;
  late SettingsStore settings;
  late _CompatibilityKernel service;
  late TaskCenter tasks;
  final texts = lookupAppLocalizations(const Locale('en'));

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('kernel-compatibility-');
    final steam = await Directory(p.join(temporary.path, 'Steam')).create();
    final paths = AppPaths(p.join(temporary.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', steam.path);
    service = _CompatibilityKernel(paths: paths, settings: settings);
    tasks = TaskCenter();
    await KernelConfig(steam.path).update('remote', {
      'url_template': service.tomlChannelSettings.urlTemplate,
    });
  });

  tearDown(() async {
    service.dispose();
    settings.dispose();
    tasks.dispose();
    await temporary.delete(recursive: true);
  });

  Future<void> mount(WidgetTester tester, {bool settingsPage = false}) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(),
        home: settingsPage
            ? KernelSettingsPage(
                service: service,
                tasks: tasks,
                settings: settings,
              )
            : KernelTomlChannelPage(service: service, tasks: tasks),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> editSource(WidgetTester tester) async {
    await tapKey(tester, 'steam-compatibility-source');
    expect(
      find.byKey(const ValueKey('steam-compatibility-source-form')),
      findsOneWidget,
    );
    final repository = tester.widget<flapp.FormRowSelect<String>>(
      find.byKey(const ValueKey('steam-compatibility-repository')),
    );
    repository.onChanged!(
      repository.options
          .singleWhere((item) => item.$2 == texts.customRepository)
          .$1,
    );
    await tester.pumpAndSettle();
    for (final entry in {
      'steam-compatibility-custom-repository': 'fixture/steam-monitor',
      'steam-compatibility-branch': 'compatibility',
    }.entries) {
      final field = find.descendant(
        of: find.byKey(ValueKey(entry.key)),
        matching: find.byType(TextFormField),
      );
      await tester.ensureVisible(field);
      await tester.enterText(field, entry.value);
    }
    await tester.pump();
  }

  testWidgets(
    'manual signature deletion requires confirmation and runs through tasks',
    (tester) async {
      await mount(tester);
      await tapKey(tester, 'steam-compatibility-delete-signatures');
      await tester.tap(find.text(texts.cancel));
      await tester.pumpAndSettle();
      expect(service.deletions, 0);
      await tapKey(tester, 'steam-compatibility-delete-signatures');
      await tester.tap(find.text(texts.delete));
      await tester.pumpAndSettle();
      expect(service.deletions, 1);
      expect(tasks.tasks.single.status, TaskStatus.succeeded);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('kernel settings expose one Steam compatibility entry', (
    tester,
  ) async {
    await mount(tester, settingsPage: true);
    final entry = find.byKey(const ValueKey('steam-compatibility'));
    await tester.scrollUntilVisible(
      entry,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(entry, findsOneWidget);
    expect(find.text(texts.steamClientDataChannel), findsOneWidget);
    expect(find.text(texts.fetchSteamSignatures), findsNothing);
    expect(find.text(texts.localTemporaryBuild), findsNothing);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(KernelTomlChannelPage), findsOneWidget);
    for (final key in ['source', 'download', 'local-build']) {
      expect(find.byKey(ValueKey('steam-compatibility-$key')), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'data source drafts cancel cleanly and save only on confirmation',
    (tester) async {
      final original = service.tomlChannelSettings.urlTemplate;
      await mount(tester);
      await editSource(tester);
      expect(service.tomlChannelSettings.urlTemplate, original);
      await tester.tap(find.text(texts.cancel));
      await tester.pumpAndSettle();
      expect(find.byType(flapp.FormPage), findsNothing);
      expect(service.savedSources, 0);
      expect(service.tomlChannelSettings.urlTemplate, original);
      expect(
        KernelConfig(service.installRoot).readSync()['remote']['url_template'],
        original,
      );

      await tapKey(tester, 'steam-compatibility-download');
      await tapKey(tester, 'steam-compatibility-confirm-download');
      expect(service.fetchedTemplate, original);
      await tapKey(tester, 'side-sheet-close');

      await editSource(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text(texts.save));
        await service.sourceSave!;
      });
      await tester.pumpAndSettle();
      expect(find.byType(flapp.FormPage), findsNothing);
      expect(service.savedSources, 1);
      expect(service.tomlChannelSettings.repository, 'fixture/steam-monitor');
      expect(service.tomlChannelSettings.channel, 'compatibility');
      expect(
        KernelConfig(service.installRoot).readSync()['remote']['url_template'],
        service.tomlChannelSettings.urlTemplate,
      );
      expect(
        find.text('fixture/steam-monitor · compatibility'),
        findsOneWidget,
      );
      await tapKey(tester, 'steam-compatibility-download');
      await tapKey(tester, 'steam-compatibility-confirm-download');
      expect(service.fetches, 2);
      expect(service.fetchedTemplate, service.tomlChannelSettings.urlTemplate);
      expect(service.fetchedTemplate, isNot(original));
      await tapKey(tester, 'side-sheet-close');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'download preview cancellation does not fetch and confirmation uses tasks',
    (tester) async {
      await mount(tester);
      await tapKey(tester, 'steam-compatibility-download');
      expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
      expect(find.text(_CompatibilityKernel.info.clientSha), findsOneWidget);
      expect(service.fetches, 0);
      await tester.tap(find.text(texts.cancel));
      await tester.pumpAndSettle();
      expect(service.fetches, 0);
      expect(service.fetchContext, isNull);
      expect(tasks.tasks, hasLength(1));
      expect(tasks.tasks.single.status, TaskStatus.succeeded);
      expect(service.detections, 1);

      service.pendingFetch = Completer<List<TomlFetchResult>>();
      await tapKey(tester, 'steam-compatibility-download');
      await tester.tap(
        find.byKey(const ValueKey('steam-compatibility-confirm-download')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(service.fetches, 1);
      expect(service.fetchContext, isNotNull);
      expect(service.fetchedInfo, same(_CompatibilityKernel.info));
      expect(tasks.tasks, contains(same(service.fetchContext!.task)));
      expect(service.fetchContext!.task.status, TaskStatus.running);
      expect(tasks.runningCount, 1);
      service.pendingFetch!.complete(_CompatibilityKernel.results);
      await tester.pumpAndSettle();
      expect(service.fetchContext!.task.status, TaskStatus.succeeded);
      expect(tasks.runningCount, 0);
      expect(
        find.text(_CompatibilityKernel.results.single.relativePath),
        findsOneWidget,
      );
      expect(find.text(texts.kernelTomlReady), findsOneWidget);
      expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'local compatibility generation still opens its existing side sheet',
    (tester) async {
      await mount(tester);
      await tapKey(tester, 'steam-compatibility-local-build');
      expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
      expect(find.text('steamclient64.dll'), findsOneWidget);
      expect(find.text('SteamUI.dll'), findsOneWidget);
      expect(find.byTooltip(texts.localBuildStart), findsOneWidget);
      expect(service.detections, 1);
      expect(service.fetches, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
