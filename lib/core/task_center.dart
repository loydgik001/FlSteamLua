import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'resource_coordinator.dart';
import 'task_activity.dart';

export 'task_activity.dart';

enum TaskStatus { running, succeeded, failed, cancelled }

class TaskCancelled implements Exception {
  const TaskCancelled();
  @override
  String toString() => 'Task cancelled';
}

class TaskExclusiveException implements Exception {
  const TaskExclusiveException();
}

class TaskProgress {
  TaskProgress(
    this.id,
    this.title, {
    this.appId,
    this.actionId,
    this.logModule,
    this.details,
    this.activity,
  });
  final String id;
  final String title;
  final int? appId;
  final String? actionId;
  final String? logModule;
  final Object? details;
  final TaskActivity? activity;
  final DateTime startedAt = DateTime.now();
  TaskStatus status = TaskStatus.running;
  double? progress;
  String message = '';
  String? resultSummary;
  String? outputPath;
  Object? error;
  bool cancellationRequested = false;
  final List<String> logs = [];
  late final _warningLogIndexes = <int>{};
  bool isWarningLog(int index) => _warningLogIndexes.contains(index);
  Future<void> Function(TaskContext)? _retryAction;
  bool _exclusive = false;

  bool get canRetry =>
      _retryAction != null &&
      (status == TaskStatus.failed || status == TaskStatus.cancelled);
}

class TaskContext {
  TaskContext(this.task, this._notify);
  final TaskProgress task;
  final VoidCallback _notify;

  bool get isCancelled => task.cancellationRequested;
  void checkCancelled() {
    if (isCancelled) throw const TaskCancelled();
  }

  void report(String message, [double? progress]) {
    task.message = message;
    task.progress = progress;
    if (progress == null) _appendLog(message);
    _notify();
  }

  void reportProgress(String message, [double? progress]) {
    task.message = message;
    task.progress = progress;
    _notify();
  }

  void log(String message, {bool warning = false}) {
    _appendLog(message, warning: warning);
    _notify();
  }

  void setOutputPath(String path) {
    if (path.trim().isEmpty) return;
    task.outputPath = path;
    _notify();
  }

  void setResultSummary(String summary) {
    task.resultSummary = summary;
    _notify();
  }

  void _appendLog(String message, {bool warning = false}) {
    final value = message.trim();
    if (value.isEmpty || task.logs.lastOrNull == value) return;
    if (warning) task._warningLogIndexes.add(task.logs.length);
    task.logs.add(value);
  }
}

class TaskCenter extends ChangeNotifier {
  @override
  void notifyListeners() =>
      ResourceCoordinator.shared.publish(super.notifyListeners);

  final List<TaskProgress> _tasks = [];
  final _activities = <TaskProgress>{};
  // Insertion order keeps the expanded slots stable as new tasks arrive.
  Iterable<TaskProgress> get activities => _activities;
  int _sequence = 0;
  Completer<void>? _idle;
  TaskProgress? _exclusiveTask;
  List<TaskProgress> get tasks => List.unmodifiable(_tasks);
  TaskContext? contextForAction(String actionId) {
    final task = _tasks.where((task) => task.actionId == actionId).firstOrNull;
    return task == null ? null : TaskContext(task, notifyListeners);
  }

  int get runningCount =>
      _tasks.where((t) => t.status == TaskStatus.running).length;

  Future<T> run<T>(
    String title,
    Future<T> Function(TaskContext) action, {
    int? appId,
    String? logModule,
    Object? details,
    TaskActivity? activity,
    bool retryable = false,
    bool exclusive = false,
  }) async {
    _ensureCanStart(exclusive);
    final task = TaskProgress(
      '${DateTime.now().microsecondsSinceEpoch}-${_sequence++}',
      title,
      appId: appId,
      logModule: logModule,
      details: details,
      activity: activity,
    ).._exclusive = exclusive;
    if (retryable) {
      task._retryAction = (context) async {
        await action(context);
      };
    }
    _tasks.insert(0, task);
    return _execute(task, action);
  }

