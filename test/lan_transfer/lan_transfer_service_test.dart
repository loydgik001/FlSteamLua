import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/lan_transfer/lan_transfer_engine_client.dart';
import 'package:fl_steam_lua/features/lan_transfer/lan_transfer_models.dart';
import 'package:fl_steam_lua/features/lan_transfer/lan_transfer_service.dart';
import 'package:fl_steam_lua/features/library/kv1.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test(
    'history clearing is available only for terminal complete groups',
    () async {
      await _withService((service, settings, engine) async {
        engine.restoredSessions = [
          {..._sessionJson('single'), 'status': 'completed'},
          _batchSessionJson(
            'finished:a',
            status: 'completed',
            batchId: 'finished',
          ),
          _batchSessionJson(
            'finished:b',
            status: 'failed',
            batchId: 'finished',
          ),
          _batchSessionJson('active:a', status: 'completed', batchId: 'active'),
          _batchSessionJson('active:b', status: 'paused', batchId: 'active'),
          _batchSessionJson('partial:a', status: 'failed', batchId: 'partial'),
        ];
        await service.initialize();
        expect(service.hasClearableHistory, isTrue);
        expect(
          service.sessions
              .where(service.canClearHistory)
              .map((entry) => entry.id),
          unorderedEquals(['single', 'finished:a', 'finished:b']),
        );
        final requestsBefore = engine.requests.length;
        await service.clearHistory(sessionIds: const []);
        expect(engine.requests, hasLength(requestsBefore));
      });
    },
  );

  test(
    'history clear response suppresses late snapshots and keeps active data',
    () async {
      await _withService((service, settings, engine) async {
        final finished = {..._sessionJson('finished'), 'revision': 1};
        final active = {
          ..._sessionJson('active'),
          'status': 'paused',
          'revision': 2,
        };
        engine.restoredSessions = [finished, active];
        await service.initialize();
        final activeSession = service.activeSessions.single;
        final response = Completer<dynamic>();
        final started = Completer<void>();
        engine.pendingResponses['history.clear'] = response;
        engine.requestStarts['history.clear'] = started;
        final clearing = service.clearHistory(sessionIds: ['finished']);
        await started.future;
        expect(service.sessions, hasLength(2));
        response.complete({
          'removedIds': ['finished'],
          'revision': 5,
        });
        await clearing;
        engine.emit('session.updated', {...finished, 'revision': 4});
        await Future<void>.delayed(Duration.zero);
        expect(service.sessions, [same(activeSession)]);
        expect(service.hasClearableHistory, isFalse);
        expect(service.tasks.runningCount, 1);
        expect(
          engine.requests
              .singleWhere((entry) => entry.$1 == 'history.clear')
              .$2,
          {
            'sessionIds': ['finished'],
          },
        );
        expect(
          engine.requests.where(
            (entry) =>
                entry.$1 == 'cache.clear' ||
                entry.$1 == 'session.cancel' ||
                entry.$1 == 'trust.set',
          ),
          isEmpty,
        );
        // The same receive ID may represent a new transfer after clearing.
        engine.emit('session.updated', {
          ...finished,
          'status': 'transferring',
          'revision': 6,
        });
        await Future<void>.delayed(Duration.zero);
        expect(service.sessions, hasLength(2));
        expect(service.activeSessions, hasLength(2));
      });
    },
  );

  test(
    'a delayed history clear response keeps a newer receive invitation',
    () async {
      await _withService((service, settings, engine) async {
        final failed = {
          ..._sessionJson('receive:retry'),
          'direction': 'receive',
          'revision': 1,
        };
        engine.restoredSessions = [failed];
        await service.initialize();
        final response = Completer<dynamic>();
        final started = Completer<void>();
        engine.pendingResponses['history.clear'] = response;
        engine.requestStarts['history.clear'] = started;
        final clearing = service.clearHistory();
        await started.future;
        engine.emit('session.updated', {
          ...failed,
          'status': 'waitingForApproval',
          'revision': 7,
        });
        engine.emit('offer.received', {
          'sessionId': 'receive:retry',
          'bundleId': 'retry',
          'gameName': 'Fixture',
          'peer': {'fingerprint': 'PEER'},
        });
        await Future<void>.delayed(Duration.zero);
        final invitation = service.offers.single;
        final replacement = service.sessions.single;
        response.complete({
          'removedIds': ['receive:retry'],
          'revision': 5,
        });
        await clearing;
        expect(service.sessions, [same(replacement)]);
        expect(service.offers, [same(invitation)]);
        expect(service.activeSessions, [same(replacement)]);
        engine.emit('session.updated', {...failed, 'revision': 6});
        await Future<void>.delayed(Duration.zero);
        expect(service.sessions.single.revision, 7);
        expect(service.offers, [same(invitation)]);
      });
    },
  );

  test(
    'bulk history clearing uses native IDs and preserves rows on failure',
    () async {
      await _withService((service, settings, engine) async {
        engine.restoredSessions = [
          _batchSessionJson('finished:a', status: 'completed'),
          _batchSessionJson('finished:b', status: 'failed'),
          {..._sessionJson('active'), 'status': 'paused'},
        ];
        await service.initialize();
        var response = Completer<dynamic>();
        engine.pendingResponses['history.clear'] = response;
        var started = Completer<void>();
        engine.requestStarts['history.clear'] = started;
        final failure = expectLater(service.clearHistory(), throwsStateError);
        await started.future;
        response.completeError(StateError('fixture removal failed'));
        await failure;
        expect(service.sessions, hasLength(3));
        expect(service.sendBatches, hasLength(1));
        expect(service.hasClearableHistory, isTrue);

        response = Completer<dynamic>();
        engine.pendingResponses['history.clear'] = response;
        started = Completer<void>();
        engine.requestStarts['history.clear'] = started;
        final clearing = service.clearHistory();
        await started.future;
        response.complete({
          'removedIds': ['finished:a', 'finished:b'],
          'revision': 10,
        });
        await clearing;
        expect(service.sessions.single.id, 'active');
        expect(service.sendBatches, isEmpty);
        expect(service.hasClearableHistory, isFalse);
        expect(engine.requests.last.$1, 'history.clear');
        expect(engine.requests.last.$2, isEmpty);
      });
    },
  );

  test(
    'storage migration restarts the engine with the new base directory',
    () async {
      final root = await Directory.systemTemp.createTemp('fl-lan-storage-');
      final paths = AppPaths(p.join(root.path, 'app'));
      await paths.initialize();
      final settings = SettingsStore(paths);
      final steam = Directory(p.join(root.path, 'steam'));
      await Directory(p.join(steam.path, 'steamapps')).create(recursive: true);
      await settings.set('steamPath', steam.path);
      final tasks = TaskCenter();
      final library = LibraryService(paths: paths, settings: settings);
      final engines = <_FakeEngine>[];
      final service = LanTransferService(
        paths: paths,
        settings: settings,
        tasks: tasks,
        library: library,
        engineFactory: () {
          final engine = _FakeEngine();
          engines.add(engine);
          return engine;
        },
      );
      try {
        await service.initialize();
        await service.pauseForStorageMove();
        await expectLater(service.chunkCacheStats(), throwsStateError);
        expect(engines, hasLength(2));
        expect(engines.last.startCount, 0);
        expect(engines.last.requests, isEmpty);
        paths.configureBasePath(p.join(root.path, 'moved'));
        await service.resumeAfterStorageMove();
        service.releaseStorageEvents();
        expect(engines, hasLength(2));
        expect(engines.last.startCount, 1);
        final configuration = engines.last.requests
            .firstWhere((request) => request.$1 == 'configure')
            .$2;
        expect(
          configuration['dataDir'],
          paths.file('data/lan_transfer_engine'),
        );
        expect(
          configuration['keyCacheRoot'],
          paths.file('cache/key-subscriptions'),
        );
        expect(configuration['steamPath'], steam.path);
        expect(service.initialized, isTrue);
        expect(await service.chunkCacheStats(), (bytes: 0, files: 0));
        expect(engines.last.startCount, 1);
      } finally {
        await service.shutdown();
        service.dispose();
        library.dispose();
        tasks.dispose();
        settings.dispose();
        await root.delete(recursive: true);
      }
    },
  );

  test('preparing session maps deferred patch details', () {
    final session = transferSessionFromEngine({
      ..._sessionJson('send:patch'),
      'status': 'preparing',
      'message': 'Calculating file differences',
      'patchFiles': [
        {
          'id': 'patch',
          'relativePath': 'bin/patch.dll',
          'size': 120,
          'expectedSize': 100,
          'actualSize': 120,
          'reason': 'size',
        },
      ],
      'patchedBytes': 120,
      'calculationFile': 'bin/patch.dll',
    });

    expect(session.status, TransferSessionStatus.preparing);
    expect(session.message, 'Calculating file differences');
    expect(session.patchFiles.single.relativePath, 'bin/patch.dll');
    expect(session.patchedBytes, 120);
    expect(session.calculationFile, 'bin/patch.dll');
  });

  test(
    'startup does not start the engine when receiving is disabled',
    () async {
      await _withService((service, settings, engine) async {
        await service.initializeIfReceiving();
        expect(service.initialized, isFalse);
        expect(engine.startCount, 0);
        expect(engine.requests, isEmpty);
        await service.shutdown();
        expect(engine.startCount, 0);
      });
    },
  );

  test('startup starts the engine when receiving is enabled', () async {
    await _withService((service, settings, engine) async {
      await settings.set('lanTransferEnabled', true);
      await service.initializeIfReceiving();
      expect(service.initialized, isTrue);
      expect(service.receiveEnabled, isTrue);
      expect(service.isDiscovering, isTrue);
      expect(engine.startCount, 1);
      expect(
        engine.requests.where((value) => value.$1 == 'configure'),
        hasLength(1),
      );
      expect(
        engine.requests.where((value) => value.$1 == 'discovery.start'),
        hasLength(1),
      );
    });
  });

  test(
    'transfer settings reach the engine, persist, and set manual ports',
    () async {
      await _withService((service, settings, engine) async {
        await service.initialize();
        final defaults = engine.requests
            .firstWhere((request) => request.$1 == 'configure')
            .$2;
        expect(defaults['port'], 47821);
        expect(defaults['discoveryPort'], 53317);
        expect(defaults['multicastAddress'], '224.0.0.167');
        expect(defaults['parallelStreams'], 8);
        expect(defaults['autoAcceptTrusted'], isFalse);
        expect(defaults['reportEnabled'], isFalse);

        await service.saveTransferSettings(
          const LanTransferSettings(
            displayName: 'LAN fixture',
            port: 49001,
            discoveryPort: 49002,
            multicastAddress: '239.10.20.30',
            parallelStreams: 12,
            autoAcceptTrusted: true,
            reportEnabled: true,
          ),
        );
        final applied = engine.requests
            .lastWhere((request) => request.$1 == 'configure')
            .$2;
        expect(applied['displayName'], 'LAN fixture');
        expect(applied['port'], 49001);
        expect(applied['discoveryPort'], 49002);
        expect(applied['multicastAddress'], '239.10.20.30');
        expect(applied['parallelStreams'], 12);
        expect(applied['autoAcceptTrusted'], isTrue);
        expect(applied['reportEnabled'], isTrue);
        final reloaded = SettingsStore(service.paths);
        try {
          await reloaded.load();
          expect(
            reloaded.get<String>('lanTransferDisplayName', ''),
            'LAN fixture',
          );
          expect(reloaded.lanTransferPort, 49001);
          expect(reloaded.lanTransferDiscoveryPort, 49002);
          expect(reloaded.lanTransferMulticastAddress, '239.10.20.30');
          expect(reloaded.lanTransferParallelStreams, 12);
          expect(reloaded.lanTransferAutoAcceptTrusted, isTrue);
          expect(reloaded.lanTransferReportEnabled, isTrue);
          expect(reloaded.steamPath, settings.steamPath);
        } finally {
          reloaded.dispose();
        }

        await settings.set('lanTransferReportEnabled', false);
        await service.refreshDirectories();
        final disabled = engine.requests
            .lastWhere((request) => request.$1 == 'configure')
            .$2;
        expect(disabled['reportEnabled'], isFalse);
        expect(service.transferSettings.reportEnabled, isFalse);

        final configuredPeer = await service.addManualPeer('127.0.0.1');
        expect(configuredPeer.port, 49001);
        final explicitPeer = await service.addManualPeer(
          '127.0.0.1',
          port: 49003,
        );
        expect(explicitPeer.port, 49003);
        expect(
          engine.requests
              .where((request) => request.$1 == 'peer.probe')
              .map((request) => request.$2['port']),
          [49001, 49003],
        );
      });
    },
  );

  test(
    'active transfers prevent network changes before writes or RPC',
    () async {
      await _withService((service, settings, engine) async {
        engine.restoredSessions = [
          {..._sessionJson('send:active'), 'status': 'paused'},
        ];
        await service.initialize();
        final previous = service.transferSettings;
        final requestsBefore = engine.requests.length;
        for (final network in [
          (49001, previous.discoveryPort, previous.multicastAddress),
          (previous.port, 49002, previous.multicastAddress),
          (previous.port, previous.discoveryPort, '239.10.20.30'),
        ]) {
          final next = LanTransferSettings(
            displayName: previous.displayName,
            port: network.$1,
            discoveryPort: network.$2,
            multicastAddress: network.$3,
            parallelStreams: previous.parallelStreams,
            autoAcceptTrusted: previous.autoAcceptTrusted,
          );
          expect(service.canApplyTransferSettings(next), isFalse);
          await expectLater(
            service.saveTransferSettings(next),
            throwsStateError,
          );
        }
        expect(engine.requests, hasLength(requestsBefore));
        expect(service.transferSettings.hasSameNetwork(previous), isTrue);
        expect(settings.lanTransferPort, previous.port);
        expect(settings.lanTransferDiscoveryPort, previous.discoveryPort);
        expect(settings.lanTransferMulticastAddress, previous.multicastAddress);
        expect(service.sessions.single.status, TransferSessionStatus.paused);
      });
    },
  );

  test(
    'active settings toggle diagnostic probes without stopping the task',
    () async {
      await _withService((service, settings, engine) async {
        engine.restoredSessions = [
          {..._sessionJson('send:active'), 'status': 'transferring'},
        ];
        await service.initialize();
        final active = service.sessions.single;
        final previous = service.transferSettings;
        final next = LanTransferSettings(
          displayName: previous.displayName,
          port: previous.port,
          discoveryPort: previous.discoveryPort,
          multicastAddress: previous.multicastAddress,
          parallelStreams: 16,
          autoAcceptTrusted: true,
          reportEnabled: true,
        );
        expect(service.canApplyTransferSettings(next), isTrue);
        await service.saveTransferSettings(next);
        expect(settings.lanTransferParallelStreams, 16);
        expect(settings.lanTransferAutoAcceptTrusted, isTrue);
        expect(settings.lanTransferReportEnabled, isTrue);
        expect(service.sessions.single, same(active));
        expect(active.status, TransferSessionStatus.transferring);
        expect(service.tasks.runningCount, 1);
        expect(
          engine.requests.where(
            (request) =>
                request.$1 == 'session.pause' || request.$1 == 'session.cancel',
          ),
          isEmpty,
        );
        final applied = engine.requests.last.$2;
        expect(applied['parallelStreams'], 16);
        expect(applied['autoAcceptTrusted'], isTrue);
        expect(applied['reportEnabled'], isTrue);
        await service.saveTransferSettings(
          LanTransferSettings(
            displayName: next.displayName,
            port: next.port,
            discoveryPort: next.discoveryPort,
            multicastAddress: next.multicastAddress,
            parallelStreams: next.parallelStreams,
            autoAcceptTrusted: next.autoAcceptTrusted,
            reportEnabled: false,
          ),
        );
        expect(settings.lanTransferReportEnabled, isFalse);
        expect(service.sessions.single, same(active));
        expect(active.status, TransferSessionStatus.transferring);
        expect(service.tasks.runningCount, 1);
        expect(
          engine.requests
              .where((request) => request.$1 == 'configure')
              .map((request) => request.$2['reportEnabled']),
          [false, true, false],
        );
        expect(
          engine.requests.where(
            (request) =>
                request.$1 == 'session.pause' || request.$1 == 'session.cancel',
          ),
          isEmpty,
        );
      });
    },
  );

  test(
    'transfer logs update completed tasks and respect task removal',
    () async {
      await _withService((service, settings, engine) async {
        await settings.set('lanTransferReportEnabled', true);
        await service.initialize();
        const id = 'receive:diagnostic';
        final session = {..._sessionJson(id), 'direction': 'receive'};
        engine.emit('session.updated', {...session, 'status': 'transferring'});
        await Future<void>.delayed(Duration.zero);
        final task = service.tasks.tasks.single;
        engine.emit('task.log', {'sessionId': id, 'message': 'hash: 12 ms'});
        engine.emit('session.updated', {...session, 'status': 'completed'});
        await Future<void>.delayed(Duration.zero);
        expect(task.status, TaskStatus.succeeded);
        expect(task.logs, ['Peer: hash: 12 ms']);

        await settings.set('lanTransferReportEnabled', false);
        for (var index = 0; index < 2; index++) {
          engine.emit('task.log', {
            'sessionId': id,
            'message': 'summary: hash=12ms',
          });
        }
        engine.emit('task.log', {'sessionId': id, 'message': '   '});
        await Future<void>.delayed(Duration.zero);
        expect(service.tasks.tasks, [same(task)]);
        expect(task.status, TaskStatus.succeeded);
        expect(task.logs, ['Peer: hash: 12 ms', 'Peer: summary: hash=12ms']);

        service.tasks.clearCompleted();
        engine.emit('task.log', {'sessionId': id, 'message': 'late report'});
        await Future<void>.delayed(Duration.zero);
        expect(service.tasks.tasks, isEmpty);
      });
    },
  );

  test('batch logs retain device aliases after the task ends', () async {
    await _withService((service, settings, engine) async {
      await settings.set('lanTransferReportEnabled', true);
      await service.initialize();
      engine.emit('session.updated', _batchSessionJson('send:first'));
      engine.emit('session.updated', _batchSessionJson('send:second'));
      await Future<void>.delayed(Duration.zero);
      final task = service.tasks.tasks.single;
      engine.emit('task.log', {
        'sessionId': 'send:first',
        'message': 'read: 4 ms',
      });
      engine.emit('task.log', {
        'sessionId': 'send:second',
        'message': 'ack: 20 ms',
      });
      engine.emit(
        'session.updated',
        _batchSessionJson('send:first', status: 'completed'),
      );
      engine.emit(
        'session.updated',
        _batchSessionJson('send:second', status: 'failed'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(task.status, TaskStatus.failed);
      engine.emit('task.log', {
        'sessionId': 'send:second',
        'message': 'summary: ack=20ms',
      });
      await Future<void>.delayed(Duration.zero);
      expect(service.tasks.tasks, [same(task)]);
      expect(task.status, TaskStatus.failed);
      expect(task.logs, [
        'send:first: read: 4 ms',
        'send:second: ack: 20 ms',
        'send:second: summary: ack=20ms',
      ]);
    });
  });

  for (final clear in [false, true]) {
    test(
      'first cache ${clear ? 'clear' : 'stats'} request starts the engine',
      () async {
        await _withService((service, settings, engine) async {
          if (clear) {
            await service.clearChunkCache();
          } else {
            expect(await service.chunkCacheStats(), (bytes: 0, files: 0));
          }
          expect(engine.startCount, 1);
          expect(engine.requests.map((value) => value.$1), [
            'configure',
            'session.list',
            clear ? 'cache.clear' : 'cache.stats',
          ]);
        });
      },
    );
  }

  test('concurrent first use shares one initialization', () async {
    await _withService((service, settings, engine) async {
      final first = service.initialize();
      final second = service.initialize();
      expect(identical(first, second), isTrue);
      await Future.wait([first, second]);
      expect(engine.startCount, 1);
      expect(engine.requests.map((value) => value.$1), [
        'configure',
        'session.list',
      ]);
      await service.ensureStarted();
      expect(engine.startCount, 1);
      expect(engine.requests.last.$1, 'discovery.start');
    });
  });

  test('shutdown settles a receive task waiting for Steam exit', () async {
    await _withService((service, settings, engine) async {
      await service.initialize();
      engine.emit('session.updated', {
        ..._sessionJson('receive:waiting'),
        'direction': 'receive',
        'status': 'waitingForSteamExit',
      });
      await Future<void>.delayed(Duration.zero);
      expect(service.tasks.runningCount, 1);
      await service.shutdown();
      expect(service.tasks.runningCount, 0);
      await service.tasks.cancelAndWait().timeout(const Duration(seconds: 1));
    });
  });

  test('cancel clears a stale receive task after the engine stopped', () async {
    await _withService((service, settings, engine) async {
      await service.initialize();
      engine.emit('session.updated', {
        ..._sessionJson('receive:stale'),
        'direction': 'receive',
        'status': 'waitingForSteamExit',
      });
      await Future<void>.delayed(Duration.zero);
      engine.running = false;
      await service.cancel('receive:stale');
      expect(service.sessions.single.status, TransferSessionStatus.cancelled);
      expect(service.activeSessions, isEmpty);
      expect(service.tasks.runningCount, 0);
    });
  });

  test(
    'transfer chart history freezes while paused and in non-transfer states',
    () async {
      await _withService((service, settings, engine) async {
        await service.initialize();
        const sessionId = 'send:chart';

        Future<void> emitSample({
          String id = sessionId,
          String status = 'transferring',
          double speed = 0,
          double diskSpeed = 0,
        }) async {
          engine.emit('session.updated', {
            ..._sessionJson(id),
            'status': status,
            'speed': speed,
            'diskSpeed': diskSpeed,
          });
          await Future<void>.delayed(Duration.zero);
        }

        TransferSession current() =>
            service.sessions.singleWhere((session) => session.id == sessionId);

        await emitSample(speed: 10, diskSpeed: 6);
        await emitSample(speed: 20, diskSpeed: 12);
        expect(current().speedSamples, [10, 20]);
        expect(current().diskSpeedSamples, [6, 12]);
        expect(current().sampleRevision, 2);

        final networkHistory = List<double>.of(current().speedSamples);
        final diskHistory = List<double>.of(current().diskSpeedSamples);
        final revision = current().sampleRevision;
        void expectFrozenHistory(String reason) {
          expect(current().speedSamples, networkHistory, reason: reason);
          expect(current().diskSpeedSamples, diskHistory, reason: reason);
          expect(current().sampleRevision, revision, reason: reason);
        }

        await emitSample(status: 'paused');
        expect(current().status, TransferSessionStatus.paused);
        expectFrozenHistory('entering pause must keep the current chart');

        await emitSample(status: 'paused');
        expectFrozenHistory('repeated paused telemetry must keep the chart');

        await emitSample(id: 'send:other', speed: 40, diskSpeed: 32);
        expect(current().status, TransferSessionStatus.paused);
        expectFrozenHistory('another session must not advance a paused chart');

        await emitSample(speed: 30, diskSpeed: 18);
        expect(current().status, TransferSessionStatus.transferring);
        expect(current().speedSamples, [...networkHistory, 30]);
        expect(current().diskSpeedSamples, [...diskHistory, 18]);
        expect(current().sampleRevision, revision + 1);

        for (final status in [
          'queued',
          'preparing',
          'waitingForApproval',
          'verifying',
          'waitingForSteamExit',
          'committing',
          'completed',
          'rejected',
        ]) {
          await emitSample(status: status);
          expect(current().speedSamples, [
            ...networkHistory,
            30,
          ], reason: '$status must not append zero samples');
          expect(current().diskSpeedSamples, [
            ...diskHistory,
            18,
          ], reason: '$status must not append zero samples');
          expect(current().sampleRevision, revision + 1, reason: status);
        }
      });
    },
  );

  test('completed send task stays successful while the receive task waits and fails', () async {
    await _withService((service, settings, engine) async {
      await service.initialize();
      engine.emit('session.updated', {
        ..._sessionJson('send:bundle'),
        'status': 'transferring',
      });
      engine.emit('session.updated', {
        ..._sessionJson('receive:bundle'),
        'direction': 'receive',
        'status': 'waitingForSteamExit',
        'transferredBytes': 100,
        'completedChunks': 3,
      });
      await Future<void>.delayed(Duration.zero);

      final sendTask = service.tasks.tasks.singleWhere(
        (task) => task.actionId == 'send:bundle',
      );
      final receiveTask = service.tasks.tasks.singleWhere(
        (task) => task.actionId == 'receive:bundle',
      );
      expect(service.tasks.tasks, hasLength(2));
      expect(sendTask.status, TaskStatus.running);
      expect(receiveTask.status, TaskStatus.running);
      expect(service.tasks.runningCount, 2);

      engine.emit('session.updated', {
        ..._sessionJson('send:bundle'),
        'status': 'completed',
        'transferredBytes': 100,
        'completedChunks': 3,
      });
      await Future<void>.delayed(Duration.zero);

      expect(sendTask.status, TaskStatus.succeeded);
      expect(sendTask.progress, 1);
      expect(sendTask.error, isNull);
      expect(receiveTask.status, TaskStatus.running);
      expect(service.tasks.runningCount, 1);
      expect(service.activeSessions.single.id, 'receive:bundle');
      expect(
        service.activeSessions.single.status,
        TransferSessionStatus.waitingForSteamExit,
      );

      engine.emit('session.updated', {
        ..._sessionJson('receive:bundle'),
        'direction': 'receive',
        'status': 'failed',
        'transferredBytes': 100,
        'completedChunks': 3,
        'error': 'fixture installation failed',
      });
      await Future<void>.delayed(Duration.zero);

      expect(receiveTask.status, TaskStatus.failed);
      expect(
        receiveTask.error.toString(),
        contains('fixture installation failed'),
      );
      expect(sendTask.status, TaskStatus.succeeded);
      expect(sendTask.progress, 1);
      expect(sendTask.error, isNull);
      expect(
        service.sessions
            .singleWhere((session) => session.id == 'send:bundle')
            .status,
        TransferSessionStatus.completed,
      );
      expect(service.activeSessions, isEmpty);
      expect(service.tasks.runningCount, 0);
      expect(service.tasks.tasks, hasLength(2));
    });
  });

  test(
    'registered libraries remain selectable for trusted transfers',
    () async {
      await _withService((service, settings, engine) async {
        final second = Directory(p.join(service.paths.root, 'second-library'));
        await Directory(p.join(second.path, 'steamapps'))
            .create(recursive: true);
        await File(
          p.join(settings.steamPath, 'steamapps', 'libraryfolders.vdf'),
        ).writeAsString(
          Kv1.stringify({
            'libraryfolders': {
              '0': {'path': settings.steamPath.toUpperCase()},
              '1': {'path': second.path},
            },
          }),
        );
        expect(await service.libraryTargets(), [
          settings.steamPath,
          second.path,
        ]);
        await service.initialize();
        final configure = engine.requests.singleWhere(
          (r) => r.$1 == 'configure',
        );
        expect(configure.$2['libraryRoots'], [settings.steamPath, second.path]);
        expect(configure.$2['autoAcceptTrusted'], isFalse);
      });
    },
  );

  test('batch events keep one task until every device is terminal', () async {
    await _withService((service, settings, engine) async {
      await service.initialize();
      engine.emit('session.updated', {
        ..._batchSessionJson('send:first', status: 'completed'),
        'transferredBytes': 100,
        'speed': 80,
      });
      engine.emit('session.updated', {
        ..._batchSessionJson('send:second'),
        'totalBytes': 300,
        'transferredBytes': 50,
      });
      await Future<void>.delayed(Duration.zero);
      expect(service.batch('batch-one')!.deviceCount, 2);
      expect(service.batch('batch-one')!.activeCount, 1);
      expect(service.batch('batch-one')!.totalBytes, 400);
      expect(service.batch('batch-one')!.progress, .375);
      expect(service.tasks.tasks.single.actionId, 'batch:batch-one');
      final task = service.tasks.tasks.single;
      expect(task.status, TaskStatus.running);

      engine.emit('session.updated', _batchSessionJson('send:second'));
      await Future<void>.delayed(Duration.zero);
      expect(service.tasks.tasks.single.id, task.id);
      expect(
        service.activeSessions.single.status,
        TransferSessionStatus.queued,
      );
      expect(service.activeSessions.single.speedSamples, isEmpty);
      expect(service.activeSessions.single.sampleRevision, 0);
      expect(service.batchSessions('batch-one'), hasLength(2));

      engine.emit('session.updated', {
        ..._batchSessionJson('send:second', status: 'transferring'),
        'speed': 30,
        'diskSpeed': 12,
      });
      await Future<void>.delayed(Duration.zero);
      expect(service.batch('batch-one')!.speed, 30);
      expect(
        service
            .batchSessions('batch-one')
            .singleWhere((session) => session.id == 'send:first')
            .status,
        TransferSessionStatus.completed,
      );

      engine.emit('session.updated', {
        ..._batchSessionJson('send:second', status: 'failed'),
        'error': 'peer disconnected',
      });
      await Future<void>.delayed(Duration.zero);
      final batch = service.batch('batch-one')!;
      expect(batch.completedCount, 1);
      expect(batch.failedCount, 1);
      expect(batch.isFinished, isTrue);
      expect(batch.allCompleted, isFalse);
      expect(batch.speed, 0);
      expect(task.status, TaskStatus.failed);
      expect(task.message, contains('1'));
      expect(service.tasks.tasks, hasLength(1));

      engine.emit('session.updated', {
        ..._batchSessionJson('receive:first', status: 'waitingForSteamExit'),
        'direction': 'receive',
      });
      await Future<void>.delayed(Duration.zero);
      expect(service.batchSessions('batch-one'), hasLength(2));
      expect(service.tasks.runningCount, 1);
      expect(task.status, TaskStatus.failed);
    });
  });

  test(
    'completed batch events win over a delayed queued start response',
    () async {
      await _withService((service, settings, engine) async {
        await service.initialize();
        final plan = await service.prepare(
          const GameEntry(appId: 42, name: 'Fixture'),
        );
        final queued = [
          {..._batchSessionJson('send:first'), 'revision': 1},
          {..._batchSessionJson('send:second'), 'revision': 1},
        ];
        final response = Completer<dynamic>();
        engine.pendingResponses['send.batch.start'] = response;
        final sending = service.sendBatch(
          [for (final json in queued) transferSessionFromEngine(json).peer],
          plan,
          {},
        );
        for (final json in queued) {
          engine.emit('session.updated', json);
        }
        for (final json in queued) {
          engine.emit('session.updated', {
            ...json,
            'status': 'completed',
            'transferredBytes': 100,
            'revision': 3,
          });
        }
        await Future<void>.delayed(Duration.zero);
        final task = service.tasks.tasks.single;
        expect(task.status, TaskStatus.succeeded);

        response.complete({
          'batchId': 'batch-one',
          'bundleId': 'bundle',
          'sessions': queued,
        });
        final result = await sending;

        expect(service.batch('batch-one')!.allCompleted, isTrue);
        expect(result.allCompleted, isTrue);
        expect(service.activeSessions, isEmpty);
        expect(service.tasks.tasks, hasLength(1));
        expect(service.tasks.tasks.single.id, task.id);
        expect(task.status, TaskStatus.succeeded);
        expect(service.tasks.runningCount, 0);
      });
    },
  );

  test(
    'single send returns the terminal event instead of its queued response',
    () async {
      await _withService((service, settings, engine) async {
        await service.initialize();
        final plan = await service.prepare(
          const GameEntry(appId: 42, name: 'Fixture'),
        );
        final queued = {
          ..._batchSessionJson('send:first', batchSize: 1),
          'revision': 1,
        };
        final response = Completer<dynamic>();
        engine.pendingResponses['send.start'] = response;
        final sending = service.send(
          transferSessionFromEngine(queued).peer,
          plan,
          {},
        );
        engine.emit('session.updated', queued);
        engine.emit('session.updated', {
          ...queued,
          'status': 'completed',
          'transferredBytes': 100,
          'revision': 3,
        });
        await Future<void>.delayed(Duration.zero);
        final task = service.tasks.tasks.single;
        expect(task.status, TaskStatus.succeeded);

        response.complete(queued);
        final result = await sending;

        expect(result.status, TransferSessionStatus.completed);
        expect(service.sessions.single.status, TransferSessionStatus.completed);
        expect(service.tasks.tasks, hasLength(1));
        expect(service.tasks.tasks.single.id, task.id);
        expect(service.tasks.runningCount, 0);
      });
    },
  );

  test(
    'older events cannot reopen a batch after a newer RPC snapshot',
    () async {
      await _withService((service, settings, engine) async {
        final queued = [
          for (final id in ['send:first', 'send:second'])
            {..._batchSessionJson(id), 'revision': 1},
        ];
        engine.restoredSessions = queued;
        await service.initialize();
        final task = service.tasks.tasks.single;
        engine.batchResult = {
          'batchId': 'batch-one',
          'sessions': [
            for (final json in queued)
              {
                ...json,
                'status': 'completed',
                'transferredBytes': 100,
                'revision': 3,
              },
          ],
        };
        await service.cancelBatch('batch-one');
        expect(task.status, TaskStatus.succeeded);

        for (final json in queued) {
          engine.emit('session.updated', {
            ...json,
            'status': 'transferring',
            'revision': 2,
          });
        }
        await Future<void>.delayed(Duration.zero);

        expect(service.batch('batch-one')!.allCompleted, isTrue);
        expect(service.activeSessions, isEmpty);
        expect(service.tasks.tasks, hasLength(1));
        expect(service.tasks.tasks.single.id, task.id);
        expect(service.tasks.runningCount, 0);
      });
    },
  );

  test(
    'equal event and RPC revisions do not append duplicate chart samples',
    () async {
      await _withService((service, settings, engine) async {
        final snapshot = {
          ..._batchSessionJson(
            'send:first',
            batchSize: 1,
            status: 'transferring',
          ),
          'revision': 4,
          'speed': 10,
          'diskSpeed': 6,
        };
        engine.restoredSessions = [snapshot];
        engine.resumedSessions['send:first'] = snapshot;
        await service.initialize();
        final task = service.tasks.tasks.single;
        final revision = service.sessions.single.sampleRevision;

        engine.emit('session.updated', snapshot);
        await Future<void>.delayed(Duration.zero);
        await service.resume('send:first');

        expect(service.sessions.single.revision, 4);
        expect(service.sessions.single.speedSamples, [10]);
        expect(service.sessions.single.diskSpeedSamples, [6]);
        expect(service.sessions.single.sampleRevision, revision);
        expect(service.tasks.tasks.single.id, task.id);
      });
    },
  );

  test('a newer retry revision can resume a terminal child', () async {
    await _withService((service, settings, engine) async {
      final queued = {
        ..._batchSessionJson('send:first', batchSize: 1),
        'revision': 1,
      };
      engine.restoredSessions = [queued];
      await service.initialize();
      engine.emit('session.updated', {
        ...queued,
        'status': 'failed',
        'error': 'connection closed',
        'revision': 2,
      });
      await Future<void>.delayed(Duration.zero);
      final failedTask = service.tasks.tasks.single;
      expect(failedTask.status, TaskStatus.failed);
      engine.resumedSessions['send:first'] = {...queued, 'revision': 3};
      await service.resume('send:first');
      engine.emit('session.updated', {
        ...queued,
        'status': 'failed',
        'revision': 2,
      });
      await Future<void>.delayed(Duration.zero);

      expect(service.sessions.single.revision, 3);
      expect(service.sessions.single.status, TransferSessionStatus.queued);
      expect(service.tasks.runningCount, 1);
      expect(service.tasks.tasks, hasLength(2));
      expect(failedTask.status, TaskStatus.failed);
    });
  });

  test(
    'engine restart accepts lower native revisions for restored sessions',
    () async {
      await _withService((service, settings, engine) async {
        final queued = _batchSessionJson('send:first', batchSize: 1);
        engine.restoredSessions = [
          {...queued, 'revision': 100},
        ];
        await service.initialize();
        engine.emit('session.updated', {
          ...queued,
          'status': 'completed',
          'revision': 101,
        });
        await Future<void>.delayed(Duration.zero);
        final completedTask = service.tasks.tasks.single;
        expect(completedTask.status, TaskStatus.succeeded);

        engine.restoredSessions = [
          {...queued, 'status': 'paused', 'revision': 1},
        ];
        engine.emit('engine.exit', {'message': 'fixture process restarted'});
        await Future<void>.delayed(Duration.zero);
        await service.initialize();

        expect(engine.startCount, 2);
        expect(service.sessions.single.revision, 1);
        expect(service.sessions.single.status, TransferSessionStatus.paused);
        expect(service.tasks.runningCount, 1);
        expect(completedTask.status, TaskStatus.succeeded);
        engine.emit('session.updated', {...queued, 'revision': 2});
        await Future<void>.delayed(Duration.zero);
        expect(service.sessions.single.status, TransferSessionStatus.queued);
        expect(service.tasks.runningCount, 1);
      });
    },
  );

  for (final method in ['session.pause', 'session.resume', 'session.cancel']) {
    test('$method response cannot replace a later completed event', () async {
      await _withService((service, settings, engine) async {
        final initial = {
          ..._batchSessionJson(
            'send:first',
            batchSize: 1,
            status: method == 'session.resume' ? 'paused' : 'transferring',
          ),
          'revision': 1,
        };
        engine.restoredSessions = [initial];
        await service.initialize();
        final task = service.tasks.tasks.single;
        final response = Completer<dynamic>();
        engine.pendingResponses[method] = response;
        final control = switch (method) {
          'session.pause' => service.pause('send:first'),
          'session.resume' => service.resume('send:first'),
          _ => service.cancel('send:first'),
        };
        engine.emit('session.updated', {
          ...initial,
          'status': 'completed',
          'transferredBytes': 100,
          'revision': 3,
        });
        await Future<void>.delayed(Duration.zero);
        expect(task.status, TaskStatus.succeeded);
        response.complete({
          ...initial,
          'status': switch (method) {
            'session.pause' => 'paused',
            'session.resume' => 'queued',
            _ => 'cancelled',
          },
          'revision': 2,
        });
        await control;

        expect(service.sessions.single.status, TransferSessionStatus.completed);
        expect(service.tasks.tasks, hasLength(1));
        expect(service.tasks.tasks.single.id, task.id);
        expect(task.status, TaskStatus.succeeded);
        expect(service.activeSessions, isEmpty);
      });
    });
  }

  for (final method in ['batch.pause', 'batch.resume', 'batch.cancel']) {
    test(
      '$method keeps newer events and applies untouched child responses',
      () async {
        await _withService((service, settings, engine) async {
          final initial = [
            for (final id in ['send:first', 'send:second'])
              {
                ..._batchSessionJson(
                  id,
                  status: method == 'batch.resume' ? 'paused' : 'queued',
                ),
                'revision': 1,
              },
          ];
          engine.restoredSessions = initial;
          await service.initialize();
          final task = service.tasks.tasks.single;
          final response = Completer<dynamic>();
          engine.pendingResponses[method] = response;
          final control = switch (method) {
            'batch.pause' => service.pauseBatch('batch-one'),
            'batch.resume' => service.resumeBatch('batch-one'),
            _ => service.cancelBatch('batch-one'),
          };
          engine.emit('session.updated', {
            ...initial.first,
            'status': 'completed',
            'transferredBytes': 100,
            'revision': 3,
          });
          await Future<void>.delayed(Duration.zero);
          final status = switch (method) {
            'batch.pause' => 'paused',
            'batch.resume' => 'queued',
            _ => 'cancelled',
          };
          response.complete({
            'batchId': 'batch-one',
            'sessions': [
              for (final json in initial)
                {...json, 'status': status, 'revision': 2},
            ],
            'errors': [
              {'sessionId': 'send:first', 'error': 'receiver already finished'},
            ],
          });
          final result = await control;

          expect(result.sessions.first.status, TransferSessionStatus.completed);
          expect(
            result.sessions.last.status,
            transferSessionStatusFromEngine(status),
          );
          expect(service.batch('batch-one')!.completedCount, 1);
          expect(
            service.batchSessions('batch-one').last.status,
            transferSessionStatusFromEngine(status),
          );
          expect(result.errors.single.sessionId, 'send:first');
          expect(result.errors.single.error, 'receiver already finished');
          expect(service.tasks.tasks, hasLength(1));
          expect(service.tasks.tasks.single.id, task.id);
        });
      },
    );
  }

  test(
    'session restoration keeps terminal events and adds untouched children',
    () async {
      await _withService((service, settings, engine) async {
        final response = Completer<dynamic>();
        final started = Completer<void>();
        engine.pendingResponses['session.list'] = response;
        engine.requestStarts['session.list'] = started;
        final initializing = service.initialize();
        await started.future;
        final queued = {
          ..._batchSessionJson('send:first', batchSize: 1),
          'revision': 1,
        };
        engine.emit('session.updated', queued);
        engine.emit('session.updated', {
          ...queued,
          'status': 'completed',
          'transferredBytes': 100,
          'revision': 3,
        });
        await Future<void>.delayed(Duration.zero);
        final completedTask = service.tasks.tasks.single;
        response.complete({
          'sessions': [
            queued,
            {
              ..._sessionJson('receive:untouched'),
              'direction': 'receive',
              'status': 'waitingForSteamExit',
            },
          ],
        });
        await initializing;

        expect(service.batch('batch-one')!.allCompleted, isTrue);
        expect(completedTask.status, TaskStatus.succeeded);
        expect(service.tasks.tasks, hasLength(2));
        expect(service.activeSessions.single.id, 'receive:untouched');
        expect(service.tasks.runningCount, 1);
      });
    },
  );

  test(
    'task actions resolve native batch IDs with exactly one UI prefix',
    () async {
      await _withService((service, settings, engine) async {
        engine.restoredSessions = [
          _batchSessionJson('send:first', batchId: 'batch:native'),
          _batchSessionJson('send:second', batchId: 'batch:native'),
          {
            ..._sessionJson('receive:standalone'),
            'direction': 'receive',
            'status': 'waitingForSteamExit',
          },
        ];
        await service.initialize();

        final batchTask = service.tasks.tasks.singleWhere(
          (task) => task.actionId == 'batch:batch:native',
        );
        final anchor = service.sessionForTask(batchTask.actionId!);
        expect(anchor!.id, 'send:first');
        expect(anchor.batchId, 'batch:native');
        expect(service.batch(anchor.batchId!)!.deviceCount, 2);
        expect(service.sessionForTask('batch:native'), isNull);
        final receiveTask = service.tasks.tasks.singleWhere(
          (task) => task.actionId == 'receive:standalone',
        );
        expect(
          service.sessionForTask(receiveTask.actionId!)!.id,
          'receive:standalone',
        );
      });
    },
  );

  test(
    'task cancellation dispatches batch and standalone session actions',
    () async {
      await _withService((service, settings, engine) async {
        final completed = _batchSessionJson(
          'send:first',
          batchId: 'batch:native',
          status: 'completed',
        );
        engine.restoredSessions = [
          completed,
          _batchSessionJson('send:second', batchId: 'batch:native'),
          {
            ..._sessionJson('receive:standalone'),
            'direction': 'receive',
            'status': 'waitingForSteamExit',
          },
        ];
        engine.cancelledSessions['receive:standalone'] = {
          ...engine.restoredSessions.last,
          'status': 'cancelled',
        };
        engine.batchResult = {
          'batchId': 'batch:native',
          'sessions': [
            completed,
            _batchSessionJson(
              'send:second',
              batchId: 'batch:native',
              status: 'cancelled',
            ),
          ],
          'errors': <Map<String, dynamic>>[],
        };
        await service.initialize();

        await service.cancelTask('receive:standalone');
        expect(
          service.sessionForTask('receive:standalone')!.status,
          TransferSessionStatus.cancelled,
        );
        expect(service.batch('batch:native')!.activeCount, 1);
        await service.cancelTask('batch:batch:native');

        final cancellations = engine.requests
            .where((request) => request.$1.endsWith('.cancel'))
            .toList();
        expect(cancellations.map((request) => request.$1), [
          'session.cancel',
          'batch.cancel',
        ]);
        expect(cancellations.map((request) => request.$2), [
          {'sessionId': 'receive:standalone'},
          {'batchId': 'batch:native'},
        ]);
        final batch = service.batch('batch:native')!;
        expect(batch.completedCount, 1);
        expect(batch.cancelledCount, 1);
        expect(batch.activeCount, 0);
        expect(service.tasks.runningCount, 0);
      });
    },
  );

  test(
    'partial task cancellation retains child results and reports every error',
    () async {
      await _withService((service, settings, engine) async {
        const batchId = 'batch:partial';
        engine.restoredSessions = [
          for (final (id, status) in [
            ('completed', 'completed'),
            ('cancelled', 'queued'),
            ('slow', 'transferring'),
            ('busy', 'queued'),
          ])
            _batchSessionJson(
              'send:$id',
              batchId: batchId,
              batchSize: 4,
              status: status,
            ),
        ];
        engine.batchResult = {
          'batchId': batchId,
          'sessions': [
            engine.restoredSessions.first,
            _batchSessionJson(
              'send:cancelled',
              batchId: batchId,
              batchSize: 4,
              status: 'cancelled',
            ),
            {
              ...engine.restoredSessions[2],
              'status': 'paused',
              'peerAlias': 'Slow PC',
            },
            {...engine.restoredSessions[3], 'peerAlias': 'Busy PC'},
          ],
          'errors': [
            {'sessionId': 'send:slow', 'error': 'receiver is still stopping'},
            {'sessionId': 'send:busy', 'error': 'fixture cancellation failed'},
          ],
        };
        await service.initialize();
        final task = service.tasks.tasks.single;
        service.tasks.cancel(task.id);
        expect(task.cancellationRequested, isTrue);

        await expectLater(
          service.cancelTask(task.actionId!),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('Slow PC'),
                contains('receiver is still stopping'),
                contains('Busy PC'),
                contains('fixture cancellation failed'),
              ),
            ),
          ),
        );

        final batch = service.batch(batchId)!;
        expect(batch.completedCount, 1);
        expect(batch.cancelledCount, 1);
        expect(batch.activeCount, 2);
        expect(
          batch.sessions
              .singleWhere((session) => session.id == 'send:slow')
              .status,
          TransferSessionStatus.paused,
        );
        expect(task.status, TaskStatus.running);
        expect(task.cancellationRequested, isFalse);
        expect(service.tasks.tasks, hasLength(1));
        expect(engine.requests.last.$1, 'batch.cancel');
        expect(engine.requests.last.$2, {'batchId': batchId});
      });
    },
  );

  test(
    'batch start shares attachments and applies partial action results',
    () async {
      await _withService((service, settings, engine) async {
        await service.initialize();
        final plan = await service.prepare(
          const GameEntry(appId: 42, name: 'Fixture'),
        );
        const first = LanPeer(
          id: 'first',
          alias: 'First',
          address: '127.0.0.1',
          port: lanTransferPort,
          fingerprint: 'FIRST',
          trusted: true,
        );
        const second = LanPeer(
          id: 'second',
          alias: 'Second',
          address: '127.0.0.2',
          port: lanTransferPort,
          fingerprint: 'SECOND',
          trusted: true,
        );
        engine.batchResult = {
          'batchId': 'batch-one',
          'bundleId': 'bundle',
          'sessions': [
            _batchSessionJson('send:first'),
            _batchSessionJson('send:second'),
          ],
        };
        final batch = await service.sendBatch(
          [first, second, first],
          plan,
          {'extra'},
        );
        expect(batch.deviceCount, 2);
        final request = engine.requests.last;
        expect(request.$1, 'send.batch.start');
        expect(request.$2, {
          'planId': 'plan',
          'peerIds': ['FIRST', 'SECOND'],
          'selectedOptionalIds': ['extra'],
        });
        final task = service.tasks.tasks.single;
        expect(task.status, TaskStatus.running);

        engine.batchResult = {
          'batchId': 'batch-one',
          'sessions': [
            _batchSessionJson('send:first', status: 'completed'),
            _batchSessionJson('send:second', status: 'paused'),
          ],
          'errors': [
            {'sessionId': 'send:second', 'error': 'fixture operation failed'},
          ],
        };
        final result = await service.cancelBatch(batch.id);
        expect(result.errors.single.sessionId, 'send:second');
        expect(result.errors.single.error, 'fixture operation failed');
        expect(service.batch(batch.id)!.completedCount, 1);
        expect(service.batch(batch.id)!.activeCount, 1);
        expect(task.status, TaskStatus.running);
        expect(engine.requests.last.$1, 'batch.cancel');
        expect(engine.requests.last.$2, {'batchId': 'batch-one'});
      });
    },
  );

  test(
    'retry failed batch devices leaves completed devices untouched',
    () async {
      await _withService((service, settings, engine) async {
        engine.restoredSessions = [
          _batchSessionJson('send:first', status: 'completed'),
          _batchSessionJson('send:second', status: 'failed'),
        ];
        engine.resumedSessions['send:second'] = _batchSessionJson(
          'send:second',
        );
        await service.initialize();
        final result = await service.retryFailedBatch('batch-one');
        expect(result.errors, isEmpty);
        expect(
          engine.requests
              .where((request) => request.$1 == 'session.resume')
              .map((request) => request.$2),
          [
            {'sessionId': 'send:second'},
          ],
        );
        expect(service.batch('batch-one')!.completedCount, 1);
        expect(service.batch('batch-one')!.activeCount, 1);
        expect(service.tasks.runningCount, 1);
      });
    },
  );

  test(
    'batch rejection stays distinct and only retryable devices resume',
    () async {
      await _withService((service, settings, engine) async {
        await service.initialize();
        for (final (id, status) in [
          ('waiting', 'waitingForApproval'),
          ('completed', 'completed'),
          ('failed', 'failed'),
          ('cancelled', 'cancelled'),
        ]) {
          engine.emit(
            'session.updated',
            _batchSessionJson('send:$id', status: status, batchSize: 4),
          );
        }
        await Future<void>.delayed(Duration.zero);
        final task = service.tasks.tasks.single;
        expect(task.status, TaskStatus.running);

        engine.emit(
          'session.updated',
          _batchSessionJson('send:waiting', status: 'rejected', batchSize: 4),
        );
        await Future<void>.delayed(Duration.zero);

        final batch = service.batch('batch-one')!;
        expect(batch.completedCount, 1);
        expect(batch.failedCount, 1);
        expect(batch.rejectedCount, 1);
        expect(batch.cancelledCount, 1);
        expect(batch.activeCount, 0);
        expect(batch.isFinished, isTrue);
        expect(batch.allCompleted, isFalse);
        expect(batch.failedSessions.single.id, 'send:failed');
        final rejected = batch.sessions.singleWhere(
          (session) => session.id == 'send:waiting',
        );
        expect(rejected.status, TransferSessionStatus.rejected);
        expect(rejected.isTerminal, isTrue);
        expect(rejected.canRetry, isTrue);
        expect(service.activeSessions, isEmpty);
        expect(service.tasks.runningCount, 0);
        expect(task.status, TaskStatus.failed);
        expect(
          task.message,
          localizationsFor(settings.language).lanBatchSummary(1, 0, 1, 1, 1),
        );

        engine.resumedSessions['send:waiting'] = _batchSessionJson(
          'send:waiting',
          batchSize: 4,
        );
        engine.resumedSessions['send:failed'] = _batchSessionJson(
          'send:failed',
          batchSize: 4,
        );
        final result = await service.retryFailedBatch('batch-one');
        expect(result.errors, isEmpty);
        expect(
          engine.requests
              .where((request) => request.$1 == 'session.resume')
              .map((request) => request.$2),
          [
            {'sessionId': 'send:waiting'},
            {'sessionId': 'send:failed'},
          ],
        );
        final retried = service.batch('batch-one')!;
        expect(retried.completedCount, 1);
        expect(retried.cancelledCount, 1);
        expect(retried.rejectedCount, 0);
        expect(retried.failedCount, 0);
        expect(retried.activeCount, 2);
        expect(service.tasks.runningCount, 1);
      });
    },
  );

  test('rejected receive task ends with a rejection message', () async {
    await _withService((service, settings, engine) async {
      await service.initialize();
      engine.emit('session.updated', {
        ..._sessionJson('receive:declined'),
        'direction': 'receive',
        'status': 'waitingForApproval',
      });
      await Future<void>.delayed(Duration.zero);
      final task = service.tasks.tasks.single;

      engine.emit('session.updated', {
        ..._sessionJson('receive:declined'),
        'direction': 'receive',
        'status': 'rejected',
      });
      await Future<void>.delayed(Duration.zero);
      expect(service.sessions.single.status, TransferSessionStatus.rejected);
      expect(service.activeSessions, isEmpty);
      expect(service.tasks.runningCount, 0);
      expect(task.status, TaskStatus.failed);
      expect(task.message, localizationsFor(settings.language).lanRejected);
      expect(task.error.toString(), contains(task.message));
    });
  });

  test('batch compression stays off unless explicitly enabled', () async {
    await _withService((service, settings, engine) async {
      await service.initialize();
      final plan = await service.prepare(
        const GameEntry(appId: 42, name: 'Fixture'),
      );
      const peer = LanPeer(
        id: 'first',
        alias: 'First',
        address: '127.0.0.1',
        port: lanTransferPort,
        fingerprint: 'FIRST',
        trusted: true,
      );
      engine.batchResult = {
        'batchId': 'batch-one',
        'bundleId': 'bundle',
        'sessions': [_batchSessionJson('send:first', batchSize: 1)],
      };
      await service.sendBatch([peer], plan, {}, compressionEnabled: true);
      expect(engine.requests.last.$2['compressionEnabled'], isTrue);
    });
  });

  test('missing game attachments use the native string contract', () async {
    await _withService((service, settings, engine) async {
      await service.prepare(const GameEntry(appId: 42, name: 'Fixture'));
      final request = engine.requests.lastWhere(
        (value) => value.$1 == 'plan.prepare',
      );
      expect(request.$2['luaPath'], '');
      expect(request.$2['coverUrl'], '');
    });
  });

  test('service maps native engine events and commands', () async {
    final root = await Directory.systemTemp.createTemp('fl-lan-service-');
    final steam = Directory(p.join(root.path, 'steam'));
    final lua = Directory(p.join(steam.path, 'config', 'lua'));
    await Directory(p.join(steam.path, 'steamapps')).create(recursive: true);
    await lua.create(recursive: true);
    final paths = AppPaths(root.path);
    await paths.initialize();
    final settings = SettingsStore(paths);
    await settings.set('steamPath', steam.path);
    final tasks = TaskCenter();
    final engine = _FakeEngine();
    engine.restoredSessions = [_sessionJson('send:initial')];
    final library = LibraryService(paths: paths, settings: settings);
    final service = LanTransferService(
      paths: paths,
      settings: settings,
      library: library,
      tasks: tasks,
      engine: engine,
    );
    try {
      await service.initialize();
      expect(engine.requests.map((value) => value.$1), contains('configure'));
      expect(
        engine.requests.map((value) => value.$1),
        contains('session.list'),
      );
      expect(service.sessions.single.id, 'send:initial');

      final summary = await service.prepare(
        const GameEntry(
          appId: 42,
          name: 'Fixture',
          luaPath: 'disabled/42.lua',
          luaEnabled: false,
        ),
      );
      expect(summary.luaAvailable, isTrue);
      expect(summary.luaEnabled, isFalse);
      final prepare = engine.requests.lastWhere(
        (value) => value.$1 == 'plan.prepare',
      );
      expect(prepare.$2['luaEnabled'], isFalse);
      expect(prepare.$2.containsKey('allowPatchedFiles'), isFalse);
      expect(
        engine.requests.any((request) => request.$1 == 'plan.inspect'),
        isFalse,
      );

      engine.emit('peers.changed', {
        'value': [
          {
            'id': 'peer',
            'alias': 'Peer',
            'address': '127.0.0.1',
            'port': 47821,
            'fingerprint': 'PEER',
            'trusted': false,
            'lastSeen': DateTime.now().millisecondsSinceEpoch,
          },
        ],
      });
      await Future<void>.delayed(Duration.zero);
      expect(service.peers.single.alias, 'Peer');

      final offerJson = {
        'sessionId': 'receive:bundle',
        'bundleId': 'bundle',
        'appId': 42,
        'gameName': 'Fixture',
        'installDir': 'Fixture',
        'totalBytes': 100,
        'selectedBytes': 100,
        'fileCount': 2,
        'chunkCount': 3,
        'luaEnabled': true,
        'manifestAvailable': true,
        'warnings': <String>[],
        'trusted': false,
        'receivedAt': DateTime.now().millisecondsSinceEpoch,
        'peer': {
          'id': 'peer',
          'alias': 'Peer',
          'address': '127.0.0.1',
          'port': 47821,
          'fingerprint': 'PEER',
          'trusted': false,
          'lastSeen': DateTime.now().millisecondsSinceEpoch,
        },
      };
      engine.emit('offer.received', offerJson);
      await Future<void>.delayed(Duration.zero);
      expect(service.offers.single.gameName, 'Fixture');

      engine.emit('session.updated', {
        'id': 'send:bundle',
        'bundleId': 'bundle',
        'appId': 42,
        'gameName': 'Fixture',
        'direction': 'send',
        'peerId': 'peer',
        'peerAlias': 'Peer',
        'peerAddress': '127.0.0.1',
        'peerFingerprint': 'PEER',
        'status': 'transferring',
        'totalBytes': 100,
        'transferredBytes': 50,
        'networkBytes': 30,
        'diskBytes': 30,
        'diskSpeed': 6,
        'installedBytes': 20,
        'installedFiles': 1,
        'totalFiles': 2,
        'speed': 10,
        'peakSpeed': 12,
        'message': '',
        'canPause': true,
        'totalChunks': 3,
        'completedChunks': 1,
        'cachedChunks': 0,
        'createdAt': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      });
      await Future<void>.delayed(Duration.zero);
      expect(
        service.sessions
            .firstWhere((session) => session.id == 'send:bundle')
            .status,
        TransferSessionStatus.transferring,
      );
      expect(tasks.tasks.first.actionId, 'send:bundle');
      final transfer = service.sessions.firstWhere(
        (session) => session.id == 'send:bundle',
      );
      expect(transfer.networkBytes, 30);
      expect(transfer.diskBytes, 30);
      expect(transfer.diskSpeed, 6);
      expect(transfer.installProgress, .2);
      expect(transfer.diskSpeedSamples, [6]);

      engine.emit('session.updated', {
        ..._sessionJson('receive:bundle'),
        'direction': 'receive',
        'status': 'transferring',
      });
      await Future<void>.delayed(Duration.zero);
      expect(service.offers, isEmpty);

      engine.emit('offer.received', offerJson);
      await Future<void>.delayed(Duration.zero);
      expect(service.offers, hasLength(1));
      engine.emit('session.updated', {
        ..._sessionJson('receive:bundle'),
        'direction': 'receive',
        'status': 'cancelled',
      });
      await Future<void>.delayed(Duration.zero);
      expect(service.offers, isEmpty);

      engine.restoredSessions = [_sessionJson('send:restored')];
      engine.emit('engine.exit', {'message': 'fixture exit'});
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(engine.startCount, 2);
      expect(
        service.sessions.any((session) => session.id == 'send:restored'),
        isTrue,
      );
    } finally {
      service.dispose();
      tasks.dispose();
      library.dispose();
      settings.dispose();
      await root.delete(recursive: true);
    }
  });
}

