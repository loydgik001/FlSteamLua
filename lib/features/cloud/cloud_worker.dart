import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/task_center.dart';
import 'remote/native_provider_store.dart';
import 'remote/remote_store.dart';

class CloudPluginCapabilities {
  const CloudPluginCapabilities({this.steam760 = false});

  final bool steam760;
}

typedef CloudCapabilityProbe = Future<CloudPluginCapabilities> Function(
  String library,
);

typedef Cloud760OperationRunner = Future<Map<String, dynamic>> Function({
  required String steamPath,
  required Map<String, dynamic> request,
  TaskContext? context,
});

/// Owns isolated plugin commands and the application's 760 helper processes.
class CloudWorker {
  CloudWorker({String? executable, String? helper, this.configurationDirectory})
    : executable =
          executable ??
          p.join(
            p.dirname(Platform.resolvedExecutable),
            'cloud_sync_worker.exe',
          ),
      helper =
          helper ??
          p.join(p.dirname(Platform.resolvedExecutable), 'cloud760_tool.exe');

  final String executable;
  final String helper;
  final String? configurationDirectory;
  final Set<Process> _processes = {};
  final Set<Process> _sessionOperations = {};
  final Set<Completer<void>> _runs = {};
  int _sessionGeneration = 0;
  bool _closed = false;
  Future<void>? _closing;

