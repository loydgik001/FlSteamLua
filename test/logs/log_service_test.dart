import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/features/logs/app_log_service.dart';
import 'package:fl_steam_lua/features/logs/log_entry.dart';
import 'package:fl_steam_lua/features/logs/log_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _PollingTimer implements Timer {
  _PollingTimer(this.interval, this.callback);

  final Duration interval;
  final void Function(Timer) callback;
  bool _active = true;
  int _tick = 0;

  void fire() {
    if (!_active) return;
    _tick++;
    callback(this);
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;
}

class _PollingLogs extends LogService {
  _PollingLogs({
    required super.application,
    required super.kernelRoot,
    required super.steamRoot,
  });

  int refreshRequests = 0;
  Future<void>? latestRefresh;

  @override
  Future<void> refresh() {
    refreshRequests++;
    return latestRefresh = super.refresh();
  }
}

Future<void> _withPollingTimers(
  Future<void> Function(List<_PollingTimer> timers) action,
) {
  final timers = <_PollingTimer>[];
  return runZoned(
    () => action(timers),
    zoneSpecification: ZoneSpecification(
      createPeriodicTimer: (self, parent, zone, interval, callback) {
        final timer = _PollingTimer(
          interval,
          (timer) => zone.runUnaryGuarded(callback, timer),
        );
        timers.add(timer);
        return timer;
      },
    ),
  );
}

