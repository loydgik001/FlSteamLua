import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/game_entry.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/kv1.dart';
import '../library/library_service.dart';
import 'lan_transfer_engine_client.dart';
import 'lan_transfer_models.dart';

class LanTransferService extends ChangeNotifier {
  LanTransferService({
    required this.paths,
    required this.settings,
    required this.library,
    required this.tasks,
    LanTransferEngineTransport? engine,
    LanTransferEngineTransport Function()? engineFactory,
  }) : _engineFactory = engineFactory ?? LanTransferEngineClient.new,
       _engine = engine ?? (engineFactory ?? LanTransferEngineClient.new)();

  final AppPaths paths;
  final SettingsStore settings;
  final LibraryService library;
  final TaskCenter tasks;

  LanTransferEngineTransport _engine;
  final LanTransferEngineTransport Function() _engineFactory;
  StreamSubscription<LanTransferEngineEvent>? _engineEvents;
  final List<LanPeer> _peers = [];
  final List<TransferSession> _sessions = [];
  final List<LanTransferOffer> _offers = [];
  final Map<String, TaskContext> _sessionTasks = {};
  final Map<String, int> _acceptedSessionRevisions = {};
  static const _batchTaskPrefix = 'batch:';
  Future<void>? _initFuture;
  bool _initialized = false;
  bool _discovering = false;
  bool _receiveEnabled = false;
  bool _disposed = false;
  bool _shuttingDown = false;
  bool _storagePaused = false;
  String? _networkError;
  String _fingerprint = '';
  String? _configuredLuaRoot;
  LanTransferSettings? _configuredTransferSettings;

  bool get initialized => _initialized;
  bool get receiveEnabled => _receiveEnabled;
  bool get isDiscovering => _discovering;
  String? get networkError => _networkError;
  String get fingerprint => _fingerprint;
  LanTransferSettings get transferSettings => LanTransferSettings(
    displayName: settings.get<String>(
      'lanTransferDisplayName',
      Platform.environment['USERNAME'] ?? 'FlSteamLua',
    ),
    port: settings.lanTransferPort,
    discoveryPort: settings.lanTransferDiscoveryPort,
    multicastAddress: settings.lanTransferMulticastAddress,
    parallelStreams: settings.lanTransferParallelStreams,
    autoAcceptTrusted: settings.lanTransferAutoAcceptTrusted,
    reportEnabled: settings.lanTransferReportEnabled,
  );

  bool canApplyTransferSettings(LanTransferSettings value) =>
      activeSessions.isEmpty ||
      value.hasSameNetwork(_configuredTransferSettings ?? transferSettings);
  List<LanPeer> get peers => List.unmodifiable(_peers);
  List<TransferSession> get sessions {
    final values = [..._sessions]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(values);
  }

  List<LanTransferOffer> get offers => List.unmodifiable(_offers);

  bool get hasClearableHistory => _sessions.any(canClearHistory);

  bool canClearHistory(TransferSession session) =>
      session.isTerminal &&
      (!session.belongsToSendBatch || batch(session.batchId!)!.isFinished);

  Future<void> clearHistory({Iterable<String>? sessionIds}) async {
    final ids = sessionIds?.toList(growable: false);
    if (ids != null && ids.isEmpty) return;
    await initialize();
    final result = _map(
      await _engine.request('history.clear', {'sessionIds': ?ids}),
    );
    final revision = (result['revision'] as num).toInt();
    final removedIds = (result['removedIds'] as List)
        .cast<String>()
        .where((id) => (_acceptedSessionRevisions[id] ?? -1) <= revision)
        .toSet();
    // Keep the clear response as an ordering floor for delayed native events.
    for (final id in removedIds) {
      _acceptedSessionRevisions[id] = revision;
    }
    _sessions.removeWhere((session) => removedIds.contains(session.id));
    _offers.removeWhere((offer) => removedIds.contains(offer.sessionId));
    _emit();
  }

  List<TransferSession> batchSessions(String batchId) => List.unmodifiable(
    _sessions.where(
      (session) => session.belongsToSendBatch && session.batchId == batchId,
    ),
  );

