import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/steam_protocol/steam_protocol_service.dart';
import 'package:fl_steam_lua/features/tools/lua_extraction_service.dart';
import 'package:fl_steam_lua/features/tools/extraction/extraction_activity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

typedef _Call = ({int appId, String account, bool includeDlc, bool manifests});

class _ExtractionSteam extends SteamProtocolService {
  _ExtractionSteam(this.fixture)
    : super(paths: fixture.paths, settings: fixture.settings);
  final _Fixture fixture;
  String _selected = '';

  @override
  Future<bool> restoreLocalSession({
    String? accountName,
    TaskContext? task,
  }) async {
    _selected = accountName!;
    return true;
  }

  @override
  Future<SteamExtractionResult> extractApp(
    int appId,
    String destination, {
    TaskContext? task,
    void Function(SteamExtractionPhase)? onPhase,
    bool includeDlc = true,
    bool downloadManifests = true,
    bool pinManifests = false,
    bool copyAchievements = true,
  }) async {
    fixture.calls.add((
      appId: appId,
      account: _selected,
      includeDlc: includeDlc,
      manifests: downloadManifests,
    ));
    onPhase?.call(SteamExtractionPhase.reading);
    task?.report('Reading fixture data');
    onPhase?.call(SteamExtractionPhase.extracting);
    task?.report('Extracting fixture data');
    final started = fixture.started[appId]!;
    if (!started.isCompleted) started.complete();
    await fixture.gates[appId]!.future;
    task?.checkCancelled();
    if (fixture.failures.contains(appId)) {
      throw StateError('Fixture extraction failed');
    }
    onPhase?.call(SteamExtractionPhase.writing);
    task?.report('Writing fixture files');
    await Directory(destination).create(recursive: true);
    final lua = File(p.join(destination, '$appId.lua'));
    await lua.writeAsString('addappid($appId)', encoding: utf8);
    final manifest = File(p.join(destination, '${appId}_1.manifest'));
    if (downloadManifests) await manifest.writeAsBytes([1, 2, 3]);
    task?.log('Fixture extraction saved');
    return SteamExtractionResult(
      appName: 'Game $appId',
      luaFile: lua.path,
      keyCount: 1,
      manifests: [if (downloadManifests) manifest.path],
      warnings: const [],
    );
  }
}

class _Fixture {
  _Fixture(this.directory) {
    paths = AppPaths(directory.path);
    settings = SettingsStore(paths);
    library = LibraryService(paths: paths, settings: settings);
    service = LuaExtractionService(
      paths: paths,
      settings: settings,
      tasks: tasks,
      library: library,
      steamFactory: () => _ExtractionSteam(this),
    );
  }
  final Directory directory;
  late final AppPaths paths;
  late final SettingsStore settings;
  late final LibraryService library;
  late final LuaExtractionService service;
  final tasks = TaskCenter();
  final calls = <_Call>[];
  final started = <int, Completer<void>>{};
  final gates = <int, Completer<void>>{};
  final failures = <int>{};

  void prepare(Iterable<int> ids) {
    for (final id in ids) {
      started[id] = Completer<void>();
      gates[id] = Completer<void>();
    }
  }