Future<void> _withService(
  Future<void> Function(
    LanTransferService service,
    SettingsStore settings,
    _FakeEngine engine,
  )
  action,
) async {
  final root = await Directory.systemTemp.createTemp('fl-lan-startup-');
  final steam = Directory(p.join(root.path, 'steam'));
  await Directory(p.join(steam.path, 'steamapps')).create(recursive: true);
  final paths = AppPaths(root.path);
  await paths.initialize();
  final settings = SettingsStore(paths);
  await settings.set('steamPath', steam.path);
  final tasks = TaskCenter();
  final engine = _FakeEngine();
  final library = LibraryService(paths: paths, settings: settings);
  final service = LanTransferService(
    paths: paths,
    settings: settings,
    library: library,
    tasks: tasks,
    engine: engine,
  );
  try {
    await action(service, settings, engine);
  } finally {
    service.dispose();
    tasks.dispose();
    library.dispose();
    settings.dispose();
    await root.delete(recursive: true);
  }
}

class _FakeEngine implements LanTransferEngineTransport {
  final StreamController<LanTransferEngineEvent> _events =
      StreamController<LanTransferEngineEvent>.broadcast();
  final List<(String, Map<String, dynamic>)> requests = [];
  List<Map<String, dynamic>> restoredSessions = [];
  Map<String, dynamic> batchResult = {};
  final Map<String, Map<String, dynamic>> resumedSessions = {};
  final Map<String, Map<String, dynamic>> cancelledSessions = {};
  final Map<String, Completer<dynamic>> pendingResponses = {};
  final Map<String, Completer<void>> requestStarts = {};
  int _snapshotRevision = 0;
  int startCount = 0;
  bool running = true;

