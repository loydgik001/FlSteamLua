import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

// Offline Windows rendering of Steam client version action availability.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as graphics;

import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/app/task_panel.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/library/kv1.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/steam_versions/steam_version_service.dart';
import 'package:fl_steam_lua/features/steam_versions/steam_versions_page.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:http/testing.dart';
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
final _geometry = <String, List<double>>{};
final _cornerPixels = <String, List<int>>{};
const _pixelRatio = 1.25;
late Directory _output;
late SteamVersionService _service;
late SteamClientVersion _version;
var _networkAttempts = 0;
var _httpRequests = 0;

class _OfflineOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    _networkAttempts++;
    throw StateError('Steam version fixture must remain offline');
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

Element _row(String label) => _elements(_sheet).singleWhere((element) {
  final widget = element.widget;
  return widget is ui.DecorationListItem &&
      widget.title is Text &&
      (widget.title as Text).data == label;
});

Rect _rect(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

void _recordRect(String name, Rect rect) {
  _geometry[name] = [rect.left, rect.top, rect.width, rect.height];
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

Future<void> _capture(String name, {Rect? disabledBottomRow}) async {
  final boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: _pixelRatio);
  if (disabledBottomRow != null) {
    final pixels = await image.toByteData(
      format: graphics.ImageByteFormat.rawRgba,
    );
    final origin = boundary.localToGlobal(Offset.zero);
    List<int> sample(Offset position) {
      final point = (position - origin) * _pixelRatio;
      final offset = (point.dy.floor() * image.width + point.dx.floor()) * 4;
      return List.generate(4, (index) => pixels!.getUint8(offset + index));
    }

    for (final (side, corner, background) in [
      (
        'left',
        Offset(disabledBottomRow.left + 2, disabledBottomRow.bottom - 2),
        Offset(disabledBottomRow.left - 3, disabledBottomRow.bottom - 2),
      ),
      (
        'right',
        Offset(disabledBottomRow.right - 2, disabledBottomRow.bottom - 2),
        Offset(disabledBottomRow.right + 3, disabledBottomRow.bottom - 2),
      ),
    ]) {
      final actual = sample(corner);
      final expected = sample(background);
      _cornerPixels['$name-$side-corner'] = actual;
      _cornerPixels['$name-$side-background'] = expected;
      _require(
        List.generate(
          3,
          (channel) => (actual[channel] - expected[channel]).abs(),
        ).every((difference) => difference <= 3),
        '$name-disabled-mask-clipped-at-bottom-$side-corner',
      );
    }
  }
  final bytes = await image.toByteData(format: graphics.ImageByteFormat.png);
  await File(p.join(_output.path, '$name.png')).writeAsBytes(
    bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    flush: true,
  );
  image.dispose();
  _captures.add('$name.png');
}

bool _masked(Element row) {
  ui.DisabledMask? mask;
  row.visitAncestorElements((element) {
    if (element.widget case final ui.DisabledMask found) {
      mask = found;
      return false;
    }
    return true;
  });
  return mask!.status;
}

void _checkAction(String label, bool enabled, String name) {
  final row = _row(label);
  final action = row.widget as ui.DecorationListItem;
  _require((action.onPressed != null) == enabled, '$name-row-enabled');
  final surface = _elements(row)
      .map((element) => element.widget)
      .whereType<ui.PressSurface>()
      .single;
  _require((surface.onPressed != null) == enabled, '$name-callback');
  _require(_masked(row) == !enabled, '$name-shared-disabled-mask');
  _require(
    surface.shape is RoundedSuperellipseBorder,
    '$name-shared-row-shape',
  );
}

void _checkNoInlineFeedback(String name) {
  _require(
    !_elements().any(
      (element) =>
          element.widget is ui.Card && (element.widget as ui.Card).isError,
    ),
    '$name-no-inline-error-card',
  );
  _require(
    !_elements().any(
      (element) =>
          element.widget is SelectableText &&
          (element.widget as SelectableText).data == 'Task cancelled',
    ),
    '$name-no-raw-cancellation-message',
  );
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
      child: flapp.StatusManager(
        topOffset: appui.windowHeaderHeight + ui.pageToolbarHeight,
        child: child!,
      ),
    ),
  ),
  home: Builder(
    key: _hostKey,
    builder: (context) => TestPage(
      child: Column(
        children: [
          const appui.WindowHeader(),
          Expanded(
            child: SteamVersionsPage(service: _service, tasks: _tasks),
          ),
        ],
      ),
    ),
  ),
);

