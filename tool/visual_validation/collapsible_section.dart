import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

// Offline captures of production collapsible sections during closing motion.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as graphics;

import 'package:fl_steam_lua/app/task_panel.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import '../../test/helpers/prism_test_app.dart';

final _captureKey = GlobalKey();
final _hostKey = GlobalKey();
final _fixture = ValueNotifier<_Fixture>(_Fixture.empty);
final _textScale = ValueNotifier<double>(1);
final _tasks = TaskCenter();
final _assertions = <String, bool>{};
final _captures = <String>[];
final _frames = <Map<String, Object?>>[];
final _errors = <String>[];
late Directory _output;
var _networkAttempts = 0;

const _slowMotion = 4.0;
const _settledMilliseconds = 1700;
// The pinned Prism outline spring reaches rest at approximately 0.367 seconds.
const _unfoldRestMilliseconds = 367;
const _followingTask = '下一项离线任务';
const _entryHeights = [56.0, 132.0, 76.0];
final _taskLog = List.generate(
  12,
  (index) => '记录 ${(index + 1).toString().padLeft(2, '0')}：核对离线样本。',
).join('\n');

enum _Fixture { empty, box, sliver }

class _OfflineHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    _networkAttempts++;
    throw StateError('Collapsible-section fixture must remain offline');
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

Element _keyed(String key) =>
    _elements().singleWhere((element) => element.widget.key == ValueKey(key));

Element _ofType<T extends Widget>() =>
    _elements().singleWhere((element) => element.widget is T);

Element _ancestor<T extends Widget>(Element element) {
  Element? result;
  element.visitAncestorElements((parent) {
    if (parent.widget is T) result = parent;
    return result == null;
  });
  return result!;
}

Element _text(String text, [Element? root]) => _elements(root).singleWhere(
  (element) => element.widget is Text && (element.widget as Text).data == text,
);

Rect _rect(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

List<double> _coordinates(Rect rect) => [
  rect.left,
  rect.top,
  rect.right,
  rect.bottom,
];

void _require(bool value, String name) {
  _assertions[name] = value;
  if (!value) throw StateError(name);
}

Future<void> _settle([int milliseconds = _settledMilliseconds]) async {
  await Future<void>.delayed(Duration(milliseconds: milliseconds));
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

Future<graphics.Image> _picture() {
  final boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return boundary.toImage(pixelRatio: 1.25);
}

Future<void> _writePicture(String name, Future<graphics.Image> pending) async {
  final image = await pending;
  try {
    final bytes = await image.toByteData(format: graphics.ImageByteFormat.png);
    await File(p.join(_output.path, '$name.png')).writeAsBytes(
      bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      flush: true,
    );
    _captures.add('$name.png');
  } finally {
    image.dispose();
  }
}

Element _header(Element section) => _elements(section).firstWhere(
  (element) =>
      element.widget is GestureDetector &&
      (element.widget as GestureDetector).onTap != null,
);

void _toggle(Element section) =>
    (_header(section).widget as GestureDetector).onTap!();

AnimationController? _controller(Element section) {
  for (final element in _elements(section)) {
    final widget = element.widget;
    final Animation<double>? animation = switch (widget) {
      ui.CollapsibleHeader() => widget.unfold,
      SizeTransition() => widget.sizeFactor,
      _ => null,
    };
    if (animation is AnimationController) return animation;
    if (animation is CurvedAnimation &&
        animation.parent is AnimationController) {
      return animation.parent as AnimationController;
    }
  }
  return null;
}

Map<String, Object?> _paintBounds(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  var visible = _rect(element);
  final clips = <Map<String, Object?>>[];
  RenderObject child = box;
  while (child.parent != null) {
    final parent = child.parent!;
    final clip = parent.describeApproximatePaintClip(child);
    if (clip != null) {
      final global = MatrixUtils.transformRect(
        parent.getTransformTo(null),
        clip,
      );
      visible = visible.intersect(global);
      clips.add({
        'renderType': parent.runtimeType.toString(),
        'bounds': _coordinates(global),
      });
    }
    child = parent;
  }
  var opacity = 1.0;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is FadeTransition) opacity *= widget.opacity.value;
    return true;
  });
  return {
    'bounds': _coordinates(_rect(element)),
    'paintBounds': visible.isEmpty ? null : _coordinates(visible),
    'opacity': opacity,
    'clips': clips,
  };
}

