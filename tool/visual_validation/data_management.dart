import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

// Offline Windows rendering of the production base-path storage workflow.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as graphics;

import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/app/data_management_page.dart';
import 'package:fl_steam_lua/app/data_management_service.dart';
import 'package:fl_steam_lua/app/task_panel.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import '../../test/helpers/prism_test_app.dart';

final _captureKey = GlobalKey();
final _hostKey = GlobalKey();
final _scale = ValueNotifier<double>(1);
final _assertions = <String, bool>{};
final _captures = <String>[];
final _errors = <String>[];
final _geometry = <String, List<double>>{};
final _opened = <String>[];
late Directory _output;
late _StorageServices _services;
late String _source;
late String _destination;
var _networkAttempts = 0;

class _OfflineOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _OfflineHttpClient();
}

class _OfflineHttpClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.isSetter || invocation.memberName == #close) return null;
    _networkAttempts++;
    throw StateError(
      'Unexpected network access in data management fixture: '
      '${invocation.memberName}',
    );
  }
}

class _StorageServices extends AppServices {
  _StorageServices(super.paths) {
    _storage = DataManagementService(
      paths: paths,
      setStorageBasePath: (path) async {
        await settings.setStorageBasePath(path);
        paths.configureBasePath(path);
      },
      beforeMove: () async {
        beforeMoves++;
        started.complete();
        await release.future;
      },
      afterMove: () async => afterMoves++,
      lanCacheStats: () async => (bytes: 0, files: 0),
      clearLanCache: () async {},
      clearMemoryCache: () {},
      clearImageCache: () {},
    );
  }

  late final DataManagementService _storage;
  final started = Completer<void>();
  final release = Completer<void>();
  var beforeMoves = 0;
  var afterMoves = 0;

  @override
  DataManagementService get dataManagement => _storage;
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

Element get _page =>
    _elements().singleWhere((element) => element.widget is DataManagementPage);

Element _key(String key) =>
    _elements(_page)
        .singleWhere((element) => element.widget.key == ValueKey(key));

ScrollPosition get _position =>
    _elements(_page)
        .whereType<StatefulElement>()
        .map((element) => element.state)
        .whereType<ScrollableState>()
        .first
        .position;

Rect _rect(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

void _record(String name, Rect rect) =>
    _geometry[name] = [rect.left, rect.top, rect.width, rect.height];

void _require(bool value, String name) {
  _assertions[name] = value;
  if (!value) throw StateError(name);
}

Future<void> _settle([int milliseconds = 350]) async {
  await Future<void>.delayed(Duration(milliseconds: milliseconds));
  WidgetsBinding.instance.scheduleFrame();
  await WidgetsBinding.instance.endOfFrame;
}

Future<void> _waitReady() async {
  for (var attempt = 0; attempt < 100; attempt++) {
    final scaffold = _elements(_page)
        .map((element) => element.widget)
        .whereType<flapp.AppScaffold>()
        .single;
    if (!scaffold.isLoading && _services.tasks.runningCount == 0) {
      await _settle();
      return;
    }
    await _settle(30);
  }
  throw StateError('Data management storage scan or migration did not finish');
}

Future<void> _capture(String name) async {
  final boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.25);
  try {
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

Future<Element> _reveal(String key) async {
  for (var attempt = 0; attempt < 20; attempt++) {
    final matches = _elements(_page)
        .where((element) => element.widget.key == ValueKey(key));
    if (matches.isNotEmpty) {
      final element = matches.single;
      await Scrollable.ensureVisible(element, alignment: .35);
      await _settle(50);
      return _key(key);
    }
    _position.jumpTo(
      (_position.pixels + _position.viewportDimension * .6).clamp(
        _position.minScrollExtent,
        _position.maxScrollExtent,
      ),
    );
    await _settle(50);
  }
  throw StateError('Data management row was not built: $key');
}

Future<void> _checkLocations(String name, {required bool enabled}) async {
  final previousOffset = _position.pixels;
  _require(
    !_elements(_page).any((element) => element.widget is ui.PopupAnchor),
    '$name-no-independent-folder-settings',
  );
  var checked = 0;
  for (final category in storageCategories) {
    final element = await _reveal('storage-location-$category');
    final row = element.widget as ui.DecorationListItem;
    final suffix = (row.key! as ValueKey<String>).value;
    final icon = _elements(element)
        .map((element) => element.widget)
        .whereType<IconButton>()
        .single;
    _require(
      (row.onPressed != null) == enabled && (icon.onPressed != null) == enabled,
      '$name-$suffix-enabled',
    );
    _require(
      icon.tooltip == _hostKey.currentContext!.l10n.openFolder &&
          icon.icon is ui.GlyphIcon &&
          (icon.icon as ui.GlyphIcon).glyph == flapp.AppGlyphs.openExternal,
      '$name-$suffix-consistent-open-icon',
    );
    final path = (row.subtitle! as Text).data!;
    _require(path.contains(_services.paths.root), '$name-$suffix-current-root');
    checked++;
  }
  _require(checked == storageCategories.length, '$name-all-storage-rows');
  _position.jumpTo(previousOffset);
  await _settle();
}

Widget _app() => TestApp(
  theme: appui.buildAppTheme().copyWith(platform: TargetPlatform.windows),
  locale: const Locale('zh'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: appLocalizationsDelegates,
  scrollBehavior: const ui.BaseScrollBehavior(),
  builder: (context, child) => ValueListenableBuilder<double>(
    valueListenable: _scale,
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
            child: DataManagementPage(
              services: _services,
              folderOpener: (path) async {
                _opened.add(path);
                return true;
              },
              pickBasePath: (current) async {
                _require(current == _source, 'picker-starts-at-current-base');
                return _destination;
              },
            ),
          ),
        ],
      ),
    ),
  ),
);

