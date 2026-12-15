import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

// Offline Windows rendering of shared side-sheet fades and production lists.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as graphics;

import 'package:fl_steam_lua/app/task_panel.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/cloud/cloud_workflows.dart';
import 'package:fl_steam_lua/features/library/local_game_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import '../../test/helpers/prism_test_app.dart';

const _ratio = 1.25;
final _captureKey = GlobalKey();
final _hostKey = GlobalKey();
final _scale = ValueNotifier<double>(1);
final _tasks = TaskCenter();
final _errors = <String>[];
final _captures = <String>[];
final _assertions = <String, bool>{};
final _geometry = <String, List<double>>{};
final _pixels = <String, Object>{};
late Directory _output;
var _networkAttempts = 0;

class _OfflineOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    _networkAttempts++;
    throw StateError('Side-sheet fixture must remain offline');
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

Element get _sheet => _elements().singleWhere(
  (element) => element.widget is flapp.SideSheetScaffold,
);

Element get _list =>
    _elements(_sheet).firstWhere((element) => element.widget is ListView);

ScrollPosition get _position => _scrollPositionIn(_list);

ScrollPosition _scrollPositionIn(Element parent) =>
    _elements(parent)
        .whereType<StatefulElement>()
        .map((element) => element.state)
        .whereType<ScrollableState>()
        .first
        .position;

