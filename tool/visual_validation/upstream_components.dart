import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

// Isolated rendering of the adapted Prism UI controls and persistent menus.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as graphics;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import '../../test/helpers/prism_test_app.dart';

final _captureKey = GlobalKey();
final _navigatorKey = GlobalKey<NavigatorState>();
final _screenKey = GlobalKey<_ScreenState>();
final _assertions = <String, bool>{};
final _captures = <String>[];
final _errors = <String>[];
final _geometry = <String, List<double>>{};
late Directory _output;
var _scale = 1.0;
var _menuBuilds = 0;
var _menuSelections = 0;

class _Screen extends StatefulWidget {
  const _Screen({super.key});
  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> with SingleTickerProviderStateMixin {
  final scroll = ScrollController();
  late final relayPresence = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 240),
  );
  var relayVersion = 0;
  bool active = false;
  int segment = 0;

  void replayRelay() {
    relayPresence.value = 1;
    setState(() => relayVersion++);
  }

  @override
  void dispose() {
    relayPresence.dispose();
    scroll.dispose();
    super.dispose();
  }

  Widget _controls(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ui.ListHeader(
        key: const ValueKey('caption-header'),
        title: '分段选择',
        caption: '共享控件与现有自定义功能',
        atTop: true,
        actions: [
          ui.IconButtonData(
            glyph: flapp.AppGlyphs.add,
            tooltip: '添加',
            onPressed: () {},
          ),
        ],
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: ui.SegmentedControl<int>(
          key: const ValueKey('sized-segments'),
          segments: const [(0, '全部'), (1, '当前已安装'), (2, '收藏')],
          value: segment,
          onChanged: (value) => setState(() => segment = value),
        ),
      ),
      const SizedBox(height: 16),
      Directionality(
        textDirection: TextDirection.rtl,
        child: ui.SegmentedControl<int>(
          key: const ValueKey('rtl-segments'),
          segments: const [(0, 'قصير'), (1, 'عنوان أطول')],
          value: segment == 0 ? 0 : 1,
          onChanged: (value) => setState(() => segment = value),
        ),
      ),
      const SizedBox(height: 16),
      ui.generateSection(
        items: [
          const ui.DecorationListItem(
            key: ValueKey('repository-row'),
            title: Text('插件仓库', key: ValueKey('repository-title')),
            trailing: Text(
              'huanyuejue/OpenSteamTool/a/very/long/repository/name',
              key: ValueKey('repository-value'),
            ),
          ),
          ui.DecorationListItem(
            title: const Text('切换与加载'),
            trailing: ui.Switch(
              key: const ValueKey('sample-switch'),
              value: active,
              onChanged: (value) => setState(() => active = value),
            ),
          ),
          const ui.DecorationListItem(
            title: Text('小尺寸加载'),
            trailing: ui.ActivityIndicator(size: 24),
          ),
        ],
      ),
      const ui.ListHeader(title: '页面加载'),
      SizedBox(
        key: const ValueKey('page-loading-region'),
        height: 192,
        child: Center(
          child: ui.ActivityPresence(
            animation: relayPresence,
            child: ui.ActivityIndicator.page(
              key: ValueKey('page-loading-relay-$relayVersion'),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      ui.SearchField(hintText: '搜索条目'),
      const SizedBox(height: 16),
      ui.ContextMenuRegion(
        key: const ValueKey('menu-region'),
        menuBuilder: (_) {
          _menuBuilds++;
          return [
            ui.PopupMenuItem(
              label: '显示已安装',
              detail: '128',
              checked: false,
              keepsOpen: true,
              onPressed: () => _menuSelections++,
            ),
            ui.PopupMenuItem(label: '收藏', detail: '12', onPressed: () {}),
            ui.PopupMenuItem(label: '全部条目', detail: '256', onPressed: () {}),
          ];
        },
        child: const ui.DecorationListItem(
          title: Text('菜单与数量'),
          subtitle: Text('保持打开的选择项'),
          trailing: ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
        ),
      ),
    ],
  );

  Widget _scrolling() => SizedBox(
    key: const ValueKey('scroll-sample'),
    height: 250,
    child: ui.FloatingScrollbar(
      controller: scroll,
      hintBuilder: (fraction) => '${(fraction * 99).round() + 1} / 100',
      child: ListView.builder(
        controller: scroll,
        itemExtent: 50,
        itemCount: 100,
        itemBuilder: (_, index) =>
            ui.DecorationListItem(title: Text('条目 ${index + 1}')),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: '共享组件',
    body: ListView(
      padding: EdgeInsets.fromLTRB(16, flapp.pageContentTopInset + 16, 16, 24),
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 900) {
              return Column(
                children: [
                  _controls(context),
                  const SizedBox(height: 24),
                  _scrolling(),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _controls(context)),
                const SizedBox(width: 32),
                Expanded(child: _scrolling()),
              ],
            );
          },
        ),
      ],
    ),
  );
}

