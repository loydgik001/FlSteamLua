import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

// Offline Windows rendering of the production Lua library and game cards.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as graphics;

import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/app/library_page.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/library/game_card.dart';
import 'package:fl_steam_lua/features/library/library_preferences.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import '../../test/helpers/prism_test_app.dart';

final _captureKey = GlobalKey();
final _textScale = ValueNotifier<double>(1);
final _sidebarExpanded = ValueNotifier<bool>(true);
final _disableAnimations = ValueNotifier<bool>(true);
final _glassEnabled = ValueNotifier<bool>(true);
final _assertions = <String, bool>{};
final _captures = <String>[];
final _errors = <String>[];
final _networkAttempts = <String>[];
final _geometry = <String, List<double>>{};
late Directory _output;

class _OfflineHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _OfflineHttpClient();
}

class _OfflineHttpClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isSetter || invocation.memberName == #close) return null;
    final call = '${invocation.memberName} ${invocation.positionalArguments}';
    _networkAttempts.add(call);
    throw StateError('Unexpected network access in library fixture: $call');
  }
}

class _FixtureLibrary extends LibraryService {
  _FixtureLibrary(AppPaths paths, SettingsStore settings)
    : super(
        paths: paths,
        settings: settings,
        processSnapshotReader: () async => [],
      );

  List<GameEntry> entries = [];
  final toggleCalls = <(int, bool)>[];
  var toggleGate = Completer<void>();

  @override
  List<GameEntry> get games => entries;

  @override
  String get steamPath => settings.steamPath;

  @override
  Future<void> persistLuaEnabled(int appId, bool enabled) async {
    toggleCalls.add((appId, enabled));
    await toggleGate.future;
    entries = [
      for (final game in entries)
        if (game.appId == appId) game.copyWith(luaEnabled: enabled) else game,
    ];
    notifyListeners();
  }
}

class _FixtureServices extends AppServices {
  _FixtureServices(super.paths) {
    _fixtureLibrary = _FixtureLibrary(paths, settings);
  }

  _FixtureLibrary? _fixtureLibrary;

  @override
  LibraryService get library => _fixtureLibrary ?? super.library;

  @override
  void dispose() {
    super.library.dispose();
    super.dispose();
  }
}

List<Element> _elements([Element? root]) {
  final result = <Element>[];
  void visit(Element element) {
    result.add(element);
    element.visitChildren(visit);
  }

  visit(root ?? _captureKey.currentContext! as Element);
  return result;
}

void _require(bool value, String name) {
  _assertions[name] = value;
  if (!value) throw StateError(name);
}

