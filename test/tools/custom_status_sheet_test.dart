import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/steam_protocol/steam_protocol_service.dart';
import 'package:fl_steam_lua/features/tools/custom_status_sheet.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _StatusService extends SteamProtocolService {
  _StatusService(SettingsStore settings)
    : super(paths: settings.paths, settings: settings);
  bool connected = false;
  bool canConnect = true;
  bool blocked = false;
  SteamCustomStatus? active;
  int connects = 0, sends = 0, stops = 0;
  String? errorCode;
  void setBlocked(bool value) {
    blocked = value;
    notifyListeners();
  }

  @override
  bool get isLoggedOn => connected;
  @override
  bool get isPlayingBlocked => blocked;
  @override
  String? get currentAccountName => connected ? 'actual-fixture-account' : null;
  @override
  SteamCustomStatus? get customStatus => active;
  @override
  Future<bool> prepareCustomStatus() async {
    connects++;
    connected = canConnect;
    notifyListeners();
    return connected;
  }

  @override
  Future<void> setCustomStatus({
    required int appId,
    required String text,
  }) async {
    if (errorCode case final code?) throw SteamCustomStatusException(code);
    sends++;
    active = SteamCustomStatus(appId: appId, text: text);
    notifyListeners();
  }

  @override
  Future<void> stopCustomStatus() async {
    stops++;
    active = null;
    notifyListeners();
  }
}

void main() {
  late Directory directory;
  late SettingsStore settings;
  late _StatusService service;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('custom-status-ui-');
    settings = SettingsStore(AppPaths(directory.path));
    service = _StatusService(settings);
  });
  tearDown(() async {
    service.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });
  Future<void> mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1100, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late BuildContext host;
    await tester.pumpWidget(
      TestApp(
        theme: appui.buildAppTheme(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        builder: (_, child) => flapp.StatusManager(child: child!),
        home: Builder(
          builder: (context) {
            host = context;
            return const TestPage(child: SizedBox.expand());
          },
        ),
      ),
    );
    showCustomStatusSheet(host, service: service, settings: settings);
    await tester.pumpAndSettle();
  }

  Finder field(String key) => find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(TextField),
  );

  testWidgets(
    'draft does not connect or broadcast and start uses the shown account',
    (tester) async {
      await mount(tester);
      expect(service.connects, 0);
      expect(service.sends, 0);
      expect(
        tester.widget<flapp.FormPage>(find.byType(flapp.FormPage)).canSave,
        isFalse,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('custom-status-text')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(field('custom-status-text'), 'Fixture game text');
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Save draft'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(settings.get<String>('customStatusText', ''), 'Fixture game text');
      expect(service.connects, 0);
      expect(service.sends, 0);
      await tester.tap(find.byKey(const ValueKey('custom-status-connect')));
      await tester.pumpAndSettle();
      expect(find.text('actual-fixture-account'), findsOneWidget);
      expect(service.connects, 1);
      expect(service.sends, 0);
      await tester.tap(find.text('Go online and show status'));
      await tester.pumpAndSettle();
      expect(service.active!.appId, 0);
      expect(service.active!.text, 'Fixture game text');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(service.stops, 0);
      expect(service.active, isNotNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'owned AppID updates and stop are explicit and blocked errors retain active status',
    (tester) async {
      service.connected = true;
      service.active = const SteamCustomStatus(appId: 0, text: 'Before');
      await mount(tester);
      tester
          .widget<flapp.FormRowSelect<bool>>(
            find.byKey(const ValueKey('custom-status-mode')),
          )
          .onChanged!(true);
      await tester.pumpAndSettle();
      await tester.enterText(field('custom-status-app-id'), '550');
      await tester.enterText(field('custom-status-text'), 'Fixture owned game');
      await tester.tap(find.text('Update status'));
      await tester.pumpAndSettle();
      expect(service.active!.appId, 550);
      expect(service.sends, 1);
      service.errorCode = 'playingElsewhere';
      await tester.tap(find.text('Update status'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          lookupAppLocalizations(const Locale('en'))
              .customStatusPlayingElsewhere,
        ),
        findsOneWidget,
      );
      expect(service.active!.appId, 550);
      service.setBlocked(true);
      await tester.pumpAndSettle();
      expect(
        tester.widget<flapp.FormPage>(find.byType(flapp.FormPage)).canSave,
        isFalse,
      );
      await tester.tap(find.byTooltip('Stop status'));
      await tester.pumpAndSettle();
      expect(service.stops, 1);
      expect(service.active, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
