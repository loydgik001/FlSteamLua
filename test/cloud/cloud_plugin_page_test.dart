import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/update_release_sheet.dart'
    as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/steam_process_actions.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/cloud/cloud_redirect_plugin_page.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

class _PluginUiService extends CloudService {
  _PluginUiService({
    required super.paths,
    required super.settings,
    required super.configDirectory,
    required super.client,
    required super.capabilityProbe,
  }) : super(
         credentialCodec: CredentialCodec(
           protect: (b) => b,
           unprotect: (b) => b,
         ),
         processReader: () async => [],
       );

  final achievementModeSaved = Completer<void>();
  final _ioZone = Zone.current;
  var achievementModeRequested = false;
  Completer<void>? pendingRefresh;
  Completer<void>? pendingMetadataWrite;
  var refreshCalls = 0;
  var metadataWrites = 0;
  var failMetadataWrite = false;

  @override
  Future<void> refresh({
    int? appId,
    TaskContext? context,
    bool includeRemote = true,
  }) => _ioZone.run(() async {
    refreshCalls++;
    await pendingRefresh?.future;
    await super.refresh(
      appId: appId,
      context: context,
      includeRemote: includeRemote,
    );
  });

  @override
  Future<void> setMetadataSync({
    required bool achievements,
    required bool playtime,
  }) {
    final operationZone = Zone.current;
    return _ioZone.run(() async {
      metadataWrites++;
      await pendingMetadataWrite?.future;
      if (failMetadataWrite) {
        throw const FileSystemException('Fixture cloud setting write failed');
      }
      await operationZone.run(
        () => super.setMetadataSync(
          achievements: achievements,
          playtime: playtime,
        ),
      );
    });
  }

  @override
  Future<void> setAchievementSyncMode(CloudAchievementSyncMode mode) {
    achievementModeRequested = true;
    final operationZone = Zone.current;
    return _ioZone.run(() async {
      try {
        await operationZone.run(() => super.setAchievementSyncMode(mode));
        achievementModeSaved.complete();
      } catch (error, stack) {
        achievementModeSaved.completeError(error, stack);
        rethrow;
      }
    });
  }

  @override
  Future<CloudPluginStatus> inspectPlugin() => _ioZone.run(super.inspectPlugin);
}