Map<String, Object?> _snapshot({
  required String name,
  required Element section,
  required Element footer,
  required Iterable<Element> contents,
  Element? card,
  double? controllerValue,
  Duration? frameTimeStamp,
  double? animationMilliseconds,
}) {
  final header = _rect(_header(section));
  final content = contents.map(_paintBounds).toList();
  final frame = <String, Object?>{
    'name': name,
    'frameMilliseconds': frameTimeStamp == null
        ? null
        : frameTimeStamp.inMicroseconds / 1000,
    'controllerValue': controllerValue,
    'animationMilliseconds': animationMilliseconds,
    'header': _coordinates(header),
    'card': card == null ? null : _coordinates(_rect(card)),
    'following': _coordinates(_rect(footer)),
    'contents': content,
  };
  _frames.add(frame);
  var clipsClearHeader = true;
  for (final entry in content) {
    final bounds = entry['paintBounds'] as List<double>?;
    if (bounds != null && (entry['opacity'] as double) > .001) {
      clipsClearHeader &= bounds[1] >= header.bottom - .5;
    }
  }
  _require(clipsClearHeader, '$name-content-paint-clipped-below-header');
  return frame;
}

Future<void> _closeAndCapture({
  required String prefix,
  required Element Function() section,
  required Element Function() footer,
  required Iterable<Element> Function() contents,
  required Map<String, Object?> collapsed,
  Element Function()? card,
  bool fullSequence = false,
}) async {
  final expanded = _snapshot(
    name: '$prefix-expanded',
    section: section(),
    card: card?.call(),
    footer: footer(),
    contents: contents(),
    controllerValue: 1,
  );
  final pictures = <(String, Future<graphics.Image>)>[
    ('$prefix-expanded', _picture()),
  ];
  final samples = <int, Map<String, Object?>>{};
  const duration = _unfoldRestMilliseconds;
  final targets = fullSequence ? [48, 120, 216, duration] : [120, duration];
  AnimationController? animation = _controller(section());
  final finished = Completer<void>();
  final started = SchedulerBinding.instance.currentFrameTimeStamp;
  var nextTarget = 0;
  void inspect(Duration timestamp) {
    try {
      animation ??= _controller(section());
      final controller = animation!;
      final elapsed = (timestamp - started).inMicroseconds / 1000;
      while (nextTarget < targets.length) {
        final target = targets[nextTarget];
        if (target == duration ? !controller.isDismissed : elapsed < target) {
          break;
        }
        final stage = target == duration ? 'closed' : 'closing-${target}ms';
        final name = '$prefix-$stage';
        samples[target] = _snapshot(
          name: name,
          section: section(),
          card: card?.call(),
          footer: footer(),
          contents: contents(),
          controllerValue: controller.value,
          frameTimeStamp: timestamp,
          animationMilliseconds: elapsed,
        );
        pictures.add((name, _picture()));
        nextTarget++;
      }
      if (nextTarget == targets.length) {
        finished.complete();
      } else {
        WidgetsBinding.instance.addPostFrameCallback(inspect);
        WidgetsBinding.instance.scheduleFrame();
      }
    } catch (error, stack) {
      finished.completeError(error, stack);
    }
  }

  _toggle(section());
  WidgetsBinding.instance.addPostFrameCallback(inspect);
  WidgetsBinding.instance.scheduleFrame();
  await finished.future.timeout(const Duration(seconds: 8));
  // Encode after motion sampling so PNG encoding cannot delay later frames.
  for (final (name, image) in pictures) {
    await _writePicture(name, image);
  }
  final expandedFollowing = (expanded['following'] as List<double>)[1];
  final middleFollowing = (samples[120]!['following'] as List<double>)[1];
  final closedFollowing = (samples[duration]!['following'] as List<double>)[1];
  final collapsedFollowing = (collapsed['following'] as List<double>)[1];
  _require(
    middleFollowing < expandedFollowing - 1,
    '$prefix-layout-shrinks-during-motion',
  );
  _require(
    (closedFollowing - collapsedFollowing).abs() <= .75,
    '$prefix-following-content-restored-within-one-duration',
  );
  if (card != null) {
    final closedCard = samples[duration]!['card'] as List<double>;
    final collapsedCard = collapsed['card'] as List<double>;
    _require(
      ((closedCard[3] - closedCard[1]) - (collapsedCard[3] - collapsedCard[1]))
              .abs() <=
          .75,
      '$prefix-card-has-no-blank-tail-after-one-duration',
    );
  }
  if (fullSequence) {
    final earlyFollowing = (samples[48]!['following'] as List<double>)[1];
    _require(
      earlyFollowing < expandedFollowing - 1 &&
          middleFollowing < earlyFollowing - 1,
      '$prefix-layout-follows-early-and-middle-animation-frames',
    );
  }
  _require(_errors.isEmpty, '$prefix-no-rendering-errors');
}