  Future<String> _run(
    List<String> Function(String output) arguments, {
    Map<String, dynamic>? request,
    TaskContext? context,
    bool requiresPluginSession = false,
    bool providerResult = false,
    Duration timeout = const Duration(seconds: 130),
  }) async {
    if (_closed) throw const TaskCancelled();
    final sessionGeneration = _sessionGeneration;
    context?.checkCancelled();
    final completed = Completer<void>();
    _runs.add(completed);
    Directory? directory;
    Process? process;
    Timer? timer;
    Future<void>? stdout;
    Future<String>? stderr;
    try {
      directory = await Directory.systemTemp.createTemp('fl-cloud-worker-');
      final output = File(p.join(directory.path, 'result.json'));
      final input = File(p.join(directory.path, 'request.json'));
      if (request != null) await input.writeAsString(jsonEncode(request));
      if (_closed ||
          (requiresPluginSession && sessionGeneration != _sessionGeneration)) {
        throw const TaskCancelled();
      }
      context?.checkCancelled();
      final args = arguments(output.path)
          .map((v) => v == '<request>' ? input.path : v)
          .toList();
      process = await Process.start(
        executable,
        args,
        environment: configurationDirectory == null
            ? null
            : {'CLOUDREDIRECT_CONFIG_DIR': configurationDirectory!},
      );
      _processes.add(process);
      if (requiresPluginSession) _sessionOperations.add(process);
      final child = process;
      stdout = child.stdout.drain<void>();
      stderr = utf8.decodeStream(child.stderr);
      if (_closed ||
          context?.isCancelled == true ||
          (requiresPluginSession && sessionGeneration != _sessionGeneration)) {
        child.kill();
      }
      timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (_closed || context?.isCancelled == true) child.kill();
      });
      final exit = await child.exitCode.timeout(
        timeout,
        onTimeout: () async {
          child.kill();
          await child.exitCode;
          throw TimeoutException('CloudRedirect worker deadline');
        },
      );
      await stdout;
      final diagnostics = await stderr;
      context?.checkCancelled();
      if (_closed ||
          (requiresPluginSession && sessionGeneration != _sessionGeneration)) {
        throw const TaskCancelled();
      }
      if (exit != 0 && !providerResult) {
        throw ProcessException(executable, args, diagnostics.trim(), exit);
      }
      if (!await output.exists() || await output.length() > 64 * 1024 * 1024) {
        throw const FormatException('Invalid CloudRedirect worker result file');
      }
      final result = await output.readAsString();
      if (result.trim().isEmpty) {
        throw ProcessException(
          executable,
          args,
          [
            'CloudRedirect worker returned an empty result',
            if (diagnostics.trim().isNotEmpty) diagnostics.trim(),
          ].join('\n'),
          exit,
        );
      }
      if (exit != 0 && _object(result)['success'] != false) {
        throw ProcessException(executable, args, diagnostics.trim(), exit);
      }
      return result;
    } finally {
      timer?.cancel();
      if (process != null) {
        _processes.remove(process);
        _sessionOperations.remove(process);
        process.kill();
        await process.exitCode;
      }
      // Drain both channels even when cancellation or timeout bypasses normal
      // result parsing; no stream future may outlive the owned process.
      try {
        await stdout;
        await stderr;
      } finally {
        try {
          if (directory != null) await directory.delete(recursive: true);
        } finally {
          _runs.remove(completed);
          completed.complete();
        }
      }
    }
  }

  Future<CloudPluginCapabilities> probe(String library) async {
    try {
      final provider = await providerInfo(library, 'steam760');
      return CloudPluginCapabilities(
        steam760:
            provider.provider == 'steam760' &&
            provider.fileLayout &&
            provider.requiresSteamSession,
      );
    } on ProcessException catch (error) {
      // Published plugins without the provider API print usage and no JSON.
      if (const LineSplitter()
          .convert(error.message)
          .any((line) => line.trim() == 'Unknown command: provider-info')) {
        return const CloudPluginCapabilities();
      }
      rethrow;
    } on RemoteStoreException catch (error) {
      if (error.message == 'Unknown provider: steam760') {
        return const CloudPluginCapabilities();
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> steam760({
    required String steamPath,
    required Map<String, dynamic> request,
    TaskContext? context,
  }) async => _object(
    await _run(
      (output) => ['--steam760', steamPath, helper, '<request>', output],
      request: request,
      context: context,
    ),
  );

  Future<String> cli(
    String library,
    List<String> arguments, {
    TaskContext? context,
    bool requiresSteamSession = false,
  }) => _run(
    (output) => ['--cli', library, output, ...arguments],
    context: context,
    requiresPluginSession: requiresSteamSession,
  );

  Future<CloudProviderCapabilities> providerInfo(
    String library,
    String provider,
  ) async => CloudProviderCapabilities.fromJson(
    _object(
      await _run(
        (output) => ['--cli', library, output, 'provider-info', provider],
        providerResult: true,
      ),
    ),
  );

  Future<Map<String, dynamic>> providerQuota({
    required String library,
    required String provider,
    required String initPath,
    required bool requiresSteamSession,
    TaskContext? context,
  }) async => _object(
    await _run(
      (output) => [
        '--cli',
        library,
        output,
        'provider-quota',
        provider,
        initPath,
      ],
      context: context,
      requiresPluginSession: requiresSteamSession,
    ),
  );

  Future<Map<String, dynamic>> providerFiles({
    required String library,
    required String provider,
    required String initPath,
    required Map<String, dynamic> request,
    required bool requiresSteamSession,
    TaskContext? context,
  }) async => _object(
    await _run(
      (output) => [
        '--cli',
        library,
        output,
        'provider-files',
        provider,
        initPath,
        '<request>',
      ],
      request: request,
      context: context,
      requiresPluginSession: requiresSteamSession,
      providerResult: true,
    ),
  );

  Future<Map<String, dynamic>> sync({
    required String library,
    required String provider,
    required String accountId,
    required int appId,
    required String cloudRoot,
    TaskContext? context,
  }) async {
    final value = _object(
      await _run(
        (output) => [
          '--cli',
          library,
          output,
          'sync-remote-app',
          provider,
          accountId,
          '$appId',
          cloudRoot,
        ],
        context: context,
        timeout: const Duration(minutes: 5),
      ),
    );
    if (value['success'] != true ||
        value['drained'] != true ||
        value['local_cn'] is! int ||
        value['local_file_count'] is! int ||
        value['had_newer'] is! bool) {
      throw const FormatException(
        'CloudRedirect did not confirm synchronization',
      );
    }
    return value;
  }

  void cancelPluginSession() {
    ++_sessionGeneration;
    for (final child in _sessionOperations) {
      child.kill();
    }
  }

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    _closed = true;
    final children = _processes.toList();
    for (final child in children) {
      child.kill();
    }
    await Future.wait(_runs.map((run) => run.future));
  }

  static Map<String, dynamic> _object(String text) {
    final value = jsonDecode(text);
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid CloudRedirect result');
    }
    return value;
  }
}