  List<SessionBatch> get sendBatches {
    final groups = <String, List<TransferSession>>{};
    for (final session in sessions.where(
      (session) => session.belongsToSendBatch,
    )) {
      groups.putIfAbsent(session.batchId!, () => []).add(session);
    }
    return [
      for (final entry in groups.entries)
        SessionBatch(id: entry.key, sessions: entry.value),
    ];
  }

  SessionBatch? batch(String batchId) {
    final children = batchSessions(batchId);
    return children.isEmpty
        ? null
        : SessionBatch(id: batchId, sessions: children);
  }

  TransferSession? sessionForTask(String actionId) {
    final batchId = _batchIdForTask(actionId);
    return batchId == null
        ? _sessions.where((session) => session.id == actionId).firstOrNull
        : batchSessions(batchId).firstOrNull;
  }

  static String? _batchIdForTask(String actionId) =>
      actionId.startsWith(_batchTaskPrefix)
      ? actionId.substring(_batchTaskPrefix.length)
      : null;

  Future<void> cancelTask(String actionId) async {
    try {
      final batchId = _batchIdForTask(actionId);
      if (batchId == null) {
        await cancel(actionId);
        return;
      }
      final result = await cancelBatch(batchId);
      if (result.errors.isNotEmpty) {
        final names = {
          for (final session in batchSessions(batchId))
            session.id: session.peer.alias,
        };
        final texts = localizationsFor(settings.language);
        throw StateError(
          result.errors
              .map(
                (error) => texts.lanBatchActionError(
                  names[error.sessionId] ?? error.sessionId,
                  error.error,
                ),
              )
              .join('\n'),
        );
      }
    } catch (_) {
      final context = _sessionTasks[actionId];
      if (context != null) {
        context.task.cancellationRequested = false;
        context.reportProgress(context.task.message, context.task.progress);
      }
      rethrow;
    }
  }

  List<TransferSession> get activeSessions => List.unmodifiable(
    _sessions.where(
      (session) => switch (session.status) {
        TransferSessionStatus.queued ||
        TransferSessionStatus.preparing ||
        TransferSessionStatus.waitingForApproval ||
        TransferSessionStatus.transferring ||
        TransferSessionStatus.paused ||
        TransferSessionStatus.verifying ||
        TransferSessionStatus.waitingForSteamExit ||
        TransferSessionStatus.committing => true,
        _ => false,
      },
    ),
  );

  Future<void> initializeIfReceiving() async {
    if (settings.lanTransferEnabled) await initialize();
  }

  Future<void> initialize() {
    if (_initialized) return Future.value();
    return _initFuture ??= _initialize().whenComplete(() {
      _initFuture = null;
    });
  }

  Future<void> _initialize() async {
    await paths.initialize();
    _engineEvents ??= _engine.events.listen(_engineEvent);
    _acceptedSessionRevisions.clear();
    await _engine.start(paths.file(p.join('data', 'lan_transfer_engine')));
    await _configure();
    await _syncSessions();
    if (settings.lanTransferEnabled) {
      await _startDiscovery();
    }
    _initialized = true;
    _emit();
  }

  Future<void> ensureStarted() async {
    await initialize();
    if (!_discovering) await _startDiscovery();
  }

  Future<void> _startDiscovery() async {
    await _engine.request('discovery.start', const {});
    _discovering = true;
    _emit();
  }

  Future<void> setDisplayName(String value) async {
    if (!_initialized) await initialize();
    await settings.set('lanTransferDisplayName', value.trim());
    await _configure();
  }

  Future<void> saveTransferSettings(LanTransferSettings value) async {
    if (!_initialized) await initialize();
    final previous = _configuredTransferSettings ?? transferSettings;
    await _configure(value);
    try {
      await settings.setValues({
        'lanTransferDisplayName': value.displayName,
        'lanTransferPort': value.port,
        'lanTransferDiscoveryPort': value.discoveryPort,
        'lanTransferMulticastAddress': value.multicastAddress,
        'lanTransferParallelStreams': value.parallelStreams,
        'lanTransferAutoAcceptTrusted': value.autoAcceptTrusted,
        'lanTransferReportEnabled': value.reportEnabled,
      });
    } catch (_) {
      await _configure(previous);
      rethrow;
    }
    _emit();
  }

