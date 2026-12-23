import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/app/library_page.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/collection_groups.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/library/game_card.dart';
import 'package:fl_steam_lua/features/library/kv1.dart';
import 'package:fl_steam_lua/features/library/library_preferences.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/library/lua_editor_page.dart';
import 'package:fl_steam_lua/features/network/network_cover_image.dart';
import 'package:fl_steam_lua/features/patching/cw_authorization.dart';
import 'package:fl_steam_lua/features/patching/ticket_authorization.dart';
import 'package:fl_steam_lua/features/patching/ticket_page.dart';
import 'package:fl_steam_lua/app/presentation/group_tabs.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

class _FakeLuaLibrary extends LibraryService {
  _FakeLuaLibrary(AppPaths paths, SettingsStore settings)
    : super(paths: paths, settings: settings);

  @override
  Future<String> readLua(int appId) async => 'addappid(550)\n';

  @override
  Future<LuaValidationResult> saveLua(int appId, String content) async =>
      const LuaValidationResult(LuaValidationStatus.notNeeded);
}

class _MenuLibrary extends LibraryService {
  _MenuLibrary(AppPaths paths)
    : super(paths: paths, settings: SettingsStore(paths));

  final opened = <(String, int)>[];
  final toggles = <(int, bool)>[];
  Completer<void>? toggleGate;
  Completer<void>? deleteGate;
  final deleteStarted = Completer<void>();
  final deletions = <List<int>>[];
  bool failToggle = false;

  List<GameEntry> entries = const [
    GameEntry(appId: 10, name: 'First Lua game', luaPath: 'fixture/10.lua'),
    GameEntry(
      appId: 20,
      name: 'Second Lua game',
      luaPath: 'fixture/20.lua',
      isInstalled: true,
    ),
  ];

  @override
  List<GameEntry> get games => entries;

  @override
  Future<void> persistLuaEnabled(int appId, bool enabled) async {
    toggles.add((appId, enabled));
    await toggleGate?.future;
    if (failToggle) throw const FileSystemException('Lua move failed');
    entries = [
      for (final game in entries)
        game.appId == appId ? game.copyWith(luaEnabled: enabled) : game,
    ];
    notifyListeners();
  }

  @override
  Future<ImportResult> deleteLuaFiles(
    Iterable<int> appIds, {
    TaskContext? context,
  }) => withLuaResources(appIds, () async {
    final ids = appIds.toList();
    deletions.add(ids);
    if (!deleteStarted.isCompleted) deleteStarted.complete();
    await deleteGate?.future;
    final removed = entries.where((game) => ids.contains(game.appId)).toList();
    entries = entries.where((game) => !ids.contains(game.appId)).toList();
    notifyListeners();
    return ImportResult(
      written: removed.map((game) => game.luaPath!).toList(),
      skipped: const [],
      errors: const {},
    );
  });

  @override
  Future<void> openSteamDb(int appId) async => opened.add(('steamdb', appId));

  @override
  Future<void> openTicketRegistry(int appId) async =>
      opened.add(('ticket-registry', appId));

  @override
  Future<void> openStore(int appId) async => opened.add(('steam-store', appId));
}

class _MenuServices extends AppServices {
  _MenuServices(super.paths) {
    _fixtureLibrary = _MenuLibrary(paths);
  }

  _MenuLibrary? _fixtureLibrary;
  _MenuLibrary get fixtureLibrary => _fixtureLibrary!;

  @override
  LibraryService get library => _fixtureLibrary ?? super.library;

  @override
  void dispose() {
    super.library.dispose();
    super.dispose();
    fixtureLibrary.settings.dispose();
  }
}

class _FeedbackObserver extends flapp.StatusManager {
  const _FeedbackObserver({required super.child, required this.onMessage});

  final ValueChanged<String> onMessage;

  @override
  flapp.StatusManagerState createState() => _FeedbackObserverState();
}

class _FeedbackObserverState extends flapp.StatusManagerState {
  @override
  void message(
    String text, {
    flapp.MessageLevel level = flapp.MessageLevel.info,
    flapp.MessageActionState? actionState,
  }) {
    super.message(text, level: level, actionState: actionState);
    (widget as _FeedbackObserver).onMessage(text);
  }
}

