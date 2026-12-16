import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/steam_protocol/steam_account_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart' as ui;

import '../helpers/prism_test_app.dart';

void main() {
  late SettingsStore settings;
  late _AccountLibrary library;

  setUp(() {
    final paths = AppPaths('.temp/account-management/page-tests');
    settings = SettingsStore(paths);
    library = _AccountLibrary(paths: paths, settings: settings);
  });

  tearDown(() {
    library.dispose();
    settings.dispose();
  });

  Future<void> mount(WidgetTester tester, {double textScale = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1040, 760);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      TestApp(
        theme: ui.ThemeData(platform: TargetPlatform.windows),
        textScale: textScale,
        home: SteamAccountManagerPage(library: library),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Finder account(String steamId) =>
      find.byKey(ValueKey('steam-account-$steamId'));

  Future<void> openMenu(WidgetTester tester) async {
    final gesture = await tester.startGesture(
      tester.getCenter(account('76561197960265771')),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('search identities survive the grid and list switch', (
    tester,
  ) async {
    await mount(tester, textScale: 1.5);
    expect(library.refreshes, 1);
    expect(find.byType(SliverGrid), findsOneWidget);
    final search = find.byWidgetPredicate(
      (widget) => widget is ui.Tooltip && widget.message == 'Search',
    );
    await tester.tap(search);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    final field = find.byType(ui.TextField).hitTestable();
    expect(field, findsOneWidget);
    await tester.enterText(field, '  bOB  ');
    await tester.pump();
    expect(account('76561197960265771'), findsOneWidget);
    expect(account('76561197960265770'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('steam-account-view-toggle')).hitTestable(),
    );
    await tester.pump();
    expect(find.byType(SliverGrid), findsNothing);
    expect(find.byType(ui.DecorationListItem), findsOneWidget);
    expect(find.text('  bOB  ').hitTestable(), findsOneWidget);
    await tester.enterText(field, '43');
    await tester.pump();
    expect(account('76561197960265771'), findsOneWidget);
    await tester.enterText(field, '76561197960265770');
    await tester.pump();
    expect(account('76561197960265770'), findsOneWidget);
    expect(account('76561197960265771'), findsNothing);
    await tester.enterText(field, 'ALICE_LOGIN');
    await tester.pump();
    expect(account('76561197960265770'), findsOneWidget);
    await tester.enterText(field, 'missing account');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('No matching results'), findsOneWidget);

    await tester.enterText(field, '');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(
      find.byKey(const ValueKey('steam-account-view-toggle')).hitTestable(),
    );
    await tester.pump();
    tester.view.physicalSize = const Size(540, 760);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(account('76561197960265770'), findsOneWidget);
    expect(account('76561197960265771'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'account menus dispatch launch, clipboard and confirmed removal',
    (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await mount(tester);
      await openMenu(tester);
      for (final label in [
        'Launch Steam online',
        'Launch Steam offline',
        'Open userdata folder',
        'Copy SteamID64',
        'Copy SteamID3 (numeric)',
        'Remove account',
      ]) {
        expect(find.text(label).hitTestable(), findsOneWidget);
      }
      await tester.tap(find.text('Copy SteamID64'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(copied, '76561197960265771');
      await openMenu(tester);
      await tester.tap(find.text('Copy SteamID3 (numeric)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(copied, '43');

      await openMenu(tester);
      await tester.tap(find.text('Open userdata folder'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(library.opened, ['76561197960265771']);
      await tester.tap(account('76561197960265771'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(library.switches, isEmpty);
      await tester.tap(find.text('Confirm').hitTestable());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(library.switches, [(accountName: 'bob_login', offline: false)]);
      await openMenu(tester);
      await tester.tap(find.text('Launch Steam offline'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('Confirm').hitTestable());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(library.switches.last, (accountName: 'bob_login', offline: true));

      await openMenu(tester);
      await tester.tap(find.text('Remove account'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(library.removed, isEmpty);
      await tester.tap(find.text('Remove').hitTestable());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(library.removed, ['76561197960265771']);
      expect(account('76561197960265771'), findsNothing);
      expect(account('76561197960265770'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

class _AccountLibrary extends LibraryService {
  _AccountLibrary({required super.paths, required super.settings});

  var refreshes = 0;
  final switches = <({String accountName, bool offline})>[];
  final opened = <String>[];
  final removed = <String>[];
  final _accounts = [
    const SteamLocalAccount(
      steamId: '76561197960265770',
      accountName: 'alice_login',
      personaName: 'Alice',
      mostRecent: true,
    ),
    const SteamLocalAccount(
      steamId: '76561197960265771',
      accountName: 'bob_login',
      personaName: 'Bob',
    ),
  ];

  @override
  List<SteamLocalAccount> get accounts => _accounts;

  @override
  String? avatarPath(SteamLocalAccount account) => null;

  @override
  Future<void> refreshAccounts() async {
    refreshes++;
  }

  @override
  Future<void> switchAccount(String accountName, {bool offline = false}) async {
    switches.add((accountName: accountName, offline: offline));
  }

  @override
  Future<void> openAccountUserdata(SteamLocalAccount account) async {
    opened.add(account.steamId);
  }

  @override
  Future<void> removeAccount(SteamLocalAccount account) async {
    removed.add(account.steamId);
    _accounts.remove(account);
    notifyListeners();
  }
}