  Future<void> setReceiveEnabled(bool enabled, {bool persist = true}) async {
    if (!_initialized) await initialize();
    if (persist) await settings.set('lanTransferEnabled', enabled);
    _receiveEnabled = enabled;
    await _configure();
    if (enabled) {
      await ensureStarted();
    } else {
      _discovering = false;
    }
    _emit();
  }

  Future<LanTransferPlanSummary> prepare(
    GameEntry game, {
    TaskContext? task,
  }) async {
    if (!_initialized) await initialize();
    task?.report(localizationsFor(settings.language).lanPreparing);
    final result = await _engine.request('plan.prepare', {
      'appId': game.appId,
      'name': game.name,
      'installPath': game.installPath ?? '',
      'libraryPath': game.libraryPath ?? '',
      'luaPath': game.luaPath ?? '',
      'luaEnabled': game.luaEnabled,
      'coverUrl': game.coverUrl ?? '',
      'sizeOnDisk': game.sizeOnDisk,
    }, timeout: const Duration(minutes: 5));
    return LanTransferPlanSummary.fromJson(_map(result));
  }

  Future<void> discardPlan(String planId) async {
    if (_disposed || _shuttingDown) return;
    await _engine.request('plan.discard', {'planId': planId});
  }

  Future<TransferSession> send(
    LanPeer peer,
    LanTransferPlanSummary plan,
    Set<String> selectedOptionalIds, {
    bool compressionEnabled = false,
  }) async {
    if (!_initialized) await initialize();
    final result = await _engine.request('send.start', {
      'planId': plan.planId,
      'peerId': peer.fingerprint,
      'selectedOptionalIds': selectedOptionalIds.toList(),
      if (compressionEnabled) 'compressionEnabled': true,
    });
    final session = transferSessionFromEngine(_map(result));
    _upsertSession(session);
    return _sessions.firstWhere((value) => value.id == session.id);
  }

  Future<void> pause(String sessionId) async {
    final result = await _engine.request('session.pause', {
      'sessionId': sessionId,
    });
    _upsertSession(transferSessionFromEngine(_map(result)));
  }

  Future<SessionBatch> sendBatch(
    List<LanPeer> peers,
    LanTransferPlanSummary plan,
    Set<String> selectedOptionalIds, {
    bool compressionEnabled = false,
  }) async {
    if (!_initialized) await initialize();
    final result = BatchActionResult.fromEngineJson(
      _map(
        await _engine.request('send.batch.start', {
          'planId': plan.planId,
          'peerIds': peers.map((peer) => peer.fingerprint).toSet().toList(),
          'selectedOptionalIds': selectedOptionalIds.toList(),
          if (compressionEnabled) 'compressionEnabled': true,
        }),
      ),
    );
    _upsertSessions(result.sessions);
    return SessionBatch(
      id: result.batchId,
      sessions: batchSessions(result.batchId),
    );
  }

  Future<BatchActionResult> pauseBatch(String batchId) =>
      _controlBatch('batch.pause', batchId);

  Future<BatchActionResult> resumeBatch(String batchId) =>
      _controlBatch('batch.resume', batchId);

  Future<BatchActionResult> cancelBatch(String batchId) =>
      _controlBatch('batch.cancel', batchId);

  Future<BatchActionResult> _controlBatch(String method, String batchId) async {
    final result = BatchActionResult.fromEngineJson(
      _map(await _engine.request(method, {'batchId': batchId})),
    );
    _upsertSessions(result.sessions);
    return BatchActionResult(
      batchId: result.batchId,
      sessions: [
        for (final session in result.sessions)
          _sessions.firstWhere((value) => value.id == session.id),
      ],
      errors: result.errors,
    );
  }

  Future<BatchActionResult> retryFailedBatch(String batchId) async {
    final failed = batchSessions(batchId)
        .where((session) => session.canRetry)
        .toList(growable: false);
    final errors = <BatchSessionError>[];
    for (final session in failed) {
      try {
        await resume(session.id);
      } catch (error) {
        errors.add(BatchSessionError(sessionId: session.id, error: '$error'));
      }
    }
    return BatchActionResult(
      batchId: batchId,
      sessions: batchSessions(batchId),
      errors: errors,
    );
  }