List<Element> _elements([Element? root]) {
  final found = <Element>[];
  void visit(Element element) {
    found.add(element);
    element.visitChildren(visit);
  }

  visit(root ?? _captureKey.currentContext! as Element);
  return found;
}

Element _keyed(String key) =>
    _elements().singleWhere((element) => element.widget.key == ValueKey(key));
Rect _rect(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

void _require(bool value, String name) {
  _assertions[name] = value;
  if (!value) throw StateError(name);
}

void _checkRepositoryLayout(String sample) {
  final title = _rect(_keyed('repository-title'));
  final value = _rect(_keyed('repository-value'));
  final row = _rect(_keyed('repository-row'));
  _geometry['repository-$sample'] = [
    title.left,
    title.width,
    value.left,
    value.width,
    row.width,
  ];
  _require(
    title.width >= 40 && title.right <= value.left - 15.9,
    'long-repository-keeps-title-$sample',
  );
  _require(value.right <= row.right - 15.9, 'repository-value-inset-$sample');
}

void _checkPageLoading(String sample) {
  final region = _keyed('page-loading-region');
  final loading = _elements(region)
      .singleWhere((element) => element.widget is ui.ActivityIndicator);
  final available = _rect(region);
  final bounds = _rect(loading);
  final dimension = MediaQuery.sizeOf(loading).height < 560 ? 96.0 : 128.0;
  _geometry['page-loading-$sample'] = [
    bounds.left,
    bounds.top,
    bounds.width,
    bounds.height,
    available.width,
    available.height,
  ];
  _require(
    (bounds.width - dimension).abs() < .5 &&
        (bounds.height - dimension).abs() < .5,
    'page-loading-keeps-responsive-size-$sample',
  );
  _require(
    available.contains(bounds.topLeft) &&
        available.contains(bounds.bottomRight - const Offset(.01, .01)),
    'page-loading-fits-independent-region-$sample',
  );
}

Future<void> _settle([int delay = 400]) async {
  await Future<void>.delayed(Duration(milliseconds: delay));
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

Future<void> _capture(String name) async {
  final boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.25);
  try {
    final data = await image.toByteData(format: graphics.ImageByteFormat.png);
    await File(p.join(_output.path, '$name.png')).writeAsBytes(
      data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    _captures.add('$name.png');
  } finally {
    image.dispose();
  }
}

Rect _thumb() {
  final stack =
      _elements(_keyed('sample-switch'))
              .firstWhere((element) => element.widget is Stack)
              .findRenderObject()!
          as RenderStack;
  final thumb = stack.childAfter(stack.firstChild!)!;
  return thumb.localToGlobal(Offset.zero) & thumb.size;
}

Widget _app() => TestApp(
  navigatorKey: _navigatorKey,
  theme: appui.buildAppTheme(),
  locale: const Locale('zh'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: appLocalizationsDelegates,
  scrollBehavior: const ui.BaseScrollBehavior(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(_scale)),
    child: child!,
  ),
  home: _Screen(key: _screenKey),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _output = Directory(Platform.environment['FLSTEAMLUA_VISUAL_OUTPUT']!);
  await _output.create(recursive: true);
  FlutterError.onError = (details) => _errors.add(details.toString());
  graphics.PlatformDispatcher.instance.onError = (error, stack) {
    _errors.add('$error\n$stack');
    return true;
  };
  final deadline = Timer(const Duration(seconds: 25), () => exit(124));
  var code = 0;
  try {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        size: Size(1280, 850),
        center: false,
        titleBarStyle: TitleBarStyle.hidden,
        windowButtonVisibility: false,
      ),
    );
    await windowManager.setPosition(const Offset(-2400, -1800));
    await windowManager.setSkipTaskbar(true);
    runApp(RepaintBoundary(key: _captureKey, child: _app()));
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    await _settle();
    _screenKey.currentState!.replayRelay();
    await _settle(120);
    _checkPageLoading('entry');
    await _capture('07-page-loading-entry');
    await _settle(280);
    _screenKey.currentState!.relayPresence.reverse();
    await _settle(120);
    _checkPageLoading('exit');
    _require(
      _screenKey.currentState!.relayPresence.value > 0 &&
          _screenKey.currentState!.relayPresence.value < 1,
      'page-loading-exit-captures-intermediate-presence',
    );
    await _capture('08-page-loading-exit');
    _screenKey.currentState!.replayRelay();
    await _settle();
    final contentBounds = _rect(_keyed('sized-segments'));
    _require(_menuBuilds == 0, 'context-menu-built-only-on-open');
    _require(
      _rect(_keyed('rtl-segments')).height == ui.viewSwitcherHeight,
      'RTL-segmented-control-height',
    );
    _checkRepositoryLayout('wide');
    await _capture('01-controls-wide');
    final before = _thumb();
    (_keyed('sample-switch').widget as ui.Switch).onChanged!(true);
    (_keyed('sized-segments').widget as ui.SegmentedControl<int>).onChanged(1);
    await _settle(70);
    final middle = _thumb();
    _geometry['switch-middle'] = [
      middle.left,
      middle.top,
      middle.width,
      middle.height,
    ];
    _require(
      middle.width > before.width && middle.center.dx != before.center.dx,
      'switch-shows-lifted-intermediate-thumb',
    );
    _require(
      _rect(_keyed('sized-segments')) == contentBounds,
      'loading-entry-does-not-move-body',
    );
    await _capture('02-switch-and-loading-entry');
    await _settle();
    _screenKey.currentState!.scroll.jumpTo(1800);
    await _settle(30);
    final bar = _elements(_keyed('scroll-sample'))
        .map((e) => e.widget)
        .whereType<ui.Scrollbar>()
        .singleWhere((bar) => bar.onScrub != null);
    bar.onScrub!(.5);
    await _settle(250);
    _require(
      _elements().any(
        (e) => e.widget.key == const ValueKey('scrollbarHintPill'),
      ),
      'scrollbar-shows-fraction-and-rate-pill',
    );
    await _capture('03-scrolling-hint');
    bar.onScrub!(null);
    (_keyed('sample-switch').widget as ui.Switch).onChanged!(false);
    await _settle(70);
    _require(
      _rect(_keyed('sized-segments')) == contentBounds,
      'loading-exit-does-not-move-body',
    );
    await _capture('04-loading-exit');
    await _settle(900);
    _scale = 1.5;
    await windowManager.setSize(const Size(760, 1000));
    runApp(RepaintBoundary(key: _captureKey, child: _app()));
    await _settle();
    _checkRepositoryLayout('large-text');
    _checkPageLoading('large-text');
    await _capture('05-controls-large-text');
    final region = _keyed('menu-region');
    await Scrollable.ensureVisible(region, alignment: .6);
    await _settle();
    final triggerPosition = _rect(region).center;
    GestureBinding.instance.handlePointerEvent(
      PointerDownEvent(
        pointer: 901,
        position: triggerPosition,
        kind: graphics.PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      ),
    );
    GestureBinding.instance.handlePointerEvent(
      PointerUpEvent(
        pointer: 901,
        position: triggerPosition,
        kind: graphics.PointerDeviceKind.mouse,
      ),
    );
    await _settle(650);
    final menu = _elements().lastWhere((e) => e.widget is ui.PopupMenu);
    final row = _elements(menu)
        .map((e) => e.widget)
        .whereType<ui.PressRegion>()
        .firstWhere((w) => w.onTap != null);
    row.onTap!();
    await _settle(100);
    _require(
      _menuBuilds == 1 && _menuSelections == 1 && menu.mounted,
      'persistent-menu-selection-keeps-menu-open',
    );
    _require(
      _elements(menu).any(
        (e) =>
            e.widget is Semantics &&
            (e.widget as Semantics).properties.checked == true,
      ),
      'persistent-menu-updates-check',
    );
    await _capture('06-menu-detail-and-selection');
    _navigatorKey.currentState!.pop();
    await _settle(700);
    _require(_errors.isEmpty, 'no-render-errors');
  } catch (error, stack) {
    _errors.add('$error\n$stack');
    code = 1;
  } finally {
    runApp(const SizedBox.shrink());
    await _settle(40);
    if (_errors.isNotEmpty || _assertions.containsValue(false)) code = 1;
    await File(p.join(_output.path, 'render-result.json')).writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'exit': code,
        'assertions': _assertions,
        'captures': _captures,
        'errors': _errors,
        'geometry': _geometry,
        'animationSampleMilliseconds': {
          '07-page-loading-entry': 120,
          '08-page-loading-exit': 120,
        },
        'network': false,
        'steamIpc': false,
        'inputInjection': false,
        'limitations': [
          'Callbacks exercise production controls; no physical pointer or scrollbar drag.',
        ],
      }),
      encoding: utf8,
      flush: true,
    );
    deadline.cancel();
    exit(code);
  }
}