Future<void> _initial(String size, String capture) async {
  _position.jumpTo(0);
  await _settle();
  final base = _key('storage-base-path');
  final row = base.widget as ui.DecorationListItem;
  _require(
    (row.title as Text).data == _hostKey.currentContext!.l10n.storageBasePath &&
        (row.subtitle as Text).data == _source,
    '$size-single-base-path-setting',
  );
  _require(
    _elements(_page)
            .where(
              (element) =>
                  element.widget.key == const ValueKey('storage-base-path'),
            )
            .length ==
        1,
    '$size-only-one-base-path-setting',
  );
  await _checkLocations(size, enabled: true);
  final frame = _rect(_page);
  final baseRect = _rect(_key('storage-base-path'));
  _record('$size-base-path', baseRect);
  _require(
    baseRect.left >= frame.left + 15.5 &&
        baseRect.right <= frame.right - 15.5 &&
        baseRect.top >= frame.top + ui.pageToolbarHeight,
    '$size-base-path-fits-page-and-toolbar',
  );
  await _capture(capture);
}

Future<void> _run() async {
  await _waitReady();
  await _initial('wide', '01-data-management-wide');
  final root = _key('storage-open-root').widget as ui.DecorationListItem;
  root.onPressed!();
  await _settle(50);
  _require(
    _opened.single == _source,
    'application-directory-opens-active-root',
  );

  _scale.value = 1.5;
  await windowManager.setSize(const Size(760, 560));
  await _settle();
  await _initial('large-text', '02-data-management-large-text');
  final cache = await _reveal('storage-location-cache');
  final frame = _rect(_page);
  final rowRect = _rect(cache);
  _record('large-text-cache-row', rowRect);
  _require(
    rowRect.left >= frame.left + 15.5 && rowRect.right <= frame.right - 15.5,
    'large-text-location-row-stays-in-page',
  );
  await _capture('03-data-management-large-text-locations');

  _position.jumpTo(0);
  await _settle();
  _scale.value = 1;
  await windowManager.setSize(const Size(1280, 900));
  await _settle();
  final base = _key('storage-base-path');
  (base.widget as ui.DecorationListItem).onPressed!();
  await _settle();
  final confirm = _elements()
      .map((element) => element.widget)
      .whereType<ui.TextButton>()
      .singleWhere(
        (action) =>
            (action.child as Text).data ==
            _hostKey.currentContext!.l10n.confirm,
      );
  confirm.onPressed!();
  await _services.started.future;
  await _settle();
  _require(
    _services.tasks.runningCount == 1,
    'migration-registers-running-task',
  );
  final task = _services.tasks.tasks.single;
  _require(task.status == TaskStatus.running, 'migration-task-is-running');
  for (final key in ['storage-base-path', 'storage-open-root']) {
    final row = _key(key).widget as ui.DecorationListItem;
    _require(row.onPressed == null, 'migration-disables-$key');
  }
  await _checkLocations('migration', enabled: false);
  await _capture('04-data-management-migrating-wide');
  unawaited(
    showTaskPanel(context: _hostKey.currentContext!, tasks: _services.tasks),
  );
  await _settle();
  _require(
    _elements().any((element) => element.widget is ui.LinearProgressIndicator),
    'migration-task-panel-shows-production-progress',
  );
  await _capture('05-data-management-migration-task');
  _services.release.complete();
  await _waitReady();
  _require(task.status == TaskStatus.succeeded, 'migration-task-succeeded');
  _require(
    _services.paths.root == _destination,
    'migration-updates-active-root',
  );
  _require(
    _services.settings.storageBasePath == _destination,
    'migration-persists-new-root',
  );
  _require(
    _services.beforeMoves == 1 && _services.afterMoves == 1,
    'migration-runtime-hooks-run-once',
  );
  for (final entry in _fixtureFiles.entries) {
    _require(
      await File(p.join(_destination, entry.key)).readAsString() == entry.value,
      'migration-preserves-${entry.key}',
    );
    _require(
      !await File(p.join(_source, entry.key)).exists(),
      'migration-removes-old-${entry.key}',
    );
  }
  final sheet = _elements().singleWhere(
    (element) => element.widget is TaskPanel,
  );
  Navigator.of(sheet).pop();
  await _settle();
  _position.jumpTo(0);
  await _settle();
  final moved = _key('storage-base-path').widget as ui.DecorationListItem;
  _require(
    (moved.subtitle as Text).data == _destination,
    'page-refreshes-base-path',
  );
  await _checkLocations('relocated', enabled: true);
  await _capture('06-data-management-relocated-wide');
  _require(_networkAttempts == 0, 'no-network-attempts');
  _require(_errors.isEmpty, 'no-flutter-rendering-errors');
}