  Future<void> resume(String sessionId) async {
    final result = await _engine.request('session.resume', {
      'sessionId': sessionId,
    });
    _upsertSession(transferSessionFromEngine(_map(result)));
  }

  Future<void> cancel(String sessionId) async {
    if (_engine.isRunning) {
      try {
        final result = await _engine.request('session.cancel', {
          'sessionId': sessionId,
        });
        _upsertSession(transferSessionFromEngine(_map(result)));
        return;
      } catch (_) {
        if (_engine.isRunning) rethrow;
      }
    }
    final session = _sessions
        .where((value) => value.id == sessionId)
        .firstOrNull;
    if (session != null) {
      session
        ..status = TransferSessionStatus.cancelled
        ..speed = 0
        ..diskSpeed = 0
        ..error = null
        ..message = '';
      _syncTask(session);
    }
    _offers.removeWhere((offer) => offer.sessionId == sessionId);
    _emit();
  }

  Future<LanPeer> addManualPeer(String address, {int? port}) async {
    if (!_initialized) await initialize();
    final result = await _engine.request('peer.probe', {
      'address': address,
      'port': port ?? settings.lanTransferPort,
    });
    final peer = LanTransferPeerJson.fromEngineJson(_map(result));
    _upsertPeer(peer);
    return peer;
  }

  Future<void> acceptOffer(
    LanTransferOffer offer, {
    required String targetLibraryRoot,
    required bool remember,
  }) async {
    await _engine.request('offer.accept', {
      'sessionId': offer.sessionId,
      'targetLibrary': targetLibraryRoot,
      'luaRoot': _configuredLuaRoot ?? settings.steamPath,
      'remember': remember,
    });
    _offers.removeWhere((item) => item.sessionId == offer.sessionId);
    _emit();
  }

  Future<void> rejectOffer(LanTransferOffer offer, {String reason = ''}) async {
    await _engine.request('offer.reject', {
      'sessionId': offer.sessionId,
      'reason': reason,
    });
    _offers.removeWhere((item) => item.sessionId == offer.sessionId);
    _emit();
  }

  Future<void> forgetPeer(String fingerprint) async {
    await _engine.request('trust.set', {
      'remove': true,
      'fingerprint': fingerprint,
    });
    _peers.removeWhere((peer) => peer.fingerprint == fingerprint);
    _emit();
  }

