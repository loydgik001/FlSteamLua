import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/update_release_sheet.dart'
    as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/cloud/cloud_redirect_plugin_page.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_steam760_page.dart';
import 'package:fl_steam_lua/features/cloud/cloud_storage_form.dart';
import 'package:fl_steam_lua/features/cloud/cloud_storage_page.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:fl_steam_lua/features/library/process_observer.dart';

import 'support/native_inventory_worker.dart';
import '../helpers/prism_test_app.dart';

void main() {
  late Directory directory;
  late SettingsStore settings;
  late CloudService service;
  var supported = true;
  Future<void> setup(WidgetTester tester) async {
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp(
        'cloud-ui-regressions-',
      );
      final paths = AppPaths(p.join(directory.path, 'app'));
      await paths.initialize();
      settings = SettingsStore(paths);
      await settings.set('language', 'en');
      await settings.set(
        'cloudPluginRepository',
        cloudPluginUpstreamRepository,
      );
      await settings.set('steamPath', p.join(directory.path, 'steam'));
      final dll = File(p.join(settings.steamPath, 'cloud_redirect.dll'));
      await dll.parent.create(recursive: true);
      await dll.writeAsBytes([77, 90]);
      await File(p.join(settings.steamPath, 'steam.exe'))
          .writeAsBytes([77, 90]);
      supported = true;
      service = CloudService(
        paths: paths,
        settings: settings,
        configDirectory: p.join(directory.path, 'config'),
        credentialCodec: CredentialCodec(
          protect: (value) => value,
          unprotect: (value) => value,
        ),
        processReader: () async => [
          RunningProcess(
            pid: 1,
            executablePath: p.join(settings.steamPath, 'steam.exe'),
          ),
        ],
        capabilityProbe: (_) async =>
            CloudPluginCapabilities(steam760: supported),
        worker: NativeInventoryWorker(
          () async => const Cloud760Inventory(
            accountId: '123',
            files: [
              Cloud760File(
                name: 'st/440/save.dat',
                size: 1,
                timestamp: 100,
                persisted: true,
              ),
            ],
          ),
        ),
        steam760Runner:
            ({required steamPath, required request, context}) async => {
              'ok': true,
              'app_id': 760,
              'inventory': 'steam_known_files',
              'account_id': '123',
              if (request['operation'] == 'list')
                'files': [
                  {
                    'name': 'st/440/save.dat',
                    'size': 1,
                    'timestamp': 100,
                    'persisted': true,
                  },
                ],
              if (request['operation'] == 'quota')
                'quota': {'total_bytes': 100, 'available_bytes': 90},
            },
        client: MockClient((request) async {
          if (request.url.host == 'api.github.com') {
            return http.Response(
              jsonEncode({
                'tag_name': 'v2.6.10',
                'assets': [
                  {
                    'name': 'cloud_redirect.dll',
                    'browser_download_url': 'https://github.com/huanyuejue/CloudRedirect/releases/download/v2.6.10/cloud_redirect.dll',
                  },
                  {
                    'name': 'cloud_redirect.dll.sha256',
                    'browser_download_url': 'https://github.com/huanyuejue/CloudRedirect/releases/download/v2.6.10/cloud_redirect.dll.sha256',
                  },
                ],
              }),
              200,
            );
          }
          return http.Response('offline', 503);
        }),
      );
      await service.setSyncPath(p.join(directory.path, 'saves'));
    });
  }

  Future<void> cleanup(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    var closed = false;
    service.shutdown().then((_) => closed = true);
    // Service work started by widgets completes in the fake async zone.
    // Advance it while native file watchers finish on the real clock.
    for (var i = 0; i < 200 && !closed; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(closed, isTrue, reason: 'Cloud service shutdown must finish');
    await tester.runAsync(() async {
      service.dispose();
      settings.dispose();
      await directory.delete(recursive: true);
    });
  }

  Widget app(Widget home) => TestApp(
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: home,
  );
  Future<void> settleIO(WidgetTester tester) async {
    // Let real filesystem/process futures run between fake-clock frames;
    // pumpAndSettle alone only advances the animated loading indicator.
    for (var i = 0; i < 200; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (i >= 10 && !tester.binding.hasScheduledFrame) return;
    }
    fail('UI operation did not finish within the bounded IO pump');
  }

  testWidgets('plugin capability changes retain 760 details and its page', (
    tester,
  ) async {
    await setup(tester);
    try {
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => TestPage(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  FadePageRoute<void>(
                    builder: (_) => CloudSteam760Page(service: service),
                  ),
                ),
                child: const Text('Open fixture'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open fixture'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cloud760-refresh')));
      await settleIO(tester);
      expect(
        find.byKey(const ValueKey('cloud760-file-st/440/save.dat')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('cloud760-expand-440')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('cloud760-file-st/440/save.dat')),
        findsWidgets,
      );
      await tester.tap(
        find.byKey(const ValueKey('cloud760-file-st/440/save.dat')).last,
      );
      await tester.pumpAndSettle();
      expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
      supported = false;
      await tester.runAsync(
        () => service.refreshPluginCapabilities(force: true),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CloudSteam760Page), findsOneWidget);
      expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
      expect(find.text('st/440/save.dat'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await cleanup(tester);
    }
  });

  testWidgets(
    'unavailable 760 storage stays visible and editable in the list and order sheet',
    (tester) async {
      await setup(tester);
      try {
        await tester.runAsync(() async {
          await service.saveStorage(
            name: 'A folder',
            kind: 'folder',
            values: {'folder': p.join(directory.path, 'a')},
          );
          await service.saveStorage(
            name: '760 unavailable fixture',
            kind: 'steam760',
            values: {},
          );
          await service.saveStorage(
            name: 'B folder',
            kind: 'folder',
            values: {'folder': p.join(directory.path, 'b')},
          );
          supported = false;
          await service.refreshPluginCapabilities(force: true);
        });
        final ids = service.savedStorageProfiles
            .map((profile) => profile.id)
            .toList();
        await tester.pumpWidget(app(CloudStoragePage(service: service)));
        await tester.pumpAndSettle();
        expect(find.text('760 unavailable fixture'), findsOneWidget);
        final unavailable = service.savedStorageProfiles.singleWhere(
          (profile) => profile.provider == 'steam760',
        );
        final row = find.byWidgetPredicate(
          (widget) =>
              widget is ContextMenuRegion &&
              widget.key == ValueKey(unavailable.id),
        );
        expect(
          tester
              .widget<DecorationListItem>(
                find
                    .descendant(
                      of: row,
                      matching: find.byType(DecorationListItem),
                    )
                    .first,
              )
              .onPressed,
          isNull,
        );
        final menu = tester.widget<ContextMenuRegion>(row).menuItems!;
        final texts = tester.element(row).l10n;
        expect(
          find.descendant(
            of: row,
            matching: find.widgetWithText(
              MetaChip,
              texts.cloudProviderUnavailable,
            ),
          ),
          findsOneWidget,
        );
        for (final action in [
          texts.cloudBrowse,
          texts.cloudTestRead,
          texts.cloudTestWrite,
        ]) {
          expect(
            menu.singleWhere((item) => item.label == action).onPressed,
            isNull,
          );
        }
        expect(
          menu.singleWhere((item) => item.label == texts.edit).onPressed,
          isNotNull,
        );
        await tester.tap(find.byTooltip('Storage order'));
        await tester.pumpAndSettle();
        expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(flapp.SideSheetScaffold),
            matching: find.text('760 unavailable fixture'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byTooltip('Save'));
        await settleIO(tester);
        expect(service.savedStorageProfiles.map((profile) => profile.id), ids);
        menu.singleWhere((item) => item.label == texts.edit).onPressed!();
        await settleIO(tester);
        expect(find.byType(CloudStorageForm), findsOneWidget);
        expect(
          tester
              .widget<flapp.FormRowSelect<String>>(
                find.byKey(const ValueKey('cloud-storage-provider')),
              )
              .value,
          'steam760',
        );
        expect(tester.takeException(), isNull);
      } finally {
        await cleanup(tester);
      }
    },
  );

  testWidgets(
    'failed source switch clears the former release candidate in the plugin page',
    (tester) async {
      await setup(tester);
      try {
        await tester.pumpWidget(app(CloudRedirectPluginPage(service: service)));
        await settleIO(tester);
        expect(service.latestPluginRelease?.tag, 'v2.6.10');
        await tester.tap(
          find.byKey(const ValueKey('cloud-plugin-check-update')),
        );
        await settleIO(tester);
        expect(find.byType(appui.UpdateReleaseSheet), findsOneWidget);
        expect(
          tester
              .widget<appui.UpdateReleaseSheet>(
                find.byType(appui.UpdateReleaseSheet),
              )
              .version,
          'v2.6.10',
        );
        expect(
          tester
              .widget<flapp.SideSheetHeaderButton>(
                find.byKey(const ValueKey('download-update-sheet')),
              )
              .onPressed,
          isNotNull,
        );
        Navigator.of(tester.element(find.byType(appui.UpdateReleaseSheet)))
            .pop();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('cloud-plugin-repository')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const ValueKey(
              'cloud-plugin-source-https://gitee.com/LoyDgIk/CloudRedirect',
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save').last);
        await settleIO(tester);
        expect(service.pluginRepository, cloudPluginCommunityRepository);
        expect(service.latestPluginRelease, isNull);
        expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
        await tester.tap(
          find.byKey(const ValueKey('cloud-plugin-check-update')),
        );
        await settleIO(tester);
        expect(service.latestPluginRelease, isNull);
        expect(find.byType(appui.UpdateReleaseSheet), findsNothing);
        expect(
          find.byKey(const ValueKey('download-update-sheet')),
          findsNothing,
        );
        expect(find.textContaining('v2.6.10'), findsNothing);
      } finally {
        await cleanup(tester);
      }
    },
  );
}
