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

  Future<T> _runTask<T>(
    String action,
    _EngineCall operation,
    Future<T> Function(_EngineCall, TaskContext) run, {
    MultiplayerPlugin? method,
    bool room = false,
  }) {
    final selected = method ?? plugin!;
    final title = '$action · ${selected.name.get(_text.localeName)}';
    return tasks.run(title, (task) async {
      void cancel() {
        if (task.isCancelled && !operation.cancelled) {
          operation.cancel(graceful: room);
          _publish();
        }
      }

      tasks.addListener(cancel);
      try {
        task.checkCancelled();
        final mode = selected.networkMode;
        final option = room && mode != null
            ? mode.choices[config[mode.key]]
            : null;
        task.log(
          [
            selected.id,
            ?selected.version,
            operation.arguments.first,
            if (option != null) option.get(_text.localeName),
          ].join(' · '),
        );
        final result = await run(operation, task);
        if (operation.cancelled && !(room && started != null)) {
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
    }, appId: room ? game?.appId : null);
  }
}