const _fixtureFiles = {
  'cache/sample.txt': 'isolated cache fixture',
  'backups/sample.txt': 'isolated backup fixture',
  'downloads/sample.txt': 'isolated download fixture',
  'logs/sample.txt': 'isolated log fixture',
  'data/sample.txt': 'isolated app-data fixture',
  'kernel-packages/backup/sample/core.dll': 'isolated kernel backup fixture',
  'kernel-packages/packages/sample/core.zip': 'isolated kernel package fixture',
  'custom/keep.txt': 'isolated file outside counted categories',
};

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
  _StorageServices? services;
  var code = 0;
  try {
    _source = p.join(_output.path, 'fixture', 'app');
    _destination = p.join(_output.path, 'fixture', 'moved-app');
    services = _StorageServices(AppPaths(_source));
    _services = services;
    await services.paths.initialize();
    await services.settings.set('language', 'zh');
    for (final entry in _fixtureFiles.entries) {
      final file = File(p.join(_source, entry.key));
      await file.parent.create(recursive: true);
      await file.writeAsString(entry.value);
    }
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
    if (services != null && services.tasks.runningCount > 0) {
      services.tasks.requestCancellation();
      if (!services.release.isCompleted) services.release.complete();
      await services.tasks.cancelAndWait();
    }
    runApp(const SizedBox.shrink());
    await _settle(50);
    services?.dispose();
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
        'opened': _opened,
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
