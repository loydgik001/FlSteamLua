import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/cloud/cloud_page.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_storage_page.dart';
import 'package:fl_steam_lua/features/cloud/cloud_steam760_page.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:fl_steam_lua/features/cloud/cloud_workflows.dart';
import 'package:fl_steam_lua/features/library/process_observer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import 'support/native_inventory_worker.dart';
import '../helpers/prism_test_app.dart';

class _UiCloudService extends CloudService {
  _UiCloudService({
    required super.paths,
    required super.settings,
    required super.configDirectory,
    required super.capabilityProbe,
    required super.steam760Runner,
    required super.worker,
    this.pluginInstalled = true,
  }) : super(
         credentialCodec: CredentialCodec(
           protect: (b) => b,
           unprotect: (b) => b,
         ),
         processReader: () async => const [
           RunningProcess(pid: 123, executablePath: r'C:\Fixture\steam.exe'),
         ],
         client: MockClient(
           (_) async => http.Response.bytes(
             base64Decode(
               'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Wl2O6sAAAAASUVORK5CYII=',
             ),
             200,
             headers: {'content-type': 'image/png'},
           ),
         ),
       );

  final bool pluginInstalled;

  @override
  Future<CloudPluginStatus> inspectPlugin() async => CloudPluginStatus(
    installed: pluginInstalled,
    enabled: pluginInstalled,
    path: p.join(settings.steamPath, 'cloud_redirect.dll'),
    managedVersion: 'v2.6.10',
  );
}

Widget _app(Widget child) => TestApp(
  locale: const Locale('en'),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: appui.buildAppTheme(),
  home: flapp.StatusManager(child: child),
);

Future<void> _flush(WidgetTester tester, CloudService service) async {
  for (var i = 0; i < 200; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (i >= 12 && !service.loading) return;
  }
  fail('Cloud listing did not finish within the bounded IO pump');
}