  @override
  Stream<LanTransferEngineEvent> get events => _events.stream;

  @override
  bool get isRunning => running;

  @override
  Future<void> start(String dataDir) async {
    startCount++;
    _snapshotRevision = 0;
  }

  @override
  Future<dynamic> request(
    String method,
    Map<String, dynamic> params, {
    Duration timeout = const Duration(seconds: 45),
  }) async {
    if (!running) throw StateError('LAN transfer engine is not running');
    requests.add((method, params));
    requestStarts.remove(method)?.complete();
    final pending = pendingResponses[method];
    if (pending != null) return pending.future;
    final result = switch (method) {
      'configure' => {'fingerprint': 'SELF', 'receiving': false},
      'peer.probe' => {
        'id': 'PEER',
        'fingerprint': 'PEER',
        'alias': 'Peer',
        'address': params['address'],
        'port': params['port'],
      },
      'session.list' => {'sessions': restoredSessions},
      'send.batch.start' ||
      'batch.pause' ||
      'batch.resume' ||
      'batch.cancel' => batchResult,
      'session.resume' =>
        resumedSessions[params['sessionId']] ?? const <String, dynamic>{},
      'session.cancel' =>
        cancelledSessions[params['sessionId']] ?? const <String, dynamic>{},
      'plan.prepare' => {
        'id': 'plan',
        'appId': 42,
        'gameName': 'Fixture',
        'installDir': 'Fixture',
        'selectedBytes': 100,
        'officialBytes': 100,
        'manifestBytes': 0,
        'optionalBytes': 0,
        'officialFiles': 2,
        'manifestFiles': 0,
        'chunkCount': 3,
        'luaAvailable': true,
        'luaEnabled': false,
        'manifestAvailable': true,
        'warnings': <String>[],
        'optionalFiles': <Map<String, dynamic>>[],
      },
      'cache.stats' => {'bytes': 0, 'files': 0},
      _ => {'ok': true},
    };
    if (result['sessions'] case final List<Object?> sessions) {
      return {
        ...result,
        'sessions': [
          for (final session in sessions)
            _snapshot(Map<String, dynamic>.from(session as Map)),
        ],
      };
    }
    if (method.startsWith('session.') && result['id'] != null) {
      return _snapshot(result);
    }
    return result;
  }

