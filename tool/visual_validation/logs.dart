import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

// Offline Windows rendering of the production log page with 2,000 records.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as graphics;

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/logs/app_log_service.dart';
import 'package:fl_steam_lua/features/logs/log_entry.dart';
import 'package:fl_steam_lua/features/logs/log_service.dart';
import 'package:fl_steam_lua/features/logs/logs_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import '../../test/helpers/prism_test_app.dart';

final _captureKey = GlobalKey();
final _assertions = <String, bool>{};
final _captures = <String>[];
final _errors = <String>[];
final _networkAttempts = <String>[];
late Directory _output;

const _seedCount = 2000;
const _appendCount = 40;
const _searchTerm = 'sync-check';
const _lastArrival =
    'Paused arrival 2039 · Metadata refresh completed for the isolated Lua '
    'library fixture; cached manifests and local content remain available.';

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
    throw StateError('Unexpected network access in logs fixture: $call');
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

void _require(bool value, String name) {
  _assertions[name] = value;
  if (!value) throw StateError(name);
}

Rect _rect(Element element) {
  final box = element.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

Future<void> _settle([int milliseconds = 350]) async {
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

flapp.RecordTableFrame<LogEntry> _table() => _elements()
    .map((element) => element.widget)
    .whereType<flapp.RecordTableFrame<LogEntry>>()
    .single;

ScrollController _scroll() =>
    (_keyed('log-entries').widget as ListView).controller!;

flapp.DashboardIconButton _action(String tooltip) => _elements()
    .map((element) => element.widget)
    .whereType<flapp.DashboardIconButton>()
    .singleWhere((button) => button.tooltip == tooltip);

void _search(String query) {
  _elements()
      .map((element) => element.widget)
      .whereType<flapp.AppScaffold>()
      .single
      .searchState!
      .onSearch(query);
}

void _checkLayout(String prefix, {required bool compact}) {
  final list = _rect(_keyed('log-entries'));
  final page = _rect(
    _elements().singleWhere((element) => element.widget is LogsPage),
  );
  _require(
    list.top >= page.top + flapp.pageContentTopInset &&
        list.bottom <= page.bottom + .5,
    '$prefix-records-clear-toolbar',
  );
  final rows = _elements().where(
    (element) => element.widget is flapp.RecordTableRow,
  );
  final cards = _elements().where(
    (element) => element.widget is flapp.RecordListItem,
  );
  if (compact) {
    _require(page.width < 720, '$prefix-actual-width-below-table-threshold');
    _require(
      rows.isEmpty && cards.isNotEmpty,
      '$prefix-production-list-layout',
    );
    _require(cards.length < 100, '$prefix-records-built-lazily');
    final visible = cards.where((element) => _rect(element).overlaps(list));
    _require(visible.isNotEmpty, '$prefix-visible-records-present');
    for (final element in visible) {
      final rect = _rect(element);
      _require(
        rect.left >= list.left && rect.right <= list.right + .5,
        '$prefix-card-${element.widget.key}-fits-width',
      );
    }
  } else {
    _require(page.width >= 1000, '$prefix-wide-viewport');
    _require(
      rows.isNotEmpty && cards.isEmpty,
      '$prefix-production-table-layout',
    );
    _require(rows.length < 160, '$prefix-records-built-lazily');
    final visible = rows.firstWhere((element) => _rect(element).overlaps(list));
    final row = _rect(
      _elements(visible)
          .singleWhere((element) => element.widget is ui.TableCells),
    );
    final header = _elements().singleWhere(
      (element) => element.widget is ui.TableColumnResizer,
    );
    final headerCells = _rect(
      _elements(header)
          .singleWhere((element) => element.widget is ui.TableCells),
    );
    _require(
      (row.left - headerCells.left).abs() < .5 &&
          (row.right - headerCells.right).abs() < .5,
      '$prefix-table-columns-aligned',
    );
  }
}

Future<void> _seed(AppPaths paths) async {
  final file = File(paths.file('logs/application.jsonl'));
  final buffer = StringBuffer();
  final started = DateTime.utc(2026, 12, 5, 8);
  const modules = ['library', 'manifests', 'cloud', 'import', 'cache', 'tasks'];
  for (var index = 0; index < _seedCount; index++) {
    buffer.writeln(
      jsonEncode({
        'version': 1,
        'time': started.add(Duration(seconds: index)).toIso8601String(),
        'level': LogLevel.values[index % LogLevel.values.length].name,
        'module': modules[index % modules.length],
        'message':
            'Entry ${index.toString().padLeft(4, '0')} · '
            '${index % 37 == 0 ? '$_searchTerm · ' : ''}'
            'Checked local library metadata for fixture game ${10000 + index}; '
            'manifest inventory, cache entries and content-source references '
            'were compared without contacting a remote service.',
      }),
    );
  }
  await file.writeAsString(buffer.toString(), encoding: utf8, flush: true);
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
  final deadline = Timer(const Duration(seconds: 60), () => exit(124));
  AppLogService? application;
  LogService? logs;
  SettingsStore? settings;
  var code = 0;
  try {
    final paths = AppPaths(p.join(_output.path, 'fixture', 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('language', 'en');
    await _seed(paths);
    application = AppLogService(paths: paths);
    await application.initialize();
    logs = LogService(
      application: application,
      kernelRoot: () => '',
      steamRoot: () => '',
    );
    _require(
      application.entries.length == _seedCount,
      'load-2000-persisted-logs',
    );
    _require(logs.entries.length == _seedCount, 'service-retains-2000-records');
    final texts = localizationsFor('en');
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
    runApp(
      RepaintBoundary(
        key: _captureKey,
        child: TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme().copyWith(
            platform: TargetPlatform.windows,
          ),
          scrollBehavior: const ui.BaseScrollBehavior(),
          builder: (_, child) => flapp.StatusManager(child: child!),
          home: LogsPage(service: logs, settings: settings),
        ),
      ),
    );
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    await logs.refresh();
    await _settle(800);
    _require(
      _table().items.length == _seedCount,
      'wide-table-has-2000-records',
    );
    _checkLayout('wide', compact: false);
    _scroll().jumpTo(_scroll().position.maxScrollExtent);
    await _settle();
    await _capture('01-logs-table-1566');

    (_keyed('toolbar-search-button').widget as IconButton).onPressed!();
    await _settle();
    _search(_searchTerm);
    await _settle();
    (_keyed('log-level-tabs').widget as ui.SegmentedControl<LogLevel?>)
        .onChanged(LogLevel.error);
    await _settle();
    final expected = logs.entries.where(
      (entry) =>
          entry.message.contains(_searchTerm) && entry.level == LogLevel.error,
    );
    _require(expected.isNotEmpty, 'search-fixture-has-error-matches');
    _require(
      listEquals(
        _table().items.map((entry) => entry.id).toList(),
        expected.map((entry) => entry.id).toList(),
      ),
      'search-and-level-filter-return-exact-matches',
    );
    _checkLayout('filtered', compact: false);
    await _capture('02-logs-search-filter-1566');
    (_keyed('log-level-tabs').widget as ui.SegmentedControl<LogLevel?>)
        .onChanged(null);
    _search('');
    await _settle();
    _require(
      _table().items.length == _seedCount,
      'clearing-filters-restores-all',
    );
    await windowManager.setSize(const Size(680, 820));
    await _settle(800);
    (_keyed('toolbar-search-cancel').widget as IconButton).onPressed!();
    await _settle();
    await windowManager.setSize(const Size(1566, 1018));
    await _settle(800);
    _scroll().jumpTo(_scroll().position.maxScrollExtent);
    await _settle();

    _action(texts.logsPause).onPressed!();
    await _settle();
    final pausedIds = _table().items.map((entry) => entry.id).toList();
    final pausedOffset = _scroll().offset;
    final pausedListRect = _rect(_keyed('log-entries'));
    for (var index = 0; index < _appendCount; index++) {
      application.record(
        LogLevel.warning,
        'live-refresh',
        index == _appendCount - 1
            ? _lastArrival
            : 'Paused arrival ${_seedCount + index} · Verified local metadata '
                  'and queued the next fixture update while the displayed '
                  'log snapshot remains paused.',
      );
    }
    await application.flush();
    await logs.refresh();
    await _settle();
    _require(
      logs.entries.last.message == _lastArrival,
      'paused-service-receives-burst',
    );
    _require(logs.entries.length == _seedCount, 'burst-keeps-service-bounded');
    _require(
      listEquals(_table().items.map((entry) => entry.id).toList(), pausedIds),
      'pause-preserves-displayed-record-identities',
    );
    _require(
      (_scroll().offset - pausedOffset).abs() < .5,
      'pause-preserves-scroll',
    );
    _require(
      _rect(_keyed('log-entries')) == pausedListRect,
      'pause-preserves-geometry',
    );
    _require(
      !_action(texts.logsFollow).selected,
      'paused-follow-action-available',
    );
    _checkLayout('paused', compact: false);
    await _capture('03-logs-paused-1566');

    _action(texts.logsFollow).onPressed!();
    await _settle();
    _require(
      _table().items.last.message == _lastArrival,
      'resume-includes-newest-record',
    );
    _require(
      (_scroll().offset - _scroll().position.maxScrollExtent).abs() < 1,
      'resume-scrolls-to-latest-record',
    );
    _require(_action(texts.logsPause).selected, 'resume-enables-follow');
    _checkLayout('following', compact: false);
    await _capture('04-logs-following-1566');

    _action(texts.logsPause).onPressed!();
    await _settle();
    await windowManager.setSize(const Size(680, 820));
    await _settle(800);
    _scroll().jumpTo(0);
    await _settle();
    _require(
      _table().items.length == _seedCount,
      'compact-retains-all-records',
    );
    _checkLayout('compact', compact: true);
    await _capture('05-logs-compact-680');
    _require(logs.issues.isEmpty, 'logs-have-no-read-issues');
    _require(
      application.persistenceError == null,
      'logs-persist-without-errors',
    );
    _require(_networkAttempts.isEmpty, 'no-network-attempts');
  } catch (error, stack) {
    _errors.add('$error\n$stack');
    code = 1;
  } finally {
    runApp(const SizedBox.shrink());
    await _settle(50);
    logs?.stop();
    await logs?.refresh();
    logs?.dispose();
    await application?.close();
    application?.dispose();
    settings?.dispose();
    HttpOverrides.global = previousOverrides;
    if (_errors.isNotEmpty || _assertions.containsValue(false)) code = 1;
    await File(p.join(_output.path, 'render-result.json')).writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'exit': code,
        'errors': _errors,
        'assertions': _assertions,
        'captures': _captures,
        'networkAttempts': _networkAttempts,
        'fixtureRecords': _seedCount,
        'appendedWhilePaused': _appendCount,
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