  Future<void> get idle async {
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

  Future<void> close() async {
    for (final gate in gates.values) {
      if (!gate.isCompleted) gate.complete();
    }
    await tasks.cancelAndWait();
    service.dispose();
    library.dispose();
    settings.dispose();
    tasks.dispose();
    await directory.delete(recursive: true);
  }
}

void main() {
  late _Fixture fixture;
  setUp(() async {
    fixture = _Fixture(
      await Directory.systemTemp.createTemp('lua-extraction-'),
    );
  });
  tearDown(() => fixture.close());

  test(
    'batch input validates the whole list and preserves unique AppID order',
    () {
      expect(parseLuaExtractionAppIds('10, 20\n10；30，40'), [10, 20, 30, 40]);
      for (final value in ['', '10, invalid,20', '-1', '4294967296']) {
        expect(() => parseLuaExtractionAppIds(value), throwsFormatException);
      }
    },
  );

  test('consecutive submissions preserve accounts and options, persist history and share all files', () async {
    fixture.prepare([10, 20]);
    expect(fixture.service.submit([10], accountName: 'first'), 1);
    await fixture.started[10]!.future;
    expect(
      fixture.service.submit(
        [20],
        accountName: 'second',
        options: const LuaExtractionOptions(
          includeDlc: false,
          downloadManifests: false,
        ),
      ),
      1,
    );
    expect(fixture.calls.map((call) => call.appId), [10]);
    expect(fixture.tasks.activities.length, 2);
    final firstActivity =
        fixture.tasks.tasks.singleWhere((task) => task.appId == 10).activity
            as ExtractionActivity;
    final secondActivity =
        fixture.tasks.tasks.singleWhere((task) => task.appId == 20).activity
            as ExtractionActivity;
    expect(firstActivity, isNot(same(secondActivity)));
    expect(firstActivity.stage, ExtractionStage.extracting);
    expect(secondActivity.stage, ExtractionStage.waiting);
    expect(
      fixture.tasks.activities.every(
        (task) => task.activity is ExtractionActivity,
      ),
      isTrue,
    );
    fixture.gates[10]!.complete();
    await fixture.started[20]!.future;
    fixture.gates[20]!.complete();
    await fixture.idle;
    expect(fixture.calls, [
      (appId: 10, account: 'first', includeDlc: true, manifests: true),
      (appId: 20, account: 'second', includeDlc: false, manifests: false),
    ]);
    expect(
      fixture.tasks.tasks.every((task) => task.status == TaskStatus.succeeded),
      isTrue,
    );
    expect(
      fixture.tasks.tasks.every(
        (task) => task.logs.contains('Fixture extraction saved'),
      ),
      isTrue,
    );
    final records = fixture.service.records;
    expect(records.map((record) => record.appId), [20, 10]);
    expect(records.map(fixture.service.directoryOf).toSet().length, 2);
    final original = records.last;
    final zip = await fixture.service.createZip(original);
    final archive = ZipDecoder().decodeBytes(
      await zip.readAsBytes(),
      verify: true,
    );
    expect(archive.files.map((file) => file.name).toSet(), {
      '10.lua',
      '10_1.manifest',
    });
    expect(
      utf8.decode(
        archive.files.singleWhere((file) => file.name == '10.lua').content,
      ),
      'addappid(10)',
    );
    final reloaded = LuaExtractionService(
      paths: fixture.paths,
      settings: fixture.settings,
      tasks: fixture.tasks,
      library: fixture.library,
    );
    try {
      await reloaded.load();
      expect(reloaded.records.map((record) => record.accountName), [
        'second',
        'first',
      ]);
      expect(reloaded.records.first.options.downloadManifests, isFalse);
      await reloaded.delete([reloaded.records.last]);
      expect(reloaded.records.single.appId, 20);
      expect(await Directory(reloaded.directoryOf(original)).exists(), isFalse);
      expect(await zip.exists(), isFalse);
    } finally {
      reloaded.dispose();
    }
  });

  test('failure and queued cancellation release the queue, and retry records only completed output', () async {
    fixture.prepare([10, 20, 30]);
    fixture.failures.add(10);
    fixture.service.submit([10, 20, 30], accountName: 'first');
    await fixture.started[10]!.future;
    final cancelled = fixture.tasks.tasks.singleWhere(
      (task) => task.appId == 20,
    );
    fixture.tasks.cancel(cancelled.id);
    fixture.gates[10]!.complete();
    await fixture.started[30]!.future;
    fixture.gates[30]!.complete();
    await fixture.idle;
    final failed = fixture.tasks.tasks.singleWhere((task) => task.appId == 10);
    expect(failed.status, TaskStatus.failed);
    expect(cancelled.status, TaskStatus.cancelled);
    expect(fixture.calls.map((call) => call.appId), [10, 30]);
    expect(fixture.service.records.single.appId, 30);
    fixture.failures.clear();
    await fixture.tasks.retry(failed.id);
    expect(failed.status, TaskStatus.succeeded);
    expect(fixture.service.records.map((record) => record.appId), [10, 30]);
  });

  test('persisted records reject paths that could escape managed storage', () {
    final record = LuaExtractionRecord(
      id: '123-0',
      appId: 10,
      appName: 'Game',
      accountName: 'first',
      createdAt: DateTime.utc(2026),
      keyCount: 1,
      files: const ['10.lua'],
      warnings: const [],
      options: const LuaExtractionOptions(),
    );
    expect(
      () => LuaExtractionRecord.fromJson({
        ...record.toJson(),
        'id': '../outside',
      }),
      throwsFormatException,
    );
    expect(
      () => LuaExtractionRecord.fromJson({
        ...record.toJson(),
        'files': ['10.lua', '../secret'],
      }),
      throwsFormatException,
    );
  });
}
