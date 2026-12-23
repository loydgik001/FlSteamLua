import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/achievements/achievement_models.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/patching/cw_authorization.dart';
import 'package:fl_steam_lua/features/patching/ticket_authorization.dart';
import 'package:fl_steam_lua/features/tools/denuvo_extraction_service.dart';
import 'package:fl_steam_lua/features/tools/extraction/extraction_activity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

SteamTickets _ticket(int appId) {
  final app = Uint8List(24);
  ByteData.sublistView(app)
    ..setUint64(8, 76561198000000001, Endian.little)
    ..setUint32(16, appId, Endian.little);
  return SteamTickets(
    appId: appId,
    steamId: '76561198000000001',
    appTicketBase64: base64Encode(app),
    encryptedTicketBase64: base64Encode([1, 2, 3]),
  );
}

Future<void> _idle(TaskCenter tasks) async {
  if (tasks.runningCount == 0) return;
  final done = Completer<void>();
  void changed() {
    if (tasks.runningCount == 0 && !done.isCompleted) done.complete();
  }

  tasks.addListener(changed);
  try {
    await done.future.timeout(const Duration(seconds: 5));
  } finally {
    tasks.removeListener(changed);
  }
}

void main() {
  late Directory directory;
  late AppPaths paths;
  late SettingsStore settings;
  late LibraryService library;
  late TaskCenter tasks;
  late DenuvoExtractionService service;
  var now = DateTime.utc(2026, 12, 16, 10);
  final calls = <int>[];
  Future<SteamTickets> Function(int)? extractor;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('denuvo-extraction-');
    paths = AppPaths(directory.path);
    settings = SettingsStore(paths);
    await settings.set('steamPath', directory.path);
    library = LibraryService(paths: paths, settings: settings);
    tasks = TaskCenter();
    now = DateTime.utc(2026, 12, 16, 10);
    calls.clear();
    extractor = null;
    service = DenuvoExtractionService(
      paths: paths,
      settings: settings,
      tasks: tasks,
      library: library,
      now: () => now,
      extractTickets: ({required appId, required steamPath}) async {
        calls.add(appId);
        return extractor == null ? _ticket(appId) : extractor!(appId);
      },
    );
  });
  tearDown(() async {
    await tasks.cancelAndWait();
    service.dispose();
    tasks.dispose();
    library.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  test(
    'CW export keeps ETicket validity anchored to extraction time',
    () async {
      service.submit(
        480,
        game: const GameEntry(appId: 480, name: 'Fixture'),
        format: TicketExportFormat.cw,
      );
      await _idle(tasks);
      expect(tasks.tasks.single.status, TaskStatus.succeeded);
      expect(tasks.tasks.single.activity, isA<ExtractionActivity>());
      final original = service.records.single;
      final extractedAt = now;
      final first = await service.readTicket(original);
      expect(first.createdAt, extractedAt);
      expect(
        first.expiresAt,
        extractedAt.add(AuthorizationTicket.eticketValidity),
      );
      now = now.add(const Duration(minutes: 45));
      expect(original.isExpiredAt(now), isTrue);
      final exported = await service.exportFile(
        original,
        TicketExportFormat.cw,
      );
      final second = parseAuthorizationTicketFile(
        exported.path,
        await exported.readAsBytes(),
      );
      expect(second.createdAt, extractedAt);
      expect(
        second.expiresAt,
        extractedAt.add(AuthorizationTicket.eticketValidity),
      );
      expect(second.appTicket, first.appTicket);
      expect(second.eTicket, first.eTicket);
      expect(service.records.single.createdAt, original.createdAt);
      expect(service.records.single.cwExportedAt, now);
      expect(
        service.records.single.expiresAt,
        extractedAt.add(AuthorizationTicket.eticketValidity),
      );
      expect(service.records.single.isExpiredAt(now), isTrue);
      expect(calls, [480]);
      final current = await service.readTicket(service.records.single);
      expect(current.createdAt, extractedAt);
      expect(
        current.expiresAt,
        extractedAt.add(AuthorizationTicket.eticketValidity),
      );
      final text = await service.exportFile(original, TicketExportFormat.text);
      expect(
        parseAuthorizationTicketFile(
          text.path,
          await text.readAsBytes(),
        ).eTicket,
        first.eTicket,
      );
      final history = await File(
        paths.file(p.join('data', 'denuvo_extraction_history.json')),
      ).readAsString();
      expect(history, isNot(contains('appTicketBase64')));
      final loaded = DenuvoExtractionService(
        paths: paths,
        settings: settings,
        tasks: tasks,
        library: library,
        extractTickets: ({required appId, required steamPath}) async =>
            _ticket(appId),
      );
      try {
        await loaded.load();
        expect(loaded.records.single.cwExportedAt, now);
        await loaded.delete(loaded.records);
        expect(loaded.records, isEmpty);
        expect(
          await Directory(service.directoryOf(original)).exists(),
          isFalse,
        );
      } finally {
        loaded.dispose();
      }
    },
  );

  test(
    'TXT extraction starts ETicket validity without waiting for CW export',
    () async {
      service.submit(480);
      await _idle(tasks);
      final record = service.records.single;
      final extractedAt = now;
      expect(
        record.expiresAt,
        extractedAt.add(AuthorizationTicket.eticketValidity),
      );
      final plain = await service.readTicket(record);
      expect(plain.createdAt, extractedAt);
      expect(
        plain.expiresAt,
        extractedAt.add(AuthorizationTicket.eticketValidity),
      );
      now = now.add(const Duration(hours: 1));
      expect(record.isExpiredAt(now), isTrue);
      final exported = await service.exportFile(record, TicketExportFormat.cw);
      final imported = parseAuthorizationTicketFile(
        exported.path,
        await exported.readAsBytes(),
      );
      final current = service.records.single;
      expect(current.cwExportedAt, now);
      expect(
        current.expiresAt,
        extractedAt.add(AuthorizationTicket.eticketValidity),
      );
      expect(imported.createdAt, extractedAt);
      expect(
        imported.expiresAt,
        extractedAt.add(AuthorizationTicket.eticketValidity),
      );
      expect(current.isExpiredAt(current.expiresAt), isTrue);
    },
  );

  test('obtaining a new ETicket starts a fresh 30-minute window', () async {
    service.submit(480);
    await _idle(tasks);
    final first = service.records.single;
    final firstWindowEnd = first.expiresAt;

    now = now.add(const Duration(minutes: 10));
    service.submit(480);
    await _idle(tasks);

    final second = service.records.first;
    expect(second.id, isNot(first.id));
    expect(second.createdAt, now);
    expect(second.expiresAt, now.add(AuthorizationTicket.eticketValidity));
    expect(second.expiresAt.isAfter(firstWindowEnd), isTrue);
    expect(first.expiresAt, firstWindowEnd);
    expect(calls, [480, 480]);
  });

  test('failed extraction and a cancelled queued task do not block following games', () async {
    final started = Completer<void>();
    final release = Completer<void>();
    extractor = (id) async {
      if (id == 480) {
        started.complete();
        await release.future;
        throw StateError('Fixture extraction failed');
      }
      return _ticket(id);
    };
    service.submit(480);
    service.submit(481);
    service.submit(482);
    await started.future;
    final cancelled = tasks.tasks.singleWhere((task) => task.appId == 481);
    tasks.cancel(cancelled.id);
    release.complete();
    await _idle(tasks);
    expect(calls, [480, 482]);
    expect(
      tasks.tasks.singleWhere((task) => task.appId == 480).status,
      TaskStatus.failed,
    );
    expect(cancelled.status, TaskStatus.cancelled);
    expect(service.records.single.appId, 482);
  });
}