SteamClientVersion _fixture() {
  const files = {
    'public.zip.fixture': [1, 2, 3, 4],
    'steam_win64.zip.fixture': [5, 6, 7, 8, 9, 10, 11, 12],
  };
  Map<String, String> package(String name) => {
    'file': name,
    'size': '${files[name]!.length}',
    'sha2': sha256.convert(files[name]!).toString(),
  };
  return SteamClientVersion(
    arch: 'win64',
    build: '1792618285',
    manifest: Kv1.stringify({
      'win64': {
        'version': '1792618285',
        'public_all': package('public.zip.fixture'),
        'steam_win64': {
          ...package('steam_win64.zip.fixture'),
          'IsBootstrapperPackage': '1',
        },
      },
    }),
    source: 'official',
    manifestUrl: '${SteamVersionService.cdn}/steam_client_win64',
  );
}

Future<void> _openDetails() async {
  final row = _elements().singleWhere(
    (element) =>
        element.widget is ui.DecorationListItem &&
        element.widget.key == ValueKey(_version.id),
  );
  (row.widget as ui.DecorationListItem).onPressed!();
  await _settle();
}

Element _taskCard(TaskProgress task) => _elements().singleWhere(
  (element) =>
      element.widget is ui.Card &&
      _elements(element).any(
        (child) =>
            child.widget is Text && (child.widget as Text).data == task.title,
      ),
);

Element _retryButton(TaskProgress task) =>
    _elements(_taskCard(task)).singleWhere(
      (element) =>
          element.widget is ui.TonalButton &&
          (element.widget as ui.TonalButton).label ==
              _hostKey.currentContext!.l10n.retry,
    );

void _checkRetry(TaskProgress task, String name) {
  final button = _retryButton(task);
  final widget = button.widget as ui.TonalButton;
  _require(task.canRetry && widget.onPressed != null, '$name-retry-enabled');
  _require(
    widget.size == ui.TonalButtonSize.compact,
    '$name-shared-compact-button',
  );
  final buttonRect = _rect(button);
  final cardRect = _rect(_taskCard(task));
  final panel = _elements().singleWhere(
    (element) => element.widget is TaskPanel,
  );
  final viewport = _rect(
    _elements(panel).firstWhere((element) => element.widget is Scrollable),
  );
  _require(
    buttonRect.left >= cardRect.left &&
        buttonRect.right <= cardRect.right &&
        buttonRect.top >= cardRect.top &&
        buttonRect.bottom <= cardRect.bottom &&
        buttonRect.top >= viewport.top &&
        buttonRect.bottom <= viewport.bottom,
    '$name-retry-fits-card-and-visible-panel',
  );
}