void main() {
  late Directory temp;
  late SettingsStore settings;
  late CloudService service;
  var capabilities = const CloudPluginCapabilities();
  var probeCalls = 0;
  var failProbe = false;
  var failInventory = false;

  Future<void> create({
    bool grouped = false,
    int totalBytes = 1024,
    int availableBytes = 896,
    Map<String, dynamic>? deletionResult,
    List<Map<String, dynamic>>? requests,
    String Function()? signedInAccount,
    bool pluginInstalled = true,
  }) async {
    probeCalls = 0;
    failProbe = false;
    failInventory = false;
    temp = await Directory.systemTemp.createTemp('cloud760-ui-');
    final paths = AppPaths(p.join(temp.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', p.join(temp.path, 'Steam'));
    await settings.set('language', 'en');
    final library = File(p.join(settings.steamPath, 'cloud_redirect.dll'));
    await library.parent.create(recursive: true);
    if (pluginInstalled) await library.writeAsBytes([77, 90, 1, 2]);
    final config = File(p.join(temp.path, 'config', 'config.json'));
    await config.parent.create();
    await config.writeAsString(
      jsonEncode({
        'provider': 'folder',
        'sync_path': p.join(temp.path, 'saves'),
      }),
    );
    Cloud760Inventory inventory() => Cloud760Inventory(
      accountId: signedInAccount?.call() ?? '123',
      files: [
        const Cloud760File(
          name: 'st/440/slot.sav',
          size: 128,
          timestamp: 1,
          persisted: true,
        ),
        const Cloud760File(
          name: 'st/570/other.sav',
          size: 64,
          timestamp: 2,
          persisted: true,
        ),
        const Cloud760File(
          name: 'screenshots/image.jpg',
          size: 32,
          timestamp: 3,
          persisted: true,
        ),
        if (grouped) ...[
          const Cloud760File(
            name: 'st/440/second.sav',
            size: 256,
            timestamp: 4,
            persisted: true,
          ),
          const Cloud760File(
            name: 'st/4400/separate.sav',
            size: 16,
            timestamp: 5,
            persisted: true,
          ),
        ],
      ],
    );
    service = _UiCloudService(
      paths: paths,
      settings: settings,
      configDirectory: config.parent.path,
      pluginInstalled: pluginInstalled,
      capabilityProbe: (_) async {
        probeCalls++;
        if (failProbe) throw StateError('Fixture plugin probe failed');
        return capabilities;
      },
      worker: NativeInventoryWorker(() async => inventory()),
      steam760Runner: ({required steamPath, required request, context}) async {
        requests?.add(Map<String, dynamic>.from(request));
        if (request['operation'] == 'list' && failInventory) {
          throw StateError('Fixture inventory load failed');
        }
        final accountId = signedInAccount?.call() ?? '123';
        if (request['operation'] != 'list' &&
            request['operation'] != 'quota' &&
            request['account_id'] != int.parse(accountId)) {
          return {'app_id': 760, 'ok': false, 'error': 'account_mismatch'};
        }
        return {
          'app_id': 760,
          'ok': true,
          'inventory': 'steam_known_files',
          'account_id': accountId,
          if (request['operation'] == 'list')
            'files': [
              for (final file in inventory().files)
                {
                  'name': file.name,
                  'size': file.size,
                  'timestamp': file.timestamp,
                  'persisted': file.persisted,
                },
            ],
          if (request['operation'] == 'quota')
            'quota': {
              'total_bytes': totalBytes,
              'available_bytes': availableBytes,
              'account_enabled': true,
              'app_enabled': true,
            },
          if (request['operation'] == 'delete') ...?deletionResult,
        };
      },
    );
    await service.refresh(includeRemote: false);
  }

  Future<void> close(WidgetTester tester) async {
    var stopped = false;
    final shutdown = service.shutdown().whenComplete(() => stopped = true);
    for (var i = 0; i < 200 && !stopped; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(stopped, isTrue, reason: 'Cloud fixture shutdown must complete');
    await shutdown;
    service.dispose();
    settings.dispose();
    await tester.runAsync(() async {
      for (var attempt = 0; attempt < 10; attempt++) {
        try {
          await temp.delete(recursive: true);
          return;
        } on FileSystemException {
          if (attempt == 9) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      }
    });
  }

  for (final pluginState in ['absent', 'unsupported', 'probe failure']) {
    testWidgets('760 management works with $pluginState plugin', (
      tester,
    ) async {
      capabilities = const CloudPluginCapabilities();
      final requests = <Map<String, dynamic>>[];
      await tester.runAsync(
        () => create(
          pluginInstalled: pluginState != 'absent',
          requests: requests,
        ),
      );
      try {
        await tester.pumpWidget(_app(CloudPage(service: service)));
        await _flush(tester, service);
        expect(
          find.byKey(const ValueKey('cloud-steam760-entry')),
          findsOneWidget,
        );
        expect(service.availableProviders, isNot(contains('steam760')));
        failProbe = pluginState == 'probe failure';
        final callsBeforeOpening = probeCalls;
        await tester.tap(find.byKey(const ValueKey('cloud-steam760-entry')));
        await tester.pumpAndSettle();
        expect(find.byType(CloudSteam760Page), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('cloud760-refresh')));
        });
        await _flush(tester, service);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('cloud760-expand-440')),
          findsOneWidget,
        );
        expect(requests.map((request) => request['operation']), [
          'list',
          'quota',
        ]);
        expect(probeCalls, callsBeforeOpening);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await close(tester);
      }
    });
  }

  testWidgets(
    '760 load failures use the empty state and preserve loaded files',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.runAsync(() => create());
      failInventory = true;
      final texts = localizationsFor('en');
      try {
        await tester.pumpWidget(_app(CloudSteam760Page(service: service)));
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('cloud760-refresh')));
        });
        await _flush(tester, service);
        await tester.pumpAndSettle();
        final errorState = find.byKey(const ValueKey('cloud760-load-error'));
        expect(errorState, findsOneWidget);
        expect(
          find.descendant(
            of: errorState,
            matching: find.text(texts.operationFailedDetails),
          ),
          findsOneWidget,
        );
        expect(find.text(texts.operationFailedDetails), findsOneWidget);
        expect(find.byType(flapp.LogRecordCard), findsNothing);
        expect(
          find.textContaining('Fixture inventory load failed'),
          findsNothing,
        );
        await tester.tap(find.text(texts.details));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Fixture inventory load failed'),
          findsOneWidget,
        );
        await tester.tap(find.text(texts.confirm));
        await tester.pumpAndSettle();

        failInventory = false;
        await tester.runAsync(() async {
          await tester.tap(find.text(texts.retry));
        });
        await _flush(tester, service);
        await tester.pumpAndSettle();
        expect(errorState, findsNothing);
        await tester.tap(find.byKey(const ValueKey('cloud760-expand-440')));
        await tester.pumpAndSettle();
        final file = find.widgetWithText(ui.DecorationListItem, 'slot.sav');
        expect(file, findsOneWidget);

        failInventory = true;
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('cloud760-refresh')));
        });
        await _flush(tester, service);
        await tester.pumpAndSettle();
        expect(file, findsOneWidget);
        expect(errorState, findsNothing);
        expect(find.text(texts.operationFailedDetails), findsOneWidget);
        expect(find.byType(flapp.LogRecordCard), findsNothing);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await close(tester);
      }
    },
  );

  testWidgets(
    'removing the plugin preserves 760 details and further requests',
    (tester) async {
      capabilities = const CloudPluginCapabilities(steam760: true);
      final requests = <Map<String, dynamic>>[];
      await tester.runAsync(() => create(requests: requests));
      try {
        await tester.pumpWidget(_app(CloudPage(service: service)));
        await _flush(tester, service);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('cloud-steam760-entry')));
        });
        await _flush(tester, service);
        expect(find.byType(CloudSteam760Page), findsOneWidget);
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('cloud760-refresh')));
        });
        await _flush(tester, service);
        await tester.tap(find.byKey(const ValueKey('cloud760-expand-440')));
        await tester.pumpAndSettle();
        final file = find.widgetWithText(ui.DecorationListItem, 'slot.sav');
        expect(file, findsOneWidget);
        await tester.ensureVisible(file);
        await tester.tap(file);
        await tester.pumpAndSettle();
        expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
        capabilities = const CloudPluginCapabilities();
        await tester.runAsync(() async {
          await File(p.join(settings.steamPath, 'cloud_redirect.dll')).delete();
          await service.refreshPluginCapabilities(force: true);
        });
        await tester.pumpAndSettle();
        expect(find.byType(CloudSteam760Page), findsOneWidget);
        expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
        Navigator.of(tester.element(find.byType(flapp.SideSheetScaffold)))
            .pop();
        await tester.pumpAndSettle();
        final requestsBeforeRefresh = requests.length;
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('cloud760-refresh')));
        });
        await _flush(tester, service);
        await tester.pumpAndSettle();
        expect(requests.length, requestsBeforeRefresh + 2);
        expect(find.byType(CloudSteam760Page), findsOneWidget);
        expect(
          find.widgetWithText(ui.DecorationListItem, 'slot.sav'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await close(tester);
      }
    },
  );

  testWidgets('760 files are grouped by game with toolbar selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    capabilities = const CloudPluginCapabilities(steam760: true);
    await tester.runAsync(
      () => create(
        grouped: true,
        totalBytes: 20000000000,
        availableBytes: 17500000000,
      ),
    );
    try {
      await tester.pumpWidget(
        _app(
          CloudPage(
            service: service,
            games: const [
              GameEntry(appId: 440, name: 'Fixture Alpha'),
              GameEntry(appId: 570, name: 'Fixture Beta'),
            ],
          ),
        ),
      );
      await _flush(tester, service);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('cloud-steam760-entry')));
      });
      await _flush(tester, service);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('cloud760-refresh')));
      });
      await _flush(tester, service);
      await tester.pumpAndSettle();

      expect(find.text('Fixture Alpha'), findsOneWidget);
      expect(find.text('Fixture Beta'), findsOneWidget);
      expect(find.text('Other files'), findsOneWidget);
      expect(find.text('AppID 440 · 2 files · 384 B'), findsOneWidget);
      expect(find.text('AppID 4400 · 1 files · 16 B'), findsOneWidget);
      expect(find.text('slot.sav'), findsNothing);
      expect(find.text('second.sav'), findsNothing);
      final accountRow = find.byKey(const ValueKey('cloud760-account'));
      final accountId = find.byKey(const ValueKey('cloud760-account-id'));
      final refreshedAt = find.byKey(const ValueKey('cloud760-refreshed-at'));
      final lastChecked = find.byKey(const ValueKey('cloud760-last-checked'));
      expect(
        find.descendant(of: accountRow, matching: lastChecked),
        findsOneWidget,
      );
      expect(
        find.text(localizationsFor('en').cloudLastChecked),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(refreshedAt).dx,
        greaterThan(tester.getTopLeft(accountId).dx),
      );
      expect(
        tester.getTopRight(refreshedAt).dx,
        closeTo(tester.getTopRight(lastChecked).dx, 0.1),
      );
      expect(
        tester.getTopLeft(refreshedAt).dy,
        closeTo(tester.getTopLeft(accountId).dy, 0.1),
      );
      final quotaBar = find.byKey(const ValueKey('cloud760-quota-bar'));
      expect(
        tester
            .widget<ui.ProportionBar>(quotaBar)
            .segments
            .map((segment) => segment.value),
        [2500000000, 17500000000],
      );
      expect(find.text('2.33 GB used / 18.6 GB'), findsOneWidget);
      expect(find.text('12.5%'), findsOneWidget);
      final inventoryHint = find.text(
        localizationsFor('en').cloud760InventoryHint,
      );
      final firstGame = find
          .byKey(const ValueKey('cloud760-game-summary-440'))
          .last;
      expect(
        tester.getRect(inventoryHint).bottom,
        lessThanOrEqualTo(tester.getRect(firstGame).top),
      );
      tester.view.physicalSize = const Size(600, 1000);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(inventoryHint).bottom,
        lessThanOrEqualTo(tester.getRect(firstGame).top),
      );
      expect(
        tester.getTopRight(refreshedAt).dx,
        closeTo(tester.getTopRight(lastChecked).dx, 0.1),
      );
      expect(
        tester.getTopLeft(refreshedAt).dy,
        closeTo(tester.getTopLeft(accountId).dy, 0.1),
      );
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(1280, 1000);
      await tester.pumpAndSettle();
      final scaffold = tester.widget<flapp.AppScaffold>(
        find.byType(flapp.AppScaffold).last,
      );
      final selectAll = find.byKey(const ValueKey('cloud760-select-all'));
      expect(
        scaffold.actionGroups!
            .expand((group) => group)
            .any(
              (action) => action.key == const ValueKey('cloud760-select-all'),
            ),
        isTrue,
      );
      expect(
        find.descendant(of: find.byWidget(scaffold.body), matching: selectAll),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('cloud760-select-game-440')));
      await tester.pumpAndSettle();
      expect(find.text('2 selected / 5 visible files'), findsOneWidget);
      expect(
        tester
            .widget<ui.Checkbox>(
              find.byKey(const ValueKey('cloud760-select-game-4400')),
            )
            .value,
        isFalse,
      );
      await tester.tap(find.byKey(const ValueKey('cloud760-expand-440')));
      await tester.pumpAndSettle();
      expect(find.text('slot.sav'), findsOneWidget);
      expect(find.text('second.sav'), findsOneWidget);
      for (final path in ['st/440/slot.sav', 'st/440/second.sav']) {
        expect(
          tester
              .widget<ui.Checkbox>(
                find.byKey(ValueKey('cloud760-select-$path')),
              )
              .value,
          isTrue,
        );
      }

      await tester.tap(find.byKey(const ValueKey('cloud760-delete-selected')));
      await tester.pumpAndSettle();
      expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
      expect(find.text('st/440/second.sav\nst/440/slot.sav'), findsOneWidget);
      expect(find.textContaining('st/4400/separate.sav'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('slot.sav'));
      await tester.pumpAndSettle();
      expect(find.text('st/440/slot.sav'), findsOneWidget);
      Navigator.of(tester.element(find.byType(flapp.SideSheetScaffold))).pop();
      await tester.pumpAndSettle();

      scaffold.searchState!.onSearch('Fixture Beta');
      await tester.pumpAndSettle();
      expect(find.text('Fixture Alpha'), findsNothing);
      expect(find.text('Fixture Beta'), findsOneWidget);
      expect(find.text('2 selected / 1 visible files'), findsOneWidget);
      await tester.tap(selectAll);
      await tester.pumpAndSettle();
      expect(find.text('3 selected / 1 visible files'), findsOneWidget);
      expect(
        tester.widget<flapp.DashboardIconButton>(selectAll).selected,
        isTrue,
      );
      await tester.tap(selectAll);
      await tester.pumpAndSettle();
      expect(find.text('2 selected / 1 visible files'), findsOneWidget);
      scaffold.searchState!.onSearch('');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ui.Checkbox>(
              find.byKey(const ValueKey('cloud760-select-game-440')),
            )
            .value,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await close(tester);
    }
  });

  testWidgets(
    'confirmed cloud deletions update files and quota while failures stay selected',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      capabilities = const CloudPluginCapabilities();
      await tester.runAsync(
        () => create(
          pluginInstalled: false,
          availableBytes: 800,
          deletionResult: {
            'ok': false,
            'accepted': 1,
            'failed': 1,
            'results': [
              {'name': 'st/440/slot.sav', 'accepted': true},
              {'name': 'st/570/other.sav', 'accepted': false},
            ],
          },
        ),
      );
      try {
        await tester.pumpWidget(_app(CloudSteam760Page(service: service)));
        await tester.runAsync(() async {
          await tester.tap(find.byKey(const ValueKey('cloud760-refresh')));
        });
        await _flush(tester, service);
        await tester.pumpAndSettle();
        for (final appId in [440, 570]) {
          await tester.tap(find.byKey(ValueKey('cloud760-select-game-$appId')));
        }
        await tester.tap(find.byKey(const ValueKey('cloud760-expand-570')));
        await tester.pumpAndSettle();
        expect(find.text('2 selected / 3 visible files'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('cloud760-delete-selected')),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(const ValueKey('cloud-confirm-operation')),
          );
        });
        await _flush(tester, service);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('cloud760-game-440')), findsNothing);
        expect(find.text('other.sav'), findsOneWidget);
        expect(find.text('1 selected / 2 visible files'), findsOneWidget);
        expect(find.text('1 deleted · 1 failed'), findsOneWidget);
        expect(
          tester
              .widget<ui.Checkbox>(
                find.byKey(const ValueKey('cloud760-select-st/570/other.sav')),
              )
              .value,
          isTrue,
        );
        expect(
          tester
              .widget<ui.ProportionBar>(
                find.byKey(const ValueKey('cloud760-quota-bar')),
              )
              .segments
              .map((segment) => segment.value),
          [96, 928],
        );
        expect(find.text('9.4%'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await close(tester);
      }
    },
  );

  for (final operation in ['delete', 'clear-game', 'clear-all']) {
    testWidgets(
      '$operation stays bound to the displayed account if Steam switches during confirmation',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        capabilities = const CloudPluginCapabilities(steam760: true);
        var signedInAccount = '123';
        final requests = <Map<String, dynamic>>[];
        await tester.runAsync(
          () => create(
            requests: requests,
            signedInAccount: () => signedInAccount,
          ),
        );
        try {
          await tester.pumpWidget(_app(CloudSteam760Page(service: service)));
          await tester.runAsync(() async {
            await tester.tap(find.byKey(const ValueKey('cloud760-refresh')));
          });
          await _flush(tester, service);
          await tester.pumpAndSettle();

          if (operation == 'delete') {
            await tester.tap(
              find.byKey(const ValueKey('cloud760-select-game-440')),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const ValueKey('cloud760-delete-selected')),
            );
          } else {
            await tester.tap(find.byKey(const ValueKey('cloud760-actions')));
            await tester.pumpAndSettle();
            await tester.tap(
              find.text(
                operation == 'clear-game'
                    ? 'Clear one game'
                    : 'Clear all 760 files',
              ),
            );
            await tester.pumpAndSettle();
            if (operation == 'clear-game') {
              await tester.tap(
                find.descendant(
                  of: find.byType(flapp.SideSheetScaffold),
                  matching: find.text('AppID 440'),
                ),
              );
            }
          }
          await tester.pumpAndSettle();
          signedInAccount = '456';
          await tester.runAsync(() async {
            await tester.tap(
              find.byKey(const ValueKey('cloud-confirm-operation')),
            );
          });
          await _flush(tester, service);
          await tester.pumpAndSettle();

          final mutation = requests.singleWhere(
            (request) => request['operation'] == operation,
          );
          expect(mutation['account_id'], 123);
          expect(
            find.text(localizationsFor('en').operationFailedDetails),
            findsOneWidget,
          );
          expect(find.byType(flapp.LogRecordCard), findsNothing);
          expect(find.textContaining('account_mismatch'), findsNothing);
          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is ui.DecorationListItem &&
                  widget.key == const ValueKey('cloud760-game-summary-440'),
            ),
            findsOneWidget,
          );
          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is ui.DecorationListItem &&
                  widget.key == const ValueKey('cloud760-game-summary-570'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('cloud760-deletion-results')),
            findsNothing,
          );
          await tester.tap(find.text(localizationsFor('en').details));
          await tester.pumpAndSettle();
          expect(find.textContaining('account_mismatch'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await close(tester);
        }
      },
    );
  }

  testWidgets('760 storage browsing opens only the selected game files', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    capabilities = const CloudPluginCapabilities(steam760: true);
    late CloudStorageProfile profile;
    await tester.runAsync(() async {
      await create();
      profile = await service.saveStorage(
        name: '760 archive',
        kind: 'steam760',
        values: {},
      );
    });
    try {
      await tester.pumpWidget(_app(CloudPage(service: service)));
      await _flush(tester, service);
      await tester.tap(find.byKey(const ValueKey('cloud-configure')));
      await tester.pumpAndSettle();
      final storage = find.byKey(ValueKey(profile.id)).last;
      await tester.tap(
        find.descendant(of: storage, matching: find.byTooltip('Manage')),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Browse saves'));
      });
      await _flush(tester, service);
      final expectedRows = {(440, '123'), (570, '123')};
      bool rowsReady() {
        final actualRows = service.saves
            .where((save) => save.storageId == profile.id)
            .map((save) => (save.appId, save.accountId))
            .toSet();
        return actualRows.containsAll(expectedRows);
      }

      // The storage identity is read before the inventory's loading state starts,
      // and the route pops only after browseStorage finishes.
      for (
        var i = 0;
        i < 200 &&
            (service.loading ||
                find.byType(CloudStoragePage).evaluate().isNotEmpty ||
                !rowsReady());
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(service.browsingStorageId, profile.id);
      expect(service.activeStorageId, 'current');
      expect(service.lastError, isNull);
      expect(rowsReady(), isTrue);
      expect(find.byType(CloudStoragePage), findsNothing);
      final game440 = find.byWidgetPredicate(
        (widget) =>
            widget is ui.DecorationListItem &&
            widget.key == const ValueKey('cloud-game-440-123'),
      );
      final game570 = find.byWidgetPredicate(
        (widget) =>
            widget is ui.DecorationListItem &&
            widget.key == const ValueKey('cloud-game-570-123'),
      );
      expect(game440, findsOneWidget);
      expect(game570, findsOneWidget);
      expect(find.byType(ui.SegmentedControl<String>), findsNothing);
      await tester.tap(game440);
      await tester.pumpAndSettle();
      final native = find.byKey(const ValueKey('cloud-save-remote'));
      expect(native, findsOneWidget);
      expect(
        tester
            .widget<ui.ContextMenuRegion>(native)
            .menuItems!
            .map((item) => item.label),
        containsAll([
          'Back up selected save location',
          'Export',
          'Preview deletion',
        ]),
      );
      final labels = tester
          .widget<ui.ContextMenuRegion>(native)
          .menuItems!
          .map((item) => item.label);
      final l10n = AppLocalizations.of(tester.element(native));
      expect(labels, isNot(contains(l10n.diagnostics)));
      expect(labels, isNot(contains(l10n.cloudPull)));
      await tester.runAsync(() async {
        await tester.tap(
          find.descendant(of: native, matching: find.byType(ui.GlyphIcon)).last,
        );
      });
      await _flush(tester, service);
      for (
        var i = 0;
        i < 200 &&
            service.fileDetails.isEmpty &&
            service.locationErrors.isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(service.locationErrors, isEmpty);
      expect(find.byType(CloudFilesSheet), findsOneWidget);
      expect(find.byType(CloudSteam760Page), findsNothing);
      expect(find.text('slot.sav'), findsOneWidget);
      expect(find.text('other.sav'), findsNothing);
      expect(find.text('screenshots/image.jpg'), findsNothing);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await close(tester);
    }
  });
}
