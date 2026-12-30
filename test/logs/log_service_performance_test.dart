import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/features/logs/app_log_service.dart';
import 'package:fl_steam_lua/features/logs/log_entry.dart';
import 'package:fl_steam_lua/features/logs/log_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _CountingAppLogService extends AppLogService {
  _CountingAppLogService({required super.paths});

  int snapshotReads = 0;

  @override
  List<LogEntry> get entries {
    snapshotReads++;
    return super.entries;
  }
}

void main() {
  late Directory temporary;
  late Directory steam;
  late _CountingAppLogService application;
  late LogService logs;

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('log-service-perf-');
    steam = Directory(p.join(temporary.path, 'Steam'));
    await steam.create();
    application = _CountingAppLogService(
      paths: AppPaths(p.join(temporary.path, 'app')),
    );
    logs = LogService(
      application: application,
      kernelRoot: () => steam.path,
      steamRoot: () => steam.path,
    );
  });

  tearDown(() async {
    logs.dispose();
    application.setCaptureEnabled(false);
    await application.close();
    application.dispose();
    await temporary.delete(recursive: true);
  });

  test(
    'a native log burst keeps the latest entries from each source',
    () async {
      await application.initialize();
      application.record(LogLevel.error, 'multiplayer:steam', '[disconnected]');
      await application.flush();
      final failure = logs.entries.single;
      const count = LogService.maxEntries;
      final kernel = File(p.join(steam.path, 'opensteamtool', 'main.log'));
      await kernel.parent.create(recursive: true);
      await kernel.writeAsString(
        List.generate(
          count,
          (i) => '[2026-12-05 12:00:00.000] [info] Kernel $i\n',
        ).join(),
      );
      await File(p.join(steam.path, 'cloud_redirect.log')).writeAsString(
        List.generate(count, (i) => '[12:35:01] Cloud $i\n').join(),
      );

      await logs.refresh();

      expect(logs.entries, hasLength(count));
      expect(logs.entries.first, same(failure));
      final share = (count - 1) ~/ 2;
      for (final source in [LogSource.kernel, LogSource.cloud]) {
        final records = logs.entries.where((entry) => entry.source == source);
        expect(records.length, inInclusiveRange(share, share + 1));
        expect(records.first.message, endsWith(' ${count - records.length}'));
        expect(records.last.message, endsWith(' ${count - 1}'));
      }
    },
  );

  test('batches a 2000-record burst and ignores unchanged polling', () async {
    var notifications = 0;
    logs.addListener(() => notifications++);
    application.snapshotReads = 0;

    for (var index = 0; index < LogService.maxEntries; index++) {
      application.record(
        LogLevel.info,
        'burst',
        'Synthetic record $index ${'x' * 2048}',
      );
    }
    await Future<void>.delayed(Duration.zero);

    expect(logs.entries, hasLength(LogService.maxEntries));
    expect(application.snapshotReads, 0);
    expect(notifications, 1);

    notifications = 0;
    await logs.refresh();

    expect(logs.entries, hasLength(LogService.maxEntries));
    expect(notifications, 0);
  });

  test(
    'parses long native continuations incrementally across refreshes',
    () async {
      const continuationCount = 512;
      const redactedValue = 'fixture-secret-token';
      final continuationLines = List.generate(continuationCount, (index) {
        if (index == 200) return 'Authorization: Bearer $redactedValue';
        if (index == 0) return 'continuation-start ${'x' * 240}';
        if (index == continuationCount - 1) {
          return 'continuation-end ${'x' * 240} full-tail-marker';
        }
        return 'continuation-$index ${'x' * 240}';
      });
      final file = File(p.join(steam.path, 'opensteamtool', 'main.log'));
      await file.parent.create(recursive: true);
      await file.writeAsString(
        [
          '[2026-12-05 12:00:00.000] [error] Long event',
          ...continuationLines,
          '[2026-12-05 12:00:01.000] [info] Next event',
          'Initial next-event detail',
          '',
        ].join('\n'),
        encoding: utf8,
        flush: true,
      );

      final stopwatch = Stopwatch()..start();
      await logs.refresh();
      stopwatch.stop();

      final firstBatch = logs.entries
          .where((entry) => entry.source == LogSource.kernel)
          .toList();
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(firstBatch, hasLength(2));

      final longEvent = firstBatch.first;
      final nextEvent = firstBatch.last;
      expect(longEvent.line, 1);
      expect(
        longEvent.message,
        [
          'Long event',
          for (var index = 0; index < continuationLines.length; index++)
            index == 200
                ? 'Authorization: [redacted]'
                : continuationLines[index],
        ].join('\n'),
      );
      expect(longEvent.message, isNot(contains(redactedValue)));
      expect(nextEvent.line, continuationCount + 2);
      expect(nextEvent.message, 'Next event\nInitial next-event detail');

      await file.writeAsString(
        'cross-refresh-continuation access_token=refresh-secret\n'
        '[2026-12-05 12:00:02.000] [warning] Final event\n'
        'Final event detail\n',
        mode: FileMode.append,
        encoding: utf8,
        flush: true,
      );
      await logs.refresh();

      final afterRefresh = {
        for (final entry in logs.entries)
          if (entry.source == LogSource.kernel) entry.id: entry,
      };
      final continuedEvent = afterRefresh[nextEvent.id]!;
      expect(afterRefresh, hasLength(3));
      expect(afterRefresh[longEvent.id], same(longEvent));
      expect(continuedEvent.id, nextEvent.id);
      expect(continuedEvent.line, nextEvent.line);
      expect(
        continuedEvent.message,
        'Next event\nInitial next-event detail\n'
        'cross-refresh-continuation access_token=[redacted]',
      );
      expect(continuedEvent.message, isNot(contains('refresh-secret')));

      final finalEvent = afterRefresh.values.singleWhere(
        (entry) => entry.message == 'Final event\nFinal event detail',
      );
      expect(finalEvent.line, continuationCount + 5);
    },
  );
}