void main() {
  late Directory temp;
  late Directory steam;
  late AppLogService application;
  late LogService logs;
  late String kernelPath;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('fl-log-reader-');
    steam = Directory(p.join(temp.path, 'Steam'));
    await steam.create();
    kernelPath = steam.path;
    application = AppLogService(paths: AppPaths(p.join(temp.path, 'app')));
    await application.initialize();
    logs = LogService(
      application: application,
      kernelRoot: () => kernelPath,
      steamRoot: () => steam.path,
    );
  });

  tearDown(() async {
    logs.dispose();
    await application.close();
    application.dispose();
    await temp.delete(recursive: true);
  });

  Future<File> write(String relative, String content, {String? root}) async {
    final file = File(p.join(root ?? steam.path, relative));
    await file.parent.create(recursive: true);
    await file.writeAsString(content, encoding: utf8, flush: true);
    return file;
  }

  String kernelLine(String message, {String level = 'info'}) =>
      '[2026-11-29 12:34:56.123] [$level] [tid=42] [sample.cpp:10 Run()] $message\n';

  test(
    'aggregates application, kernel modules, and the plugin clock time',
    () async {
      application.record(LogLevel.info, 'fixture', 'Application event');
      final main = await write(
        'opensteamtool/main.log',
        kernelLine('Kernel event'),
      );
      await write(
        'opensteamtool/manifest.log',
        kernelLine('Missing manifest', level: 'warning'),
      );
      await write(
        'cloud_redirect.log',
        '[12:35:01] [CloudStorage] Sync complete\n',
      );
      await write('launcher.log', 'Steam started with OpenSteamTool.dll\r\n');
      await logs.refresh();

      expect(logs.issues, isEmpty);
      expect(logs.loading, isFalse);
      expect(logs.entries, hasLength(5));
      expect(logs.entries.first.source, LogSource.application);
      final kernel = logs.entries.singleWhere(
        (entry) => entry.module == 'main',
      );
      expect(kernel.time, '2026-11-29 12:34:56.123');
      expect(kernel.level, LogLevel.info);
      expect(p.normalize(kernel.filePath), p.normalize(main.absolute.path));
      expect(kernel.line, 1);
      expect(kernel.message, '[tid=42] [sample.cpp:10 Run()] Kernel event');
      expect(
        logs.entries.singleWhere((entry) => entry.module == 'manifest').level,
        LogLevel.warning,
      );
      final cloud = logs.entries.singleWhere(
        (entry) => entry.source == LogSource.cloud,
      );
      expect(cloud.time, '12:35:01');
      expect(cloud.module, 'CloudStorage');
      expect(cloud.level, LogLevel.unknown);
      final launcher = logs.entries.singleWhere(
        (entry) => entry.module == 'launcher',
      );
      expect(launcher.time, isEmpty);
      expect(launcher.message, 'Steam started with OpenSteamTool.dll');
    },
  );

  test(
    'does not duplicate polls and relays later application records',
    () async {
      final file = await write('opensteamtool/main.log', kernelLine('First'));
      await logs.refresh();
      await logs.refresh();
      expect(logs.entries, hasLength(1));
      await file.writeAsString(
        kernelLine('Second'),
        mode: FileMode.append,
        flush: true,
      );
      await logs.refresh();
      application.record(
        LogLevel.error,
        'fixture',
        'Later application failure',
      );
      await Future<void>.delayed(Duration.zero);
      expect(logs.entries, hasLength(3));
      expect(logs.entries[1].line, 2);
      expect(logs.entries.last.source, LogSource.application);
      expect(logs.entries.map((entry) => entry.id).toSet(), hasLength(3));
    },
  );

  test('restored startup history stays ordered and moving logs replaces its snapshot', () async {
    logs.dispose();
    await application.close();
    application.dispose();
    final paths = AppPaths(p.join(temp.path, 'restarted-app'));
    final file = File(paths.file('logs/application.jsonl'));
    await file.parent.create(recursive: true);
    await file.writeAsString(
      '${jsonEncode({'version': 1, 'time': '2026-11-28T08:00:00Z', 'level': 'info', 'module': 'application', 'message': 'Previous session event'})}\n',
    );
    application = AppLogService(paths: paths);
    logs = LogService(
      application: application,
      kernelRoot: () => kernelPath,
      steamRoot: () => steam.path,
    );
    application.record(
      LogLevel.info,
      'application',
      'Starting current session',
    );
    await application.initialize();
    expect(logs.entries.map((entry) => entry.message), [
      'Previous session event',
      'Starting current session',
    ]);
    await write('opensteamtool/main.log', kernelLine('Native event retained'));
    await logs.refresh();
    final native = logs.entries.singleWhere(
      (entry) => entry.source == LogSource.kernel,
    );
    await application.flush();
    final oldDirectory = Directory(paths.root);
    final destination = p.join(temp.path, 'moved-application-data');
    await oldDirectory.rename(destination);
    paths.configureBasePath(destination);
    await application.reopen();
    final applicationEntries = logs.entries.where(
      (entry) => entry.source == LogSource.application,
    );
    expect(applicationEntries.map((entry) => entry.message), [
      'Previous session event',
      'Starting current session',
    ]);
    expect(
      applicationEntries.map((entry) => p.normalize(entry.filePath)),
      everyElement(p.normalize(paths.file('logs/application.jsonl'))),
    );
    expect(logs.entries, hasLength(3));
    expect(
      logs.entries.singleWhere((entry) => entry.source == LogSource.kernel),
      same(native),
    );
    expect(await oldDirectory.exists(), isFalse);
    await logs.refresh();
    expect(logs.entries, hasLength(3));
  });

  test('keeps UTF-8 and an unfinished line across multiple appends', () async {
    final file = await write('cloud_redirect.log', '');
    final bytes = utf8.encode('[12:35:01] [CloudStorage] 云存档同步\n');
    final firstNonAscii = bytes.indexWhere((byte) => byte >= 128);
    await file.writeAsBytes(bytes.sublist(0, firstNonAscii + 1), flush: true);
    await logs.refresh();
    expect(logs.entries, isEmpty);
    await file.writeAsBytes(
      bytes.sublist(firstNonAscii + 1, bytes.length - 1),
      mode: FileMode.append,
      flush: true,
    );
    await logs.refresh();
    expect(logs.entries, isEmpty);
    await file.writeAsBytes([10], mode: FileMode.append, flush: true);
    await logs.refresh();
    expect(logs.entries.single.message, '[CloudStorage] 云存档同步');
    expect(logs.entries.single.line, 1);
  });

  test(
    'recognizes truncation, replacement, and a deleted recreated file',
    () async {
      final file = await write(
        'opensteamtool/main.log',
        kernelLine('Original long entry'),
      );
      await logs.refresh();
      await file.writeAsString(kernelLine('Short'), flush: true);
      await logs.refresh();
      final replacement = File('${file.path}.replacement');
      await replacement.writeAsString(kernelLine('Other'), flush: true);
      await replacement.rename(file.path);
      await logs.refresh();
      await file.delete();
      await logs.refresh();
      await file.writeAsString(kernelLine('Recreated'), flush: true);
      await logs.refresh();
      expect(logs.entries.map((entry) => entry.message), [
        '[tid=42] [sample.cpp:10 Run()] Original long entry',
        '[tid=42] [sample.cpp:10 Run()] Short',
        '[tid=42] [sample.cpp:10 Run()] Other',
        '[tid=42] [sample.cpp:10 Run()] Recreated',
      ]);
      expect(logs.entries.map((entry) => entry.id).toSet(), hasLength(4));
      expect(logs.entries.every((entry) => entry.line == 1), isTrue);
    },
  );

  test(
    'initial reads keep a bounded tail with unknown original line numbers',
    () async {
      final file = await write(
        'opensteamtool/main.log',
        List.generate(18000, (index) => kernelLine('Record $index')).join(),
      );
      expect(await file.length(), greaterThan(LogService.maxReadBytes));
      await logs.refresh();
      expect(logs.entries, hasLength(LogService.maxEntries));
      expect(logs.entries.last.message, endsWith('Record 17999'));
      expect(logs.entries.every((entry) => entry.line == 0), isTrue);
      expect(logs.entries.first.message, endsWith('Record 16000'));
    },
  );

  test(
    'clear view leaves files intact and displays only subsequent records',
    () async {
      application.record(LogLevel.info, 'fixture', 'Old application event');
      final file = await write(
        'cloud_redirect.log',
        '[12:35:01] Old plugin event\n',
      );
      await logs.refresh();
      final before = await file.readAsBytes();
      logs.clearView();
      await logs.refresh();
      expect(logs.entries, isEmpty);
      expect(await file.readAsBytes(), before);
      application.record(LogLevel.info, 'fixture', 'New application event');
      await file.writeAsString(
        '[12:35:02] New plugin event\n',
        mode: FileMode.append,
        flush: true,
      );
      await logs.refresh();
      expect(logs.entries.map((entry) => entry.message), [
        'New application event',
        'New plugin event',
      ]);
      expect(application.entries, hasLength(2));
    },
  );

  test('clear discards the remainder of a partially read old record', () async {
    final file = await write('cloud_redirect.log', '[12:35:01] Partial old');
    await logs.refresh();
    logs.clearView();
    await file.writeAsString(
      ' record\n[12:35:02] New record\n',
      mode: FileMode.append,
      flush: true,
    );
    await logs.refresh();
    expect(logs.entries.single.message, 'New record');
  });

  test('uses the live dedicated bridge then follows its saved copy without duplicates', () async {
    kernelPath = p.join(temp.path, 'Dedicated');
    final marker = await write(
      '.launcher-runtime/42/runtime.ready',
      '',
      root: kernelPath,
    );
    await write(
      'opensteamtool/main.log',
      kernelLine('Dedicated main'),
      root: kernelPath,
    );
    await write(
      'opensteamtool/manifest.log',
      kernelLine('Stale saved module'),
      root: kernelPath,
    );
    final live = await write(
      'opensteamtool/manifest.log',
      kernelLine('Live module'),
    );
    final liveCloud = await write(
      'cloud_redirect.log',
      '[12:35:01] Live cloud\n',
    );
    await logs.refresh();
    expect(
      logs.entries.any((entry) => entry.message.contains('Stale')),
      isFalse,
    );
    expect(logs.entries, hasLength(3));

    final saved = await live.copy(
      p.join(kernelPath, 'opensteamtool/manifest.log'),
    );
    await liveCloud.copy(p.join(kernelPath, 'cloud_redirect.log'));
    await marker.delete();
    await live.writeAsString(
      kernelLine('Restored unrelated Steam module'),
      flush: true,
    );
    await logs.refresh();
    expect(logs.entries, hasLength(3));
    expect(
      logs.entries.every((entry) => p.isWithin(kernelPath, entry.filePath)),
      isTrue,
    );
    await saved.writeAsString(
      kernelLine('Saved module continuation'),
      mode: FileMode.append,
      flush: true,
    );
    await logs.refresh();
    expect(logs.entries.last.message, endsWith('Saved module continuation'));
    expect(
      p.normalize(logs.entries.last.filePath),
      p.normalize(saved.absolute.path),
    );
  });

  test(
    'reads only known log files and reports an unreadable log separately',
    () async {
      await write('opensteamtool/main.log', kernelLine('Expected'));
      await write('opensteamtool/config.json', '{"secret":"do-not-read"}');
      await write('opensteamtool/unknown.log', 'do-not-read\n');
      await write('opensteamtool/pattern/sample.log', 'do-not-read\n');
      await write(
        'cloud_redirect/storage/account/app/pending_ops.cloudredirect',
        'do-not-read',
      );
      await Directory(p.join(steam.path, 'cloud_redirect.log')).create();
      await logs.refresh();
      expect(logs.entries.single.message, endsWith('Expected'));
      expect(logs.issues, hasLength(1));
      expect(logs.issues.single.source, LogSource.cloud);
      expect(logs.issues.single.error, contains('not a regular file'));
      expect(logs.loading, isFalse);
      await Directory(p.join(steam.path, 'cloud_redirect.log')).delete();
      await logs.refresh();
      expect(logs.issues, isEmpty);
    },
  );

  test('sanitizes native records before exposing them in the view', () async {
    const raw = 'Authorization: Bearer test-secret-value';
    await write('cloud_redirect.log', '[12:35:01] $raw\n');
    await logs.refresh();
    expect(logs.entries.single.message, sanitizeLogMessage(raw));
    expect(logs.entries.single.message, isNot(contains('test-secret-value')));
  });

  test(
    'groups native continuations before sanitization across refreshes',
    () async {
      final file = await write(
        'opensteamtool/ipc.log',
        kernelLine('GetEncryptedAppTicket: AppId=42 {'),
      );
      await logs.refresh();
      final recordId = logs.entries.single.id;
      await file.writeAsString(
        '  encrypted_payload: "private-fixture-value"\n}\n',
        mode: FileMode.append,
        flush: true,
      );
      await logs.refresh();
      expect(logs.entries, hasLength(1));
      expect(logs.entries.single.id, recordId);
      expect(logs.entries.single.message, contains('[redacted ticket]'));
      expect(
        logs.entries.single.message,
        isNot(contains('private-fixture-value')),
      );
      await file.writeAsString(
        kernelLine('Normal event'),
        mode: FileMode.append,
        flush: true,
      );
      await logs.refresh();
      expect(logs.entries, hasLength(2));
      expect(logs.entries.last.line, 4);
      expect(logs.entries.last.message, endsWith('Normal event'));
    },
  );

  test('hidden viewers pause native polling and resume once while application logs stay live', () async {
    final file = await write('cloud_redirect.log', '[12:35:01] Before hide\n');
    logs.dispose();
    final reader = _PollingLogs(
      application: application,
      kernelRoot: () => kernelPath,
      steamRoot: () => steam.path,
    );
    logs = reader;
    await _withPollingTimers((timers) async {
      logs.start();
      logs.start();
      await reader.latestRefresh;
      expect(reader.refreshRequests, 1);
      final original = timers.single;
      expect(original.interval, const Duration(seconds: 1));

      logs.setForeground(false);
      expect(original.isActive, isFalse);
      await file.writeAsString(
        '[12:35:02] While hidden\n',
        mode: FileMode.append,
        flush: true,
      );
      original.fire();
      application.record(LogLevel.info, 'fixture', 'Application while hidden');
      await application.flush();
      expect(reader.refreshRequests, 1);
      expect(logs.entries.map((entry) => entry.message), [
        'Before hide',
        'Application while hidden',
      ]);
      final persisted = await File(
        application.paths.file('logs/application.jsonl'),
      ).readAsString();
      expect(persisted, contains('Application while hidden'));

      logs.setForeground(true);
      logs.setForeground(true);
      await reader.latestRefresh;
      expect(reader.refreshRequests, 2);
      expect(logs.entries.last.message, 'While hidden');
      expect(timers.where((timer) => timer.isActive), hasLength(1));
      timers.last.fire();
      await reader.latestRefresh;
      expect(reader.refreshRequests, 3);
      logs.stop();
    });
  });

  test('hidden start defers polling and stop prevents restoration', () async {
    logs.dispose();
    final reader = _PollingLogs(
      application: application,
      kernelRoot: () => kernelPath,
      steamRoot: () => steam.path,
    );
    logs = reader;
    await _withPollingTimers((timers) async {
      logs.setForeground(false);
      logs.setForeground(true);
      expect(reader.refreshRequests, 0);
      expect(timers, isEmpty);

      logs.setForeground(false);
      logs.start();
      logs.start();
      expect(reader.refreshRequests, 0);
      expect(timers, isEmpty);
      logs.setForeground(true);
      await reader.latestRefresh;
      expect(reader.refreshRequests, 1);
      expect(timers.single.isActive, isTrue);

      logs.setForeground(false);
      logs.stop();
      logs.setForeground(true);
      expect(reader.refreshRequests, 1);
      expect(timers.where((timer) => timer.isActive), isEmpty);

      logs.setForeground(false);
      logs.start();
      logs.stop();
      logs.setForeground(true);
      expect(reader.refreshRequests, 1);
      expect(timers.where((timer) => timer.isActive), isEmpty);
    });
  });

  test(
    'stop pauses native polling while application logging stays live',
    () async {
      final file = await write(
        'cloud_redirect.log',
        '[12:35:01] Before stop\n',
      );
      logs.start();
      await logs.refresh();
      logs.stop();
      await file.writeAsString(
        '[12:35:02] After stop\n',
        mode: FileMode.append,
        flush: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      application.record(LogLevel.info, 'fixture', 'Application remains live');
      await Future<void>.delayed(Duration.zero);
      expect(logs.entries, hasLength(2));
      expect(logs.entries.last.message, 'Application remains live');
      logs.start();
      await logs.refresh();
      logs.stop();
      expect(logs.entries.last.message, 'After stop');
    },
  );

  test(
    'exposes application persistence failures without losing its records',
    () async {
      final current = File(application.paths.file('logs/application.jsonl'));
      await application.flush();
      if (await current.exists()) await current.delete();
      await Directory(current.path).create(recursive: true);
      application.record(LogLevel.error, 'fixture', 'Still visible in memory');
      await application.flush();
      expect(logs.entries.last.message, 'Still visible in memory');
      expect(logs.issues.single.source, LogSource.application);
      expect(logs.issues.single.path, current.absolute.path);
      expect(logs.issues.single.error, isNotEmpty);
    },
  );
}