Rect _rect(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

bool _contains(Rect outer, Rect inner) =>
    inner.left >= outer.left - .5 &&
    inner.top >= outer.top - .5 &&
    inner.right <= outer.right + .5 &&
    inner.bottom <= outer.bottom + .5;

Future<void> _settle([int milliseconds = 650]) async {
  await Future<void>.delayed(Duration(milliseconds: milliseconds));
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

Future<void> _capture(String name, {bool checkFlatToolbar = false}) async {
  final boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.25);
  if (checkFlatToolbar) {
    final action = _toolbarMoreButton();
    final bounds = _rect(action);
    final surface = _elements(action)
        .map((element) => element.widget)
        .whereType<ui.PressSurface>()
        .single;
    final probe =
        boundary.globalToLocal(bounds.center - const Offset(12, 0)) * 1.25;
    final pixels = (await image.toByteData(
      format: graphics.ImageByteFormat.rawRgba,
    ))!;
    final offset = (probe.dy.round() * image.width + probe.dx.round()) * 4;
    final channels = [surface.fill.r, surface.fill.g, surface.fill.b];
    _require(
      List.generate(
        3,
        (index) =>
            (pixels.getUint8(offset + index) - channels[index] * 255).abs(),
      ).every((difference) => difference < 3),
      'flat-toolbar-more-circle-has-rendered-surface-pixels',
    );
  }
  final bytes = await image.toByteData(format: graphics.ImageByteFormat.png);
  await File(p.join(_output.path, '$name.png')).writeAsBytes(
    bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
  );
  image.dispose();
  _captures.add('$name.png');
}

Future<void> _seedCover(AppPaths paths, GameEntry game, int index) async {
  const size = Size(640, 360);
  const palettes = [
    (Color(0xff172554), Color(0xff7c3aed), Color(0xfffbbf24)),
    (Color(0xff063b35), Color(0xff119e87), Color(0xffd9f99d)),
    (Color(0xff422006), Color(0xffc2410c), Color(0xffffedd5)),
    (Color(0xff312e81), Color(0xff9d174d), Color(0xfffbcfe8)),
    (Color(0xff0c4a6e), Color(0xff0284c7), Color(0xffbae6fd)),
    (Color(0xff3f3f46), Color(0xffa16207), Color(0xfffde68a)),
  ];
  final palette = palettes[index % palettes.length];
  final recorder = graphics.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Offset.zero & size,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [palette.$1, palette.$2],
      ).createShader(Offset.zero & size),
  );
  canvas.drawCircle(
    Offset(480 - index * 15, 98 + index * 5),
    48,
    Paint()..color = palette.$3.withValues(alpha: .9),
  );
  for (var layer = 0; layer < 3; layer++) {
    final ridge = Path()
      ..moveTo(0, 235 + layer * 35)
      ..lineTo(105, 138 + layer * 40)
      ..lineTo(220, 230 + layer * 20)
      ..lineTo(335, 125 + layer * 35)
      ..lineTo(495, 238 + layer * 25)
      ..lineTo(640, 160 + layer * 35)
      ..lineTo(640, 360)
      ..lineTo(0, 360)
      ..close();
    canvas.drawPath(
      ridge,
      Paint()..color = palette.$1.withValues(alpha: .45 + layer * .2),
    );
  }
  final label = TextPainter(
    text: TextSpan(
      text: [
        'NIGHTFALL',
        'WILDLANDS',
        'ODYSSEY',
        'STARLIGHT',
        'HORIZON',
        'RUINS',
      ][index],
      style: const TextStyle(
        color: Colors.white,
        fontSize: 40,
        fontWeight: FontWeight.w700,
        letterSpacing: 5,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: 580);
  label.paint(canvas, const Offset(28, 288));
  label.dispose();
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.toInt(), size.height.toInt());
  final bytes = await image.toByteData(format: graphics.ImageByteFormat.png);
  final digest = sha256.convert(utf8.encode(game.imageUrl)).toString();
  final target = File(paths.file('cache/covers/network-$digest.img'));
  await target.parent.create(recursive: true);
  await target.writeAsBytes(
    bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
  );
  image.dispose();
  picture.dispose();
}