Rect _rect(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

void _require(bool value, String name) {
  _assertions[name] = value;
  if (!value) throw StateError(name);
}

void _record(String name, Rect rect) =>
    _geometry[name] = [rect.left, rect.top, rect.width, rect.height];

Future<void> _settle([int milliseconds = 350]) async {
  await Future<void>.delayed(Duration(milliseconds: milliseconds));
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

void _checkFrame(String name) {
  final sheet = _sheet;
  final frame = _rect(sheet);
  final scroll = _elements(sheet)
      .singleWhere((element) => element.widget is Scrollable);
  final viewport = _rect(scroll);
  _record('$name-sheet', frame);
  _record('$name-viewport', viewport);
  _require(
    (viewport.top - frame.top).abs() < .5 &&
        (viewport.bottom - frame.bottom).abs() < .5,
    '$name-full-height-scroll-viewport',
  );
  _require(
    _elements(sheet)
            .where((element) => element.widget is ui.FloatingHeader)
            .length ==
        1,
    '$name-framework-floating-header',
  );
  final bottom = _elements(sheet).singleWhere(
    (element) => element.widget.key == const ValueKey('side-sheet-bottom-fade'),
  );
  final fade = bottom.widget as flapp.FadeEdge;
  _require(
    fade.side == flapp.FadeEdgeSide.bottom && fade.extent == 24,
    '$name-shared-bottom-fade',
  );
}

Future<void> _capture(
  String name, {
  bool checkTop = false,
  bool checkBottom = false,
  Rect? bottomViewport,
}) async {
  final boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: _ratio);
  try {
    if (checkTop || checkBottom) {
      final data = await image.toByteData(
        format: graphics.ImageByteFormat.rawRgba,
      );
      final origin = boundary.localToGlobal(Offset.zero);
      final sheet = _rect(_sheet);
      List<int> sample(double x, double y) {
        final point = (Offset(x, y) - origin) * _ratio;
        final offset = (point.dy.floor() * image.width + point.dx.floor()) * 4;
        return List.generate(3, (channel) => data!.getUint8(offset + channel));
      }

      // The 16 px title/trailing gap stays clear of text and the row glyph.
      final x = sheet.right - 48;
      final page = sample(sheet.left + 4, sheet.bottom - 2);
      int distance(List<int> a, List<int> b) =>
          List.generate(3, (i) => (a[i] - b[i]).abs()).reduce(math.max);
      if (checkTop) {
        final faded = sample(x, sheet.top + 67);
        final clear = sample(x, sheet.top + 86);
        _pixels['$name-top'] = {'page': page, 'faded': faded, 'clear': clear};
        _require(
          distance(clear, page) >= distance(faded, page) + 1,
          '$name-top-scrim-actually-fades-to-content',
        );
      }
      if (checkBottom) {
        final viewport = bottomViewport ?? sheet;
        final edge = sample(x, viewport.bottom - 2);
        final middle = sample(x, viewport.bottom - 12);
        final clear = sample(x, viewport.bottom - 30);
        _pixels['$name-bottom'] = {
          'page': page,
          'edge': edge,
          'middle': middle,
          'clear': clear,
        };
        _require(
          distance(edge, page) <= 3,
          '$name-bottom-reaches-page-surface',
        );
        _require(
          distance(clear, page) >= distance(edge, page) + 4,
          '$name-bottom-content-gradually-disappears',
        );
        _require(
          distance(middle, page) > distance(edge, page) &&
              distance(middle, page) < distance(clear, page),
          '$name-bottom-intermediate-alpha-visible',
        );
      }
    }
    final png = await image.toByteData(format: graphics.ImageByteFormat.png);
    await File(p.join(_output.path, '$name.png')).writeAsBytes(
      png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      flush: true,
    );
    _captures.add('$name.png');
  } finally {
    image.dispose();
  }
}

Widget _app() => LocalGameCatalog(
  games: List.generate(
    80,
    (i) => GameEntry(
      appId: 1000 + i,
      name: '本地游戏 ${i.toString().padLeft(2, '0')}',
      isInstalled: true,
      luaPath: i.isEven ? '$i.lua' : null,
    ),
  ),
  child: TestApp(
    theme: appui.buildAppTheme().copyWith(platform: TargetPlatform.windows),
    locale: const Locale('zh'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    scrollBehavior: const ui.BaseScrollBehavior(),
    builder: (context, child) => ValueListenableBuilder<double>(
      valueListenable: _scale,
      child: child,
      builder: (context, scale, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: flapp.StatusManager(child: child!),
      ),
    ),
    home: Builder(
      key: _hostKey,
      builder: (context) => TestPage(
        child: Column(
          children: [
            const appui.WindowHeader(),
            Expanded(
              child: flapp.AppScaffold(
                title: context.l10n.steamVersionTitle,
                actions: [LocalGamePickerButton(onSelected: (_) {})],
                body: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

Future<void> _openPicker() async {
  final button = _elements().singleWhere(
    (element) => element.widget is LocalGamePickerButton,
  );
  final action = _elements(button)
      .map((element) => element.widget)
      .whereType<flapp.DashboardIconButton>()
      .single;
  action.onPressed!();
  await _settle();
}

Future<void> _pickerSize(String size, String prefix) async {
  _position.jumpTo(0);
  await _settle();
  _require(
    (_position.pixels - _position.minScrollExtent).abs() < .5,
    '$size-picker-is-at-start-before-top-capture',
  );
  _checkFrame('$size-picker-top');
  final first = _elements(_sheet).singleWhere(
    (element) => element.widget.key == const ValueKey('game-picker-1000'),
  );
  _require(
    _rect(first).top >=
        _rect(_sheet).top + flapp.SideSheetScaffold.headerHeight,
    '$size-first-game-clears-header-before-scroll',
  );
  await _capture('$prefix-top');

  _position.jumpTo(140);
  await _settle();
  _checkFrame('$size-picker-middle');
  _require(
    _elements(_sheet)
        .where(
          (element) =>
              element.widget.key is ValueKey<String> &&
              (element.widget.key as ValueKey<String>).value.startsWith(
                'game-picker-',
              ),
        )
        .any(
          (element) =>
              _rect(element).top <
              _rect(_sheet).top + flapp.SideSheetScaffold.headerHeight,
        ),
    '$size-game-rows-scroll-under-floating-header',
  );
  await _capture('$prefix-middle', checkTop: true, checkBottom: true);

  _position.jumpTo(_position.maxScrollExtent);
  await _settle();
  final last = _elements(_sheet).singleWhere(
    (element) => element.widget.key == const ValueKey('game-picker-1079'),
  );
  _record('$size-last-game', _rect(last));
  _require(
    _rect(last).bottom <= _rect(_sheet).bottom - 23.5,
    '$size-last-game-remains-above-bottom-fade',
  );
  await _capture('$prefix-bottom');
}

Rect _checkConfirmation(String name) {
  final sheet = _sheet;
  final frame = _rect(sheet);
  _require(
    !(sheet.widget as flapp.SideSheetScaffold).fadeBottom,
    '$name-frame-does-not-fade-fixed-footer',
  );
  final fade = _elements(sheet)
      .singleWhere((element) => element.widget is flapp.FadeEdge);
  final mask = fade.widget as flapp.FadeEdge;
  _require(
    mask.side == flapp.FadeEdgeSide.bottom && mask.extent == 24,
    '$name-scroll-content-uses-bottom-fade-24',
  );
  var maskInsideExpanded = false;
  fade.visitAncestorElements((ancestor) {
    if (ancestor.widget is Expanded) {
      maskInsideExpanded = true;
      return false;
    }
    return true;
  });
  _require(maskInsideExpanded, '$name-only-expanded-content-is-faded');
  final scroll = _elements(_list)
      .firstWhere((element) => element.widget is Scrollable);
  final viewport = _rect(scroll);
  _record('$name-viewport', viewport);
  _require(
    (viewport.top - frame.top).abs() < .5,
    '$name-list-reaches-floating-header',
  );
  final buttons = _elements(sheet)
      .where((element) => element.widget is ui.TonalButton)
      .toList();
  _require(buttons.length == 2, '$name-two-footer-actions');
  for (var index = 0; index < buttons.length; index++) {
    final element = buttons[index];
    final button = element.widget as ui.TonalButton;
    final rect = _rect(element);
    _record('$name-footer-button-$index', rect);
    var masked = false;
    element.visitAncestorElements((ancestor) {
      if (ancestor.widget is flapp.FadeEdge) masked = true;
      return true;
    });
    _require(!masked, '$name-footer-button-$index-outside-mask');
    _require(button.onPressed != null, '$name-footer-button-$index-clickable');
    _require(
      rect.left >= frame.left + 16 &&
          rect.right <= frame.right - 15.5 &&
          rect.bottom <= frame.bottom - 15.5 &&
          rect.top >= viewport.bottom + 15.5,
      '$name-footer-button-$index-fully-visible-below-viewport',
    );
  }
  return viewport;
}

Future<void> _confirmation() async {
  final result = confirmCloudOperation(
    _hostKey.currentContext!,
    title: _hostKey.currentContext!.l10n.confirm,
    stopSteam: false,
    details: List.generate(
      20,
      (index) => (
        '存档位置 ${index.toString().padLeft(2, '0')}',
        '离线样本 / 游戏存档 / ${index.toString().padLeft(2, '0')}',
      ),
    ),
  );
  await _settle();
  _position.jumpTo(150);
  await _settle();
  final viewport = _checkConfirmation('confirmation-large-text-middle');
  await _capture(
    '07-cloud-confirm-large-text-middle',
    checkBottom: true,
    bottomViewport: viewport,
  );
  _position.jumpTo(_position.maxScrollExtent);
  await _settle();
  final endViewport = _checkConfirmation('confirmation-large-text-bottom');
  final last = _elements(_sheet).singleWhere((element) {
    final widget = element.widget;
    return widget is ui.DecorationListItem &&
        widget.title is Text &&
        (widget.title as Text).data == '存档位置 19';
  });
  _record('confirmation-last-row', _rect(last));
  _require(
    _rect(last).bottom <= endViewport.bottom - 23.5,
    'confirmation-last-row-scrolls-clear-of-bottom-fade',
  );
  await _capture('08-cloud-confirm-large-text-bottom');
  final cancel = _elements(_sheet)
      .map((element) => element.widget)
      .whereType<ui.TonalButton>()
      .singleWhere(
        (button) => button.label == _hostKey.currentContext!.l10n.cancel,
      );
  cancel.onPressed!();
  _require(!await result, 'confirmation-cancel-returns-false');
  await _settle();
  _require(
    !_elements().any((element) => element.widget is flapp.SideSheetScaffold),
    'confirmation-cancel-closes-production-sheet',
  );
}

Future<void> _run() async {
  await _openPicker();
  await _pickerSize('wide', '01-picker-wide');
  final frame = _rect(_sheet);
  final search = _elements(_sheet)
      .map((element) => element.widget)
      .whereType<flapp.SideSheetHeaderButton>()
      .singleWhere(
        (button) => button.tooltip == _hostKey.currentContext!.l10n.search,
      );
  search.onPressed!();
  await _settle();
  _require(_rect(_sheet) == frame, 'search-preserves-sheet-geometry');
  _require(
    _elements(_sheet).where((element) => element.widget is TextField).length ==
        1,
    'search-uses-framework-toolbar-field',
  );
  await _capture('02-picker-wide-search');
  final cancel = _elements(_sheet)
      .map((element) => element.widget)
      .whereType<flapp.SideSheetHeaderButton>()
      .singleWhere(
        (button) => button.tooltip == _hostKey.currentContext!.l10n.cancel,
      );
  cancel.onPressed!();
  await _settle();
  // Finish the previous bottom-of-list sample before changing row heights.
  // A lazy sliver can correct its old offset as resized rows are measured;
  // establish the first row at the old size, then resize that settled viewport.
  _position.jumpTo(0);
  await _settle();
  _require(
    (_position.pixels - _position.minScrollExtent).abs() < .5 &&
        _elements(_sheet).any(
          (element) => element.widget.key == const ValueKey('game-picker-1000'),
        ),
    'picker-first-row-restored-before-resize',
  );
  _scale.value = 1.5;
  await windowManager.setSize(const Size(760, 560));
  await _settle();
  await _pickerSize('large-text', '03-picker-large-text');
  Navigator.of(_sheet).pop();
  await _settle();

  for (var i = 0; i < 60; i++) {
    final task = _tasks.begin('缓存检查 ${i.toString().padLeft(2, '0')}');
    task.reportProgress('离线样本 · 已完成', 1);
    _tasks.complete(task);
  }
  _scale.value = 1;
  await windowManager.setSize(const Size(1280, 900));
  await _settle();
  unawaited(showTaskPanel(context: _hostKey.currentContext!, tasks: _tasks));
  await _settle(450);
  final panel = _elements().singleWhere(
    (element) => element.widget is TaskPanel,
  );
  final tasks = _scrollPositionIn(panel);
  _require(
    !_elements().any((element) => element.widget is flapp.SideSheetScaffold),
    'tasks-float-above-the-page',
  );
  tasks.jumpTo(135);
  await _settle();
  await _capture('04-tasks-wide-middle');
  _scale.value = 1.5;
  await windowManager.setSize(const Size(760, 560));
  await _settle();
  await _capture('05-tasks-large-text-middle');
  tasks.jumpTo(tasks.maxScrollExtent);
  await _settle();
  await _capture('06-tasks-large-text-bottom');
  Navigator.of(panel).pop();
  await _settle(450);
  await _confirmation();
  _require(_errors.isEmpty, 'no-flutter-rendering-errors');
  _require(_networkAttempts == 0, 'no-network-attempts');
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
  HttpOverrides.global = _OfflineOverrides();
  final deadline = Timer(const Duration(seconds: 50), () => exit(124));
  var code = 0;
  try {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        size: Size(1280, 900),
        minimumSize: Size(600, 500),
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
    await _run();
  } catch (error, stack) {
    _errors.add('$error\n$stack');
    code = 1;
  } finally {
    runApp(const SizedBox.shrink());
    await _settle(50);
    _tasks.dispose();
    _scale.dispose();
    HttpOverrides.global = previousOverrides;
    if (_errors.isNotEmpty || _assertions.containsValue(false)) code = 1;
    await File(p.join(_output.path, 'render-result.json')).writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'exit': code,
        'errors': _errors,
        'assertions': _assertions,
        'captures': _captures,
        'geometry': _geometry,
        'pixels': _pixels,
        'networkAttempts': _networkAttempts,
        'network': false,
        'steamIpc': false,
        'inputInjection': false,
      }),
    );
    deadline.cancel();
    exit(code);
  }
}
