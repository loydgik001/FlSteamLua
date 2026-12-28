part of 'multiplayer_service.dart';

extension _MultiplayerTasks on MultiplayerService {
  String _diagnostic(String code) => '[$code] ${errorMessage(code, _text)}';

  void _reportIssue(String title, String code) {
    try {
      final task = tasks.begin('${_text.mpTitle} · $title');
      tasks.fail(task, _diagnostic(code));
    } on TaskExclusiveException {
      error = 'exclusive';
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
      if (option != null) option.get(_text.localeName),
    ].join(' · ');
  }

  TaskContext _beginRoomTask(String action) =>
      tasks.begin('$action · ${plugin!.name.get(_text.localeName)}');

  void _logRoomEvent(
    JsonObject event,
    int? previousCount,
    TaskContext? opening,
  ) {
    final message = switch (event['event']) {
      'members' ||
      'peers' when peerCount != previousCount => _text.mpPeers(peerCount!),
      'primary' ||
      'sharing' => _text.mpPortChanges(primaryPorts.length + shared.length),
      'bindings' => '${_text.mpLocal} ${bindings.length}',
      'notice' => _diagnostic(error!),
      'configured' =>
        event['error'] == null
            ? _text.mpSaved
            : _diagnostic(event['error'] as String),
      'offers' when error == 'bind' => _diagnostic('bind'),
      'invited' when event['sent'] == false => _text.mpSendFailed,
      _ => null,
    };
    if (message == null) return;
    if (opening != null) {
      opening.log(message);
    } else {
      applicationLog?.record(
        event['event'] == 'notice' ? LogLevel.warning : LogLevel.info,
        'multiplayer:${plugin!.id}',
        message,
      );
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
        final message = _diagnostic(reason);
        task.log(message);
        throw MultiplayerFailure(reason, message);
      } finally {
        tasks.removeListener(cancel);
      }
    });
  }
}