Widget _fixtureApp(_FixtureServices services) => TestApp(
  locale: const Locale('zh'),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: appui.buildAppTheme().copyWith(platform: TargetPlatform.windows),
  scrollBehavior: const ui.BaseScrollBehavior(),
  builder: (context, child) => AnimatedBuilder(
    animation: Listenable.merge([
      _textScale,
      _disableAnimations,
      _glassEnabled,
    ]),
    child: child,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(_textScale.value),
        disableAnimations: _disableAnimations.value,
      ),
      child: ui.LiquidGlassScope(
        enabled: _glassEnabled.value,
        quality: ui.LiquidGlassQuality.ultra,
        child: ui.LiquidGlassHost(
          enabled: _glassEnabled.value,
          child: flapp.StatusManager(
            topOffset: appui.windowHeaderHeight + ui.pageToolbarHeight,
            child: child!,
          ),
        ),
      ),
    ),
  ),
  home: Builder(
    builder: (context) => TestPage(
      child: Column(
        children: [
          const appui.WindowHeader(),
          Expanded(
            child: Row(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: _sidebarExpanded,
                  builder: (context, expanded, _) => ui.NavigationSidebar(
                    destinations: [
                      ui.SidebarDestination(
                        glyph: flapp.AppGlyphs.dashboard,
                        label: context.l10n.dashboard,
                      ),
                      ui.SidebarDestination(
                        glyph: flapp.AppGlyphs.profiles,
                        label: context.l10n.library,
                      ),
                      ui.SidebarDestination(
                        glyph: flapp.AppGlyphs.resources,
                        label: context.l10n.store,
                      ),
                      ui.SidebarDestination(
                        glyph: flapp.AppGlyphs.star,
                        label: context.l10n.achievements,
                      ),
                      ui.SidebarDestination(
                        glyph: flapp.AppGlyphs.cloudSync,
                        label: context.l10n.cloudSaves,
                      ),
                    ],
                    selectedIndex: 1,
                    expanded:
                        expanded && MediaQuery.sizeOf(context).width >= 900,
                    onSelected: (_) {},
                    onToggle: () {},
                    reduceMotion: true,
                  ),
                ),
                Expanded(
                  child: LibraryPage(
                    services: services,
                    detailBuilder: (_) => const SizedBox.shrink(),
                    onSettings: () {},
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);

Element _toolbarMoreButton() {
  final anchor = _elements().singleWhere(
    (element) => element.widget.key == const ValueKey('library-more-menu'),
  );
  return _elements(anchor)
      .singleWhere((element) => element.widget is flapp.DashboardIconButton);
}

void _checkToolbar(String prefix) {
  final action = _toolbarMoreButton();
  final bounds = _rect(action);
  final surface = _elements(action)
      .map((element) => element.widget)
      .whereType<ui.PressSurface>()
      .single;
  _geometry['$prefix-toolbar-more'] = [
    bounds.left,
    bounds.top,
    bounds.width,
    bounds.height,
  ];
  _require(
    bounds.size == Size.square(ui.TonalButtonSize.bar.button),
    '$prefix-toolbar-more-keeps-shared-bar-size',
  );
  final panes = _elements(action)
      .where((element) => element.widget is ui.LiquidGlass);
  if (_glassEnabled.value) {
    _require(
      panes.length == 1 && ui.TonalButtonTheme.glassOf(action),
      '$prefix-toolbar-more-has-own-glass-pane',
    );
  } else {
    _require(
      panes.isEmpty &&
          surface.fill == action.raisedSurfaceLevel.colorOf(action.colorScheme),
      '$prefix-toolbar-more-inherits-tonal-circle-surface',
    );
  }
}

void _checkCards(String prefix, {int? columns}) {
  _checkToolbar(prefix);
  final cards = _elements()
      .where((element) => element.widget is GameCard)
      .toList();
  _require(cards.isNotEmpty, '$prefix-production-game-cards-visible');
  if (columns != null) {
    final firstTop = cards
        .map(_rect)
        .map((rect) => rect.top)
        .reduce((left, right) => left < right ? left : right);
    final firstRow = cards.where(
      (card) => (_rect(card).top - firstTop).abs() < 1,
    );
    _require(firstRow.length == columns, '$prefix-$columns-grid-columns');
  }
  for (final card in cards) {
    final game = (card.widget as GameCard).game;
    final scope = _elements(card);
    final cardRect = _rect(card);
    final id = '$prefix-${game.appId}';
    final appId = scope.singleWhere(
      (element) =>
          element.widget is Text &&
          (element.widget as Text).data == 'AppID ${game.appId}',
    );
    final paragraph = appId.findRenderObject()! as RenderParagraph;
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: 'AppID ${game.appId}'.length),
    );
    _require(
      boxes.isNotEmpty &&
          boxes.every((box) => (box.top - boxes.first.top).abs() < .5),
      '$id-appid-single-line',
    );
    final text = appId.widget as Text;
    final measure = TextPainter(
      text: TextSpan(
        text: text.data,
        style: DefaultTextStyle.of(appId).style.merge(text.style),
      ),
      textDirection: Directionality.of(appId),
      textScaler: MediaQuery.textScalerOf(appId),
    )..layout();
    _require(
      measure.width <= paragraph.size.width + .5,
      '$id-complete-appid-fits',
    );
    measure.dispose();
    _require(_contains(cardRect, _rect(appId)), '$id-appid-inside-card');
    final title = scope.singleWhere(
      (element) =>
          element.widget is Text && (element.widget as Text).data == game.name,
    );
    _require(_contains(cardRect, _rect(title)), '$id-title-inside-card');
    final edit = scope.singleWhere(
      (element) =>
          element.widget is IconButton &&
          (element.widget as IconButton).tooltip == card.l10n.editLua,
    );
    final menu = scope.singleWhere(
      (element) =>
          element.widget is IconButton &&
          (element.widget as IconButton).tooltip ==
              card.l10n.manage2(game.name),
    );
    final toggle = scope.singleWhere((element) => element.widget is ui.Switch);
    for (final action in [('edit', edit), ('menu', menu), ('switch', toggle)]) {
      _require(
        _contains(cardRect, _rect(action.$2)),
        '$id-${action.$1}-inside-card',
      );
    }
    _require(
      scope.any(
            (element) =>
                element.widget is flapp.AppImage &&
                (element.widget as flapp.AppImage).file != null,
          ) &&
          scope.any(
            (element) =>
                element.widget is RawImage &&
                (element.widget as RawImage).image != null,
          ),
      '$id-offline-cover-decoded',
    );
  }
  _require(_errors.isEmpty, '$prefix-no-flutter-rendering-errors');
}

Element _luaSwitch(int appId) {
  final card = _elements().singleWhere(
    (element) =>
        element.widget is GameCard &&
        (element.widget as GameCard).game.appId == appId,
  );
  return _elements(card).singleWhere((element) => element.widget is ui.Switch);
}

({Rect track, Rect thumb}) _switchParts(int appId) {
  // Switch paints the track and thumb as the first two stack children.
  final stack =
      _elements(_luaSwitch(appId))
              .firstWhere((element) => element.widget is Stack)
              .findRenderObject()!
          as RenderStack;
  final track = stack.firstChild!;
  final thumb = stack.childAfter(track)!;
  return (
    track: track.localToGlobal(Offset.zero) & track.size,
    thumb: thumb.localToGlobal(Offset.zero) & thumb.size,
  );
}

Future<void> _nextFrame() async {
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

Future<Rect> _switchFrame(
  int appId, {
  required bool value,
  required Rect before,
  required bool intermediate,
  required String name,
}) async {
  while (true) {
    await _nextFrame();
    final parts = _switchParts(appId);
    final rtl = Directionality.of(_luaSwitch(appId)) == TextDirection.rtl;
    final targetX = value != rtl
        ? parts.track.right - parts.track.height / 2
        : parts.track.left + parts.track.height / 2;
    final atRest =
        (parts.thumb.center - Offset(targetX, parts.track.center.dy)).distance <
            .5 &&
        parts.thumb.size == before.size;
    final between =
        (parts.thumb.center.dx - before.center.dx) *
            (parts.thumb.center.dx - targetX) <
        0;
    final stretched = parts.thumb.width > before.width + .5;
    if ((intermediate && between && stretched) || (!intermediate && atRest)) {
      final thumb = parts.thumb;
      _geometry[name] = [thumb.left, thumb.top, thumb.width, thumb.height];
      _require(true, '$name-production-thumb-frame-observed');
      return thumb;
    }
    if (intermediate && atRest) {
      _require(false, '$name-production-thumb-frame-observed');
    }
  }
}

void _checkPendingToggle(
  _FixtureLibrary library,
  int appId,
  bool value,
  String name,
) {
  final toggle = _luaSwitch(appId).widget as ui.Switch;
  _require(!library.toggleGate.isCompleted, '$name-write-is-still-pending');
  _require(toggle.value == value, '$name-switch-reflects-requested-value');
  _require(toggle.onChanged != null, '$name-switch-remains-interactive');
  _require(
    library.games.singleWhere((game) => game.appId == appId).luaEnabled !=
        value,
    '$name-fixture-waits-before-updating-persisted-value',
  );
  _require(
    !_elements().any((element) => element.widget is ui.LinearProgressIndicator),
    '$name-does-not-show-page-progress',
  );
}

Future<void> _runLuaToggle(_FixtureLibrary library, int appId) async {
  _disableAnimations.value = false;
  await _nextFrame();
  final toggle = _luaSwitch(appId).widget as ui.Switch;
  _require(
    toggle.value && toggle.onChanged != null,
    'lua-toggle-starts-enabled',
  );
  _require(
    !MediaQuery.disableAnimationsOf(_luaSwitch(appId)),
    'lua-toggle-uses-production-animations',
  );

  for (final (value, name) in [(false, 'lua-disable'), (true, 'lua-enable')]) {
    library.toggleGate = Completer<void>();
    final before = _switchParts(appId).thumb;
    (_luaSwitch(appId).widget as ui.Switch).onChanged!(value);
    await _nextFrame();
    _checkPendingToggle(library, appId, value, '$name-pending');
    _require(
      library.toggleCalls.length == (value ? 2 : 1) &&
          library.toggleCalls.last == (appId, value),
      '$name-invokes-one-production-callback',
    );
    final middle = await _switchFrame(
      appId,
      value: value,
      before: before,
      intermediate: true,
      name: '$name-intermediate',
    );
    await _capture(
      value
          ? '08-lua-enable-intermediate-1253'
          : '06-lua-disable-intermediate-1253',
    );
    final settled = await _switchFrame(
      appId,
      value: value,
      before: before,
      intermediate: false,
      name: '$name-settled',
    );
    _checkPendingToggle(library, appId, value, '$name-settled-pending');
    _require(middle != settled, '$name-thumb-paints-distinct-motion-frames');
    if (!value) await _capture('07-lua-disabled-pending-1253');
    library.toggleGate.complete();
    await _nextFrame();
    _require(
      library.games.singleWhere((game) => game.appId == appId).luaEnabled ==
              value &&
          (_luaSwitch(appId).widget as ui.Switch).value == value,
      '$name-completion-keeps-the-requested-value',
    );
  }
  _require(_errors.isEmpty, 'lua-toggle-has-no-render-errors');
}

Future<void> _checkLibraryViews(_FixtureServices services) async {
  final anchor = _elements().singleWhere(
    (element) => element.widget.key == const ValueKey('library-view-menu'),
  );
  final button = _elements(anchor)
      .map((element) => element.widget)
      .whereType<flapp.DashboardIconButton>()
      .single;
  button.onPressed!();
  await _settle();
  await _capture('10-library-view-menu');
  final popup = _elements().singleWhere(
    (element) => element.widget is ui.PopupMenu,
  );
  final menu = popup.widget as ui.PopupMenu;
  final styles = menu.items.singleWhere(
    (item) => item.label == popup.l10n.style,
  );
  final covers = styles.subItems.singleWhere(
    (item) => item.label == popup.l10n.coverView,
  );
  Navigator.of(popup).pop();
  covers.onPressed!();
  await _nextFrame();
  final grid = _elements().singleWhere(
    (element) => element.widget.key == const PageStorageKey('library-0-covers'),
  );
  final incoming = grid
      .findAncestorWidgetOfExactType<ui.FadeThroughTransition>()!;
  while (incoming.animation.value < .48) {
    await _nextFrame();
  }
  _require(
    incoming.animation.value < 1,
    'cover-transition-has-intermediate-frame',
  );
  await _capture('11-library-layout-transition');
  await _settle();
  _checkCards('covers', columns: 4);
  await _capture('12-library-covers');
  final preferences = services.settingsController;
  await preferences.libraryLayout.set(LibraryLayout.compact);
  await _settle();
  _require(
    !_elements().any((element) => element.widget is ui.Switch),
    'compact-covers-use-context-actions',
  );
  await _capture('13-library-compact-covers');
  await preferences.libraryStyle.set(LibraryStyle.grid);
  await preferences.librarySize.set(LibrarySize.small);
  await _settle();
  await _capture('14-library-compact-cards');
  await preferences.libraryStyle.set(LibraryStyle.table);
  await _settle();
  _require(
    _elements().any((element) => element.widget is flapp.RecordTableRow),
    'compact-table-shows-game-rows',
  );
  await _capture('15-library-compact-table');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _output = Directory(Platform.environment['FLSTEAMLUA_VISUAL_OUTPUT']!);
  await _output.create(recursive: true);
  FlutterError.onError = (details) => _errors.add(details.toString());
  graphics.PlatformDispatcher.instance.onError = (error, stack) {
    _errors.add('$error\n$stack');
    return true;
  };
  final previousOverrides = HttpOverrides.current;
  HttpOverrides.global = _OfflineHttpOverrides();
  final deadline = Timer(const Duration(seconds: 40), () => exit(124));
  _FixtureServices? services;
  var code = 0;
  try {
    final paths = AppPaths(p.join(_output.path, 'fixture', 'app'));
    await paths.initialize();
    services = _FixtureServices(paths);
    await services.settings.set('language', 'zh');
    await services.settings.set('coverCdn', 'direct');
    await services.settings.set('dartProxyMode', 'direct');
    final steam = p.join(_output.path, 'fixture', 'Steam');
    await services.settings.set('steamPath', steam);
    final names = [
      'A 夜幕远征：失落王国与永恒之海的漫长旅程',
      'B Wildlands — The Complete Expedition Collection',
      'C 奥德赛：重返群星与远古文明',
      'D Starlight Adventures Beyond the Last Frontier',
      'E 地平线：深海遗迹与风暴之城',
      'F Ruins of the Forgotten Kingdom Definitive Edition',
    ];
    final ids = [1962700, 2197400, 1145360, 367520, 1245620, 646570];
    final games = [
      for (var index = 0; index < ids.length; index++)
        GameEntry(
          appId: ids[index],
          name: names[index],
          luaPath: p.join(steam, 'config', 'lua', '${ids[index]}.lua'),
          luaEnabled: index != 2,
          versionPinned: index == 1 || index == 4,
          isInstalled: index == 0 || index == 3,
          playtimeMinutes: index == 0 ? 1234 : null,
          coverUrl: 'https://visual-fixture.invalid/${ids[index]}.png',
        ),
    ];
    services._fixtureLibrary!.entries = games;
    for (var index = 0; index < games.length; index++) {
      final lua = File(games[index].luaPath!);
      await lua.parent.create(recursive: true);
      await lua.writeAsString('addappid(${games[index].appId})\n');
      await _seedCover(paths, games[index], index);
    }
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        size: Size(1566, 1018),
        minimumSize: Size(600, 500),
        center: false,
        titleBarStyle: TitleBarStyle.hidden,
        windowButtonVisibility: false,
      ),
    );
    await windowManager.setPosition(const Offset(-2400, -1800));
    await windowManager.setSkipTaskbar(true);
    runApp(RepaintBoundary(key: _captureKey, child: _fixtureApp(services)));
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    await _settle(1000);
    _checkCards('wide', columns: 3);
    await _capture('01-lua-library-1566');
    await windowManager.setSize(const Size(760, 560));
    await _settle();
    _checkCards('narrow');
    await _capture('02-lua-library-760');
    _textScale.value = 1.5;
    await windowManager.setSize(const Size(1566, 1018));
    await _settle();
    _checkCards('wide-large-text');
    await _capture('03-lua-library-large-text-1566');
    await windowManager.setSize(const Size(760, 560));
    await _settle();
    _checkCards('narrow-large-text');
    await _capture('04-lua-library-large-text-760');
    _textScale.value = 1;
    _sidebarExpanded.value = false;
    await windowManager.setSize(const Size(1253, 814));
    await _settle();
    _checkCards('compact-reference', columns: 3);
    _require(
      _elements()
          .where((element) => element.widget is GameCard)
          .every((card) => _rect(card).width < 390),
      'compact-reference-cards-reproduce-narrow-three-column-layout',
    );
    await _capture('05-lua-library-compact-1253');
    await _runLuaToggle(services._fixtureLibrary!, ids.first);
    _glassEnabled.value = false;
    await _settle();
    _checkToolbar('flat');
    await _capture('09-lua-library-flat-toolbar', checkFlatToolbar: true);
    await _checkLibraryViews(services);
    _require(_networkAttempts.isEmpty, 'no-network-attempts');
    _require(services.tasks.tasks.isEmpty, 'browsing-starts-no-tasks');
    _require(!services.initialized, 'fixture-skips-background-initialization');
  } catch (error, stack) {
    _errors.add('$error\n$stack');
    code = 1;
  } finally {
    runApp(const SizedBox.shrink());
    await _settle(50);
    await services?.shutdown();
    services?.dispose();
    HttpOverrides.global = previousOverrides;
    _textScale.dispose();
    _sidebarExpanded.dispose();
    _disableAnimations.dispose();
    _glassEnabled.dispose();
    if (_errors.isNotEmpty || _assertions.containsValue(false)) code = 1;
    await File(p.join(_output.path, 'render-result.json')).writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'exit': code,
        'errors': _errors,
        'assertions': _assertions,
        'captures': _captures,
        'geometry': _geometry,
        'luaToggleCalls': [
          for (final call
              in services?._fixtureLibrary?.toggleCalls ??
                  const <(int, bool)>[])
            {'appId': call.$1, 'enabled': call.$2},
        ],
        'networkAttempts': _networkAttempts,
        'steamIpc': false,
        'network': false,
        'inputInjection': false,
      }),
    );
    deadline.cancel();
    exit(code);
  }
}