  Future<({int bytes, int files})> chunkCacheStats() async {
    if (_storagePaused) {
      throw StateError(
        localizationsFor(settings.language).storageChangeBlockedByTasks,
      );
    }
    await initialize();
    final result = _map(await _engine.request('cache.stats', const {}));
    return (
      bytes: (result['bytes'] as num?)?.toInt() ?? 0,
      files: (result['files'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> clearChunkCache() async {
    await initialize();
    await _engine.request('cache.clear', const {});
    _emit();
  }

  Future<List<String>> libraryTargets() async {
    final steamRoot = settings.steamPath.trim();
    if (steamRoot.isEmpty) return const [];
    final roots = <String>[p.normalize(p.absolute(steamRoot))];
    final file = File(p.join(steamRoot, 'steamapps', 'libraryfolders.vdf'));
    if (await file.exists()) {
      try {
        final parsed = Kv1.parse(await file.readAsString());
        final listing = _mapValue(parsed, 'libraryfolders') ?? parsed;
        for (final entry in listing.entries) {
          if (int.tryParse(entry.key) == null) continue;
          final value = entry.value;
          final path = value is Map
              ? _stringValue(value, 'path')
              : value.toString();
          if (path.isNotEmpty) roots.add(p.normalize(p.absolute(path)));
        }
      } on FormatException {
        // Keep the primary Steam library available.
      }
    }
    final seen = <String>{};
    return roots
        .where(
          (root) =>
              seen.add(root.toLowerCase()) &&
              Directory(p.join(root, 'steamapps')).existsSync(),
        )
        .toList(growable: false);
  }

  Future<void> shutdown() async {
    _shuttingDown = true;
    try {
      await _engine.close();
    } finally {
      _endActiveSessions(TransferSessionStatus.cancelled);
      _offers.clear();
      _discovering = false;
      _initialized = false;
      _emit();
    }
  }

  Future<void> refreshDirectories() async {
    if (_initialized) await _configure();
  }

  Future<void> pauseForStorageMove() async {
    _storagePaused = true;
    await _engineEvents?.cancel();
    _engineEvents = null;
    await shutdown();
    _engine = _engineFactory();
  }

  Future<void> resumeAfterStorageMove() async {
    _shuttingDown = false;
    await initialize();
  }

  void holdStorageEvents() => _storagePaused = true;

  void releaseStorageEvents() => _storagePaused = false;

  Future<void> _configure([LanTransferSettings? proposed]) async {
    final value = proposed ?? transferSettings;
    final directories = await library.contentDirectories();
    _configuredLuaRoot = directories.lua;
    final roots = await libraryTargets();
    if (!canApplyTransferSettings(value)) {
      throw StateError(
        localizationsFor(settings.language).lanNetworkSettingsBusy,
      );
    }
    final result = _map(
      await _engine.request('configure', {
        'dataDir': paths.file(p.join('data', 'lan_transfer_engine')),
        'steamPath': settings.steamPath,
        'luaRoot': directories.lua,
        'keyCacheRoot': paths.file(p.join('cache', 'key-subscriptions')),
        'displayName': value.displayName,
        'port': value.port,
        'discoveryPort': value.discoveryPort,
        'multicastAddress': value.multicastAddress,
        'parallelStreams': value.parallelStreams,
        'receiveEnabled': settings.lanTransferEnabled,
        'autoAcceptTrusted': value.autoAcceptTrusted,
        'reportEnabled': value.reportEnabled,
        'libraryRoots': roots,
      }, timeout: const Duration(seconds: 30)),
    );
    _receiveEnabled = settings.lanTransferEnabled;
    _configuredTransferSettings = value;
    _fingerprint = '${result['fingerprint'] ?? ''}';
    _networkError = null;
    _emit();
  }

  void _engineEvent(LanTransferEngineEvent event) {
    if (_disposed || _storagePaused) return;
    switch (event.name) {
      case 'peers.changed':
        final values = event.data['value'];
        final list = values is List<Object?> ? values : const <Object?>[];
        _peers
          ..clear()
          ..addAll(
            list.whereType<Map<Object?, Object?>>().map(
              (json) => LanTransferPeerJson.fromEngineJson(
                json.cast<String, dynamic>(),
              ),
            ),
          );
      case 'offer.received':
        final offer = LanTransferOffer.fromJson(event.data);
        _offers.removeWhere((item) => item.sessionId == offer.sessionId);
        _offers.insert(0, offer);
      case 'session.updated':
        _upsertSession(transferSessionFromEngine(event.data));
      case 'task.log':
        _recordTransferLog(event.data);
      case 'engine.error':
        _networkError = '${event.data['message'] ?? event.data}';
        _failActiveTasks(_networkError!);
      case 'engine.exit':
        _acceptedSessionRevisions.clear();
        _networkError = '${event.data['message'] ?? 'LAN engine exited'}';
        _initialized = false;
        _discovering = false;
        _offers.clear();
        _endActiveSessions(
          _shuttingDown
              ? TransferSessionStatus.cancelled
              : TransferSessionStatus.failed,
          error: _shuttingDown ? null : _networkError,
        );
        if (!_disposed && !_shuttingDown) {
          unawaited(_restartEngine());
        }
      case 'ready' || 'plan.ready':
        break;
    }
    _emit();
  }

  ({TransferSession session, TaskContext context})? _transferTask(String id) {
    final session = _sessions.where((session) => session.id == id).firstOrNull;
    if (session == null) return null;
    final actionId = session.belongsToSendBatch
        ? '$_batchTaskPrefix${session.batchId}'
        : session.id;
    final context = _sessionTasks[actionId] ?? tasks.contextForAction(actionId);
    return context == null ? null : (session: session, context: context);
  }

  void _recordTransferLog(Map<String, dynamic> data) {
    if (data['sessionId'] case final String id) {
      if (data['message'] case final String message) {
        final value = message.trim();
        if (value.isEmpty) return;
        final task = _transferTask(id);
        if (task != null) {
          task.context.log('${task.session.peer.alias}: $value');
        }
      }
    }
  }

  bool _upsertSession(TransferSession session, {bool syncTask = true}) {
    // Native RPC snapshots and events may arrive in either order. A revision
    // belongs to one engine process; restarts clear this accepted-revision map.
    final accepted = _acceptedSessionRevisions[session.id];
    if (accepted != null && session.revision <= accepted) return false;
    _acceptedSessionRevisions[session.id] = session.revision;
    if (session.status != TransferSessionStatus.waitingForApproval) {
      _offers.removeWhere((item) => item.sessionId == session.id);
    }
    final index = _sessions.indexWhere((item) => item.id == session.id);
    if (index >= 0) {
      final previous = _sessions[index];
      session.speedSamples.addAll(previous.speedSamples);
      session.diskSpeedSamples.addAll(previous.diskSpeedSamples);
      session.sampleRevision = previous.sampleRevision;
    }
    if (session.status == TransferSessionStatus.transferring) {
      session.speedSamples.add(session.speed);
      session.diskSpeedSamples.add(session.diskSpeed);
      session.sampleRevision++;
      if (session.speedSamples.length > lanTransferHistoryCapacity) {
        session.speedSamples.removeRange(
          0,
          session.speedSamples.length - lanTransferHistoryCapacity,
        );
      }
      if (session.diskSpeedSamples.length > lanTransferHistoryCapacity) {
        session.diskSpeedSamples.removeRange(
          0,
          session.diskSpeedSamples.length - lanTransferHistoryCapacity,
        );
      }
    }
    if (index < 0) {
      _sessions.add(session);
    } else {
      _sessions[index] = session;
    }
    if (syncTask) _syncTask(session);
    _emit();
    return true;
  }

  void _upsertSessions(List<TransferSession> values) {
    final accepted = <TransferSession>[];
    for (final session in values) {
      if (_upsertSession(session, syncTask: false)) accepted.add(session);
    }
    final syncedBatches = <String>{};
    for (final session in accepted) {
      if (session.belongsToSendBatch && !syncedBatches.add(session.batchId!)) {
        continue;
      }
      _syncTask(session);
    }
  }

  void _syncTask(TransferSession session) {
    if (_storagePaused) return;
    if (session.belongsToSendBatch) {
      _syncBatchTask(batch(session.batchId!)!);
      return;
    }
    final active = switch (session.status) {
      TransferSessionStatus.completed ||
      TransferSessionStatus.failed ||
      TransferSessionStatus.rejected ||
      TransferSessionStatus.cancelled => false,
      _ => true,
    };
    var context = _sessionTasks[session.id];
    if (context == null && active) {
      context = tasks.begin(
        localizationsFor(settings.language).lanTransferTask(session.gameName),
        appId: session.appId,
        actionId: session.id,
        activity: ProgressTaskActivity.transfer,
      );
      _sessionTasks[session.id] = context;
    }
    if (context == null) return;
    context.task
      ..progress = session.progress
      ..message =
          session.status == TransferSessionStatus.preparing &&
              session.calculationFile.isNotEmpty
          ? localizationsFor(settings.language)
                .lanCalculatingFileDifferences(session.calculationFile)
          : session.message.isNotEmpty
          ? session.message
          : switch (session.status) {
              TransferSessionStatus.waitingForSteamExit => localizationsFor(
                settings.language,
              ).lanWaitingSteam,
              TransferSessionStatus.completed
                  when session.direction == TransferDirection.send =>
                localizationsFor(settings.language).lanSendCompleted,
              TransferSessionStatus.rejected => localizationsFor(
                settings.language,
              ).lanRejected,
              _ => '${session.completedChunks}/${session.totalChunks}',
            };
    if (session.status == TransferSessionStatus.rejected) {
      tasks.fail(context, StateError(context.task.message));
      _sessionTasks.remove(session.id);
    } else if (session.error?.toString().isNotEmpty == true) {
      tasks.fail(context, StateError(session.error.toString()));
      _sessionTasks.remove(session.id);
    } else if (session.status == TransferSessionStatus.cancelled) {
      tasks.cancelManual(context);
      _sessionTasks.remove(session.id);
    } else if (!active) {
      tasks.complete(context);
      _sessionTasks.remove(session.id);
    } else {
      context.reportProgress(context.task.message, context.task.progress);
    }
  }

  void _syncBatchTask(SessionBatch batch) {
    final key = '$_batchTaskPrefix${batch.id}';
    final texts = localizationsFor(settings.language);
    var context = _sessionTasks[key];
    if (context == null && !batch.isFinished) {
      context = tasks.begin(
        texts.lanTransferTask(batch.gameName),
        appId: batch.appId,
        actionId: key,
        activity: ProgressTaskActivity.transfer,
      );
      _sessionTasks[key] = context;
    }
    if (context == null) return;
    final summary = texts.lanBatchSummary(
      batch.completedCount,
      batch.activeCount,
      batch.failedCount,
      batch.rejectedCount,
      batch.cancelledCount,
    );
    context.task
      ..progress = batch.progress
      ..message = batch.deviceCount == 1
          ? switch (batch.sessions.single.status) {
              TransferSessionStatus.queued => texts.lanQueued,
              TransferSessionStatus.completed => texts.lanSendCompleted,
              TransferSessionStatus.paused => texts.lanPaused,
              TransferSessionStatus.rejected => texts.lanRejected,
              _ => summary,
            }
          : summary;
    if (!batch.isFinished) {
      context.reportProgress(context.task.message, context.task.progress);
    } else {
      if (batch.failedCount > 0 || batch.rejectedCount > 0) {
        tasks.fail(context, StateError(summary));
      } else if (batch.cancelledCount > 0) {
        tasks.cancelManual(context);
      } else {
        tasks.complete(context);
      }
      _sessionTasks.remove(key);
    }
  }

  void _failActiveTasks(String message) {
    for (final context in _sessionTasks.values) {
      tasks.fail(context, StateError(message));
    }
    _sessionTasks.clear();
  }

  void _endActiveSessions(TransferSessionStatus status, {Object? error}) {
    for (final session in activeSessions) {
      session
        ..status = status
        ..speed = 0
        ..diskSpeed = 0
        ..error = error
        ..message = '';
      _syncTask(session);
    }
  }

  Future<void> _restartEngine() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    if (_disposed || _shuttingDown) return;
    try {
      await initialize();
      _networkError = null;
    } catch (error) {
      _networkError = '$error';
    }
    _emit();
  }

  Future<void> _syncSessions() async {
    final result = _map(await _engine.request('session.list', const {}));
    final values = result['sessions'];
    if (values is! List) return;
    _upsertSessions([
      for (final value in values.whereType<Map<Object?, Object?>>())
        transferSessionFromEngine(value.cast<String, dynamic>()),
    ]);
  }

  void _upsertPeer(LanPeer peer) {
    final index = _peers.indexWhere(
      (item) => item.fingerprint == peer.fingerprint,
    );
    if (index < 0) {
      _peers.add(peer);
    } else {
      _peers[index] = peer;
    }
    _emit();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_engineEvents?.cancel());
    unawaited(_engine.close());
    super.dispose();
  }

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : {};

  static Map<String, dynamic>? _mapValue(
    Map<dynamic, dynamic> source,
    String key,
  ) {
    for (final entry in source.entries) {
      if (entry.key.toString().toLowerCase() == key.toLowerCase() &&
          entry.value is Map) {
        return (entry.value as Map).cast<String, dynamic>();
      }
    }
    return null;
  }

  static String _stringValue(Map<dynamic, dynamic> source, String key) {
    for (final entry in source.entries) {
      if (entry.key.toString().toLowerCase() == key.toLowerCase()) {
        return entry.value?.toString() ?? '';
      }
    }
    return '';
  }
}
