import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:code_forge/code_forge.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/library/steam_account_picker.dart';
import 'package:fl_steam_lua/features/steam_protocol/steam_avatar.dart';
import 'package:fl_steam_lua/features/patching/goldberg_capabilities.dart';
import 'package:fl_steam_lua/features/patching/goldberg_game_settings.dart';
import 'package:fl_steam_lua/features/patching/goldberg_settings_page.dart';
import 'package:fl_steam_lua/features/patching/cw_authorization.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_config.dart';
import 'package:fl_steam_lua/features/patching/ticket_authorization.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

class _TicketRegistry extends Fake implements TicketRegistry {
  final tickets = <int, Uint8List>{};
  final reads = <int>[];

  @override
  Map<String, Uint8List?> read(int appId) {
    reads.add(appId);
    return {'ETicket': tickets[appId]};
  }
}

class _TicketFilePicker extends FilePicker {
  _TicketFilePicker(this.file);

  final File file;
  List<String>? requestedExtensions;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    requestedExtensions = allowedExtensions;
    return FilePickerResult([
      PlatformFile(name: p.basename(file.path), path: file.path, size: 0),
    ]);
  }
}

class _ObservedSettingsService extends GoldbergGameSettingsService {
  _ObservedSettingsService({
    required super.packageTemplateDirectory,
    super.backupDirectory,
  });

  final _preparedProfiles = <String, GoldbergGameSettings>{};
  List<String>? _preparedLocations;
  Future<GoldbergGameSettings>? saving;

  Future<void> prepare(String gameDirectory) async {
    _preparedProfiles[p.normalize(gameDirectory)] = await super.load(
      gameDirectory,
    );
  }

  Future<void> prepareLocations(String gameDirectory) async {
    _preparedLocations = await super.configurationLocations(gameDirectory);
  }

  @override
  Future<List<String>> configurationLocations(String gameDirectory) =>
      _preparedLocations == null
      ? super.configurationLocations(gameDirectory)
      : Future.value(_preparedLocations);

  @override
  Future<GoldbergGameSettings> load(String gameDirectory) {
    if (_preparedProfiles.remove(p.normalize(gameDirectory))
        case final profile?) {
      return Future.value(profile);
    }
    return super.load(gameDirectory);
  }

