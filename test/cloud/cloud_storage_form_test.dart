import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_storage_form.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

Future<void> _flush(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget _app(
  CloudService service, {
  String provider = 'gdrive',
  Map<String, dynamic> values = const {},
}) => TestApp(
  locale: const Locale('en'),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: appui.buildAppTheme(),
  home: TestPage(
    child: Builder(
      builder: (context) => ui.TonalButton(
        label: 'Open form',
        onPressed: () => ui.showFormSheet<void>(
          context: context,
          builder: (_) => CloudStorageForm(
            service: service,
            initialProvider: provider,
            initialName: 'Fixture',
            initialValues: values,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  late Directory temp;
  late AppPaths paths;
  late SettingsStore settings;
  late CloudService service;
  late Completer<bool> browser;
  late Completer<Uri> opened;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('cloud-storage-form-');
    paths = AppPaths(p.join(temp.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    browser = Completer<bool>();
    opened = Completer<Uri>();
    service = CloudService(
      paths: paths,
      settings: settings,
      configDirectory: p.join(temp.path, 'config'),
      credentialCodec: CredentialCodec(protect: (b) => b, unprotect: (b) => b),
      processReader: () async => [],
      openBrowser: (uri) {
        opened.complete(uri);
        return browser.future;
      },
      client: MockClient((_) async => throw StateError('Unexpected request')),
    );
  });

  tearDown(() async {
    await service.shutdown();
    service.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });

  testWidgets('new storage saves without connection-test controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _app(
        service,
        provider: 'folder',
        values: {'folder': p.join(temp.path, 'draft folder')},
      ),
    );
    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    expect(find.text('Test reading'), findsNothing);
    expect(find.text('Test writing and cleanup'), findsNothing);
    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pumpAndSettle();
    expect(find.byType(CloudStorageForm), findsNothing);
    expect(service.savedStorageProfiles.single.name, 'Fixture');
    expect(service.savedStorageProfiles.single.checkedAt, isNull);
    expect(service.activeStorageId, 'current');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final unavailable in ['steam760', 'steam']) {
    testWidgets(
      'unavailable $unavailable provider stays selected until the user switches',
      (tester) async {
        await tester.pumpWidget(_app(service, provider: unavailable));
        await tester.tap(find.text('Open form'));
        await tester.pumpAndSettle();
        final selector = find.byKey(const ValueKey('cloud-storage-provider'));
        final provider = tester.widget<flapp.FormRowSelect<String>>(selector);
        expect(provider.value, unavailable);
        expect(
          provider.options.map((option) => option.$1),
          contains(unavailable),
        );
        final texts = tester.element(selector).l10n;
        expect(
          provider.options.singleWhere((option) => option.$1 == unavailable).$2,
          contains(texts.cloudProviderUnavailable),
        );
        expect(find.text(texts.cloudSwitchProviderHint), findsOneWidget);
        expect(provider.enabled, isTrue);
        expect(
          tester.widget<flapp.FormPage>(find.byType(flapp.FormPage)).canSave,
          isFalse,
        );

        provider.onChanged!('folder');
        await tester.pumpAndSettle();
        expect(
          tester.widget<flapp.FormRowSelect<String>>(selector).value,
          'folder',
        );
        expect(
          tester.widget<flapp.FormPage>(find.byType(flapp.FormPage)).canSave,
          isTrue,
        );
        expect(find.text(texts.cloudSwitchProviderHint), findsNothing);
        expect(service.savedStorageProfiles, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('Cancel closes an authorizing storage form and frees its port', (
    tester,
  ) async {
    await tester.pumpWidget(_app(service));
    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    final authorization = await tester.runAsync(() async {
      await tester.tap(find.text('Authorize'));
      return opened.future;
    });
    await tester.pump();
    try {
      await tester.tap(find.text('Cancel'));
      await _flush(tester);
      expect(find.byType(CloudStorageForm), findsNothing);
      final redirect = Uri.parse(
        authorization!.queryParameters['redirect_uri']!,
      );
      await tester.runAsync(() async {
        final rebound = await HttpServer.bind(
          InternetAddress.loopbackIPv4,
          redirect.port,
        );
        await rebound.close(force: true);
      });
      expect(service.savedStorageProfiles, isEmpty);
    } finally {
      browser.complete(false);
      await _flush(tester);
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final closeByBack in [true, false]) {
    testWidgets(
      '${closeByBack ? 'back' : 'disposal'} cancels authorization without saving',
      (tester) async {
        await tester.pumpWidget(_app(service));
        await tester.tap(find.text('Open form'));
        await tester.pumpAndSettle();
        final authorization = await tester.runAsync(() async {
          await tester.tap(find.text('Authorize'));
          return opened.future;
        });
        await tester.pump();
        try {
          if (closeByBack) {
            await tester.binding.handlePopRoute();
          } else {
            await tester.pumpWidget(const SizedBox());
          }
          await _flush(tester);
          expect(find.byType(CloudStorageForm), findsNothing);
          await tester.pumpWidget(const SizedBox());
          final redirect = Uri.parse(
            authorization!.queryParameters['redirect_uri']!,
          );
          await tester.runAsync(() async {
            final rebound = await HttpServer.bind(
              InternetAddress.loopbackIPv4,
              redirect.port,
            );
            await rebound.close(force: true);
          });
          browser.complete(true);
          await _flush(tester);
          expect(service.savedStorageProfiles, isEmpty);
          expect(tester.takeException(), isNull);
        } finally {
          if (!browser.isCompleted) browser.complete(false);
          await _flush(tester);
          await tester.pumpWidget(const SizedBox());
        }
      },
    );
  }

  testWidgets(
    'cancelled login keeps an edited draft when discard is declined',
    (tester) async {
      await tester.pumpWidget(_app(service));
      await tester.tap(find.text('Open form'));
      await tester.pumpAndSettle();
      final buffer = find.byKey(const ValueKey('cloud-gdrive-upload-buffer'));
      tester.widget<Slider>(buffer).onChanged!(44);
      await tester.pump();
      final authorization = await tester.runAsync(() async {
        await tester.tap(find.text('Authorize'));
        return opened.future;
      });
      await tester.pump();
      try {
        await tester.tap(find.text('Cancel'));
        await _flush(tester);
        expect(find.byType(ui.AlertDialog), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(ui.AlertDialog),
            matching: find.text('Cancel'),
          ),
        );
        await _flush(tester);
        expect(find.byType(ui.AlertDialog), findsNothing);
        final form = tester.widget<flapp.FormPage>(find.byType(flapp.FormPage));
        expect(form.saving, isFalse);
        expect(form.error, isNull);
        expect(tester.widget<Slider>(buffer).value, 44);
        final redirect = Uri.parse(
          authorization!.queryParameters['redirect_uri']!,
        );
        await tester.runAsync(() async {
          final rebound = await HttpServer.bind(
            InternetAddress.loopbackIPv4,
            redirect.port,
          );
          await rebound.close(force: true);
        });
        expect(service.savedStorageProfiles, isEmpty);
      } finally {
        browser.complete(false);
        await _flush(tester);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets(
    'Google Drive buffer is provider scoped and saved with its profile',
    (tester) async {
      await tester.pumpWidget(
        _app(
          service,
          values: const {
            'refresh_token': 'refresh-fixture',
            'remote_account_id': 'google-fixture',
            'account_label': 'Fixture account',
            'upload_inflight_mb': 34,
          },
        ),
      );
      await tester.tap(find.text('Open form'));
      await tester.pumpAndSettle();
      final buffer = find.byKey(const ValueKey('cloud-gdrive-upload-buffer'));
      expect(tester.widget<Slider>(buffer).value, 34);
      tester.widget<Slider>(buffer).onChanged!(44);
      await tester.pump();
      final provider = find.byKey(const ValueKey('cloud-storage-provider'));
      tester.widget<flapp.FormRowSelect<String>>(provider).onChanged!(
        'onedrive',
      );
      await tester.pumpAndSettle();
      expect(buffer, findsNothing);
      tester.widget<flapp.FormRowSelect<String>>(provider).onChanged!('gdrive');
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(buffer).value, 44);
      await tester.runAsync(() async {
        tester.widget<flapp.FormPage>(find.byType(flapp.FormPage)).onSave();
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });
      await tester.pumpAndSettle();
      expect(find.byType(CloudStorageForm), findsNothing);
      final saved = await tester.runAsync(
        () => service.storageValues(service.savedStorageProfiles.single.id),
      );
      expect(saved!['upload_inflight_mb'], 44);
      expect(saved['refresh_token'], 'refresh-fixture');
      expect(saved['remote_account_id'], 'google-fixture');
      expect(
        await tester.runAsync(
          () => File(p.join(service.configDirectory, 'config.json')).exists(),
        ),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
