part of 'multiplayer_service.dart';

extension _MultiplayerTasks on MultiplayerService {
  String _diagnostic(String code) => '[$code] ${errorMessage(code, _text)}';

  String get _logModule =>
      plugin == null ? 'multiplayer' : 'multiplayer:${plugin!.id}';

  void _reportIssue(String title, String code) {
    try {
      final task = tasks.begin(
        '${_text.mpTitle} · $title',
        logModule: _logModule,
      );
      tasks.fail(task, _diagnostic(code));
    } on TaskExclusiveException {
      applicationLog?.record(LogLevel.error, _logModule, _diagnostic(code));
    }
  }

  String _operationInfo(MultiplayerPlugin method, String action) {
    final mode = visibleMode;
    final option = action == 'start' && mode != null
        ? mode.choices[config[mode.key]]
        : null;
    return [
      method.id,
      ?method.version,
      action,
      if (action == 'start') host ? _text.mpHost : _text.mpJoin,
      if (option != null) option.get(_text.localeName),
    ].join(' · ');
  }

  TaskContext _beginRoomTask(String action) => tasks.begin(
    '$action · ${plugin!.name.get(_text.localeName)}',
    logModule: _logModule,
  );

  void _logRoomEvent(
    JsonObject event,
    int? previousCount,
    TaskContext? opening,
  ) {
    final entry = switch (event['event']) {
      'members' || 'peers' when peerCount != previousCount => (
        _text.mpPeers(peerCount!),
        LogLevel.info,
      ),
      'primary' || 'sharing' => (
        _text.mpPortChanges(primaryPorts.length + shared.length),
        LogLevel.info,
      ),
      'bindings' => ('${_text.mpLocal} ${bindings.length}', LogLevel.info),
      'notice' => (_diagnostic(error!), LogLevel.warning),
      'configured' when event['error'] != null => (
        _diagnostic(event['error'] as String),
        LogLevel.warning,
      ),
      'configured' => (_text.mpSaved, LogLevel.info),
      'offers' when error == 'bind' => (_diagnostic('bind'), LogLevel.warning),
      'invited' when event['sent'] == false => (
        _text.mpSendFailed,
        LogLevel.warning,
      ),
      _ => null,
    };
    if (entry == null) return;
    final (message, level) = entry;
    if (opening != null) {
      opening.log(message, warning: level == LogLevel.warning);
    } else {
      applicationLog?.record(level, _logModule, message);
    }
  }

  Future<T> _runTask<T>(
    String action,
    _EngineCall operation,
    Future<T> Function(_EngineCall, TaskContext) run, {
    MultiplayerPlugin? method,
  }) {
    final selected = method ?? plugin!;
    final title = '$action · ${selected.name.get(_text.localeName)}';
    return tasks.run(title, (task) async {
      void cancel() {
        if (task.isCancelled && !operation.cancelled) {
          operation.cancel();
          _publish();
        }
      }

      tasks.addListener(cancel);
      try {
        task.checkCancelled();
        operation.captureDiagnostics(
          selected,
          (message) => task.log(message, warning: true),
        );
        task.log(_operationInfo(selected, operation.arguments.first));
        final result = await run(operation, task);
        if (operation.cancelled) {
          throw const TaskCancelled();
        }
        task.checkCancelled();
        return result;
      } catch (e) {
        if (e is TaskCancelled || task.isCancelled || operation.cancelled) {
          task.report(_text.operationCancelled);
          throw const TaskCancelled();
        }
        // Engine requests and raw exceptions may contain credentials or invite codes.
        final reason = _reason(e);
        throw MultiplayerFailure(reason, _diagnostic(reason));
      } finally {
        tasks.removeListener(cancel);
      }
    }, logModule: 'multiplayer:${selected.id}');
  }
}