Future<void> _flush(WidgetTester tester, [int count = 15]) async {
  for (var i = 0; i < count; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Widget _app(Widget child) => TestApp(
  locale: const Locale('en'),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: appui.buildAppTheme(),
  builder: (_, child) =>
      flapp.StatusManager(topOffset: ui.pageToolbarHeight, child: child!),
  home: child,
);

void main() {
  late Directory temp;
  late SettingsStore settings;
  late _PluginUiService service;
  late File dll, metadata;
  final requests = <Uri>[];
  var giteeOffline = false;
  var latestTag = 'v2.6.11';
  var supports760 = false;
  const downloadedDll = [77, 90, 3, 4, 5];

  Future<void> create({bool community = false, bool steam760 = false}) async {
    supports760 = steam760;
    temp = await Directory.systemTemp.createTemp('cloud-plugin-ui-');
    final paths = AppPaths(p.join(temp.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', p.join(temp.path, 'Steam'));
    await settings.set('language', 'en');
    await settings.set(
      'cloudPluginRepository',
      community
          ? cloudPluginCommunityRepository
          : cloudPluginUpstreamRepository,
    );
    dll = File(p.join(settings.steamPath, 'cloud_redirect.dll'));
    await dll.parent.create(recursive: true);
    await dll.writeAsBytes([77, 90, 1, 2]);
    await File(p.join(settings.steamPath, 'steam.exe')).writeAsBytes([77, 90]);
    await File(p.join(settings.steamPath, 'opensteamtool.toml')).writeAsString(
      '[cloud]\nenabled = true\nlibrary = "cloud_redirect.dll"\n',
    );
    metadata = File(paths.file('data/cloud-redirect-plugin.json'));
    await metadata.writeAsString(
      jsonEncode({
        'repository': cloudPluginUpstreamRepository,
        'tag': 'v2.6.10',
        'sha256': sha256.convert(await dll.readAsBytes()).toString(),
        'path': dll.path,
        'installedAt': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    final config = File(p.join(temp.path, 'config', 'config.json'));
    await config.parent.create();
    await config.writeAsString(
      jsonEncode({
        'provider': steam760 ? 'steam760' : 'folder',
        'sync_path': p.join(temp.path, 'saves'),
      }),
    );
    requests.clear();
    service = _PluginUiService(
      paths: paths,
      settings: settings,
      configDirectory: config.parent.path,
      capabilityProbe: (_) async =>
          CloudPluginCapabilities(steam760: supports760),
      client: MockClient((request) async {
        requests.add(request.url);
        if (request.url.host == 'gitee.com' && giteeOffline) {
          return http.Response('offline', 503);
        }
        if (request.url.host == 'gitee.com' &&
            request.url.path.startsWith('/api/v5/')) {
          return http.Response(
            jsonEncode([
              {
                'tag_name': latestTag,
                'body': 'fixture release',
                'assets': [
                  for (final name in [
                    'cloud_redirect.dll',
                    'cloud_redirect.dll.sha256',
                  ])
                    {
                      'name': name,
                      'browser_download_url':
                          'https://gitee.com/LoyDgIk/CloudRedirect/releases/download/$latestTag/$name',
                    },
                ],
              },
            ]),
            200,
          );
        }
        if (request.url.path.endsWith('.sha256')) {
          return http.Response(
            '${sha256.convert(downloadedDll)}  cloud_redirect.dll\n',
            200,
          );
        }
        if (request.url.path.endsWith('.dll')) {
          return http.Response.bytes(downloadedDll, 200);
        }
        if (request.url.host == 'gitee.com') {
          return http.Response('''
<div class="releases-layout"><div class="release-tag-item" data-tag="$latestTag">
<textarea>fixture release</textarea><div class="releases-download-list">
<div class="item"><a href="/LoyDgIk/CloudRedirect/releases/download/$latestTag/cloud_redirect.dll">DLL</a></div>
<div class="item"><a href="/LoyDgIk/CloudRedirect/releases/download/$latestTag/cloud_redirect.dll.sha256">SHA</a></div>
</div></div></div>''', 200);
        }
        return http.Response(
          jsonEncode({
            'tag_name': latestTag,
            'assets': [
              for (final name in [
                'cloud_redirect.dll',
                'cloud_redirect.dll.sha256',
              ])
                {
                  'name': name,
                  'browser_download_url':
                      'https://github.com/huanyuejue/CloudRedirect/releases/download/$latestTag/$name',
                },
            ],
          }),
          200,
        );
      }),
    );
    await service.refresh(includeRemote: false);
  }

  Future<void> close() async {
    await service.shutdown();
    service.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  }

  for (final provider in ['steam', 'steam760']) {
    testWidgets(
      'unsupported provider $provider disables redirection until a usable provider is selected',
      (tester) async {
        final texts = localizationsFor('en');
        await tester.runAsync(() => create(steam760: provider == 'steam760'));
        try {
          await tester.runAsync(() async {
            await tester.pumpWidget(
              _app(CloudRedirectPluginPage(service: service)),
            );
          });
          await _flush(tester);
          final redirection = find.byKey(
            const ValueKey('cloud-plugin-redirection'),
          );
          final toggle = find.descendant(
            of: redirection,
            matching: find.byType(ui.Switch),
          );
          expect(tester.widget<ui.Switch>(toggle).onChanged, isNotNull);

          await tester.runAsync(() async {
            if (provider == 'steam760') {
              supports760 = false;
              await dll.writeAsBytes([77, 90, 1, 2, 3]);
            } else {
              final config = File(
                p.join(service.configDirectory, 'config.json'),
              );
              final values = jsonDecode(await config.readAsString()) as Map;
              values['provider'] = provider;
              await config.writeAsString(jsonEncode(values));
            }
            await service.refresh(includeRemote: false);
          });
          await _flush(tester);

          expect(service.provider, provider);
          expect(
            tester.widget<ui.DecorationListItem>(redirection).onPressed,
            isNull,
          );
          expect(tester.widget<ui.Switch>(toggle).onChanged, isNull);
          expect(tester.widget<ui.Switch>(toggle).value, isFalse);
          expect(find.text(texts.cloudProviderUnavailable), findsOneWidget);
          expect(find.text(texts.cloudSwitchProviderHint), findsOneWidget);

          await tester.runAsync(() => service.configureProvider('folder', {}));
          await _flush(tester);

          expect(service.provider, 'folder');
          expect(
            tester.widget<ui.DecorationListItem>(redirection).onPressed,
            isNotNull,
          );
          expect(tester.widget<ui.Switch>(toggle).onChanged, isNotNull);
          expect(find.text(texts.cloudProviderUnavailable), findsNothing);
          expect(find.text(texts.cloudSwitchProviderHint), findsNothing);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.runAsync(close);
        }
      },
    );
  }

  for (final withTasks in [false, true]) {
    testWidgets(
      'plugin mutation reuses one service refresh with task center=$withTasks',
      (tester) async {
        final tasks = withTasks ? TaskCenter() : null;
        final texts = localizationsFor('en');
        await tester.runAsync(create);
        final gate = Completer<void>();
        try {
          await tester.runAsync(() async {
            await tester.pumpWidget(
              _app(CloudRedirectPluginPage(service: service, tasks: tasks)),
            );
          });
          await _flush(tester);
          final sync = find.byWidgetPredicate(
            (widget) =>
                widget is flapp.FormRowSwitch &&
                widget.title == texts.cloudSyncAchievements,
          );
          final baselineRefreshes = service.refreshCalls;
          service.pendingMetadataWrite = gate;

          await tester.runAsync(() async {
            tester.widget<flapp.FormRowSwitch>(sync).onChanged!(true);
          });
          await tester.pump();

          expect(service.metadataWrites, 1);
          expect(gate.isCompleted, isFalse);
          expect(service.busy, isTrue);
          expect(service.status.syncAchievements, isFalse);
          expect(tester.widget<flapp.FormRowSwitch>(sync).value, isTrue);
          expect(tester.widget<flapp.FormRowSwitch>(sync).onChanged, isNotNull);
          expect(service.refreshCalls, baselineRefreshes);
          expect(find.text(texts.cloudConfigurationSavedRestart), findsNothing);

          gate.complete();
          await _flush(tester);

          expect(service.refreshCalls, baselineRefreshes + 1);
          expect(service.metadataWrites, 1);
          expect(service.status.syncAchievements, isTrue);
          expect(tester.widget<flapp.FormRowSwitch>(sync).value, isTrue);
          expect(tester.widget<flapp.FormRowSwitch>(sync).onChanged, isNotNull);
          expect(service.busy, isFalse);
          expect(find.textContaining('v2.6.10'), findsWidgets);
          expect(
            find.text(texts.cloudConfigurationSavedRestart),
            findsOneWidget,
          );
          if (tasks != null) {
            expect(tasks.tasks.single.status, TaskStatus.succeeded);
          }
          expect(tester.takeException(), isNull);
        } finally {
          if (!gate.isCompleted) gate.complete();
          await tester.pumpWidget(const SizedBox.shrink());
          tasks?.dispose();
          await tester.runAsync(close);
        }
      },
    );
  }

  testWidgets(
    'failed plugin mutation keeps confirmed state and does not refresh again',
    (tester) async {
      final texts = localizationsFor('en');
      await tester.runAsync(create);
      final gate = Completer<void>();
      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            _app(CloudRedirectPluginPage(service: service)),
          );
        });
        await _flush(tester);
        final sync = find.byWidgetPredicate(
          (widget) =>
              widget is flapp.FormRowSwitch &&
              widget.title == texts.cloudSyncAchievements,
        );
        final baselineRefreshes = service.refreshCalls;
        service.pendingMetadataWrite = gate;
        service.failMetadataWrite = true;

        await tester.runAsync(() async {
          tester.widget<flapp.FormRowSwitch>(sync).onChanged!(true);
        });
        await tester.pump();
        expect(service.busy, isTrue);
        expect(tester.widget<flapp.FormRowSwitch>(sync).value, isTrue);

        gate.complete();
        await _flush(tester);

        expect(service.refreshCalls, baselineRefreshes);
        expect(service.status.syncAchievements, isFalse);
        expect(tester.widget<flapp.FormRowSwitch>(sync).value, isFalse);
        expect(tester.widget<flapp.FormRowSwitch>(sync).onChanged, isNotNull);
        expect(service.busy, isFalse);
        expect(find.text(texts.cloudConfigurationSavedRestart), findsNothing);
        expect(find.text(texts.fileOperationFailedHint), findsOneWidget);
        await tester.tap(find.text(texts.details));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Fixture cloud setting write failed'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      } finally {
        if (!gate.isCompleted) gate.complete();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(close);
      }
    },
  );

  testWidgets('pending plugin mutation can finish after the page closes', (
    tester,
  ) async {
    final texts = localizationsFor('en');
    await tester.runAsync(create);
    final gate = Completer<void>();
    try {
      await tester.runAsync(() async {
        await tester.pumpWidget(
          _app(CloudRedirectPluginPage(service: service)),
        );
      });
      await _flush(tester);
      final sync = find.byWidgetPredicate(
        (widget) =>
            widget is flapp.FormRowSwitch &&
            widget.title == texts.cloudSyncAchievements,
      );
      final baselineRefreshes = service.refreshCalls;
      service.pendingMetadataWrite = gate;
      await tester.runAsync(() async {
        tester.widget<flapp.FormRowSwitch>(sync).onChanged!(true);
      });
      await tester.pump();
      expect(service.busy, isTrue);
      await tester.pumpWidget(_app(const SizedBox.shrink()));

      gate.complete();
      await _flush(tester);

      expect(service.refreshCalls, baselineRefreshes + 1);
      expect(service.status.syncAchievements, isTrue);
      expect(service.busy, isFalse);
      expect(find.text(texts.cloudConfigurationSavedRestart), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      if (!gate.isCompleted) gate.complete();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(close);
    }
  });

  testWidgets(
    'redirection row reserves its position while plugin settings load',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(create);
      final gate = Completer<void>();
      service.pendingRefresh = gate;
      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            _app(CloudRedirectPluginPage(service: service)),
          );
        });
        await tester.pump();
        final redirection = find.byKey(
          const ValueKey('cloud-plugin-redirection'),
        );
        final status = find.byKey(const ValueKey('cloud-plugin-status'));
        final parental = find.byKey(const ValueKey('cloud-parental-ignore'));
        expect(redirection, findsOneWidget);
        final initialRects = [
          tester.getRect(status),
          tester.getRect(redirection),
          tester.getRect(parental),
        ];
        expect(
          tester.widget<ui.DecorationListItem>(redirection).onPressed,
          isNull,
        );
        expect(
          find.descendant(
            of: redirection,
            matching: find.byType(ui.SkeletonPill),
          ),
          findsOneWidget,
        );
        expect(
          find.text(lookupAppLocalizations(const Locale('en')).notInstalled),
          findsNothing,
        );
        expect(
          find
              .descendant(of: redirection, matching: find.byType(ui.Switch))
              .hitTestable(),
          findsNothing,
        );

        await tester.runAsync(() async {
          gate.complete();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await _flush(tester);
        await tester.pumpAndSettle();

        expect([
          tester.getRect(status),
          tester.getRect(redirection),
          tester.getRect(parental),
        ], initialRects);
        expect(
          tester.widget<ui.DecorationListItem>(redirection).onPressed,
          isNotNull,
        );
        final toggle = tester.widget<ui.Switch>(
          find.descendant(of: redirection, matching: find.byType(ui.Switch)),
        );
        expect(toggle.value, isTrue);
        expect(toggle.onChanged, isNotNull);
        expect(
          find.descendant(
            of: redirection,
            matching: find.byType(ui.SkeletonPill),
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      } finally {
        if (!gate.isCompleted) gate.complete();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(close);
      }
    },
  );

  testWidgets(
    'plugin groups keep management accessible and info taps do not toggle redirection',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final texts = localizationsFor('en');
      final tasks = TaskCenter();
      await tester.runAsync(create);
      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            _app(CloudRedirectPluginPage(service: service, tasks: tasks)),
          );
        });
        await _flush(tester);
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<ui.ListHeader>(find.byType(ui.ListHeader))
              .map((header) => header.title),
          [
            texts.cloudPluginOverview,
            texts.pluginManagement,
            texts.installAndRuntime,
            texts.cloudMetadataSync,
            texts.cloudParentalSettings,
            texts.maintenance,
          ],
        );
        final redirection = find.byKey(
          const ValueKey('cloud-plugin-redirection'),
        );
        final toggle = find.descendant(
          of: redirection,
          matching: find.byType(ui.Switch),
        );
        expect(tester.widget<ui.Switch>(toggle).value, isTrue);
        await tester.tap(
          find.byKey(const ValueKey('cloud-plugin-redirection-info')),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.text(texts.cloudConfigurationRestartDescription),
          findsOneWidget,
        );
        expect(tester.widget<ui.Switch>(toggle).value, isTrue);
        expect(tasks.tasks, isEmpty);
        expect(find.byType(flapp.SideSheetScaffold), findsNothing);
        RawTooltip.dismissAllToolTips();
        await tester.pumpAndSettle();
        final syncInfo = find.byKey(const ValueKey('cloud-plugin-sync-info'));
        final syncMessage = tester.widget<ui.Tooltip>(syncInfo).message;
        await tester.tap(syncInfo);
        await tester.pump(const Duration(milliseconds: 250));
        final tooltipText = find.text(syncMessage);
        expect(tooltipText, findsOneWidget);
        final text = tester.widget<Text>(tooltipText);
        final line = TextPainter(
          text: TextSpan(text: 'One line', style: text.style),
          textDirection: TextDirection.ltr,
        )..layout();
        expect(tester.getSize(tooltipText).height, greaterThan(line.height));
        line.dispose();
        expect(tasks.tasks, isEmpty);
        expect(tester.widget<ui.Switch>(toggle).value, isTrue);
        RawTooltip.dismissAllToolTips();
        await tester.pumpAndSettle();
        final scaffold = tester.widget<flapp.AppScaffold>(
          find.byType(flapp.AppScaffold),
        );
        expect(
          scaffold.actionGroups!.map(
            (group) => group.map((action) => action.key).toList(),
          ),
          [
            [const ValueKey('cloud-plugin-check-update')],
            [
              const ValueKey('cloud-plugin-backups-shortcut'),
              const ValueKey('cloud-plugin-refresh'),
            ],
          ],
        );
        for (final key in [
          'cloud-plugin-check-update',
          'cloud-plugin-backups-shortcut',
          'cloud-plugin-refresh',
        ]) {
          final action = find.byKey(ValueKey(key));
          expect(action.hitTestable(), findsOneWidget);
          expect(
            tester.widget<flapp.DashboardIconButton>(action).onPressed,
            isNotNull,
          );
        }
        final releaseRequests = requests.length;
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('cloud-plugin-refresh')));
        });
        await _flush(tester);
        expect(requests, hasLength(releaseRequests));
        expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('cloud-plugin-backups-shortcut')),
          );
        });
        await _flush(tester);
        expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(flapp.SideSheetScaffold),
            matching: find.text(texts.cloudPluginBackups),
          ),
          findsOneWidget,
        );
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
        });
        await _flush(tester);
        for (final key in [
          'cloud-plugin-install-update',
          'cloud-plugin-backups',
          'cloud-plugin-reset-cache',
          'cloud-plugin-remove',
        ]) {
          final row = find.byKey(ValueKey(key));
          expect(row.hitTestable(), findsOneWidget);
          expect(
            tester.widget<ui.DecorationListItem>(row).onPressed,
            isNotNull,
          );
        }
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        tasks.dispose();
        await tester.runAsync(close);
      }
    },
  );

  testWidgets(
    'cache reset previews exact directories, cancels safely, then stops Steam and resets through task center',
    (tester) async {
      latestTag = 'v2.6.10';
      giteeOffline = false;
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tasks = TaskCenter();
      var steamRunning = true;
      var stopCalls = 0;
      late List<String> directories;
      late Map<String, List<int>> cacheBytes, retainedBytes;
      await tester.runAsync(() async {
        await create();
        directories = [
          for (final name in ['storage', 'blobs', 'saves'])
            p.join(settings.steamPath, 'cloud_redirect', name),
        ];
        cacheBytes = {};
        for (final directory in directories) {
          final file = File(p.join(directory, '123', '440', 'slot.sav'));
          await file.parent.create(recursive: true);
          await file.writeAsString('cached ${p.basename(directory)}');
          cacheBytes[file.path] = await file.readAsBytes();
        }
        final providerSave = File(p.join(temp.path, 'saves', 'slot.sav'));
        await providerSave.parent.create(recursive: true);
        await providerSave.writeAsString('provider repository save');
        final pluginConfig = File(
          p.join(settings.steamPath, 'cloud_redirect', 'config.json'),
        );
        await pluginConfig.writeAsString('{"fixture":"retained"}');
        retainedBytes = {
          for (final file in [
            dll,
            metadata,
            File(p.join(service.configDirectory, 'config.json')),
            providerSave,
            pluginConfig,
          ])
            file.path: await file.readAsBytes(),
        };
      });
      final steam = SteamProcessActions(
        isRunning: () async => steamRunning,
        start: () async {},
        stop: () async {
          expect(tasks.tasks, isEmpty);
          for (final directory in directories) {
            expect(await Directory(directory).exists(), isTrue);
          }
          stopCalls++;
          steamRunning = false;
        },
        restart: () async {},
      );
      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            _app(
              flapp.StatusManager(
                child: CloudRedirectPluginPage(
                  service: service,
                  tasks: tasks,
                  steamProcess: steam,
                ),
              ),
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);
        final row = find.byKey(const ValueKey('cloud-plugin-reset-cache'));
        expect(requests, hasLength(1));
        await tester.scrollUntilVisible(
          row,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(tester.widget(row), isA<ui.DecorationListItem>());
        final reset = find.descendant(
          of: row,
          matching: find.byType(ui.TonalButton),
        );
        expect(reset, findsOneWidget);

        await tester.runAsync(() async {
          await tester.tap(reset);
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);

        expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
        expect(find.byType(ui.AlertDialog), findsNothing);
        expect(
          tester
              .widgetList<SelectableText>(
                find.descendant(
                  of: find.byType(flapp.SideSheetScaffold),
                  matching: find.byType(SelectableText),
                ),
              )
              .map((widget) => widget.data),
          unorderedEquals(directories),
        );
        expect(
          find.text(localizationsFor('en').cloudStopAndContinue),
          findsOneWidget,
        );
        await tester.tap(find.text(localizationsFor('en').cancel));
        await _flush(tester);
        expect(find.byType(flapp.SideSheetScaffold), findsNothing);
        expect(stopCalls, 0);
        expect(steamRunning, isTrue);
        expect(tasks.tasks, isEmpty);
        await tester.runAsync(() async {
          for (final original in cacheBytes.entries) {
            expect(await File(original.key).readAsBytes(), original.value);
          }
        });

        await tester.runAsync(() async {
          await tester.tap(reset);
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);
        expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('cloud-confirm-operation')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);

        expect(stopCalls, 1);
        expect(steamRunning, isFalse);
        expect(tasks.tasks, hasLength(1));
        expect(
          tasks.tasks.single.title,
          localizationsFor('en').cloudCacheReset,
        );
        expect(tasks.tasks.single.status, TaskStatus.succeeded);
        expect(
          find.text(localizationsFor('en').cloudCacheResetComplete),
          findsOneWidget,
        );
        await tester.runAsync(() async {
          for (final directory in directories) {
            expect(await Directory(directory).exists(), isFalse);
          }
          for (final original in retainedBytes.entries) {
            expect(
              await File(original.key).readAsBytes(),
              original.value,
              reason: 'Reset must preserve ${original.key}',
            );
          }
        });
        expect(find.byType(flapp.SideSheetScaffold), findsNothing);
        expect(
          requests,
          hasLength(1),
          reason: 'Local cache reset does not query releases',
        );
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        tasks.dispose();
        await tester.runAsync(close);
      }
    },
  );

  testWidgets(
    'family switches are inline and preserve provider upload settings',
    (tester) async {
      latestTag = 'v2.6.10';
      giteeOffline = false;
      await tester.runAsync(() async {
        await create();
        final config = File(p.join(service.configDirectory, 'config.json'));
        final values = jsonDecode(await config.readAsString()) as Map;
        await config.writeAsString(
          jsonEncode({
            ...values,
            'upload_inflight_mb': 44,
            'max_upload_mb': 128,
            'parental_ignore_playtime': true,
            'parental_bypass_playtime': false,
            'token_paths': {'s3': 'retained.json'},
          }),
        );
      });
      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            _app(CloudRedirectPluginPage(service: service)),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);
        final ignore = find.byKey(const ValueKey('cloud-parental-ignore'));
        final bypass = find.byKey(const ValueKey('cloud-parental-bypass'));
        await tester.scrollUntilVisible(
          ignore,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Family settings'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('cloud-plugin-advanced')),
          findsNothing,
        );
        expect(find.byType(flapp.FormPage), findsNothing);
        expect(find.text('Google Drive upload buffer (MiB)'), findsNothing);
        expect(tester.widget<flapp.FormRowSwitch>(ignore).value, isTrue);
        expect(tester.widget<flapp.FormRowSwitch>(bypass).value, isFalse);
        expect(
          tester.getTopLeft(ignore).dy,
          lessThan(tester.getTopLeft(bypass).dy),
        );

        await Scrollable.ensureVisible(tester.element(ignore), alignment: .5);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(ignore);
          while (service.busy) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        });
        await _flush(tester);
        expect(tester.widget<flapp.FormRowSwitch>(ignore).value, isFalse);
        await Scrollable.ensureVisible(tester.element(bypass), alignment: .5);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(bypass);
          while (service.busy) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        });
        await _flush(tester);
        expect(tester.widget<flapp.FormRowSwitch>(bypass).value, isTrue);
        expect(tester.widget<flapp.FormRowSwitch>(ignore).value, isFalse);
        expect(find.byType(flapp.FormPage), findsNothing);
        await tester.runAsync(() async {
          final config = jsonDecode(
            await File(p.join(service.configDirectory, 'config.json'))
                .readAsString(),
          ) as Map;
          expect(config['provider'], 'folder');
          expect(config['sync_path'], p.join(temp.path, 'saves'));
          expect(config['upload_inflight_mb'], 44);
          expect(config['max_upload_mb'], 128);
          expect(config['token_paths'], {'s3': 'retained.json'});
          expect(config['parental_ignore_playtime'], isFalse);
          expect(config['parental_bypass_playtime'], isTrue);
          expect(config['auto_update_dll'], isFalse);
        });
        expect(
          requests,
          hasLength(1),
          reason: 'Family settings do not query releases',
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('cloud-plugin-check-update')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);
        expect(
          requests,
          hasLength(2),
          reason: 'Toolbar refresh explicitly checks releases',
        );
        expect(find.byType(appui.UpdateReleaseSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(close);
      }
    },
  );

  for (final steam760 in [false, true]) {
    testWidgets(
      'achievement format selector saves for ${steam760 ? '760' : 'folder'} and explains existing definitions',
      (tester) async {
        latestTag = 'v2.6.10';
        giteeOffline = false;
        await tester.runAsync(() => create(steam760: steam760));
        try {
          await tester.runAsync(() async {
            await tester.pumpWidget(
              _app(CloudRedirectPluginPage(service: service)),
            );
            await Future<void>.delayed(const Duration(milliseconds: 100));
          });
          await _flush(tester);
          await tester.scrollUntilVisible(
            find.text('Sync achievements and statistics'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Sync achievements and statistics'), findsOneWidget);
          expect(find.text('Sync playtime'), findsOneWidget);
          final selector = find.byKey(
            const ValueKey('cloud-achievement-sync-mode'),
          );
          await Scrollable.ensureVisible(
            tester.element(selector),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<flapp.FormRowSelect<CloudAchievementSyncMode>>(selector)
                .value,
            CloudAchievementSyncMode.json,
          );
          final syncInfo = find.byKey(const ValueKey('cloud-plugin-sync-info'));
          expect(
            tester.widget<ui.Tooltip>(syncInfo).message,
            allOf(
              contains('does not include complete achievement definitions'),
              contains('Both formats merge unlocked achievements'),
            ),
          );
          await tester.runAsync(
            () => tester.tap(
              find.descendant(of: selector, matching: find.byType(TextButton)),
            ),
          );
          await tester.pumpAndSettle();
          await tester.runAsync(
            () => tester.tap(find.text('Binary (stats.bin)').last),
          );
          for (
            var frame = 0;
            frame < 120 && !service.achievementModeRequested;
            frame++
          ) {
            await tester.pump(const Duration(milliseconds: 16));
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          }
          expect(service.achievementModeRequested, isTrue);
          await tester.runAsync(
            () => service.achievementModeSaved.future.timeout(
              const Duration(seconds: 10),
            ),
          );
          for (var frame = 0; frame < 200; frame++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(const Duration(milliseconds: 16));
            final control = tester
                .widget<flapp.FormRowSelect<CloudAchievementSyncMode>>(
                  selector,
                );
            if (control.enabled &&
                control.value == CloudAchievementSyncMode.binary) {
              break;
            }
          }
          expect(
            tester
                .widget<flapp.FormRowSelect<CloudAchievementSyncMode>>(selector)
                .enabled,
            isTrue,
          );
          await tester.pumpAndSettle();
          expect(
            service.status.achievementSyncMode,
            CloudAchievementSyncMode.binary,
          );
          expect(service.status.syncAchievements, isFalse);
          expect(service.status.syncPlaytime, isFalse);
          expect(
            tester
                .widget<flapp.FormRowSelect<CloudAchievementSyncMode>>(selector)
                .value,
            CloudAchievementSyncMode.binary,
          );
          expect(
            tester.widget<ui.Tooltip>(syncInfo).message,
            allOf(
              contains(
                'cannot supply definitions missing on the source computer',
              ),
              contains('Games not uploaded again remain unchanged'),
              contains("Downloads follow each game's recorded cloud format"),
            ),
          );
          await tester.runAsync(() async {
            final saved = jsonDecode(
              await File(p.join(service.configDirectory, 'config.json'))
                  .readAsString(),
            ) as Map;
            expect(saved['achievement_sync_mode'], 'binary');
            expect(saved['provider'], steam760 ? 'steam760' : 'folder');
            expect(saved['sync_path'], p.join(temp.path, 'saves'));
          });
          await tester.runAsync(
            () => service.setMetadataSync(achievements: true, playtime: true),
          );
          await tester.pump();
          expect(service.status.syncAchievements, true);
          expect(service.status.syncPlaytime, true);
          expect(
            service.status.achievementSyncMode,
            CloudAchievementSyncMode.binary,
          );
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.runAsync(close);
        }
      },
    );
  }

  testWidgets(
    'failed repository refresh clears the previous source release candidate',
    (tester) async {
      latestTag = 'v2.6.11';
      giteeOffline = false;
      await tester.runAsync(() => create());
      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            _app(CloudRedirectPluginPage(service: service)),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);
        expect(
          find.byKey(const ValueKey('cloud-redirect-update')),
          findsNothing,
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('cloud-plugin-repository')),
          );
        });
        await tester.pumpAndSettle();
        await tester.enterText(
          find
              .byKey(const ValueKey('cloud-plugin-repository-input'))
              .hitTestable(),
          cloudPluginCommunityRepository,
        );
        giteeOffline = true;
        await tester.runAsync(() async {
          await tester.tap(find.text('Save'));
        });
        await _flush(tester);
        expect(service.pluginRepository, cloudPluginCommunityRepository);
        expect(
          find.byKey(const ValueKey('cloud-redirect-update')),
          findsNothing,
        );
        expect(find.byType(flapp.LogRecordCard), findsNothing);
        expect(
          find.text(localizationsFor('en').operationFailedDetails),
          findsOneWidget,
        );
        await tester.tap(find.text(localizationsFor('en').details));
        await tester.pumpAndSettle();
        expect(find.textContaining('503'), findsOneWidget);
        expect(requests.where((uri) => uri.host == 'gitee.com'), isNotEmpty);
        expect(requests.where((uri) => uri.path.endsWith('.dll')), isEmpty);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(close);
      }
    },
  );

  for (final failure in ['initial load', 'save settings']) {
    testWidgets(
      '$failure uses feedback with error details and no inline card',
      (tester) async {
        latestTag = 'v2.6.10';
        giteeOffline = false;
        await tester.runAsync(create);
        final config = File(p.join(service.configDirectory, 'config.json'));
        final texts = localizationsFor('en');
        try {
          if (failure == 'initial load') {
            await tester.runAsync(
              () => config.writeAsString('{invalid fixture'),
            );
          }
          await tester.runAsync(() async {
            await tester.pumpWidget(
              _app(CloudRedirectPluginPage(service: service)),
            );
            await Future<void>.delayed(const Duration(milliseconds: 100));
          });
          await _flush(tester);
          if (failure == 'initial load') {
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('cloud-plugin-status')),
                matching: find.byType(ui.ActivityIndicator),
              ),
              findsNothing,
            );
          }
          if (failure == 'save settings') {
            await tester.runAsync(
              () => config.writeAsString('{invalid fixture'),
            );
            final row = find.byKey(const ValueKey('cloud-parental-ignore'));
            await tester.scrollUntilVisible(
              row,
              180,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            await tester.runAsync(() async {
              await tester.tap(row);
              await Future<void>.delayed(const Duration(milliseconds: 100));
            });
            await _flush(tester);
          }
          expect(find.byType(flapp.LogRecordCard), findsNothing);
          expect(find.text(texts.invalidInputHint), findsOneWidget);
          await tester.tap(find.text(texts.details));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.byType(ui.AlertDialog), findsOneWidget);
          expect(find.textContaining('FormatException'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.runAsync(close);
        }
      },
    );
  }

  testWidgets('manual release refresh failure uses feedback', (tester) async {
    latestTag = 'v2.6.10';
    giteeOffline = false;
    await tester.runAsync(() => create(community: true));
    try {
      await tester.runAsync(() async {
        await tester.pumpWidget(
          _app(CloudRedirectPluginPage(service: service)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await _flush(tester);
      giteeOffline = true;
      await tester.runAsync(() async {
        await tester.tap(
          find.byKey(const ValueKey('cloud-plugin-check-update')),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await _flush(tester);
      expect(find.byType(flapp.LogRecordCard), findsNothing);
      expect(
        find.text(localizationsFor('en').operationFailedDetails),
        findsOneWidget,
      );
      expect(find.text(localizationsFor('en').details), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(close);
    }
  });

  for (final isCurrent in [false, true]) {
    testWidgets(
      'manual plugin check opens release sheet and allows download when current=$isCurrent',
      (tester) async {
        latestTag = 'v2.6.10';
        giteeOffline = false;
        await tester.runAsync(create);
        late List<int> originalDll, originalMetadata;
        await tester.runAsync(() async {
          originalDll = await dll.readAsBytes();
          originalMetadata = await metadata.readAsBytes();
        });
        try {
          await tester.runAsync(() async {
            await tester.pumpWidget(
              _app(CloudRedirectPluginPage(service: service)),
            );
            await Future<void>.delayed(const Duration(milliseconds: 100));
          });
          await _flush(tester);
          expect(requests, hasLength(1));
          expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
          expect(
            find.byKey(const ValueKey('cloud-redirect-update')),
            findsNothing,
          );

          // A manual check must refresh the remote release, not reuse page cache.
          latestTag = isCurrent ? 'v2.6.10' : 'v2.6.11';
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(const ValueKey('cloud-plugin-check-update')),
            );
            await Future<void>.delayed(const Duration(milliseconds: 100));
          });
          await _flush(tester);
          expect(requests, hasLength(2));
          final sheet = tester.widget<appui.UpdateReleaseSheet>(
            find.byType(appui.UpdateReleaseSheet),
          );
          expect(sheet.version, latestTag);
          expect(sheet.currentVersion, 'v2.6.10');
          expect(sheet.isCurrent, isCurrent);
          expect(sheet.onDownload, isNotNull);
          expect(find.byType(ui.AlertDialog), findsNothing);
          expect(
            find.byKey(const ValueKey('cloud-redirect-update')),
            findsNothing,
          );
          if (isCurrent) {
            expect(
              find.text(localizationsFor('en').updateLatestInstalled),
              findsOneWidget,
            );
          }
          expect(
            requests.where(
              (uri) =>
                  uri.path.endsWith('.dll') || uri.path.endsWith('.sha256'),
            ),
            isEmpty,
          );
          await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
          await _flush(tester);
          expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
          await tester.runAsync(() async {
            expect(await dll.readAsBytes(), originalDll);
            expect(await metadata.readAsBytes(), originalMetadata);
          });
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.runAsync(close);
        }
      },
    );
  }

  testWidgets(
    'latest plugin downloads and reinstalls from the toolbar without reopening the release sheet',
    (tester) async {
      latestTag = 'v2.6.10';
      giteeOffline = false;
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tasks = TaskCenter();
      await tester.runAsync(create);
      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            _app(CloudRedirectPluginPage(service: service, tasks: tasks)),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('cloud-plugin-check-update')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);
        expect(
          find.text(localizationsFor('en').updateLatestInstalled),
          findsOneWidget,
        );
        expect(requests, hasLength(2));

        await tester.tap(find.byKey(const ValueKey('download-update-sheet')));
        await _flush(tester);
        expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
        expect(
          find.byKey(const ValueKey('cloud-confirm-operation')),
          findsOneWidget,
        );
        expect(tasks.tasks, isEmpty);
        expect(requests, hasLength(2));

        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('cloud-confirm-operation')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);
        await tester.runAsync(service.flush);
        await tester.pump();
        expect(tasks.tasks, hasLength(1));
        expect(
          tasks.tasks.single.title,
          localizationsFor('en').installOrUpdatePlugin,
        );
        expect(tasks.tasks.single.status, TaskStatus.succeeded);
        expect(
          requests.where((uri) => uri.path.endsWith('.sha256')),
          hasLength(1),
        );
        expect(
          requests.where((uri) => uri.path.endsWith('.dll')),
          hasLength(1),
        );
        expect(
          requests,
          hasLength(4),
          reason: 'Installation does not repeat the release check',
        );
        await tester.runAsync(() async {
          expect(await dll.readAsBytes(), downloadedDll);
          final installed = jsonDecode(await metadata.readAsString()) as Map;
          expect(installed['tag'], latestTag);
          expect(installed['sha256'], sha256.convert(downloadedDll).toString());
          expect(installed['repository'], cloudPluginUpstreamRepository);
        });
        expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
        expect(find.byType(flapp.SideSheetScaffold), findsNothing);
        expect(
          find.text(localizationsFor('en').cloudConfigurationSavedRestart),
          findsOneWidget,
        );
        expect(service.busy, isFalse);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        tasks.dispose();
        await tester.runAsync(close);
      }
    },
  );

  testWidgets('invalid repository uses feedback and keeps the form open', (
    tester,
  ) async {
    latestTag = 'v2.6.10';
    giteeOffline = false;
    await tester.runAsync(create);
    try {
      await tester.runAsync(() async {
        await tester.pumpWidget(
          _app(CloudRedirectPluginPage(service: service)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await _flush(tester);
      await tester.tap(find.byKey(const ValueKey('cloud-plugin-repository')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('cloud-plugin-repository-input')),
        'invalid',
      );
      await tester.tap(find.text(localizationsFor('en').save));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(flapp.FormPage), findsOneWidget);
      final feedback = find
          .text(localizationsFor('en').cloudPluginRepositoryHint)
          .evaluate()
          .where(
            (element) =>
                element.findAncestorWidgetOfExactType<flapp.FormPage>() == null,
          );
      expect(feedback, hasLength(1));
      expect(service.pluginRepository, cloudPluginUpstreamRepository);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(close);
    }
  });

  testWidgets(
    'same-tag different-source replacement opens release sheet; cancel preserves DLL and provenance',
    (tester) async {
      latestTag = 'v2.6.10';
      giteeOffline = false;
      await tester.runAsync(() => create(community: true));
      late List<int> originalDll, originalMetadata;
      await tester.runAsync(() async {
        originalDll = await dll.readAsBytes();
        originalMetadata = await metadata.readAsBytes();
      });
      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            _app(CloudRedirectPluginPage(service: service)),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);
        expect(
          find.byKey(const ValueKey('cloud-redirect-update')),
          findsNothing,
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('cloud-plugin-check-update')),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await _flush(tester);
        expect(find.byType(ui.AlertDialog), findsNothing);
        expect(find.byType(appui.UpdateReleaseSheet), findsOneWidget);
        final sheet = tester.widget<appui.UpdateReleaseSheet>(
          find.byType(appui.UpdateReleaseSheet),
        );
        expect(sheet.isCurrent, isFalse);
        expect(
          sheet.releaseUrl.toString(),
          startsWith(cloudPluginCommunityRepository),
        );
        expect(find.textContaining('v2.6.10'), findsWidgets);
        await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
        await tester.pumpAndSettle();
        expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
        await tester.runAsync(() async {
          expect(await dll.readAsBytes(), originalDll);
          expect(await metadata.readAsBytes(), originalMetadata);
        });
        expect(
          requests.where(
            (uri) => uri.path.endsWith('.dll') || uri.path.endsWith('.sha256'),
          ),
          isEmpty,
        );
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(close);
      }
    },
  );
}