void main() {
  late Directory temp;
  late AppServices services;
  final destinations = <(String, int)>[];

  Future<void> write(String path, String content) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('fl-library-page-');
    services = AppServices(AppPaths(p.join(temp.path, 'app')));
    await services.paths.initialize();
    final steam = p.join(temp.path, 'steam');
    await services.settings.set('steamPath', steam);
    await services.settings.set('language', 'en');
    await services.settings.set('coverCdn', 'direct');
    await write(
      p.join(steam, 'config', 'lua', '10.lua'),
      'addappid(10)\nsetManifestid(11,"123456789",0)',
    );
    await write(
      p.join(steam, 'config', 'lua', 'Disable', '20.lua'),
      'addappid(20)',
    );
    for (final id in [20, 30]) {
      await write(
        p.join(steam, 'steamapps', 'appmanifest_$id.acf'),
        Kv1.stringify({
          'AppState': {
            'appid': '$id',
            'name': id == 20 ? 'Shared Adventure' : 'Installed Adventure',
            'installdir': 'game-$id',
            'StateFlags': '4',
          },
        }),
      );
      await Directory(p.join(steam, 'steamapps', 'common', 'game-$id'))
          .create(recursive: true);
    }
    await services.library.scan();
    await services.library.updateGameMetadata(
      10,
      name: 'Lua Adventure',
      coverUrl: 'https://example.test/10.jpg',
    );
    destinations.clear();
  });

  tearDown(() async {
    await services.shutdown();
    services.dispose();
    await temp.delete(recursive: true);
  });

  Widget app({
    int? initialTab,
    int tabRequest = 0,
    bool disableAnimations = true,
    bool desktopScrollbars = false,
    double textScale = 1,
    AppServices? appServices,
    ValueChanged<String>? onFeedback,
  }) => TestApp(
    theme: desktopScrollbars
        ? appui.buildAppTheme().copyWith(platform: TargetPlatform.windows)
        : appui.buildAppTheme(),
    scrollBehavior: desktopScrollbars ? const ui.BaseScrollBehavior() : null,
    textScale: textScale,
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: appLocalizationsDelegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(disableAnimations: disableAnimations),
      child: onFeedback == null
          ? child!
          : _FeedbackObserver(onMessage: onFeedback, child: child!),
    ),
    home: TestPage(
      child: LibraryPage(
        services: appServices ?? services,
        initialTab: initialTab,
        tabRequest: tabRequest,
        onSettings: () {},
        onDestination: (destination, game) =>
            destinations.add((destination, game.appId)),
        detailBuilder: (game) => TestPage(child: Text('Detail ${game.appId}')),
      ),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> mount(
    WidgetTester tester, {
    double width = 1440,
    int? initialTab,
    bool desktopScrollbars = false,
    double textScale = 1,
    AppServices? appServices,
    ValueChanged<String>? onFeedback,
  }) async {
    tester.view.physicalSize = Size(width, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      app(
        initialTab: initialTab,
        desktopScrollbars: desktopScrollbars,
        textScale: textScale,
        appServices: appServices,
        onFeedback: onFeedback,
      ),
    );
    await settle(tester);
  }

  Set<int> visibleIds(WidgetTester tester) => tester
      .widgetList<GameCard>(find.byType(GameCard))
      .map((card) => card.game.appId)
      .toSet();

  Future<void> selectOption(
    WidgetTester tester,
    String menuKey,
    String label, {
    String? submenu,
  }) async {
    await tester.tap(find.byKey(ValueKey(menuKey)));
    await settle(tester);
    final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
    final items = submenu == null
        ? menu.items
        : menu.items.singleWhere((item) => item.label == submenu).subItems;
    final page = tester.widget<LibraryPage>(find.byType(LibraryPage));
    await tester.runAsync(() async {
      items.singleWhere((item) => item.label == label).onPressed!();
      await page.services.settingsController.flush();
    });
    await tester.pump();
    Navigator.of(tester.element(find.byType(ui.PopupMenu))).pop();
    await settle(tester);
  }

  Future<void> selectScope(WidgetTester tester, String label) =>
      selectOption(tester, 'scaffold-title-menu', label);

  Future<void> selectView(WidgetTester tester, String label) =>
      selectOption(tester, 'library-view-menu', label, submenu: 'Style');

  Future<void> openSearch(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('toolbar-search-button')));
    await settle(tester);
  }

  for (final fails in [false, true]) {
    testWidgets(
      'Lua switch responds before file I/O and ${fails ? 'rolls back on failure' : 'keeps the saved value'}',
      (tester) async {
        late _MenuServices toggleServices;
        late Completer<void> gate;
        await tester.runAsync(() async {
          toggleServices = _MenuServices(
            AppPaths(p.join(temp.path, 'lua-toggle-$fails')),
          );
          gate = Completer<void>();
        });
        final library = toggleServices.fixtureLibrary
          ..toggleGate = gate
          ..failToggle = fails;
        Future<void>? toggle;
        addTearDown(() async {
          await tester.runAsync(() async {
            if (!gate.isCompleted) gate.complete();
            await toggle;
          });
          await tester.pumpWidget(const SizedBox.shrink());
          try {
            await tester.runAsync(toggleServices.shutdown);
          } finally {
            toggleServices.dispose();
          }
        });
        final messages = <String>[];
        await mount(
          tester,
          appServices: toggleServices,
          onFeedback: messages.add,
        );
        final card = find.byWidgetPredicate(
          (widget) => widget is GameCard && widget.game.appId == 10,
        );
        final control = find.descendant(
          of: card,
          matching: find.byType(ui.Switch),
        );
        final state = tester.state(control);

        await tester.runAsync(() async {
          toggle = (tester.widget<ui.Switch>(control).onChanged as dynamic)(
            false,
          ) as Future<void>;
        });
        await tester.pump();

        expect(gate.isCompleted, isFalse);
        expect(library.games.first.luaEnabled, isTrue);
        expect(tester.widget<ui.Switch>(control).value, isFalse);
        expect(tester.state(control), same(state));
        expect(library.toggles, [(10, false)]);
        final texts = AppLocalizations.of(tester.element(control));
        final editButtons = find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == texts.editLua,
        );
        expect(
          tester
              .widget<IconButton>(
                find.descendant(of: card, matching: editButtons),
              )
              .onPressed,
          isNotNull,
        );
        final otherCard = find.byWidgetPredicate(
          (widget) => widget is GameCard && widget.game.appId == 20,
        );
        expect(
          tester
              .widget<IconButton>(
                find.descendant(of: otherCard, matching: editButtons),
              )
              .onPressed,
          isNotNull,
        );

        await tester.runAsync(() async {
          gate.complete();
          await toggle;
        });
        await settle(tester);

        expect(tester.state(control), same(state));
        expect(library.games.first.luaEnabled, fails);
        expect(tester.widget<ui.Switch>(control).value, fails);
        final l10n = AppLocalizations.of(tester.element(control));
        expect(messages, fails ? [l10n.fileOperationFailedHint] : isEmpty);
        if (fails) {
          tester
              .widget<TextButton>(find.widgetWithText(TextButton, l10n.details))
              .onPressed!();
          await settle(tester);
          expect(find.byType(ui.AlertDialog), findsOneWidget);
          expect(find.textContaining('Lua move failed'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Lua delete acquires its resource only after confirmation and continues after the page closes',
    (tester) async {
      late _MenuServices deleteServices;
      late Completer<void> gate;
      await tester.runAsync(() async {
        deleteServices = _MenuServices(
          AppPaths(p.join(temp.path, 'lua-delete-lifecycle')),
        );
        gate = Completer<void>();
      });
      final library = deleteServices.fixtureLibrary;
      library.deleteGate = gate;
      addTearDown(() async {
        await tester.runAsync(() async {
          if (!gate.isCompleted) gate.complete();
          await library.operations.idle;
        });
        await tester.pumpWidget(const SizedBox.shrink());
        try {
          await tester.runAsync(deleteServices.shutdown);
        } finally {
          deleteServices.dispose();
        }
      });
      await mount(tester, appServices: deleteServices, onFeedback: (_) {});
      final texts = AppLocalizations.of(
        tester.element(find.byType(LibraryPage)),
      );
      final card = find.byWidgetPredicate(
        (widget) => widget is GameCard && widget.game.appId == 10,
      );
      final menu = tester.widget<ui.ContextMenuRegion>(
        find.ancestor(of: card, matching: find.byType(ui.ContextMenuRegion)),
      );
      await tester.runAsync(() async {
        menu.menuBuilder!(tester.element(card))
            .singleWhere((item) => item.label == texts.deleteLua)
            .onPressed!();
      });
      await settle(tester);
      expect(library.deletions, isEmpty);
      expect(library.luaBusy(10), isFalse);
      final confirm = tester
          .widgetList<ui.TextButton>(
            find.descendant(
              of: find.byType(ui.AlertDialog),
              matching: find.byType(ui.TextButton),
            ),
          )
          .singleWhere((action) => (action.child as Text).data == texts.delete);
      await tester.runAsync(() async {
        confirm.onPressed!();
        await library.deleteStarted.future;
      });
      await tester.pumpWidget(const SizedBox.shrink());
      expect(library.luaBusy(10), isTrue);
      expect(library.deletions, [
        [10],
      ]);
      await tester.runAsync(() async {
        gate.complete();
        await library.operations.idle;
      });
      expect(library.games.map((game) => game.appId), [20]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'default Lua scope manages records and Steam scope contains installed games',
    (tester) async {
      await mount(tester);
      expect(visibleIds(tester), {10, 20});
      final grid = tester.widget<GridView>(find.byType(GridView));
      expect(
        grid.padding!.resolve(TextDirection.ltr).top,
        flapp.pageContentTopInset,
      );
      expect(find.byTooltip('Set Lua library folder'), findsNothing);
      final more = find.byKey(const ValueKey('library-more-menu'));
      expect(more.hitTestable(), findsOneWidget);
      expect(tester.getSize(more), Size.square(ui.TonalButtonSize.bar.button));
      final luaCover = tester
          .widgetList<NetworkCoverImage>(find.byType(NetworkCoverImage))
          .firstWhere((image) => image.appId == 10);
      expect(luaCover.url, 'https://example.test/10.jpg');
      expect(tester.getSize(find.byWidget(luaCover)).width, 176);
      expect(find.text('Lua Adventure'), findsOneWidget);
      expect(find.text('Version pinned'), findsOneWidget);
      await selectScope(tester, 'Steam games');
      expect(visibleIds(tester), {20, 30});
      expect(find.text('Lua Adventure'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('favorites remain available across both library tabs', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await services.library.setFavorite(10, true);
      await services.library.scan();
    });
    await mount(tester);
    expect(find.text('Favorites'), findsOneWidget);
    await tester.tap(find.text('Favorites'));
    await settle(tester);
    expect(visibleIds(tester), {10});

    await selectScope(tester, 'Steam games');
    expect(find.text('Favorites'), findsOneWidget);
    expect(visibleIds(tester), {20, 30});
    await tester.tap(find.text('Favorites'));
    await settle(tester);
    expect(visibleIds(tester), isEmpty);

    await tester.runAsync(() => services.library.setFavorite(10, false));
    await settle(tester);
    expect(find.byType(GroupTabs), findsNothing);
    expect(visibleIds(tester), {20, 30});
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('library cards keep full IDs and actions visible across widths', (
    tester,
  ) async {
    late _MenuServices cardServices;
    await tester.runAsync(() async {
      cardServices = _MenuServices(AppPaths(p.join(temp.path, 'card-layout')));
    });
    addTearDown(() async {
      await cardServices.shutdown();
      cardServices.dispose();
    });
    cardServices.fixtureLibrary.entries = [
      for (var index = 0; index < 6; index++)
        GameEntry(
          appId: 1962700 + index,
          name: 'Subnautica 2 — a long library title $index',
          luaPath: 'fixture/${1962700 + index}.lua',
          luaEnabled: index.isEven,
          isInstalled: true,
          versionPinned: true,
        ),
    ];
    for (final (width, scale) in [
      (1346.0, 1.0),
      (1194.0, 1.0),
      (760.0, 1.0),
      (610.0, 1.5),
      (1346.0, 1.5),
    ]) {
      await mount(
        tester,
        width: width,
        textScale: scale,
        desktopScrollbars: true,
        appServices: cardServices,
      );
      expect(tester.takeException(), isNull, reason: '$width / $scale');
      final cards = find.byType(GameCard);
      if (width == 1346 && scale == 1) {
        final firstTop = tester.getTopLeft(cards.first).dy;
        final firstRow = cards.evaluate().where(
          (element) =>
              tester.getTopLeft(find.byWidget(element.widget)).dy == firstTop,
        );
        expect(firstRow, hasLength(3));
      }
      for (final element in cards.evaluate()) {
        final game = (element.widget as GameCard).game;
        final card = find.byWidget(element.widget);
        final bounds = tester.getRect(card);
        final identifier = find.descendant(
          of: card,
          matching: find.text('AppID ${game.appId}'),
        );
        final paragraph = tester.renderObject<RenderParagraph>(identifier);
        final textBoxes = paragraph.getBoxesForSelection(
          TextSelection(
            baseOffset: 0,
            extentOffset: 'AppID ${game.appId}'.length,
          ),
        );
        expect(textBoxes.map((box) => box.top).toSet(), hasLength(1));
        expect(paragraph.didExceedMaxLines, isFalse);
        for (final control in [
          identifier,
          find.descendant(of: card, matching: find.byTooltip('Edit Lua')),
          find.descendant(of: card, matching: find.byType(ui.Switch)),
          find.descendant(
            of: card,
            matching: find.byTooltip('Manage ${game.name}'),
          ),
        ]) {
          final rect = tester.getRect(control);
          expect(bounds.contains(rect.topLeft), isTrue);
          expect(bounds.contains(rect.bottomRight), isTrue);
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('library scroll content compensates for scrollbar lane', (
    tester,
  ) async {
    await mount(tester, desktopScrollbars: true);

    final scrollbar = find.byWidgetPredicate(
      (widget) => widget is RawScrollbar,
    );
    expect(scrollbar, findsOneWidget);
    final grid = tester.widget<GridView>(find.byType(GridView));
    final padding = grid.padding!.resolve(TextDirection.ltr);
    expect(padding.left, 24);
    expect(padding.right, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('batch mode replaces normal appbar tools with batch actions', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.byKey(const ValueKey('library-more-menu')));
    await settle(tester);
    final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
    menu.items.singleWhere((item) => item.label == 'Select').onPressed!();
    await tester.pump();
    Navigator.of(tester.element(find.byType(ui.PopupMenu))).pop();
    await settle(tester);

    expect(find.text('Selected 0 / 2'), findsOneWidget);
    final actionSwitcher = tester.widget<AnimatedSwitcher>(
      find.byKey(const ValueKey('scaffold-actions-switcher')),
    );
    expect(actionSwitcher.duration.inMilliseconds, greaterThanOrEqualTo(0));
    expect(
      find.byKey(const ValueKey('library-trailing-switcher')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('library-batch-select-all')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('library-batch-filter')), findsOneWidget);
    expect(find.byKey(const ValueKey('library-batch-clear')), findsOneWidget);
    expect(find.byKey(const ValueKey('library-batch-enable')), findsOneWidget);
    expect(find.byKey(const ValueKey('library-batch-disable')), findsOneWidget);
    expect(find.byKey(const ValueKey('library-batch-export')), findsOneWidget);
    expect(find.byKey(const ValueKey('library-batch-delete')), findsOneWidget);
    expect(find.byKey(const ValueKey('library-import-menu')), findsNothing);
    expect(find.byKey(const ValueKey('library-view-menu')), findsNothing);
    expect(find.byKey(const ValueKey('library-more-menu')), findsNothing);
    expect(find.byTooltip('Search'), findsOneWidget);
    expect(find.byTooltip('Edit Lua'), findsNothing);
    expect(find.text('Enable selected'), findsNothing);
    final done = tester.widget<flapp.DashboardIconButton>(
      find.byKey(const ValueKey('library-batch-done')),
    );
    expect(done.selected, isTrue);
    expect(done.selectedBackgroundColor, isNotNull);
    expect(done.selectedForegroundColor, isNotNull);
    expect(done.selectedBackgroundColor, isNot(done.selectedForegroundColor));

    await tester.tap(find.byKey(const ValueKey('library-batch-select-all')));
    await settle(tester);
    expect(find.text('Selected 2 / 2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('library-batch-delete')));
    await settle(tester);
    final deleteDialog = find.byType(ui.AlertDialog);
    expect(deleteDialog, findsOneWidget);
    expect(
      find.descendant(
        of: deleteDialog,
        matching: find.text('Delete 2 Lua files?'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: deleteDialog, matching: find.text('Delete')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: deleteDialog,
        matching: find.textContaining('backup', findRichText: true),
      ),
      findsNothing,
    );
    await tester.tap(
      find.descendant(of: deleteDialog, matching: find.text('Cancel')),
    );
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey('library-batch-done')));
    await settle(tester);
    expect(find.text('Lua library'), findsOneWidget);
    expect(find.byKey(const ValueKey('library-more-menu')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final scope in [0, 1]) {
    testWidgets(
      'batch groups update selected game memberships in library scope $scope',
      (tester) async {
        await tester.runAsync(
          () => services.settings.updateGroups(GroupScope.library, (groups) {
            groups.create('Co-op');
            groups.create('Other');
            groups.setMember('Co-op', '20', true);
            groups.setMember('Other', '10', true);
          }),
        );
        await mount(tester, initialTab: scope);
        final labels = tester.element(find.byType(LibraryPage)).l10n;
        await tester.tap(find.byKey(const ValueKey('library-more-menu')));
        await settle(tester);
        tester
            .widget<ui.PopupMenu>(find.byType(ui.PopupMenu))
            .items
            .singleWhere((item) => item.label == labels.select)
            .onPressed!();
        await tester.pump();
        Navigator.of(tester.element(find.byType(ui.PopupMenu))).pop();
        await settle(tester);

        Future<List<ui.PopupMenuItem>> openGroups() async {
          await tester.tap(find.byKey(const ValueKey('library-batch-groups')));
          await settle(tester);
          return tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu)).items;
        }

        void closeGroups() =>
            Navigator.of(tester.element(find.byType(ui.PopupMenu))).pop();
        var menu = await openGroups();
        expect(menu.map((item) => item.label), [labels.createGroup]);
        closeGroups();
        await settle(tester);
        await tester.tap(
          find.byKey(const ValueKey('library-batch-select-all')),
        );
        await settle(tester);
        menu = await openGroups();
        final add = menu
            .singleWhere((item) => item.label == labels.addToGroup)
            .subItems
            .singleWhere((item) => item.label == 'Co-op');
        expect(add.checked, isFalse);
        await tester.runAsync(() async {
          add.onPressed!();
          await services.settings.flush();
        });
        closeGroups();
        await settle(tester);
        final ids = scope == 0 ? ['10', '20'] : ['20', '30'];
        expect(
          ids.every(
            (id) => services.settings
                .groups(GroupScope.library)
                .contains('Co-op', id),
          ),
          isTrue,
        );
        expect(
          services.settings.groups(GroupScope.library).contains('Other', '10'),
          isTrue,
        );
        expect(find.text('Selected 2 / 2'), findsOneWidget);
        menu = await openGroups();
        expect(
          menu
              .singleWhere((item) => item.label == labels.addToGroup)
              .subItems
              .singleWhere((item) => item.label == 'Co-op')
              .checked,
          isTrue,
        );
        final remove = menu
            .singleWhere((item) => item.label == labels.removeFromGroup)
            .subItems
            .singleWhere((item) => item.label == 'Co-op');
        await tester.runAsync(() async {
          remove.onPressed!();
          await services.settings.flush();
        });
        closeGroups();
        await settle(tester);
        expect(
          ids.any(
            (id) => services.settings
                .groups(GroupScope.library)
                .contains('Co-op', id),
          ),
          isFalse,
        );
        expect(visibleIds(tester), scope == 0 ? {10, 20} : {20, 30});
        expect(services.settings.groups(GroupScope.library).names, [
          'Co-op',
          'Other',
        ]);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('batch mode keeps appbar search and filters visible results', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.byKey(const ValueKey('library-more-menu')));
    await settle(tester);
    final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
    menu.items.singleWhere((item) => item.label == 'Select').onPressed!();
    await tester.pump();
    Navigator.of(tester.element(find.byType(ui.PopupMenu))).pop();
    await settle(tester);

    expect(find.byKey(const ValueKey('library-batch-filter')), findsOneWidget);
    expect(find.byTooltip('Search'), findsOneWidget);
    await openSearch(tester);
    await tester.enterText(find.byType(TextField).first, 'Lua');
    await settle(tester);
    expect(find.text('Selected 0 / 1'), findsOneWidget);
    expect(visibleIds(tester), {10});
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'initial scope can open Steam directly and updates without replacing page state',
    (tester) async {
      await mount(tester, initialTab: 1);
      final element = tester.element(find.byType(LibraryPage));
      expect(visibleIds(tester), {20, 30});
      expect(find.text('Steam games'), findsOneWidget);
      await openSearch(tester);
      expect(find.text('Steam games'), findsOneWidget);
      expect(
        tester.getSize(find.byType(TextField).first).width,
        lessThanOrEqualTo(300),
      );
      final hiddenToolbarActions = tester
          .widgetList<FadeTransition>(
            find.ancestor(
              of: find.byKey(const ValueKey('library-more-menu')),
              matching: find.byType(FadeTransition),
            ),
          )
          .any((transition) => transition.opacity.value == 0);
      expect(hiddenToolbarActions, isTrue);
      await tester.enterText(find.byType(TextField).first, 'Adventure');
      await tester.pumpWidget(app(initialTab: 0));
      await settle(tester);
      expect(
        identical(tester.element(find.byType(LibraryPage)), element),
        isTrue,
      );
      expect(find.text('Adventure'), findsOneWidget);
      expect(visibleIds(tester), {10, 20});
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Steam game actions expose both online launch arguments', (
    tester,
  ) async {
    await mount(tester, initialTab: 1);
    await tester.tap(find.byKey(const ValueKey('online-launch-20')));
    await settle(tester);
    final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
    expect(
      menu.items.map((item) => item.label),
      containsAll([
        'Online launch (-onlinefix)',
        'Online launch (-onlinefix -realappid)',
      ]),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Steam library appbar opens the Spacewar 480 setup', (
    tester,
  ) async {
    await mount(tester, initialTab: 1);
    expect(find.byKey(const ValueKey('library-spacewar-480')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('library-spacewar-480')));
    await settle(tester);
    expect(find.text('Spacewar (480)'), findsOneWidget);
    expect(find.text('-onlinefix'), findsOneWidget);
    expect(find.text('-onlinefix -realappid'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'ordinary rebuild keeps selected scope and search; explicit request retargets it',
    (tester) async {
      await mount(tester);
      await selectScope(tester, 'Steam games');
      await openSearch(tester);
      await tester.enterText(find.byType(TextField).first, 'Adventure');
      await tester.pumpWidget(app());
      await settle(tester);
      expect(visibleIds(tester), {20, 30});
      await tester.pumpWidget(app(initialTab: 0, tabRequest: 1));
      await settle(tester);
      expect(visibleIds(tester), {10, 20});
      expect(find.text('Adventure'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('switching groups moves a game from its current visible slot', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await services.library.setFavorite(20, true);
      await services.settings.updateGroups(GroupScope.library, (groups) {
        groups.create('Shared');
        groups.setMember('Shared', '20', true);
        groups.create('Empty');
      });
    });
    await mount(tester);
    await tester.pumpWidget(app(disableAnimations: false));
    await settle(tester);
    final labels = tester.element(find.byType(LibraryPage)).l10n;
    final retained = find.text('Shared Adventure');
    final removed = find.text('Lua Adventure');
    final first = tester.getCenter(removed);
    final second = tester.getCenter(retained);
    final cover = find.byWidgetPredicate(
      (widget) => widget is NetworkCoverImage && widget.appId == 20,
    );
    final originalCover = tester.state(cover);

    await tester.tap(find.text(labels.likedGroup));
    await tester.pump();
    expect((tester.getCenter(retained) - second).distance, lessThan(.1));
    expect(removed.hitTestable(), findsNothing);
    await tester.pump(const Duration(milliseconds: 110));
    final moving = tester.getCenter(retained);
    expect(moving.dx, greaterThan(first.dx));
    expect(moving.dx, lessThan(second.dx));
    expect(retained.hitTestable(), findsOneWidget);
    expect(tester.state(cover), same(originalCover));

    await tester.tap(find.text(labels.all));
    await tester.pump();
    expect(tester.getCenter(retained).dx, closeTo(moving.dx, .1));
    await settle(tester);
    expect(tester.getCenter(retained), second);
    expect(removed.hitTestable(), findsOneWidget);

    await tester.tap(find.text('Shared'));
    await settle(tester);
    expect(visibleIds(tester), {20});
    expect(tester.getCenter(retained).dx, lessThan(second.dx));
    expect(tester.state(cover), same(originalCover));

    await tester.tap(find.text('Empty'));
    await tester.pump();
    expect(retained, findsNothing);
    expect(find.text(labels.emptyGroup), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 160));
    await tester.tap(find.text(labels.all));
    await tester.pump();
    expect(retained.hitTestable(), findsNothing);
    await tester.pump(const Duration(milliseconds: 155));
    expect(retained.hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('unfavoriting the last game restores the full library', (
    tester,
  ) async {
    await tester.runAsync(() => services.library.setFavorite(10, true));
    await mount(tester);
    final labels = tester.element(find.byType(LibraryPage)).l10n;
    expect(visibleIds(tester), {10, 20});
    await tester.tap(find.text(labels.likedGroup));
    await settle(tester);
    expect(visibleIds(tester), {10});
    await tester.runAsync(() => services.library.setFavorite(10, false));
    await settle(tester);
    expect(find.text(labels.likedGroup), findsNothing);
    expect(visibleIds(tester), {10, 20});
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'manifest cache cleanup follows ACF existence instead of installation state',
    (tester) async {
      final game = services.library.games.singleWhere(
        (entry) => entry.appId == 20,
      );
      final acf = File(
        p.join(game.libraryPath!, 'steamapps', 'appmanifest_20.acf'),
      );
      final content = await tester.runAsync(() => acf.readAsString());
      await mount(tester);
      final l10n = tester.element(find.byType(LibraryPage)).l10n;

      Iterable<String> manifestLabels(int appId) {
        final card = find.byWidgetPredicate(
          (widget) => widget is GameCard && widget.game.appId == appId,
        );
        final region = tester.widget<ui.ContextMenuRegion>(
          find.ancestor(of: card, matching: find.byType(ui.ContextMenuRegion)),
        );
        return region.menuBuilder!(tester.element(card))
            .singleWhere((item) => item.label == l10n.manifests)
            .subItems
            .map((item) => item.label);
      }

      expect(game.isInstalled, isTrue);
      expect(manifestLabels(20), contains(l10n.clearDownloadedManifests));
      expect(
        manifestLabels(10),
        isNot(contains(l10n.clearDownloadedManifests)),
      );

      await tester.runAsync(() => acf.delete());
      expect(
        manifestLabels(20),
        isNot(contains(l10n.clearDownloadedManifests)),
      );

      await tester.runAsync(() async {
        await acf.writeAsString(content!);
        await Directory(game.installPath!).delete(recursive: true);
        await services.library.scan();
      });
      await settle(tester);
      expect(
        services.library.games
            .singleWhere((entry) => entry.appId == 20)
            .isInstalled,
        isFalse,
      );
      expect(manifestLabels(20), contains(l10n.clearDownloadedManifests));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('game actions are grouped under functional second-level menus', (
    tester,
  ) async {
    await mount(tester);
    final sharedCard = find.byWidgetPredicate(
      (widget) => widget is GameCard && widget.game.appId == 20,
    );
    final card = find.ancestor(
      of: sharedCard,
      matching: find.byType(ui.ContextMenuRegion),
    );
    final contextItems = tester.widget<ui.ContextMenuRegion>(card).menuBuilder!(
      tester.element(card),
    );
    Iterable<String> labelsOf(Iterable<ui.PopupMenuItem> items) sync* {
      for (final item in items) {
        yield item.label;
        yield* labelsOf(item.subItems);
      }
    }

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(
      labelsOf(contextItems),
      containsAll([
        l10n.favorite,
        l10n.editLua,
        l10n.enableLua,
        l10n.exportLua,
        l10n.openLuaFolder,
        l10n.pinLatestPublicVersion,
        l10n.pinInstalledVersion,
        l10n.validateGameFiles,
        l10n.clearDownloadedManifests,
        l10n.dlcAnalysis,
        l10n.manageGameSaves,
        l10n.editAchievements,
        l10n.gamePatches,
        l10n.trainers,
        l10n.openGameFolder,
        l10n.openSteamDb,
        l10n.openTicketRegistry,
        l10n.openSteamStore,
        l10n.clearTicketAuthorization,
        l10n.lanSendToLan,
        l10n.luaExtraction,
        l10n.denuvoTicketExtraction,
        l10n.copyAppid,
        l10n.deleteLua,
      ]),
      reason: 'Game actions remain reachable through their functional groups.',
    );
    expect(
      labelsOf(contextItems).where((label) => label == l10n.gamePatches),
      hasLength(1),
    );
    expect(labelsOf(contextItems), isNot(contains(l10n.patchSettings)));
    expect(labelsOf(contextItems), isNot(contains(l10n.gamePatchDownload)));
    expect(labelsOf(contextItems), isNot(contains(l10n.gameDetails)));
    final pinnedCard = find.byWidgetPredicate(
      (widget) => widget is GameCard && widget.game.appId == 10,
    );
    final pinnedMenu = tester.widget<ui.ContextMenuRegion>(
      find.ancestor(
        of: pinnedCard,
        matching: find.byType(ui.ContextMenuRegion),
      ),
    );
    final pinnedItems = pinnedMenu.menuBuilder!(tester.element(pinnedCard));
    expect(labelsOf(pinnedItems), contains(l10n.unpinVersion));
    expect(labelsOf(pinnedItems), isNot(contains(l10n.validateGameFiles)));
    expect(contextItems.length, lessThanOrEqualTo(8));
    expect(contextItems.map((item) => item.label), [
      l10n.copyAppid,
      l10n.favorite,
      l10n.lua,
      l10n.manifests,
      l10n.gameTools,
      l10n.ticketTools,
      l10n.libraryExternalLinks,
      l10n.deleteLua,
    ]);
    final luaMenu = contextItems.singleWhere((item) => item.label == l10n.lua);
    expect(luaMenu.subItems.map((item) => item.label), [
      l10n.editLua,
      l10n.enableLua,
      l10n.dlcAnalysis,
      l10n.exportLua,
      l10n.luaExtraction,
      l10n.openLuaFolder,
    ]);
    final manifestMenu = contextItems.singleWhere(
      (item) => item.label == l10n.manifests,
    );
    expect(
      manifestMenu.subItems.map((item) => item.label),
      containsAll([
        l10n.pinLatestPublicVersion,
        l10n.pinInstalledVersion,
        l10n.copyLuaDownloadCommands,
        l10n.clearDownloadedManifests,
      ]),
    );
    final contextManagement = contextItems.singleWhere(
      (item) => item.label == 'Game tools',
    );
    expect(
      contextManagement.subItems.map((item) => item.label),
      contains('Manage game saves'),
    );
    expect(
      contextItems.last.label,
      l10n.deleteLua,
      reason:
          'Delete stays at the end of the top-level menu, in its own section.',
    );
    expect(contextItems.last.danger, isTrue);
    expect(contextItems.last.section, isNotNull);
    final ticketMenu = contextItems.singleWhere(
      (item) => item.label == l10n.ticketTools,
    );
    expect(ticketMenu.subItems.map((item) => item.label), [
      l10n.denuvoTicketExtraction,
      l10n.openTicketRegistry,
      l10n.clearTicketAuthorization,
    ]);
    expect(ticketMenu.subItems.last.danger, isTrue);
    expect(ticketMenu.subItems.last.section, isNotNull);
    expect(
      contextItems
          .singleWhere((item) => item.label == l10n.libraryExternalLinks)
          .subItems
          .map((item) => item.label),
      [l10n.openSteamDb, l10n.openSteamStore],
    );
    final saveAction = contextManagement.subItems.singleWhere(
      (item) => item.label == 'Manage game saves',
    );
    final patchAction = contextManagement.subItems.singleWhere(
      (item) => item.label == l10n.gamePatches,
    );
    patchAction.onPressed!();
    expect(destinations, [('patch_settings', 20)]);
    destinations.clear();
    saveAction.onPressed!();
    expect(destinations, [('cloud', 20)]);
    destinations.clear();
    final origin = tester.getTopLeft(sharedCard) + const Offset(70, 60);
    await tester.tapAt(origin, buttons: kSecondaryMouseButton);
    await settle(tester);
    final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
    expect(
      menu.items.map((item) => item.label),
      contextItems.map((item) => item.label),
    );
    final menuScroll = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ui.PopupMenu),
        matching: find.byType(Scrollable),
      ),
    );
    expect(
      menuScroll.position.maxScrollExtent,
      0,
      reason: 'All primary actions fit without scrolling at the desktop size.',
    );
    final action = menu.items
        .singleWhere((item) => item.label == 'Game tools')
        .subItems
        .singleWhere((item) => item.label == 'Manage game saves');
    action.onPressed!();
    expect(destinations, [('cloud', 20)]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Lua context links act on the right-clicked game', (
    tester,
  ) async {
    late _MenuServices menuServices;
    await tester.runAsync(() async {
      menuServices = _MenuServices(AppPaths(p.join(temp.path, 'menu')));
    });
    final l10n = lookupAppLocalizations(const Locale('en'));
    addTearDown(() async {
      await menuServices.shutdown();
      menuServices.dispose();
    });
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TestApp(
        theme: appui.buildAppTheme(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: TestPage(
          child: LibraryPage(
            services: menuServices,
            onSettings: () {},
            detailBuilder: (game) => Text('Detail ${game.appId}'),
          ),
        ),
      ),
    );
    await settle(tester);
    for (final appId in [20, 10]) {
      final card = find.byWidgetPredicate(
        (widget) => widget is GameCard && widget.game.appId == appId,
      );
      for (final action in [
        (l10n.openSteamDb, 'steamdb'),
        (l10n.openTicketRegistry, 'ticket-registry'),
        (l10n.openSteamStore, 'steam-store'),
      ]) {
        final origin = tester.getTopLeft(card) + const Offset(70, 60);
        await tester.tapAt(origin, buttons: kSecondaryMouseButton);
        await settle(tester);
        await tester.tap(
          find.text(
            action.$2 == 'ticket-registry'
                ? l10n.ticketTools
                : l10n.libraryExternalLinks,
          ),
        );
        await settle(tester);
        await tester.tap(find.text(action.$1));
        await settle(tester);
        expect(menuServices.fixtureLibrary.opened.last, (action.$2, appId));
      }
    }
    expect(menuServices.fixtureLibrary.opened, hasLength(6));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Lua manifest action copies depot commands and preserves clipboard without pins',
    (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      String? clipboardText;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardText =
              (call.arguments as Map<Object?, Object?>)['text'] as String;
        } else if (call.method == 'Clipboard.getData') {
          return {'text': clipboardText};
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      Completer<String>? nextFeedback;
      await mount(
        tester,
        initialTab: 1,
        onFeedback: (message) {
          final pending = nextFeedback;
          nextFeedback = null;
          pending?.complete(message);
        },
      );

      List<ui.PopupMenuItem> manifestItems(int appId) {
        final card = find.byWidgetPredicate(
          (widget) => widget is GameCard && widget.game.appId == appId,
        );
        return tester
            .widget<ui.ContextMenuRegion>(
              find.ancestor(
                of: card,
                matching: find.byType(ui.ContextMenuRegion),
              ),
            )
            .menuBuilder!(tester.element(card))
            .singleWhere((item) => item.label == l10n.manifests)
            .subItems;
      }

      expect(
        manifestItems(20).map((item) => item.label),
        contains(l10n.copyLuaDownloadCommands),
      );
      expect(
        manifestItems(30).map((item) => item.label),
        isNot(contains(l10n.copyLuaDownloadCommands)),
      );
      await selectScope(tester, 'Lua library');
      expect(
        manifestItems(10).map((item) => item.label),
        contains(l10n.copyLuaDownloadCommands),
      );

      Future<String?> copyFromMenu(String name) async {
        await tester.tap(find.byTooltip(l10n.manage2(name)));
        await settle(tester);
        await tester.tap(find.text(l10n.manifests));
        await settle(tester);
        expect(find.text(l10n.copyLuaDownloadCommands), findsOneWidget);
        late final Completer<String> feedback;
        // Start the file read and its completion signal outside FakeAsync.
        // Entering runAsync only to await them leaves their microtasks queued.
        await tester.runAsync(() async {
          feedback = Completer<String>();
          nextFeedback = feedback;
          await tester.tap(find.text(l10n.copyLuaDownloadCommands));
        });
        await settle(tester);
        final message = await tester.runAsync(
          () => feedback.future.timeout(const Duration(seconds: 5)),
        );
        await settle(tester);
        return message;
      }

      expect(
        await copyFromMenu('Lua Adventure'),
        l10n.luaDownloadCommandsCopied,
      );
      expect(
        (await Clipboard.getData(Clipboard.kTextPlain))?.text,
        'download_depot 10 11 123456789',
      );
      expect(find.text(l10n.luaDownloadCommandsCopied), findsOneWidget);

      const original = 'Preserve existing clipboard text';
      await Clipboard.setData(const ClipboardData(text: original));
      expect(
        await copyFromMenu('Shared Adventure'),
        l10n.luaDownloadCommandsUnavailable,
      );
      expect((await Clipboard.getData(Clipboard.kTextPlain))?.text, original);
      expect(find.text(l10n.luaDownloadCommandsUnavailable), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Lua files have a real desktop drop target and visible drop feedback',
    (tester) async {
      await mount(tester);
      final target = tester.widget<DropTarget>(find.byType(DropTarget));
      expect(target.onDragDone, isNotNull);
      target.onDragEntered!(
        DropEventDetails(
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
      await tester.pump();
      expect(
        find.text(
          'Drop to import Lua, manifests, archives or authorization files',
        ),
        findsOneWidget,
      );
      target.onDragExited!(
        DropEventDetails(
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
      await tester.pump();
      expect(
        find.text(
          'Drop to import Lua, manifests, archives or authorization files',
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Lua drop target pauses while another route covers the library', (
    tester,
  ) async {
    await mount(tester);
    final drop = find.byType(DropTarget, skipOffstage: false);
    expect(tester.widget<DropTarget>(drop).enable, isTrue);
    final navigator = Navigator.of(tester.element(find.byType(LibraryPage)));
    final closed = navigator.push<void>(
      FadePageRoute<void>(
        builder: (_) => const TestPage(child: SizedBox.expand()),
      ),
    );
    await settle(tester);
    expect(tester.widget<DropTarget>(drop).enable, isFalse);
    navigator.pop();
    await settle(tester);
    await closed;
    expect(tester.widget<DropTarget>(drop).enable, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Lua drop target pauses while its kept-alive tab is inactive', (
    tester,
  ) async {
    await mount(tester);
    final page = app();
    await tester.pumpWidget(TickerMode(enabled: false, child: page));
    await settle(tester);
    expect(tester.widget<DropTarget>(find.byType(DropTarget)).enable, isFalse);
    await tester.pumpWidget(TickerMode(enabled: true, child: page));
    await settle(tester);
    expect(tester.widget<DropTarget>(find.byType(DropTarget)).enable, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final cw in [false, true]) {
    testWidgets('${cw ? 'CW' : 'TXT'} ticket drag import opens authorization', (
      tester,
    ) async {
      final app = Uint8List(24);
      ByteData.sublistView(app)
        ..setUint32(8, 1234, Endian.little)
        ..setUint32(16, 480, Endian.little);
      final ticket = AuthorizationTicket(
        appId: 480,
        steamId: BigInt.from(1234),
        appTicket: app,
        eTicket: Uint8List.fromList([1, 2, 3]),
      );
      final file = File(p.join(temp.path, cw ? '480.cw' : 'tickets.txt'));
      await tester.runAsync(
        () => cw
            ? file.writeAsBytes(CwAuthorizationFile.encode(ticket))
            : file.writeAsString(ticket.exportText()),
      );

      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme(),
          home: Builder(
            builder: (context) => TestPage(
              child: TextButton(
                onPressed: () => importLibraryFiles(
                  context,
                  services,
                  sourcePaths: [file.path],
                ),
                child: const Text('Import ticket'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Import ticket'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await settle(tester);
      expect(find.byType(TicketPage), findsOneWidget);
      expect(find.text('Authorization'), findsWidgets);
      expect(find.text('AppID 480'), findsWidgets);
      expect(find.byKey(const ValueKey('apply-ticket')), findsOneWidget);
      expect(find.text('Use authorization'), findsNothing);
      expect(find.byKey(const ValueKey('import-ticket')), findsOneWidget);
      expect(find.byKey(const ValueKey('ticket-tools-menu')), findsOneWidget);
      expect(find.text('Ticket actions'), findsNothing);
      if (cw) expect(find.text('CloudRedirect CW 3.0'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ticket-tools-menu')));
      await settle(tester);
      expect(find.text('Export as CW file'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('restores the library, filters and personalized view from disk', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await services.library.setFavorite(20, true);
      final covers = Directory(services.paths.file('cache/covers'));
      await covers.create(recursive: true);
      for (final game in services.library.games) {
        final digest = sha256.convert(utf8.encode(game.imageUrl));
        await File('assets/branding/app.png')
            .copy(p.join(covers.path, 'network-$digest.img'));
      }
    });
    await mount(tester);
    await selectOption(tester, 'library-filter-menu', 'Enabled');
    expect(visibleIds(tester), {10});
    await selectScope(tester, 'Steam games');
    expect(visibleIds(tester), {20, 30});
    await selectOption(tester, 'library-filter-menu', 'Favorites');
    await selectView(tester, 'Cover view');
    await selectOption(
      tester,
      'library-view-menu',
      'Compact',
      submenu: 'Layout',
    );
    await selectOption(tester, 'library-view-menu', 'Large', submenu: 'Size');
    await selectOption(
      tester,
      'library-view-menu',
      'AppID descending',
      submenu: 'Sort',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      final paths = services.paths;
      await services.shutdown();
      services.dispose();
      services = AppServices(paths);
      await services.settings.load();
      await services.library.scan();
    });
    await mount(tester, width: 650, textScale: 1.5, desktopScrollbars: true);
    expect(find.text('Steam games'), findsOneWidget);
    expect(visibleIds(tester), {20});
    expect(find.byKey(const ValueKey('online-launch-20')), findsOneWidget);
    expect(find.byTooltip('Manage Shared Adventure'), findsNothing);
    expect(
      tester.getBottomLeft(find.byType(GameCoverImage)).dy,
      lessThan(tester.getTopLeft(find.text('Shared Adventure')).dy),
    );
    expect(
      services.settingsController.libraryLayout.value,
      LibraryLayout.compact,
    );
    expect(services.settingsController.librarySize.value, LibrarySize.large);
    await selectOption(tester, 'library-filter-menu', 'All');
    expect(visibleIds(tester).toList(), [30, 20]);
    await selectScope(tester, 'Lua library');
    expect(visibleIds(tester), {10});
    expect(find.byTooltip('Edit Lua'), findsNothing);
    expect(find.byType(ui.Switch), findsNothing);
    expect(find.byTooltip('Manage Lua Adventure'), findsNothing);
    await tester.tapAt(
      tester.getCenter(find.byType(GameCard)),
      buttons: kSecondaryMouseButton,
    );
    await settle(tester);
    final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
    final lua = menu.items.singleWhere((item) => item.label == 'Lua');
    expect(
      lua.subItems.map((item) => item.label),
      containsAll(['Edit Lua', 'Disable Lua']),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('only the incoming layout handles input during rapid changes', (
    tester,
  ) async {
    await mount(tester, desktopScrollbars: true);
    await tester.pumpWidget(
      app(disableAnimations: false, desktopScrollbars: true),
    );
    await settle(tester);
    final style = services.settingsController.libraryStyle;
    await tester.runAsync(() => style.set(LibraryStyle.list));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(GameCard), findsNWidgets(2));
    expect(find.byType(GameCard).hitTestable(), findsNothing);
    expect(find.byType(ui.ListRow).hitTestable(), findsNWidgets(2));

    await tester.runAsync(() => style.set(LibraryStyle.table));
    await settle(tester);
    expect(find.byType(GameCard), findsNothing);
    expect(find.byType(ui.ListRow), findsNothing);
    expect(find.byType(flapp.RecordTableRow).hitTestable(), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('toolbar switches view and search empty state', (tester) async {
    await mount(tester);
    await selectView(tester, 'List view');
    expect(find.byType(GameCard), findsNothing);
    expect(find.byType(ui.ListRow), findsNWidgets(2));
    expect(find.textContaining('Lua enabled'), findsNothing);
    expect(find.text('AppID 10 · Version pinned'), findsOneWidget);
    final firstTile = tester.getRect(find.byType(ui.ListRow).at(0));
    final secondTile = tester.getRect(find.byType(ui.ListRow).at(1));
    expect(secondTile.top - firstTile.bottom, closeTo(12, .1));

    await openSearch(tester);
    await tester.enterText(find.byType(TextField).first, 'no such game');
    await settle(tester);
    expect(find.text('No matching results'), findsOneWidget);
    expect(find.byType(ui.NullStatus), findsOneWidget);
    expect(find.byType(ui.ListRow), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('table builds visible games lazily and reaches the last game', (
    tester,
  ) async {
    late _MenuServices tableServices;
    await tester.runAsync(() async {
      tableServices = _MenuServices(AppPaths(p.join(temp.path, 'large-table')));
    });
    addTearDown(() async {
      await tableServices.shutdown();
      tableServices.dispose();
    });
    const count = 1500;
    tableServices.fixtureLibrary.entries = [
      for (var index = 0; index < count; index++)
        GameEntry(
          appId: 10000 + index,
          name: 'Bulk game ${index.toString().padLeft(4, '0')}',
          luaPath: p.join(temp.path, '${10000 + index}.lua'),
          isInstalled: true,
          playtimeMinutes: index,
        ),
    ];
    await mount(
      tester,
      width: 1100,
      desktopScrollbars: true,
      appServices: tableServices,
    );
    await selectView(tester, 'Table view');
    expect(find.byType(flapp.RecordTableFrame<GameEntry>), findsOneWidget);
    expect(find.byType(flapp.RecordTableRow).evaluate().length, lessThan(80));
    expect(find.text('Bulk game 0000'), findsOneWidget);
    expect(find.text('Bulk game 1499'), findsNothing);
    final header = find.text('Lua file');
    final headerTop = tester.getTopLeft(header).dy;
    expect(headerTop, greaterThanOrEqualTo(flapp.pageContentTopInset));
    final list = find.byKey(const PageStorageKey('library-0-table'));
    await tester.drag(list, const Offset(0, -500));
    await settle(tester);
    expect(tester.getTopLeft(header).dy, headerTop);
    final scrollable = tester.state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await settle(tester);
    expect(find.text('Bulk game 1499'), findsOneWidget);
    expect(find.text('Bulk game 0000'), findsNothing);
    expect(find.byType(flapp.RecordTableRow).evaluate().length, lessThan(80));
    expect(tester.getTopLeft(header).dy, headerTop);

    await selectOption(
      tester,
      'library-view-menu',
      'Name descending',
      submenu: 'Sort',
    );
    scrollable.position.jumpTo(0);
    await settle(tester);
    expect(find.text('Bulk game 1499'), findsOneWidget);
    expect(find.text('Bulk game 0000'), findsNothing);

    await openSearch(tester);
    await tester.enterText(find.byType(TextField).first, 'Bulk game 1499');
    await settle(tester);
    expect(find.byType(flapp.RecordTableRow), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(flapp.RecordTableRow),
        matching: find.text('Bulk game 1499'),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Manage Bulk game 1499'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('table keeps Lua selection, Steam actions and enlarged text', (
    tester,
  ) async {
    await mount(tester, width: 1100, textScale: 1.5, desktopScrollbars: true);
    await selectView(tester, 'Table view');
    expect(find.byType(flapp.RecordTableRow), findsNWidgets(2));
    expect(
      find.byWidgetPredicate((widget) => widget is RawScrollbar),
      findsOneWidget,
    );
    final luaRow = find.byKey(const ValueKey('library-table-row-10'));
    expect(
      find.descendant(of: luaRow, matching: find.text('Lua Adventure')),
      findsOneWidget,
    );
    expect(find.byTooltip('Edit Lua'), findsNWidgets(2));
    await tester.tap(find.text('Lua Adventure'));
    await settle(tester);
    expect(find.text('Detail 10'), findsOneWidget);
    Navigator.of(tester.element(find.text('Detail 10'))).pop();
    await settle(tester);

    await selectOption(
      tester,
      'library-view-menu',
      'Compact',
      submenu: 'Layout',
    );
    expect(find.text('Manage'), findsNothing);
    expect(find.byType(ui.Switch), findsNothing);
    expect(find.byTooltip('Edit Lua'), findsNothing);
    expect(find.text('Lua enabled'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('library-more-menu')));
    await settle(tester);
    final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
    menu.items.singleWhere((item) => item.label == 'Select').onPressed!();
    await tester.pump();
    Navigator.of(tester.element(find.byType(ui.PopupMenu))).pop();
    await settle(tester);
    await tester.tap(find.text('Lua Adventure'));
    await settle(tester);
    expect(find.text('Selected 1 / 2'), findsOneWidget);
    final selectedCheck = tester.widget<Checkbox>(
      find.descendant(of: luaRow, matching: find.byType(Checkbox)),
    );
    expect(selectedCheck.value, isTrue);
    await tester.tap(
      find.descendant(of: luaRow, matching: find.byType(Checkbox)),
    );
    await settle(tester);
    expect(find.text('Selected 0 / 2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('library-batch-select-all')));
    await settle(tester);
    expect(find.text('Selected 2 / 2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('library-batch-done')));
    await settle(tester);

    await selectScope(tester, 'Steam games');
    expect(find.text('Lua file'), findsNothing);
    expect(find.text('Playtime'), findsOneWidget);
    expect(find.text('Lua Adventure'), findsNothing);
    expect(find.text('Installed Adventure'), findsOneWidget);
    expect(find.byKey(const ValueKey('online-launch-20')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-launch-30')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('table uses existing lazy game rows in a narrow window', (
    tester,
  ) async {
    late _MenuServices tableServices;
    await tester.runAsync(() async {
      tableServices = _MenuServices(
        AppPaths(p.join(temp.path, 'compact-table')),
      );
    });
    addTearDown(() async {
      await tableServices.shutdown();
      tableServices.dispose();
    });
    tableServices.fixtureLibrary.entries = [
      for (final game in services.library.games)
        game.copyWith(playtimeMinutes: game.appId == 20 ? 150 : 90),
    ];
    final texts = lookupAppLocalizations(const Locale('en'));
    final luaPath = tableServices.fixtureLibrary.entries
        .singleWhere((game) => game.appId == 10)
        .luaPath!;
    await mount(
      tester,
      width: 1100,
      textScale: 1.5,
      desktopScrollbars: true,
      appServices: tableServices,
    );
    await selectView(tester, 'Table view');
    expect(find.byType(flapp.RecordTableRow), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(650, 1000);
    await settle(tester);
    expect(find.byType(flapp.RecordTableRow), findsNothing);
    expect(find.byType(ui.ListRow), findsNWidgets(2));
    expect(find.text('Lua Adventure'), findsOneWidget);
    expect(find.byTooltip('Edit Lua'), findsNWidgets(2));
    expect(find.textContaining(luaPath), findsOneWidget);
    expect(find.textContaining(texts.luaEnabled), findsOneWidget);
    expect(find.textContaining(texts.luaDisabled2), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) => widget is RawScrollbar),
      findsOneWidget,
    );
    final list = find.byKey(const PageStorageKey('library-0-table-compact'));
    expect(tester.getTopLeft(list).dy, flapp.pageContentTopInset);
    expect(tester.takeException(), isNull);

    await selectScope(tester, 'Steam games');
    expect(find.byType(flapp.RecordTableRow), findsNothing);
    expect(find.byType(ui.ListRow), findsNWidgets(2));
    expect(find.textContaining(luaPath), findsNothing);
    expect(find.textContaining(texts.playtimeHours('2.5')), findsOneWidget);
    expect(find.textContaining(texts.playtimeHours('1.5')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-launch-20')), findsOneWidget);
    expect(find.byKey(const ValueKey('online-launch-30')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('file verification requires installed Lua and confirmation', (
    tester,
  ) async {
    await mount(tester, initialTab: 1);
    final l10n = lookupAppLocalizations(const Locale('en'));

    List<ui.PopupMenuItem> manifestItems(int appId) {
      final card = find.byWidgetPredicate(
        (widget) => widget is GameCard && widget.game.appId == appId,
      );
      return tester
          .widget<ui.ContextMenuRegion>(
            find.ancestor(
              of: card,
              matching: find.byType(ui.ContextMenuRegion),
            ),
          )
          .menuBuilder!(tester.element(card))
          .singleWhere((item) => item.label == l10n.manifests)
          .subItems;
    }

    expect(
      manifestItems(30).map((item) => item.label),
      isNot(contains(l10n.validateGameFiles)),
    );
    final before = services.tasks.tasks.length;
    manifestItems(20)
        .singleWhere((item) => item.label == l10n.validateGameFiles)
        .onPressed!();
    await settle(tester);

    expect(find.byType(ui.AlertDialog), findsOneWidget);
    expect(
      find.text(l10n.gameValidationConfirmation('Shared Adventure')),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.cancel));
    await settle(tester);
    expect(services.tasks.tasks, hasLength(before));
    expect(find.byType(ui.AlertDialog), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Lua editor uses the editor toolbar layout', (tester) async {
    final library = _FakeLuaLibrary(services.paths, services.settings);
    addTearDown(library.dispose);
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TestApp(
        theme: appui.buildAppTheme(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: LuaEditorPage(
          library: library,
          game: const GameEntry(appId: 550, name: 'Fixture Lua'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('lua-editor-content')), findsOneWidget);
    expect(find.byKey(const ValueKey('lua-editor-tools')), findsOneWidget);
    expect(find.byKey(const ValueKey('lua-editor-save')), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    await tester.tap(find.byKey(const ValueKey('lua-editor-tools')));
    await tester.pumpAndSettle();
    expect(find.text('addappid(AppID)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