  @override
  Future<GoldbergGameSettings> save(
    GoldbergGameSettings settings, {
    Set<String>? dirtyPaths,
    GoldbergCapabilities capabilities = const GoldbergCapabilities.all(),
  }) => saving = super.save(
    settings,
    dirtyPaths: dirtyPaths,
    capabilities: capabilities,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory fixtureRoot;
  late Directory game;
  late Directory templates;
  late _ObservedSettingsService service;

  Future<void> writeTemplate(String path, String text) async {
    final file = File(p.joinAll([templates.path, ...p.posix.split(path)]));
    await file.parent.create(recursive: true);
    await file.writeAsString(text, encoding: utf8);
  }

  setUp(() async {
    final tempRoot = Directory('.temp/goldberg-settings-widget-tests');
    await tempRoot.create(recursive: true);
    fixtureRoot = (await tempRoot.createTemp('case-')).absolute;
    game = Directory(p.join(fixtureRoot.path, 'game'));
    templates = Directory(p.join(fixtureRoot.path, 'steam_settings.EXAMPLE'));
    await game.create(recursive: true);
    await templates.create(recursive: true);
    await writeTemplate(
      'configs.main.EXAMPLE.ini',
      '[main::general]\nsteam_deck=0\n[main::connectivity]\nlisten_port=47584\n',
    );
    await writeTemplate(
      'configs.user.EXAMPLE.ini',
      '[user::general]\naccount_name=gse orca\naccount_steamid=76561197960287930\nlanguage=english\n',
    );
    service = _ObservedSettingsService(
      packageTemplateDirectory: templates.path,
    );
    await service.prepare(game.path);
  });

  tearDown(() async {
    if (await fixtureRoot.exists()) await fixtureRoot.delete(recursive: true);
  });

  Future<void> openPage(
    WidgetTester tester, {
    List<SteamLocalAccount> accounts = const [],
    int? appId = 440,
    String? preferredLanguage = 'english',
    String? steamLanguage = 'schinese',
    GoldbergCapabilities capabilities = const GoldbergCapabilities.all(),
    List<String>? configurationLocations,
    List<Widget> toolbarActions = const [],
    List<Widget> Function(Future<bool> Function())? toolbarActionsBuilder,
    VoidCallback? backAction,
    bool embedded = false,
    ValueNotifier<bool>? busyState,
    TicketRegistry? ticketRegistry,
  }) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget buildPage(bool busy) => GoldbergGameSettingsPage(
      service: service,
      gameDirectory: game.path,
      gameName: 'Test game',
      steamAccounts: accounts,
      gameAppId: appId,
      preferredLanguage: preferredLanguage,
      steamLanguage: steamLanguage,
      capabilities: capabilities,
      configurationLocations: configurationLocations,
      toolbarActions: toolbarActions,
      toolbarActionsBuilder: toolbarActionsBuilder,
      backAction: backAction,
      busy: busy,
      ticketRegistry: ticketRegistry ?? _TicketRegistry(),
    );
    final page = busyState == null
        ? buildPage(false)
        : ValueListenableBuilder<bool>(
            valueListenable: busyState,
            builder: (_, busy, _) => buildPage(busy),
          );
    await tester.pumpWidget(
      TestApp(
        theme: appui.buildAppTheme(),
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        builder: (_, child) => flapp.StatusManager(
          topOffset: appui.windowHeaderHeight + ui.pageToolbarHeight,
          child: child!,
        ),
        home: embedded
            ? page
            : Builder(
                builder: (context) => TestPage(
                  child: Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push<void>(
                        appui.buildAppPageRoute<void>(
                          context: context,
                          builder: (_) => page,
                        ),
                      ),
                      child: const Text('Open Goldberg settings'),
                    ),
                  ),
                ),
              ),
      ),
    );
    if (!embedded) await tester.tap(find.text('Open Goldberg settings'));
    await tester.pumpAndSettle();
  }

  Future<void> chooseCategory(WidgetTester tester, String name) async {
    await tester.ensureVisible(find.byKey(ValueKey('goldberg-category-$name')));
    await tester.tap(find.byKey(ValueKey('goldberg-category-$name')));
    await tester.pumpAndSettle();
  }

  Future<String> chooseFile(WidgetTester tester, String path) async {
    await tester.tap(find.byKey(const ValueKey('goldberg-file-choose')));
    await tester.pumpAndSettle();
    final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
    final item = menu.items.singleWhere((item) => item.subtitle == path);
    expect(item.label, isNot(path));
    final label = find.text(item.label).last;
    await tester.ensureVisible(label);
    await tester.tap(label);
    await tester.pumpAndSettle();
    return item.label;
  }

  Finder saveButton() => find.byKey(const ValueKey('goldberg-manager-save'));

  Future<void> save(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.tap(saveButton());
      await service.saving!;
    });
    await tester.pumpAndSettle();
  }

  Future<void> openTicketSheet(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('goldberg-get-ticket'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('goldberg-ticket-sheet')), findsOneWidget);
  }

  Future<void> waitForTicketRead(WidgetTester tester) async {
    final sheet = find.byKey(const ValueKey('goldberg-ticket-sheet'));
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.pump();
      if (!tester.widget<flapp.SideSheetScaffold>(sheet).isLoading) {
        await tester.pumpAndSettle();
        return;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    expect(tester.widget<flapp.SideSheetScaffold>(sheet).isLoading, isFalse);
  }

  AuthorizationTicket makeTicket(int appId) {
    final ownership = Uint8List(24);
    ByteData.sublistView(ownership)
      ..setUint64(8, 76561197960265770, Endian.little)
      ..setUint32(16, appId, Endian.little);
    return AuthorizationTicket.fromPayload(
      appId: appId,
      appTicket: ownership,
      eTicket: Uint8List.fromList([0, 1, 128, 255, 42]),
    );
  }

  Finder languageRow() =>
      find.byKey(const ValueKey('goldberg-field-user::general\u0000language'));

  Future<void> selectLanguageSource(
    WidgetTester tester,
    String label,
    String value,
  ) async {
    await tester.ensureVisible(languageRow());
    await tester.tap(
      find.descendant(of: languageRow(), matching: find.byType(TextButton)),
    );
    await tester.pumpAndSettle();
    final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
    final source = menu.items.singleWhere((item) => item.label == label);
    expect(source.subtitle, value);
    expect(source.onPressed, isNotNull);
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    expect(
      tester.widget<flapp.FormRowSelect<String>>(languageRow()).value,
      value,
    );
  }

  Rect expectFileNameVisible(WidgetTester tester, String name) {
    final selector = find.byKey(const ValueKey('goldberg-file-selector'));
    expect(tester.widget(selector), isA<ui.TonalButtonGroup>());
    final label = find.descendant(
      of: selector,
      matching: find.byKey(const ValueKey('goldberg-current-file')),
    );
    expect(label, findsOneWidget);
    expect(tester.widget<Text>(label).data, name);
    expect(
      find.ancestor(of: label, matching: find.byType(ui.PopupAnchor)),
      findsNothing,
    );
    final bounds = tester.getRect(label);
    expect(bounds.width, greaterThan(0));
    expect(bounds.height, greaterThan(0));
    for (
      RenderObject? object = tester.renderObject(label);
      object != null;
      object = object.parent
    ) {
      if (object is RenderOpacity) {
        expect(object.opacity, greaterThan(.99));
      } else if (object is RenderAnimatedOpacity) {
        expect(object.opacity.value, greaterThan(.99));
      } else if (object is RenderOffstage) {
        expect(object.offstage, isFalse);
      }
    }
    return bounds;
  }

  testWidgets(
    'business file names stay visible and configuration help preserves the draft',
    (tester) async {
      await openPage(tester, preferredLanguage: null, steamLanguage: null);
      await chooseCategory(tester, 'app');
      final appName = tester
          .widget<Text>(find.byKey(const ValueKey('goldberg-current-file')))
          .data!;
      expect(appName, 'Application and DLCs');
      final before = expectFileNameVisible(tester, appName);
      final choose = find.byKey(const ValueKey('goldberg-file-choose'));
      expect(tester.widget(choose), isA<IconButton>());

      await tester.tap(choose);
      await tester.pumpAndSettle();
      final menu = tester.widget<ui.PopupMenu>(find.byType(ui.PopupMenu));
      final application = menu.items.singleWhere(
        (item) => item.subtitle == 'configs.app.ini',
      );
      expect(application.label, appName);
      expect(application.checked, isTrue);
      final branches = menu.items.singleWhere(
        (item) => item.subtitle == 'branches.json',
      );
      expect(branches.label, 'Game branches');
      expect(expectFileNameVisible(tester, appName), before);
      Navigator.of(tester.element(find.byType(ui.PopupMenu))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ui.PopupMenu), findsNothing);
      expect(expectFileNameVisible(tester, appName), before);

      await chooseFile(tester, 'branches.json');
      final after = expectFileNameVisible(tester, branches.label);
      await tester.tap(choose);
      await tester.pumpAndSettle();
      expect(expectFileNameVisible(tester, branches.label), after);
      Navigator.of(tester.element(find.byType(ui.PopupMenu))).pop();
      await tester.pumpAndSettle();
      expect(expectFileNameVisible(tester, branches.label), after);

      await chooseCategory(tester, 'main');
      await tester.tap(find.text('Text'));
      await tester.pumpAndSettle();
      const draft =
          '# Preserve this draft\n[main::general]\nsteam_deck=1\nunknown_key=keep\n';
      final editor = tester
          .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
          .controller;
      editor.text = draft;
      await tester.pump();
      await tester.tap(find.text('Visual'));
      await tester.pumpAndSettle();
      final field = find.byKey(
        const ValueKey('goldberg-field-main::general\u0000steam_deck'),
      );
      final help = tester.widget<flapp.FormRow>(field).help;
      expect(help, isNotNull);
      expect(help, isNotEmpty);
      final info = find.descendant(
        of: field,
        matching: find.byType(ui.Tooltip),
      );
      expect(info, findsOneWidget);
      expect(tester.widget<ui.Tooltip>(info).message, help);
      final toggle = find.descendant(
        of: field,
        matching: find.byType(ui.Switch),
      );
      expect(tester.widget<ui.Switch>(toggle).value, isTrue);
      await tester.tap(info);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text(help!), findsOneWidget);
      expect(tester.widget<ui.Switch>(toggle).value, isTrue);
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNotNull);
      RawTooltip.dismissAllToolTips();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Text'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('goldberg-format-help')));
      await tester.pumpAndSettle();
      expect(find.byType(flapp.SideSheetScaffold), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is SelectableText && widget.data == 'configs.main.ini',
        ),
        findsOneWidget,
      );
      expect(service.saving, isNull);
      await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
      await tester.pumpAndSettle();
      expect(find.byType(flapp.SideSheetScaffold), findsNothing);
      expect(
        tester
            .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
            .controller
            .text,
        draft,
      );
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNotNull);
      expect(
        Directory(p.join(game.path, 'steam_settings')).existsSync(),
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('raw and visual modes share one draft and save it once', (
    tester,
  ) async {
    await openPage(tester, preferredLanguage: null, steamLanguage: null);
    expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);

    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    final editorFinder = find.byType(flapp.CommonCodeEditor);
    expect(editorFinder, findsOneWidget);
    final rawBounds = tester.getRect(
      find.byKey(const ValueKey('goldberg-editor-fade')),
    );
    final fileBounds = tester.getRect(
      find.byKey(const ValueKey('goldberg-file-selector')),
    );
    final modeBounds = tester.getRect(
      find.byWidgetPredicate((widget) => widget is ui.SegmentedControl<bool>),
    );
    expect(rawBounds.left, closeTo(fileBounds.left, .5));
    expect(rawBounds.right, closeTo(modeBounds.right, .5));
    final rawSurface = find.byKey(const ValueKey('goldberg-raw-surface'));
    expect(
      tester.widget<ClipRSuperellipse>(rawSurface).borderRadius,
      ui.AppRadius.xl,
    );
    expect(
      tester.widget<ClipRSuperellipse>(rawSurface).clipBehavior,
      Clip.antiAlias,
    );
    expect(tester.getRect(rawSurface), rawBounds);
    final editor = tester
        .widget<flapp.CommonCodeEditor>(editorFinder)
        .controller;
    editor.text = '[main::general]\nsteam_deck=1\n';
    await tester.pump();

    expect(tester.widget<IconButton>(saveButton()).onPressed, isNotNull);
    expect(
      Directory(p.join(game.path, 'steam_settings')).existsSync(),
      isFalse,
    );

    await tester.tap(find.text('Visual'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(
        const ValueKey('goldberg-field-main::general\u0000steam_deck'),
      ),
      findsOneWidget,
    );
    expect(tester.widget<IconButton>(saveButton()).onPressed, isNotNull);

    await save(tester);
    final saved = File(p.join(game.path, 'steam_settings', 'configs.main.ini'))
        .readAsStringSync(encoding: utf8);
    expect(saved, contains('steam_deck=1'));
    expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('local account picker stages name and Steam64 before saving', (
    tester,
  ) async {
    const account = SteamLocalAccount(
      steamId: '76561198000000000',
      accountName: 'local_user',
      personaName: 'Local Persona',
    );
    await openPage(tester, accounts: const [account]);
    await chooseCategory(tester, 'user');

    await tester.tap(
      find.byKey(const ValueKey('goldberg-select-local-account-account_name')),
    );
    await tester.pumpAndSettle();
    final accountId = account.accountId;
    await tester.tap(find.byKey(ValueKey('steam-account-option-$accountId')));
    await tester.pumpAndSettle();

    final settingsDirectory = Directory(p.join(game.path, 'steam_settings'));
    expect(settingsDirectory.existsSync(), isFalse);
    await save(tester);
    final saved = File(p.join(settingsDirectory.path, 'configs.user.ini'))
        .readAsStringSync(encoding: utf8);
    expect(saved, contains('account_name=Local Persona'));
    expect(saved, contains('account_steamid=76561198000000000'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets(
    'registry ticket selection fills a draft only after confirmation',
    (tester) async {
      final userFile = File(
        p.join(game.path, 'steam_settings', 'configs.user.ini'),
      );
      const original =
          '# Keep user settings.\n[user::general]\naccount_name=Keep user\n'
          'account_steamid=76561198000000000\nticket=manual-ticket\n'
          '[custom]\nvalue=keep\n';
      userFile.parent.createSync(recursive: true);
      userFile.writeAsStringSync(original, encoding: utf8);
      File(p.join(userFile.parent.path, 'steam_appid.txt'))
          .writeAsStringSync('480\n', encoding: utf8);
      await tester.runAsync(() => service.prepare(game.path));
      final registry = _TicketRegistry();
      await openPage(
        tester,
        ticketRegistry: registry,
        preferredLanguage: null,
        steamLanguage: null,
      );
      await chooseCategory(tester, 'user');
      await openTicketSheet(tester);
      final read = find.byKey(const ValueKey('goldberg-ticket-registry'));
      final fill = find.byKey(const ValueKey('goldberg-ticket-fill'));
      await tester.tap(read);
      await tester.pumpAndSettle();
      final sheet = find.byKey(const ValueKey('goldberg-ticket-sheet'));
      final message = tester.element(sheet).l10n.goldbergTicketNotFound(480);
      expect(find.text(message), findsOneWidget);
      expect(
        find.descendant(of: sheet, matching: find.text(message)),
        findsNothing,
      );
      expect(tester.widget<ui.TonalButton>(fill).onPressed, isNull);

      final bytes = Uint8List.fromList([0, 1, 128, 255, 42]);
      registry.tickets[480] = bytes;
      await tester.tap(read);
      await tester.pumpAndSettle();
      expect(tester.widget<ui.TonalButton>(fill).onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
      expect(userFile.readAsStringSync(encoding: utf8), original);

      await openTicketSheet(tester);
      await tester.tap(read);
      await tester.pumpAndSettle();
      await tester.tap(fill);
      await tester.pumpAndSettle();
      expect(registry.reads, [480, 480, 480]);
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNotNull);
      expect(userFile.readAsStringSync(encoding: utf8), original);
      await save(tester);
      expect(
        userFile.readAsStringSync(encoding: utf8),
        original.replaceFirst(
          'ticket=manual-ticket',
          'ticket=${base64Encode(bytes)}',
        ),
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('selected TXT authorization file stages its encrypted ticket', (
    tester,
  ) async {
    final authorization = makeTicket(440);
    final file = File(p.join(fixtureRoot.path, 'tickets.txt'))
      ..writeAsStringSync(authorization.exportText(), encoding: utf8);
    final picker = _TicketFilePicker(file);
    FilePicker? previousPicker;
    try {
      previousPicker = FilePicker.platform;
    } catch (_) {
      previousPicker = null;
    }
    FilePicker.platform = picker;
    addTearDown(() {
      if (previousPicker != null) {
        FilePicker.platform = previousPicker;
      } else {
        FilePicker.platform = FilePickerWindows();
      }
    });
    await openPage(tester, preferredLanguage: null, steamLanguage: null);
    await chooseCategory(tester, 'user');
    await openTicketSheet(tester);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('goldberg-ticket-file')));
      await tester.pump();
    });
    await waitForTicketRead(tester);
    expect(picker.requestedExtensions, authorizationTicketExtensions);
    expect(
      tester
          .widget<ui.TonalButton>(
            find.byKey(const ValueKey('goldberg-ticket-fill')),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const ValueKey('goldberg-ticket-fill')));
    await tester.pumpAndSettle();
    final userFile = File(
      p.join(game.path, 'steam_settings', 'configs.user.ini'),
    );
    expect(userFile.existsSync(), isFalse);
    await save(tester);
    expect(
      userFile.readAsStringSync(encoding: utf8),
      contains('ticket=${base64Encode(authorization.eTicket)}'),
    );
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets(
    'dropped CW authorization must match the game and saves to the selected location',
    (tester) async {
      final nested = Directory(p.join(game.path, 'Plugins'))..createSync();
      final rootFile = File(
        p.join(game.path, 'steam_settings', 'configs.user.ini'),
      );
      rootFile.parent.createSync(recursive: true);
      const rootText = '[user::general]\nticket=root-ticket\n';
      rootFile.writeAsStringSync(rootText, encoding: utf8);
      await tester.runAsync(() => service.prepare(nested.path));
      final wrongFile = File(p.join(fixtureRoot.path, 'other.cw'))
        ..writeAsBytesSync(CwAuthorizationFile.encode(makeTicket(480)));
      final authorization = makeTicket(440);
      final matchingFile = File(p.join(fixtureRoot.path, 'matching.cw'))
        ..writeAsBytesSync(CwAuthorizationFile.encode(authorization));
      await openPage(
        tester,
        configurationLocations: [nested.path],
        preferredLanguage: null,
        steamLanguage: null,
      );
      await chooseCategory(tester, 'user');
      await openTicketSheet(tester);
      Future<void> drop(File file) async {
        final target = tester.widget<DropTarget>(find.byType(DropTarget));
        await tester.runAsync(() async {
          target.onDragDone!(
            DropDoneDetails(
              files: [DropItemFile(file.path)],
              localPosition: Offset.zero,
              globalPosition: Offset.zero,
            ),
          );
          await tester.pump();
        });
        await waitForTicketRead(tester);
      }

      await drop(wrongFile);
      final sheet = find.byKey(const ValueKey('goldberg-ticket-sheet'));
      final message = tester
          .element(sheet)
          .l10n
          .goldbergTicketAppIdMismatch(440, 480);
      expect(find.text(message), findsOneWidget);
      expect(
        find.descendant(of: sheet, matching: find.text(message)),
        findsNothing,
      );
      final fill = find.byKey(const ValueKey('goldberg-ticket-fill'));
      expect(tester.widget<ui.TonalButton>(fill).onPressed, isNull);
      await drop(matchingFile);
      expect(tester.widget<ui.TonalButton>(fill).onPressed, isNotNull);
      await tester.tap(fill);
      await tester.pumpAndSettle();
      final nestedFile = File(
        p.join(nested.path, 'steam_settings', 'configs.user.ini'),
      );
      expect(nestedFile.existsSync(), isFalse);
      await save(tester);
      expect(
        nestedFile.readAsStringSync(encoding: utf8),
        contains('ticket=${base64Encode(authorization.eTicket)}'),
      );
      expect(rootFile.readAsStringSync(encoding: utf8), rootText);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('AppID shortcut updates the visible draft and persists on save', (
    tester,
  ) async {
    await openPage(tester, preferredLanguage: null, steamLanguage: null);
    await chooseCategory(tester, 'metadata');
    await chooseFile(tester, 'steam_appid.txt');

    await tester.tap(
      find.byKey(const ValueKey('goldberg-fill-current-app-id')),
    );
    await tester.pump();
    final appIdField = tester.widget<flapp.FormRowTextField>(
      find.byKey(const ValueKey('goldberg-app-id-value')),
    );
    expect(appIdField.controller?.text, '440');
    expect(
      File(p.join(game.path, 'steam_settings', 'steam_appid.txt')).existsSync(),
      isFalse,
    );

    await save(tester);
    expect(
      File(p.join(game.path, 'steam_settings', 'steam_appid.txt'))
          .readAsStringSync(encoding: utf8),
      '440\n',
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets(
    'tool and Steam language shortcuts stage and save the selection',
    (tester) async {
      await openPage(
        tester,
        preferredLanguage: 'english',
        steamLanguage: 'schinese',
      );
      await chooseCategory(tester, 'user');
      final texts = localizationsFor('en');
      await selectLanguageSource(
        tester,
        texts.goldbergManagerUseGameLanguage,
        'schinese',
      );
      expect(
        File(p.join(game.path, 'steam_settings', 'configs.user.ini'))
            .existsSync(),
        isFalse,
      );
      await tester.tap(find.text('Text'));
      await tester.pumpAndSettle();
      final editor = tester.widget<flapp.CommonCodeEditor>(
        find.byType(flapp.CommonCodeEditor),
      );
      expect(editor.controller.text, contains('language=schinese'));

      await tester.tap(find.text('Visual'));
      await tester.pumpAndSettle();
      await selectLanguageSource(
        tester,
        texts.goldbergManagerUseConfiguredToolLanguage,
        'english',
      );
      await save(tester);
      final saved = File(
        p.join(game.path, 'steam_settings', 'configs.user.ini'),
      ).readAsStringSync(encoding: utf8);
      expect(saved, contains('language=english'));
      expect(
        tester.widget<flapp.FormRowSelect<String>>(languageRow()).value,
        'english',
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('category and toolbar search filter settings and file choices', (
    tester,
  ) async {
    await openPage(tester, preferredLanguage: null, steamLanguage: null);
    expect(find.byKey(const ValueKey('goldberg-current-file')), findsOneWidget);
    await chooseCategory(tester, 'user');
    final userName = tester
        .widget<Text>(find.byKey(const ValueKey('goldberg-current-file')))
        .data!;

    await tester.tap(find.byKey(const ValueKey('toolbar-search-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'configs.user');
    await tester.pumpAndSettle();
    expectFileNameVisible(tester, userName);
    final navigation = tester
        .widget<flapp.SidebarNavigationList<GoldbergSettingsCategory>>(
          find.byWidgetPredicate(
            (widget) =>
                widget is flapp.SidebarNavigationList<GoldbergSettingsCategory>,
          ),
        );
    expect(navigation.items.map((item) => item.value), [
      GoldbergSettingsCategory.user,
    ]);
    await tester.enterText(find.byType(TextField).last, 'no-matching-file');
    await tester.pumpAndSettle();
    expect(find.text('No matching settings files'), findsWidgets);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('close asks before discarding a dirty draft', (tester) async {
    await openPage(tester, preferredLanguage: null, steamLanguage: null);
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    final editor = tester.widget<flapp.CommonCodeEditor>(
      find.byType(flapp.CommonCodeEditor),
    );
    editor.controller.text = '[main::general]\nsteam_deck=1\n';
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('goldberg-manager-close')));
    await tester.pumpAndSettle();
    expect(find.text('Discard unsaved changes?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(GoldbergGameSettingsPage), findsOneWidget);
    expect(tester.widget<IconButton>(saveButton()).onPressed, isNotNull);

    await tester.tap(find.byKey(const ValueKey('goldberg-manager-close')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard and continue'));
    await tester.pumpAndSettle();
    expect(find.byType(GoldbergGameSettingsPage), findsNothing);
    expect(
      Directory(p.join(game.path, 'steam_settings')).existsSync(),
      isFalse,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('invalid raw INI stays editable and cannot be saved', (
    tester,
  ) async {
    await openPage(tester, preferredLanguage: null, steamLanguage: null);
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    final controller = tester
        .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
        .controller;
    controller.text = '[main::general\nsteam_deck=1\n';
    await tester.pump();

    await tester.tap(find.text('Visual'));
    await tester.pumpAndSettle();
    expect(find.byType(flapp.CommonCodeEditor), findsOneWidget);
    expect(controller.text, '[main::general\nsteam_deck=1\n');

    await tester.tap(saveButton());
    await tester.pumpAndSettle();
    expect(service.saving, isNull);
    expect(
      Directory(p.join(game.path, 'steam_settings')).existsSync(),
      isFalse,
    );
    final texts = tester.element(find.byType(GoldbergGameSettingsPage)).l10n;
    expect(find.text(texts.invalidInputHint), findsOneWidget);
    expect(find.text(texts.details), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('location selector saves raw edits only to nested settings', (
    tester,
  ) async {
    final nested = Directory(p.join(game.path, 'Game_Data', 'Plugins'))
      ..createSync(recursive: true);
    File(p.join(game.path, 'steam_api.dll')).writeAsBytesSync([0]);
    File(p.join(nested.path, 'steam_api.dll')).writeAsBytesSync([0]);
    final rootSettings = File(
      p.join(game.path, 'steam_settings', 'configs.user.ini'),
    );
    rootSettings.parent.createSync(recursive: true);
    const rootText = '[user::general]\naccount_name=Root User\n';
    rootSettings.writeAsStringSync(rootText, encoding: utf8);
    final nestedSettings = File(
      p.join(nested.path, 'steam_settings', 'configs.user.ini'),
    );
    nestedSettings.parent.createSync(recursive: true);
    const nestedText =
        '[user::general]\naccount_name=Nested User\nunknown_key=keep\n';
    nestedSettings.writeAsStringSync(nestedText, encoding: utf8);
    await tester.runAsync(() async {
      await service.prepare(game.path);
      await service.prepare(nested.path);
      await service.prepareLocations(game.path);
    });

    await openPage(tester, preferredLanguage: null, steamLanguage: null);
    await chooseCategory(tester, 'user');
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
          .controller
          .text,
      rootText,
    );

    await tester.tap(find.byKey(const ValueKey('goldberg-location-selector')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(p.relative(nested.path, from: game.path)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    final controller = tester
        .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
        .controller;
    expect(controller.text, nestedText);
    final changedText = nestedText.replaceFirst(
      'Nested User',
      'Nested Edited User',
    );
    controller.text = changedText;
    await tester.pump();
    expect(nestedSettings.readAsStringSync(encoding: utf8), nestedText);

    await save(tester);
    expect(nestedSettings.readAsStringSync(encoding: utf8), changedText);
    expect(rootSettings.readAsStringSync(encoding: utf8), rootText);
    expect(
      File(p.join(nested.path, 'steam_settings', 'configs.main.ini'))
          .existsSync(),
      isFalse,
    );
    expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('INI entry form adds and deletes a DLC after correcting port', (
    tester,
  ) async {
    await openPage(tester, preferredLanguage: null, steamLanguage: null);
    await chooseCategory(tester, 'app');
    await tester.tap(find.byKey(const ValueKey('goldberg-add-ini-entry')));
    await tester.pumpAndSettle();
    final form = find.byType(flapp.FormPage);
    expect(form, findsOneWidget);
    Finder entryInput(String label) => find.descendant(
      of: find.descendant(
        of: form,
        matching: find.byWidgetPredicate(
          (widget) => widget is flapp.FormRow && widget.title == label,
        ),
      ),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(entryInput('Section'), 'app::dlcs');
    await tester.enterText(entryInput('Key'), '12345');
    await tester.enterText(entryInput('Value'), 'My DLC');
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();
    expect(form, findsNothing);
    final dlcRow = find.byKey(
      const ValueKey('goldberg-field-app::dlcs\u000012345'),
    );
    await tester.ensureVisible(dlcRow);
    expect(dlcRow, findsOneWidget);
    final dlcValue = find.descendant(
      of: dlcRow,
      matching: find.byType(TextFormField),
    );
    expect(tester.widget<TextFormField>(dlcValue).controller?.text, 'My DLC');
    final appSettings = File(
      p.join(game.path, 'steam_settings', 'configs.app.ini'),
    );
    expect(appSettings.existsSync(), isFalse);

    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    final raw = tester
        .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
        .controller
        .text;
    expect(raw, contains('[app::dlcs]'));
    expect(
      RegExp(r'^12345=My DLC$', multiLine: true).allMatches(raw),
      hasLength(1),
    );
    await tester.tap(find.text('Visual'));
    await tester.pumpAndSettle();

    await chooseCategory(tester, 'main');
    final port = find.byKey(
      const ValueKey('goldberg-value-main::connectivity\u0000listen_port'),
    );
    await tester.scrollUntilVisible(
      port,
      400,
      scrollable: find
          .descendant(
            of: find.byKey(
              const ValueKey(('goldberg-visual', 'configs.main.ini')),
            ),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final portInput = find.descendant(
      of: port,
      matching: find.byType(TextFormField),
    );
    await tester.enterText(portInput, '70000');
    await tester.pump();
    await tester.tap(saveButton());
    await tester.pumpAndSettle();
    expect(service.saving, isNull);
    expect(appSettings.existsSync(), isFalse);
    final texts = tester.element(find.byType(GoldbergGameSettingsPage)).l10n;
    expect(find.text(texts.invalidInputHint), findsOneWidget);
    expect(find.text(texts.details), findsOneWidget);

    await tester.ensureVisible(port);
    await tester.enterText(portInput, '47585');
    await tester.pump();
    await save(tester);
    final saved = appSettings.readAsStringSync(encoding: utf8);
    expect(saved, contains('[app::dlcs]'));
    expect(
      RegExp(r'^12345=My DLC$', multiLine: true).allMatches(saved),
      hasLength(1),
    );
    expect(
      File(p.join(game.path, 'steam_settings', 'configs.main.ini'))
          .readAsStringSync(encoding: utf8),
      contains('listen_port=47585'),
    );
    await chooseCategory(tester, 'app');
    await tester.ensureVisible(dlcRow);
    expect(tester.widget<TextFormField>(dlcValue).controller?.text, 'My DLC');
    expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
    await tester.tap(
      find.descendant(of: dlcRow, matching: find.byTooltip('Delete')),
    );
    await tester.pumpAndSettle();
    expect(dlcRow, findsNothing);
    expect(appSettings.readAsStringSync(encoding: utf8), saved);
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
          .controller
          .text,
      isNot(contains('12345=')),
    );
    await save(tester);
    expect(
      appSettings.readAsStringSync(encoding: utf8),
      isNot(contains('12345=')),
    );
    expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets(
    'single-player settings keep disabled categories visible and reject raw and dynamic LAN edits',
    (tester) async {
      await openPage(
        tester,
        capabilities: const GoldbergCapabilities.fromBuild(
          OfflinePatchBuild.regular,
        ),
      );
      final texts = localizationsFor('en');
      final navigation = tester
          .widget<flapp.SidebarNavigationList<GoldbergSettingsCategory>>(
            find.byKey(const ValueKey('goldberg-category-navigation')),
          );
      for (final category in [
        GoldbergSettingsCategory.overlay,
        GoldbergSettingsCategory.network,
      ]) {
        final item = navigation.items.singleWhere(
          (item) => item.value == category,
        );
        expect(item.enabled, isFalse);
        expect(item.disabledTooltip, texts.offlinePatchUnsupportedFeature);
      }
      await tester.tap(find.byKey(const ValueKey('goldberg-category-overlay')));
      await tester.pumpAndSettle();
      expect(find.text(texts.offlinePatchUnsupportedFeature), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('goldberg-current-file')))
            .data,
        'Main configuration',
      );
      RawTooltip.dismissAllToolTips();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('toolbar-search-button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'connectivity');
      await tester.pumpAndSettle();
      final port = find.byKey(
        const ValueKey('goldberg-value-main::connectivity\u0000listen_port'),
      );
      await tester.ensureVisible(port);
      expect(
        tester
            .widget<flapp.FormRowTextField>(
              find.descendant(
                of: port,
                matching: find.byType(flapp.FormRowTextField),
              ),
            )
            .enabled,
        isFalse,
      );
      final offline = find.byKey(
        const ValueKey('goldberg-field-main::connectivity\u0000offline'),
      );
      expect(
        tester
            .widget<ui.Switch>(
              find.descendant(of: offline, matching: find.byType(ui.Switch)),
            )
            .onChanged,
        isNotNull,
      );

      // Search owns the toolbar while active. Clear it and traverse away
      // before using the normal app-bar Save action later in the test.
      await tester.tap(find.byTooltip(texts.clear));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('goldberg-add-ini-entry')),
      );
      await tester.tap(find.byKey(const ValueKey('goldberg-add-ini-entry')));
      await tester.pumpAndSettle();
      final form = find.byType(flapp.FormPage);
      Finder entryInput(String label) => find.descendant(
        of: find.descendant(
          of: form,
          matching: find.byWidgetPredicate(
            (widget) => widget is flapp.FormRow && widget.title == label,
          ),
        ),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(entryInput('Section'), 'MAIN::CONNECTIVITY');
      await tester.enterText(entryInput('Key'), 'LISTEN_PORT');
      await tester.enterText(entryInput('Value'), '47585');
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();
      expect(form, findsOneWidget);
      expect(find.text(texts.offlinePatchUnsupportedFeature), findsOneWidget);
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Text'));
      await tester.pumpAndSettle();
      final editor = tester
          .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
          .controller;
      const restrictedDraft =
          '[main::general]\nsteam_deck=1\n'
          '[main::connectivity]\nlisten_port=47585\n';
      editor.text = restrictedDraft;
      await tester.pump();
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNotNull);
      await tester.tap(saveButton());
      await tester.pumpAndSettle();
      expect(service.saving, isNull);
      expect(editor.text, restrictedDraft);
      expect(
        find.textContaining(texts.offlinePatchUnsupportedFeature),
        findsOneWidget,
      );
      expect(
        Directory(p.join(game.path, 'steam_settings')).existsSync(),
        isFalse,
      );

      await tester.tap(find.text('Visual'));
      await tester.pumpAndSettle();
      expect(find.byType(flapp.CommonCodeEditor), findsOneWidget);
      expect(editor.text, restrictedDraft);
      editor.text = '[main::general]\nsteam_deck=1\n';
      await tester.pump();
      await save(tester);
      expect(
        File(p.join(game.path, 'steam_settings', 'configs.main.ini'))
            .readAsStringSync(encoding: utf8),
        '[main::general]\nsteam_deck=1\n',
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'supplied active location is the default and the game root mirror is omitted',
    (tester) async {
      final nested = Directory(p.join(game.path, 'Game_Data', 'Plugins'))
        ..createSync(recursive: true);
      final rootFile = File(
        p.join(game.path, 'steam_settings', 'configs.main.ini'),
      );
      rootFile.parent.createSync(recursive: true);
      const rootText = '[main::general]\nsteam_deck=0\n';
      rootFile.writeAsStringSync(rootText, encoding: utf8);
      final nestedFile = File(
        p.join(nested.path, 'steam_settings', 'configs.main.ini'),
      );
      nestedFile.parent.createSync(recursive: true);
      const nestedText = '[main::general]\nsteam_deck=1\n';
      nestedFile.writeAsStringSync(nestedText, encoding: utf8);
      await tester.runAsync(() async {
        await service.prepare(game.path);
        await service.prepare(nested.path);
      });

      await openPage(tester, configurationLocations: [nested.path]);
      expect(
        find.byKey(const ValueKey('goldberg-location-selector')),
        findsNothing,
      );
      await tester.tap(find.text('Text'));
      await tester.pumpAndSettle();
      final editor = tester
          .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
          .controller;
      expect(editor.text, nestedText);
      expect(rootFile.readAsStringSync(encoding: utf8), rootText);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'a discovered nested API location becomes the default without a root mirror',
    (tester) async {
      final nested = Directory(p.join(game.path, 'Game_Data', 'Plugins'))
        ..createSync(recursive: true);
      final nestedFile = File(
        p.join(nested.path, 'steam_settings', 'configs.main.ini'),
      );
      nestedFile.parent.createSync(recursive: true);
      const nestedText = '[main::general]\nsteam_deck=1\n';
      nestedFile.writeAsStringSync(nestedText, encoding: utf8);
      File(p.join(nested.path, 'steam_api.dll')).writeAsBytesSync([0]);
      await tester.runAsync(() async {
        await service.prepare(nested.path);
        await service.prepareLocations(game.path);
      });

      await openPage(tester, preferredLanguage: null, steamLanguage: null);
      await tester.tap(find.text('Text'));
      await tester.pumpAndSettle();
      final editor = tester
          .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
          .controller;
      expect(editor.text, nestedText);
      expect(
        find.byKey(const ValueKey('goldberg-location-selector')),
        findsNothing,
      );
      expect(
        Directory(p.join(game.path, 'steam_settings')).existsSync(),
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'avatar uses the shared account picker and stages only the selected image until Save',
    (tester) async {
      const mainText = '[main::general]\nenable_account_avatar=0\n';
      const userText =
          '[user::general]\naccount_name=Keep my name\naccount_steamid=76561197960265770\n';
      final settingsDirectory = Directory(p.join(game.path, 'steam_settings'));
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jVmoAAAAASUVORK5CYII=',
      );
      late File avatar;
      await tester.runAsync(() async {
        await settingsDirectory.create(recursive: true);
        await File(p.join(settingsDirectory.path, 'configs.main.ini'))
            .writeAsString(mainText);
        await File(p.join(settingsDirectory.path, 'configs.user.ini'))
            .writeAsString(userText);
        avatar = await File(p.join(fixtureRoot.path, 'selected-avatar.png'))
            .writeAsBytes(png);
        service = _ObservedSettingsService(
          packageTemplateDirectory: templates.path,
          backupDirectory: game.path,
        );
        await service.prepare(game.path);
      });
      final account = SteamLocalAccount(
        steamId: '76561197960265770',
        accountName: 'selected',
        personaName: 'Selected player',
        avatarPath: avatar.path,
      );
      await openPage(tester, accounts: [account]);
      final choose = find.byKey(
        const ValueKey('goldberg-select-account-avatar'),
      );
      await tester.ensureVisible(choose);
      await tester.pumpAndSettle();
      final selector = tester.widget<SteamAccountSelectorButton>(choose);
      expect(selector.accounts.single.avatarPath, avatar.path);
      expect(selector.selectedId, account.accountId);
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
      final row = find.byKey(
        const ValueKey(
          'goldberg-field-main::general\u0000enable_account_avatar',
        ),
      );
      final toggle = find.descendant(of: row, matching: find.byType(ui.Switch));
      expect(tester.widget<ui.Switch>(toggle).value, isFalse);

      await tester.tap(choose);
      await tester.pumpAndSettle();
      final accountRow = find.byKey(
        ValueKey('steam-account-option-${account.accountId}'),
      );
      expect(accountRow, findsOneWidget);
      expect(
        tester
            .widget<SteamAvatar>(
              find.descendant(
                of: accountRow,
                matching: find.byType(SteamAvatar),
              ),
            )
            .path,
        avatar.path,
      );
      await tester.tap(find.byKey(const ValueKey('side-sheet-close')));
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
      expect(
        File(p.join(settingsDirectory.path, 'account_avatar.png')).existsSync(),
        isFalse,
      );

      await tester.tap(choose);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(accountRow);
      });
      for (
        var attempt = 0;
        attempt < 20 &&
            tester.widget<IconButton>(saveButton()).onPressed == null;
        attempt++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNotNull);
      expect(tester.widget<ui.Switch>(toggle).value, isFalse);
      expect(
        File(p.join(settingsDirectory.path, 'account_avatar.png')).existsSync(),
        isFalse,
      );
      expect(
        File(p.join(settingsDirectory.path, 'configs.user.ini'))
            .readAsStringSync(),
        userText,
      );
      await save(tester);
      expect(
        File(p.join(settingsDirectory.path, 'account_avatar.png'))
            .readAsBytesSync(),
        png,
      );
      expect(
        File(p.join(settingsDirectory.path, 'configs.main.ini'))
            .readAsStringSync(),
        mainText,
      );
      expect(
        File(p.join(settingsDirectory.path, 'configs.user.ini'))
            .readAsStringSync(),
        userText,
      );
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'embedded editor confirms dirty changes for host tools and custom back',
    (tester) async {
      var hostActions = 0;
      var backs = 0;
      await openPage(
        tester,
        embedded: true,
        backAction: () => backs++,
        toolbarActionsBuilder: (confirmDiscard) => [
          IconButton(
            key: const ValueKey('host-tool-action'),
            onPressed: () async {
              if (await confirmDiscard()) hostActions++;
            },
            icon: const ui.GlyphIcon(flapp.AppGlyphs.settings),
          ),
        ],
      );
      await tester.tap(find.text('Text'));
      await tester.pumpAndSettle();
      final editor = tester
          .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
          .controller;
      const draft = '[main::general]\nsteam_deck=1\n';
      editor.text = draft;
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('host-tool-action')));
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(hostActions, 0);
      expect(editor.text, draft);
      await tester.tap(find.byKey(const ValueKey('host-tool-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard and continue'));
      await tester.pumpAndSettle();
      expect(hostActions, 1);

      await tester.tap(find.byKey(const ValueKey('goldberg-manager-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(backs, 0);
      expect(editor.text, draft);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      await tester.tap(find.text('Discard and continue'));
      await tester.pumpAndSettle();
      expect(backs, 1);
      expect(find.byType(GoldbergGameSettingsPage), findsOneWidget);
      expect(service.saving, isNull);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'busy editor preserves its draft and blocks keyboard, mode, save and back actions',
    (tester) async {
      final busy = ValueNotifier(false);
      addTearDown(busy.dispose);
      var backs = 0;
      await openPage(
        tester,
        embedded: true,
        busyState: busy,
        backAction: () => backs++,
      );
      await tester.tap(find.text('Text'));
      await tester.pumpAndSettle();
      final editor = find.byType(flapp.CommonCodeEditor);
      final controller = tester
          .widget<flapp.CommonCodeEditor>(editor)
          .controller;
      const draft = '[main::general]\nsteam_deck=1\n';
      controller.text = draft;
      controller.selection = TextSelection.collapsed(offset: draft.length);
      controller.requestFocus();
      await tester.pump();
      expect(
        tester.widget<CodeForge>(find.byType(CodeForge)).focusNode!.hasFocus,
        isTrue,
      );
      final saveBeforeBusy = tester.widget<IconButton>(saveButton()).onPressed!;
      final close = find.byKey(const ValueKey('goldberg-manager-close'));
      final closeBeforeBusy = tester.widget<IconButton>(close).onPressed!;
      final changeModeBeforeBusy = tester
          .widget<ui.SegmentedControl<bool>>(
            find.byWidgetPredicate(
              (widget) => widget is ui.SegmentedControl<bool>,
            ),
          )
          .onChanged;

      busy.value = true;
      await tester.pumpAndSettle();
      expect(tester.widget<flapp.CommonCodeEditor>(editor).readOnly, isTrue);
      final lockedFocus = tester
          .widget<CodeForge>(find.byType(CodeForge))
          .focusNode!;
      expect(lockedFocus.hasFocus, isFalse);
      expect(lockedFocus.canRequestFocus, isFalse);
      expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
      expect(tester.widget<IconButton>(close).onPressed, isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      try {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      } finally {
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      }
      saveBeforeBusy();
      closeBeforeBusy();
      changeModeBeforeBusy(false);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(flapp.CommonCodeEditor), findsOneWidget);
      expect(controller.text, draft);
      expect(service.saving, isNull);
      expect(backs, 0);
      expect(find.text('Discard unsaved changes?'), findsNothing);
      final output = File(
        p.join(game.path, 'steam_settings', 'configs.main.ini'),
      );
      expect(output.existsSync(), isFalse);

      busy.value = false;
      await tester.pumpAndSettle();
      expect(tester.widget<flapp.CommonCodeEditor>(editor).readOnly, isFalse);
      controller.selection = TextSelection.collapsed(offset: draft.length);
      controller.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      final edited = draft.substring(0, draft.length - 1);
      expect(controller.text, edited);
      // The focused CodeForge caret repeats continuously. End keyboard input
      // before the shared save helper waits for all animations to settle.
      tester.widget<CodeForge>(find.byType(CodeForge)).focusNode!.unfocus();
      await tester.pump();
      await save(tester);
      expect(output.readAsStringSync(encoding: utf8), edited);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(backs, 1);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('empty branches array accepts a visual object entry', (
    tester,
  ) async {
    final branches = File(p.join(game.path, 'steam_settings', 'branches.json'));
    branches.parent.createSync(recursive: true);
    branches.writeAsStringSync('[]\n', encoding: utf8);
    await tester.runAsync(() => service.prepare(game.path));
    await openPage(tester, preferredLanguage: null, steamLanguage: null);
    await chooseCategory(tester, 'app');
    await chooseFile(tester, 'branches.json');
    expect(
      tester
          .widget<flapp.CommonJsonEditor>(find.byType(flapp.CommonJsonEditor))
          .value,
      isEmpty,
    );
    await tester.tap(find.byKey(const ValueKey('json-add:')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('json-field-type')),
        matching: find.byType(TextButton),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Object').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('json-add:/0')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('json-field-key')),
        matching: find.byType(TextFormField),
      ),
      'name',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('json-field-value:string')),
        matching: find.byType(TextFormField),
      ),
      'public',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<flapp.CommonJsonEditor>(find.byType(flapp.CommonJsonEditor))
          .value,
      [
        {'name': 'public'},
      ],
    );
    expect(branches.readAsStringSync(encoding: utf8), '[]\n');
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    final raw = tester
        .widget<flapp.CommonCodeEditor>(find.byType(flapp.CommonCodeEditor))
        .controller
        .text;
    expect(jsonDecode(raw), [
      {'name': 'public'},
    ]);
    await save(tester);
    expect(jsonDecode(branches.readAsStringSync(encoding: utf8)), [
      {'name': 'public'},
    ]);
    expect(tester.widget<IconButton>(saveButton()).onPressed, isNull);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