Widget _entry(String prefix, int index) => SizedBox(
  key: ValueKey('$prefix-entry-$index'),
  height: _entryHeights[index],
  width: double.infinity,
  child: ui.DecorationListItem(
    title: Text('离线样本 ${index + 1}'),
    subtitle: index == 1 ? const Text('不同高度的内容条目\n用于观察收起过程的布局与裁剪。') : null,
    leading: const ui.GlyphIcon(flapp.AppGlyphs.profiles),
  ),
);

Widget _footer(String prefix) => ui.Card(
  key: ValueKey('$prefix-footer'),
  inert: true,
  child: const SizedBox(
    height: 56,
    width: double.infinity,
    child: Center(child: Text('后续内容')),
  ),
);

Widget _fixtureBody(_Fixture fixture) => switch (fixture) {
  _Fixture.empty => const SizedBox.expand(),
  _Fixture.box => ListView(
    padding: const EdgeInsets.fromLTRB(24, flapp.pageContentTopInset, 24, 24),
    children: [
      ui.Card(
        key: const ValueKey('box-card'),
        inert: true,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: flapp.CollapsibleSection(
            key: const ValueKey('box-section'),
            label: '不同高度的内容',
            initiallyExpanded: false,
            itemCount: _entryHeights.length,
            itemBuilder: (_, index) => _entry('box', index),
          ),
        ),
      ),
      const SizedBox(height: 8),
      _footer('box'),
    ],
  ),
  _Fixture.sliver => CustomScrollView(
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          24,
          flapp.pageContentTopInset,
          24,
          24,
        ),
        sliver: SliverMainAxisGroup(
          slivers: [
            ui.SliverCollapsibleSection(
              key: const ValueKey('sliver-section'),
              label: '同样内容的 Sliver 对照',
              initiallyExpanded: false,
              itemCount: _entryHeights.length,
              itemBuilder: (_, index) => _entry('sliver', index),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
            SliverToBoxAdapter(child: _footer('sliver')),
          ],
        ),
      ),
    ],
  ),
};

