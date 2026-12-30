import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/logs/app_log_service.dart';
import 'package:fl_steam_lua/features/logs/log_entry.dart';
import 'package:fl_steam_lua/features/multiplayer/multiplayer_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late File engine;
  late MultiplayerService service;
  late AppLogService logs;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('multiplayer-logs-');
    final paths = AppPaths(root.path);
    engine = File(paths.file('engine.cmd'));
    final tasks = TaskCenter();
    logs = AppLogService(paths: paths)..attachTasks(tasks);
    await logs.initialize();
    service = MultiplayerService(
      paths,
      enginePath: engine.path,
      settings: SettingsStore(paths),
      tasks: tasks,
      applicationLog: logs,
    );
    service.choose(
      MultiplayerPlugin('plugin.toml', {
        'id': 'steam',
        'entry': {'type': 'exe', 'path': 'fixture.exe'},
        'name': {'en': 'Steam'},
        'description': {'en': 'Steam'},
        'account': {
          'provider': 'steam',
          'mode': 'client',
          'name': {'en': 'Steam'},
        },
        'room': {'chat': true},
        'capabilities': {'lobby_browser': true},
        'forwarding': <String, dynamic>{},
        'fields': [
          for (final key in ['roomKey', 'turnKey'])
            {
              'key': key,
              'kind': 'secret',
              'label': {'en': 'Password'},
              'default': '',
              'when': <String, String>{},
              'choices': <String, dynamic>{},
            },
        ],
        'errors': <String, dynamic>{},
      }),
    );
  });

  tearDown(() async {
    await service.shutdown();
    service.dispose();
    await logs.close();
    logs.dispose();
    service.tasks.dispose();
    service.settings.dispose();
    await root.delete(recursive: true);
  });

  Future<void> waitFor(RoomPhase phase) {
    final result = Completer<void>();
    void check() {
      if (service.phase != phase) return;
      service.removeListener(check);
      result.complete();
    }

    service.addListener(check);
    check();
    return result.future.timeout(const Duration(seconds: 10));
  }

  test(
    'failure keeps the last diagnostic, redacts secrets and renders once',
    () async {
      await engine.writeAsString(
        '@echo off\r\n'
        'set /p request=\r\n'
        'echo {"event":"error","code":"disconnected"}\r\n'
        '<nul set /p "=[steam.connect] end_reason=4001 token-secret token=private https://login.tailscale.com/a/login-value" 1>&2\r\n'
        'exit /b 1\r\n',
      );
      service.setHost(false);
      service.update('roomKey', 'token');
      service.update('turnKey', 'token-secret');
      service.start();
      await waitFor(RoomPhase.idle);
      expect(service.error, 'disconnected');
      final task = service.tasks.tasks.single;
      expect(task.status, TaskStatus.failed);
      expect(task.logs.last, contains('end_reason=4001'));
      expect(task.logs, isNot(contains(task.error)));
      expect(task.error, startsWith('[disconnected]'));
      final warning = logs.entries.singleWhere(
        (e) => e.level == LogLevel.warning,
      );
      expect(warning.module, 'multiplayer:steam');
      expect(warning.message, contains('end_reason=4001'));
      await logs.flush();
      final file = await File(service.paths.file('logs/application.jsonl'))
          .readAsString();
      expect('[disconnected]'.allMatches(file), hasLength(1));
      for (final text in [task.logs.join(), file]) {
        expect(text, contains('end_reason=4001'));
        expect(text, isNot(contains('-secret')));
        expect(text, isNot(contains('private')));
        expect(text, isNot(contains('login-value')));
      }
    },
    skip: !Platform.isWindows,
  );

  test(
    'a failed incoming connection is logged without closing the host room',
    () async {
      await engine.writeAsString(
        '@echo off\r\n'
        'set /p request=\r\n'
        'echo {"event":"ready","phase":"active","address":"local","started":1,"canInvite":false,"code":"room-invite"}\r\n'
        'set /p command=\r\n'
        'echo [steam.accept] AcceptConnection=InvalidState room-invite 1>&2\r\n'
        'set /p command=\r\n',
      );
      service.start();
      await waitFor(RoomPhase.active);
      final seen = Completer<LogEntry>();
      void inspect() {
        for (final entry in logs.entries) {
          if (entry.message.contains('AcceptConnection=')) {
            logs.removeListener(inspect);
            seen.complete(entry);
            break;
          }
        }
      }

      logs.addListener(inspect);
      service.sendMessage('test');
      final event = await seen.future.timeout(const Duration(seconds: 10));
      expect(event.module, 'multiplayer:steam');
      expect(event.level, LogLevel.warning);
      expect(event.message, contains('InvalidState'));
      expect(event.message, isNot(contains('room-invite')));
      expect(service.phase, RoomPhase.active);
      expect(service.error, isNull);
      await service.stop();
      expect(
        service.tasks.tasks.every(
          (task) => task.status == TaskStatus.succeeded,
        ),
        isTrue,
      );
    },
    skip: !Platform.isWindows,
  );

  test('an active host disconnect produces one failure', () async {
    await engine.writeAsString(
      '@echo off\r\n'
      'set /p request=\r\n'
      'echo {"event":"ready","phase":"active","address":"local","started":1,"canInvite":false}\r\n'
      'echo {"event":"error","code":"steamOffline"}\r\n'
      'echo [steam.listen] stopped=steamOffline 1>&2\r\n',
    );
    service.start();
    await waitFor(RoomPhase.idle);
    expect(service.error, 'steamOffline');
    final failure = logs.entries.singleWhere((e) => e.level == LogLevel.error);
    expect(failure.module, 'multiplayer:steam');
    expect(failure.message, contains('[steamOffline]'));
    expect(service.tasks.tasks.first.error, startsWith('[steamOffline]'));
  }, skip: !Platform.isWindows);

  test(
    'account errors keep diagnostics written after the last event',
    () async {
      await engine.writeAsString(
        '@echo off\r\n'
        'echo {"event":"error","code":"steamOffline"}\r\n'
        'echo [plugin.exit] status=9 1>&2\r\n',
      );
      final done = Completer<void>();
      void onChange() {
        if (service.accountBusy) return;
        service.removeListener(onChange);
        done.complete();
      }

      service.addListener(onChange);
      service.accountAction('login');
      await done.future.timeout(const Duration(seconds: 10));
      expect(service.error, 'steamOffline');
      expect(
        service.tasks.tasks.single.logs,
        contains('[plugin.exit] status=9'),
      );
    },
    skip: !Platform.isWindows,
  );

  test('a query that crashes reports its exit status and stderr', () async {
    await engine.writeAsString(
      '@echo off\r\necho [plugin.launch] failed 1>&2\r\nexit /b 17\r\n',
    );
    await service.browse();
    final task = service.tasks.tasks.single;
    expect(task.logs, contains('[plugin.launch] failed'));
    expect(task.logs, contains('[engine.exit] status=17'));
    expect(task.error.toString(), startsWith('[exited]'));
  }, skip: !Platform.isWindows);
}
