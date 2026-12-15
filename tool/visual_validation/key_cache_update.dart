import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

// Offline Windows rendering of completed key-subscription task summaries.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as graphics;

import 'package:fl_steam_lua/app/task_panel.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_models.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_update_summary.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import '../../test/helpers/prism_test_app.dart';

final _captureKey = GlobalKey();
final _hostKey = GlobalKey();
final _textScale = ValueNotifier<double>(1);
final _tasks = TaskCenter();
final _assertions = <String, bool>{};
final _captures = <String>[];
final _errors = <String>[];
late Directory _output;
var _networkAttempts = 0;

class _OfflineHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    _networkAttempts++;
    throw StateError('Key-cache summary fixture must remain offline');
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

Element _ofType<T extends Widget>() =>
    _elements().singleWhere((element) => element.widget is T);

Rect _rect(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

void _require(bool value, String name) {
  _assertions[name] = value;
  if (!value) throw StateError(name);
}

Future<void> _settle([int milliseconds = 450]) async {
  await Future<void>.delayed(Duration(milliseconds: milliseconds));
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

Future<void> _capture(String name) async {
  final boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.25);
  final bytes = await image.toByteData(format: graphics.ImageByteFormat.png);
  await File(p.join(_output.path, '$name.png')).writeAsBytes(
    bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    flush: true,
  );
  image.dispose();
  _captures.add('$name.png');
}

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
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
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
              body: ui.NullStatus(
                label: context.l10n.allClear,
                description:
                    context.l10n.downloadsImportsAndBackupsWillAppearHere,
                illustration: flapp.AppIllustration.data,
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

KeyCacheUpdateResult _result(String id, String name) => KeyCacheUpdateResult(
  sourceId: id,
  sourceName: name,
  depotKeys: const KeyCacheChanges(
    total: 242802,
    added: 120,
    removed: 5,
    changed: 3,
    skipped: 0,
  ),
  appTokens: const KeyCacheChanges(
    total: 9085,
    added: 20,
    removed: 2,
    changed: 1,
    skipped: 13,
  ),
);

Future<String> _completeTask(List<KeyCacheUpdateResult> results) async {
  final texts = localizationsFor('zh');
  final summary = results
      .map((result) => formatKeyCacheUpdateSummary(result, texts))
      .join('\n\n');
  await _tasks.run(texts.updateKeySubscriptions, (task) async {
    task.setResultSummary(summary);
    task.report(summary, 1);
    task.log(texts.keyCacheUpdateSkippedSummary(0, 13));
  });
  _require(
    _tasks.tasks.single.status == TaskStatus.succeeded &&
        _tasks.tasks.single.resultSummary == summary,
    'completed-task-retains-production-summary',
  );
  return summary;
}

Future<void> _openPanel() async {
  unawaited(showTaskPanel(context: _hostKey.currentContext!, tasks: _tasks));
  await _settle(450);
}

Element _summary(String value) => _elements(_ofType<TaskPanel>()).singleWhere(
  (element) => element.widget is Text && (element.widget as Text).data == value,
);

void _checkSummary(String summary, String prefix) {
  final element = _summary(summary);
  final paragraph = element.findRenderObject()! as RenderParagraph;
  final bounds = _rect(element);
  final viewport = _rect(_panelScroll().context as Element);
  _require(
    !(paragraph.didExceedMaxLines),
    '$prefix-all-summary-lines-rendered',
  );
  _require(
    bounds.left >= viewport.left + 16 && bounds.right <= viewport.right - 16,
    '$prefix-summary-fits-panel-width',
  );
  _require(bounds.top >= viewport.top, '$prefix-summary-clears-toolbar');
  final texts = localizationsFor('zh');
  _require(
    summary.contains(texts.keyCacheUpdateDepotSummary(242802, 120, 5, 3)) &&
        summary.contains(texts.keyCacheUpdateTokenSummary(9085, 20, 2, 1)) &&
        summary.contains(texts.keyCacheUpdateSkippedSummary(0, 13)),
    '$prefix-production-localization-includes-totals-additions-removals-changes-and-skips',
  );
  _require(_errors.isEmpty, '$prefix-no-render-errors');
}

ScrollableState _panelScroll() =>
    _elements(_ofType<TaskPanel>())
        .whereType<StatefulElement>()
        .map((element) => element.state)
        .whereType<ScrollableState>()
        .first;

Future<void> _runScenario() async {
  final summary = await _completeTask([
    _result('default', '默认缓存'),
    _result('steam-toolbox', 'SteamToolbox'),
  ]);
  await _openPanel();
  _checkSummary(summary, 'wide');
  await _capture('01-key-update-completed-1280');

  final logSection = _ofType<flapp.CollapsibleSection>();
  final toggle = _elements(logSection)
      .map((element) => element.widget)
      .whereType<GestureDetector>()
      .firstWhere((widget) => widget.onTap != null);
  toggle.onTap!();
  await _settle();
  final warning = localizationsFor('zh').keyCacheUpdateSkippedSummary(0, 13);
  final warningElement = _elements(logSection).singleWhere(
    (element) =>
        element.widget is Text && (element.widget as Text).data == warning,
  );
  await Scrollable.ensureVisible(warningElement, alignment: .9);
  await _settle();
  _require(
    _rect(warningElement).bottom <=
        _rect(_panelScroll().context as Element).bottom,
    'wide-skipped-entry-warning-visible-in-production-task-log',
  );
  await _capture('02-key-update-skipped-log-1280');
  Navigator.of(_ofType<TaskPanel>()).pop();
  await _settle();

  _tasks.clearCompleted();
  const longName = 'SteamToolbox — 长名称密钥订阅测试：默认缓存与应用访问令牌';
  final narrowSummary = await _completeTask([_result('long-source', longName)]);
  _textScale.value = 1.5;
  await windowManager.setSize(const Size(760, 560));
  await _settle(750);
  await _openPanel();
  _checkSummary(narrowSummary, 'large-text-760');
  _require(
    narrowSummary.startsWith(longName),
    'large-text-760-preserves-long-source-name',
  );
  await _capture('03-key-update-large-text-760-top');
  final scroll = _panelScroll();
  scroll.position.jumpTo(scroll.position.maxScrollExtent);
  await _settle();
  final bounds = _rect(_summary(narrowSummary));
  final viewport = _rect(scroll.context as Element);
  _require(
    bounds.bottom <= viewport.bottom - 16,
    'large-text-760-last-summary-line-reachable-by-scrolling',
  );
  await _capture('04-key-update-large-text-760-bottom');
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
  HttpOverrides.global = _OfflineHttpOverrides();
  final deadline = Timer(const Duration(seconds: 45), () => exit(124));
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
    await _runScenario();
  } catch (error, stack) {
    _errors.add('$error\n$stack');
    code = 1;
  } finally {
    runApp(const SizedBox.shrink());
    await _settle(50);
    _tasks.dispose();
    _textScale.dispose();
    HttpOverrides.global = previousOverrides;
    if (_errors.isNotEmpty || _assertions.containsValue(false)) code = 1;
    await File(p.join(_output.path, 'render-result.json')).writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'exit': code,
        'errors': _errors,
        'assertions': _assertions,
        'captures': _captures,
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