Widget _app() => TestApp(
  theme: appui.buildAppTheme().copyWith(platform: TargetPlatform.windows),
  locale: const Locale('zh'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: appLocalizationsDelegates,
  scrollBehavior: const ui.BaseScrollBehavior(),
  builder: (context, child) => ValueListenableBuilder<double>(
    valueListenable: _textScale,
    child: child,
    builder: (context, scale, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(scale),
        disableAnimations: false,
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
              title: context.l10n.tasks,
              body: ValueListenableBuilder<_Fixture>(
                valueListenable: _fixture,
                builder: (_, fixture, _) => _fixtureBody(fixture),
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

Future<void> _taskScenario(String prefix, {bool fullSequence = false}) async {
  _fixture.value = _Fixture.empty;
  await _settle(150);
  unawaited(showTaskPanel(context: _hostKey.currentContext!, tasks: _tasks));
  await _settle(450);
  Element section() => _ofType<flapp.CollapsibleSection>();
  Element card() => _ancestor<ui.Card>(section());
  Element footer() => _ancestor<ui.Card>(_text(_followingTask));
  Iterable<Element> contents() => _elements(section()).where(
    (element) =>
        element.widget is Text && (element.widget as Text).data == _taskLog,
  );
  final collapsed = _snapshot(
    name: '$prefix-collapsed-reference',
    section: section(),
    card: card(),
    footer: footer(),
    contents: contents(),
    controllerValue: 0,
  );
  _require(
    !MediaQuery.disableAnimationsOf(section()),
    '$prefix-motion-is-enabled',
  );
  _toggle(section());
  await _settle();
  _require(contents().isNotEmpty, '$prefix-production-task-logs-expanded');
  await _closeAndCapture(
    prefix: prefix,
    section: section,
    card: card,
    footer: footer,
    contents: contents,
    collapsed: collapsed,
    fullSequence: fullSequence,
  );
  Navigator.of(_ofType<TaskPanel>()).pop();
  await _settle(950);
}

Future<void> _sectionScenario(_Fixture mode, String prefix) async {
  _fixture.value = mode;
  await _settle(200);
  final kind = mode.name;
  Element section() => _keyed('$kind-section');
  Element footer() => _keyed('$kind-footer');
  Element? card() => mode == _Fixture.box ? _keyed('box-card') : null;
  Iterable<Element> contents() => _elements(section()).where(
    (element) => List.generate(
      _entryHeights.length,
      (index) => ValueKey('$kind-entry-$index'),
    ).contains(element.widget.key),
  );
  final collapsed = _snapshot(
    name: '$prefix-collapsed-reference',
    section: section(),
    card: card(),
    footer: footer(),
    contents: contents(),
    controllerValue: 0,
  );
  _toggle(section());
  await _settle();
  _require(
    contents().length == _entryHeights.length,
    '$prefix-all-variable-height-entries-expanded',
  );
  await _closeAndCapture(
    prefix: prefix,
    section: section,
    card: mode == _Fixture.box ? () => card()! : null,
    footer: footer,
    contents: contents,
    collapsed: collapsed,
  );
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
  final previousDilation = timeDilation;
  HttpOverrides.global = _OfflineHttpOverrides();
  timeDilation = _slowMotion;
  final deadline = Timer(const Duration(seconds: 60), () => exit(124));
  var code = 0;
  try {
    await _tasks.run(_followingTask, (task) async {
      task.report('离线样本已完成。', 1);
    });
    await _tasks.run(localizationsFor('zh').updateKeySubscriptions, (
      task,
    ) async {
      task.report('已完成离线数据检查。', 1);
      task.log(_taskLog);
    });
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
    await _settle(250);
    await _taskScenario('01-task-wide', fullSequence: true);
    await _sectionScenario(_Fixture.box, '02-box-variable-height');
    await _sectionScenario(_Fixture.sliver, '03-sliver-control');
    _textScale.value = 1.25;
    await windowManager.setSize(const Size(760, 560));
    await _settle(400);
    await _taskScenario('04-task-narrow');
    _require(_networkAttempts == 0, 'no-network-attempts');
  } catch (error, stack) {
    _errors.add('$error\n$stack');
    code = 1;
  } finally {
    runApp(const SizedBox.shrink());
    await _settle(50);
    _tasks.dispose();
    _fixture.dispose();
    _textScale.dispose();
    timeDilation = previousDilation;
    HttpOverrides.global = previousOverrides;
    if (_errors.isNotEmpty || _assertions.containsValue(false)) code = 1;
    await File(p.join(_output.path, 'render-result.json')).writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'exit': code,
        'errors': _errors,
        'assertions': _assertions,
        'captures': _captures,
        'frames': _frames,
        'timeDilation': _slowMotion,
        'unfoldRestMilliseconds': _unfoldRestMilliseconds,
        'networkAttempts': _networkAttempts,
        'steamIpc': false,
        'network': false,
        'inputInjection': false,
      }),
      encoding: utf8,
      flush: true,
    );
    deadline.cancel();
    exit(code);
  }
}