Future<void> _runRetryScenario() async {
  Navigator.of(_sheet).pop();
  await _settle();
  _textScale.value = 1;
  await windowManager.setSize(const Size(1280, 900));
  await _settle();
  _tasks.clearCompleted();
  final texts = _hostKey.currentContext!.l10n;
  final release = Completer<void>();
  var attempts = 0;
  try {
    await _tasks.run('${texts.steamVersionDownload} · 1792618285 · win64', (
      task,
    ) async {
      attempts++;
      task.reportProgress(
        texts.steamVersionDownloadProgress('public.zip.fixture', '4', '12'),
        1 / 3,
      );
      if (attempts == 1) {
        throw const SocketException('Offline fixture interruption');
      }
      await release.future;
    }, retryable: true);
  } on SocketException {
    // The production task center retains the retryable failed task.
  }
  final failed = _tasks.tasks.single;
  try {
    await _tasks.run('${texts.steamVersionDownload} · 1791918634 · win64', (
      task,
    ) async {
      task.reportProgress(texts.operationCancelled, .25);
      _tasks.cancel(task.task.id);
      task.checkCancelled();
    }, retryable: true);
  } on TaskCancelled {
    // Cancellation keeps the download action available for another attempt.
  }
  final cancelled = _tasks.tasks.first;
  _require(
    failed.status == TaskStatus.failed &&
        cancelled.status == TaskStatus.cancelled,
    'retry-fixture-uses-failed-and-cancelled-production-tasks',
  );
  unawaited(showTaskPanel(context: _hostKey.currentContext!, tasks: _tasks));
  await _settle(450);
  _checkRetry(failed, 'wide-failed-task');
  _checkRetry(cancelled, 'wide-cancelled-task');
  await _capture('08-steam-version-task-retry-1280');

  _textScale.value = 1.5;
  await windowManager.setSize(const Size(760, 560));
  await _settle();
  _checkRetry(failed, 'large-text-failed-task');
  _checkRetry(cancelled, 'large-text-cancelled-task');
  await _capture('09-steam-version-task-retry-large-text-760');

  (_retryButton(failed).widget as ui.TonalButton).onPressed!();
  await _settle();
  _require(
    attempts == 2 &&
        _tasks.tasks.length == 2 &&
        identical(
          _tasks.tasks.singleWhere((task) => task.id == failed.id),
          failed,
        ) &&
        failed.status == TaskStatus.running &&
        failed.error == null &&
        !failed.canRetry,
    'retry-restarts-same-task-without-duplicate-or-stale-error',
  );
  _require(
    !_elements(_taskCard(failed)).any(
      (element) =>
          element.widget is ui.TonalButton &&
          (element.widget as ui.TonalButton).label == texts.retry,
    ),
    'running-task-has-no-retry-action',
  );
  _checkRetry(cancelled, 'other-cancelled-task-still-retryable');
  _require(
    _elements(_taskCard(failed))
        .any((element) => element.widget is ui.LinearProgressIndicator),
    'retried-running-task-restores-production-progress-bar',
  );
  await _capture('10-steam-version-task-retrying-large-text-760');
  release.complete();
  await _settle();
  _require(
    failed.status == TaskStatus.succeeded && !failed.canRetry,
    'successful-retry-completes-existing-task',
  );
}