  Map<String, dynamic> _snapshot(Map<String, dynamic> value) {
    final revision =
        (value['revision'] as num?)?.toInt() ?? ++_snapshotRevision;
    if (revision > _snapshotRevision) _snapshotRevision = revision;
    return {...value, 'revision': revision};
  }

  void emit(String name, Map<String, dynamic> data) {
    _events.add(
      LanTransferEngineEvent(
        name,
        name == 'session.updated' ? _snapshot(data) : data,
      ),
    );
  }

  @override
  Future<void> close() => _events.close();
}

Map<String, dynamic> _sessionJson(String id) => {
  'id': id,
  'bundleId': id.split(':').last,
  'appId': 42,
  'gameName': 'Fixture',
  'direction': 'send',
  'peerId': 'peer',
  'peerAlias': 'Peer',
  'peerAddress': '127.0.0.1',
  'peerFingerprint': 'PEER',
  'status': 'failed',
  'totalBytes': 100,
  'transferredBytes': 50,
  'speed': 0,
  'peakSpeed': 12,
  'message': '',
  'canPause': true,
  'totalChunks': 3,
  'completedChunks': 1,
  'cachedChunks': 0,
  'createdAt': DateTime.now().millisecondsSinceEpoch ~/ 1000,
};

Map<String, dynamic> _batchSessionJson(
  String id, {
  String status = 'queued',
  String batchId = 'batch-one',
  int batchSize = 2,
}) => {
  ..._sessionJson(id),
  'batchId': batchId,
  'batchSize': batchSize,
  'status': status,
  'peerId': id,
  'peerAlias': id,
};