  Future<void> retry(String id) async {
    final task = _tasks.firstWhere((task) => task.id == id);
    _ensureCanStart(task._exclusive);
    if (!task.canRetry) return;
    await _execute(task, task._retryAction!);
  }

  void _ensureCanStart(bool exclusive) {
    if (_exclusiveTask != null || exclusive && runningCount > 0) {
      throw const TaskExclusiveException();
    }
  }

  Future<T> _execute<T>(
    TaskProgress task,
    Future<T> Function(TaskContext) action,
  ) async {
    if (task._exclusive) _exclusiveTask = task;
    if (task.activity != null) _activities.add(task);
    task
      ..status = TaskStatus.running
      ..cancellationRequested = false
      ..error = null
      ..resultSummary = null;
    if (_idle == null || _idle!.isCompleted) {
      _idle = Completer<void>();
    }
    notifyListeners();
    try {
      final result = await action(TaskContext(task, notifyListeners));
      task.status = TaskStatus.succeeded;
      task.progress = 1;
      task._retryAction = null;
      return result;
    } on TaskCancelled {
      task.status = TaskStatus.cancelled;
      rethrow;
    } catch (error) {
      task.status = TaskStatus.failed;
      task.error = error;
      rethrow;
    } finally {
      _activities.remove(task);
      if (task._exclusive) _exclusiveTask = null;
      notifyListeners();
      if (runningCount == 0) _idle?.complete();
    }
  }

  TaskContext begin(
    String title, {
    int? appId,
    String? actionId,
    String? logModule,
    TaskActivity? activity,
  }) {
    _ensureCanStart(false);
    final task = TaskProgress(
      '${DateTime.now().microsecondsSinceEpoch}-${_sequence++}',
      title,
      appId: appId,
      actionId: actionId,
      logModule: logModule,
      activity: activity,
    );
    _tasks.insert(0, task);
    if (activity != null) _activities.add(task);
    if (_idle == null || _idle!.isCompleted) {
      _idle = Completer<void>();
    }
    notifyListeners();
    return TaskContext(task, notifyListeners);
  }

  void complete(TaskContext context, {String? message}) {
    if (context.task.status != TaskStatus.running) return;
    _activities.remove(context.task);
    context.task
      ..status = TaskStatus.succeeded
      ..progress = 1;
    if (message != null) context.task.message = message;
    notifyListeners();
    if (runningCount == 0) _idle?.complete();
  }

  void fail(TaskContext context, Object error) {
    if (context.task.status != TaskStatus.running) return;
    _activities.remove(context.task);
    context.task
      ..status = TaskStatus.failed
      ..error = error;
    notifyListeners();
    if (runningCount == 0) _idle?.complete();
  }

  void cancelManual(TaskContext context) {
    if (context.task.status != TaskStatus.running) return;
    _activities.remove(context.task);
    context.task.status = TaskStatus.cancelled;
    notifyListeners();
    if (runningCount == 0) _idle?.complete();
  }

  void cancel(String id) {
    final task = _tasks.firstWhere((task) => task.id == id);
    if (task.status == TaskStatus.running) {
      task.cancellationRequested = true;
      notifyListeners();
    }
  }

  void clearCompleted() {
    _tasks.removeWhere((task) => task.status != TaskStatus.running);
    notifyListeners();
  }

  void removeCompleted(TaskProgress task) {
    if (task.status == TaskStatus.running) return;
    _tasks.remove(task);
    notifyListeners();
  }

  void relocateOutputPaths(String source, String destination) {
    for (final task in _tasks) {
      final output = task.outputPath;
      if (output != null &&
          (p.equals(source, output) || p.isWithin(source, output))) {
        task.outputPath = p.join(destination, p.relative(output, from: source));
      }
    }
    notifyListeners();
  }

  void requestCancellation() {
    for (final task in _tasks.where(
      (task) => task.status == TaskStatus.running,
    )) {
      task.cancellationRequested = true;
    }
    notifyListeners();
  }

  Future<void> cancelAndWait() async {
    requestCancellation();
    await _idle?.future;
  }
}