Future<void> _runScenario() async {
  final texts = _hostKey.currentContext!.l10n;
  _service.lastError = 'Task cancelled';
  await _service.refreshLocal();
  await _settle();
  _checkNoInlineFeedback('main-page');
  await _capture('01-steam-versions-list-1280');

  await _openDetails();
  _checkAction(texts.steamVersionDownload, true, 'absent-download');
  _checkAction(texts.steamVersionVerify, false, 'absent-verify');
  _checkAction(texts.steamVersionInstall, false, 'absent-install');
  _checkAction(texts.openFolder, false, 'absent-open-folder');
  _checkAction(texts.delete, false, 'absent-delete');
  _checkNoInlineFeedback('absent-details');
  final before = _rect(_row(texts.steamVersionVerify));
  _recordRect('absent-verify', before);
  _require(
    _rect(_row(texts.steamVersionDownload)).top >=
        _rect(_sheet).top + flapp.SideSheetScaffold.headerHeight,
    'details-content-clears-floating-header',
  );
  await _capture(
    '02-steam-versions-absent-1280',
    disabledBottomRow: _rect(_row(texts.delete)),
  );

  final folder = Directory(_service.directory(_version));
  await folder.create(recursive: true);
  await File(p.join(folder.path, 'public.zip.fixture.part')).writeAsBytes([1]);
  await _service.refreshLocal();
  await _settle();
  _checkAction(texts.steamVersionVerify, false, 'partial-verify');
  _checkAction(texts.steamVersionInstall, false, 'partial-install');
  _checkAction(texts.openFolder, true, 'partial-open-folder');
  _checkAction(texts.delete, true, 'partial-delete');
  final partial = _rect(_row(texts.steamVersionVerify));
  _recordRect('partial-verify', partial);
  _require(before == partial, 'directory-refresh-keeps-action-geometry');
  await _capture('03-steam-versions-partial-1280');

  for (final file in _version.files) {
    await File(p.join(folder.path, file.name)).writeAsBytes(
      file.name == 'public.zip.fixture'
          ? [1, 2, 3, 4]
          : [5, 6, 7, 8, 9, 10, 11, 12],
    );
  }
  await _service.refreshLocal();
  await _settle();
  _checkAction(texts.steamVersionVerify, true, 'complete-verify');
  _checkAction(texts.steamVersionInstall, true, 'complete-install');
  _checkAction(texts.openFolder, true, 'complete-open-folder');
  _checkAction(texts.delete, true, 'complete-delete');
  final complete = _rect(_row(texts.steamVersionVerify));
  _recordRect('complete-verify', complete);
  _require(before == complete, 'download-completion-keeps-action-geometry');
  await _capture('04-steam-versions-complete-1280');

  final release = Completer<void>();
  final busy = _service.operation(() => release.future);
  await WidgetsBinding.instance.endOfFrame;
  await _settle(55);
  _checkAction(texts.steamVersionDownload, false, 'busy-download');
  _checkAction(texts.steamVersionVerify, false, 'busy-verify');
  _checkAction(texts.steamVersionInstall, false, 'busy-install');
  _checkAction(texts.openFolder, false, 'busy-open-folder');
  _checkAction(texts.delete, false, 'busy-delete');
  final mask = _elements(_row(texts.steamVersionVerify))
      .singleWhere((element) => element.widget is ui.DisabledMask);
  final maskFades = _elements(mask)
      .map((element) => element.widget)
      .whereType<FadeTransition>();
  _require(
    maskFades.any((fade) => fade.opacity.value > 0 && fade.opacity.value < 1),
    'disabled-mask-intermediate-frame-sampled',
  );
  await _capture('05-steam-versions-busy-transition-1280');
  await _settle(230);
  final duringBusy = _rect(_row(texts.steamVersionVerify));
  _recordRect('busy-verify', duringBusy);
  _require(before == duringBusy, 'busy-state-keeps-action-geometry');
  await _capture('06-steam-versions-busy-1280');
  release.complete();
  await busy;
  await _settle();

  await folder.delete(recursive: true);
  await _service.refreshLocal();
  await _settle();
  _textScale.value = 1.5;
  await windowManager.setSize(const Size(760, 560));
  await _settle();
  final open = _row(texts.openFolder);
  await Scrollable.ensureVisible(open, alignment: .6);
  await _settle(180);
  _checkAction(texts.openFolder, false, 'large-text-absent-open-folder');
  _checkAction(texts.steamVersionInstall, false, 'large-text-absent-install');
  final openRect = _rect(open);
  final sheetRect = _rect(_sheet);
  _require(
    openRect.left >= sheetRect.left &&
        openRect.right <= sheetRect.right &&
        openRect.top >= sheetRect.top + flapp.SideSheetScaffold.headerHeight &&
        openRect.bottom <= sheetRect.bottom,
    'large-text-action-row-fits-sheet-and-header',
  );
  _checkNoInlineFeedback('large-text-details');
  await _capture(
    '07-steam-versions-absent-large-text-760',
    disabledBottomRow: _rect(_row(texts.delete)),
  );
  await _runRetryScenario();
  _require(_networkAttempts == 0 && _httpRequests == 0, 'no-network-requests');
  _require(_errors.isEmpty, 'no-flutter-rendering-errors');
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
  final deadline = Timer(const Duration(seconds: 40), () => exit(124));
  SettingsStore? settings;
  LibraryService? library;
  SteamVersionService? service;
  var code = 0;
  try {
    final paths = AppPaths(p.join(_output.path, 'fixture', 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('language', 'zh');
    await settings.set('steamPath', p.join(_output.path, 'fixture', 'Steam'));
    library = LibraryService(
      paths: paths,
      settings: settings,
      processSnapshotReader: () async => [],
    );
    _version = _fixture();
    service = SteamVersionService(
      paths: paths,
      settings: settings,
      library: library,
      builtInCatalog: () async => jsonEncode({
        'versions': [_version.toJson()],
      }),
      processReader: () async => [],
      client: MockClient((request) async {
        _httpRequests++;
        throw StateError(
          'Unexpected Steam version HTTP request: ${request.url}',
        );
      }),
    );
    _service = service;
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
    service?.dispose();
    library?.dispose();
    settings?.dispose();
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
        'geometry': _geometry,
        'cornerPixels': _cornerPixels,
        'networkAttempts': _networkAttempts,
        'httpRequests': _httpRequests,
        'steamIpc': false,
        'network': false,
        'inputInjection': false,
      }),
    );
    deadline.cancel();
    exit(code);
  }
}
