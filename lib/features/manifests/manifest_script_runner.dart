import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter_qjs_next/flutter_qjs.dart';

import '../../core/script_database.dart';
import '../../core/task_center.dart';
import 'manifest_crypto_host.dart';
import 'manifest_models.dart';

export '../../core/script_database.dart' show ScriptDatabaseContext;

typedef ManifestRequestHandler = Future<Map<String, Object?>> Function(
  Map<String, dynamic> request,
);

typedef ManifestHostHandler = Future<Object?> Function(
  String operation,
  Map<String, dynamic> arguments,
);

abstract interface class ManifestScriptRunner {
  Future<Object?> invoke({
    required String script,
    required String function,
    required Map<String, Object?> params,
    required ManifestRequestHandler request,
    required void Function(String) log,
    Map<String, Object?> environment = const {},
    ManifestHostHandler? host,
    TaskContext? task,
    ScriptDatabaseContext? database,
  });
}

class QuickJsManifestRunner implements ManifestScriptRunner {
  const QuickJsManifestRunner({
    this.timeout = const Duration(minutes: 5),
    this.executionTimeout = const Duration(seconds: 5),
  });

  final Duration timeout;
  final Duration executionTimeout;

  @override
  Future<Object?> invoke({
    required String script,
    required String function,
    required Map<String, Object?> params,
    required ManifestRequestHandler request,
    required void Function(String) log,
    Map<String, Object?> environment = const {},
    ManifestHostHandler? host,
    TaskContext? task,
    ScriptDatabaseContext? database,
  }) async {
    final events = ReceivePort();
    final completed = Completer<Object?>();
    final exited = Completer<void>();
    Isolate? worker;
    SendPort? control;
    StreamSubscription<dynamic>? subscription;
    Timer? cancellation;
    var committed = false;
    try {
      task?.checkCancelled();
      worker = await Isolate.spawn(
        _runManifestScript,
        <String, Object?>{
          'events': events.sendPort,
          'script': script,
          'function': function,
          'params': params,
          'environment': environment,
          'database': database,
          'executionTimeout': executionTimeout.inMilliseconds,
        },
        onExit: events.sendPort,
        onError: events.sendPort,
        errorsAreFatal: true,
      );
      subscription = events.listen((dynamic event) async {
        if (event == null) {
          if (!exited.isCompleted) exited.complete();
          if (!completed.isCompleted) {
            completed.completeError(
              const ManifestSourceException(
                'script_error',
                'Manifest worker stopped without a result',
              ),
            );
          }
          return;
        }
        if (event is List) {
          if (!completed.isCompleted) {
            completed.completeError(
              ManifestSourceException('script_error', '${event.first}'),
            );
          }
          return;
        }
        if (event is! Map) return;
        switch (event['type']) {
          case 'ready':
            control = event['control'] as SendPort;
            if (task?.isCancelled == true) control!.send('cancel');
          case 'log':
            log('${event['message']}');
          case 'http':
            final reply = event['reply'] as SendPort;
            try {
              reply.send(
                await request(
                  Map<String, dynamic>.from(event['payload'] as Map),
                ),
              );
            } catch (error) {
              reply.send({'__error': '$error'});
            }
          case 'host':
            final reply = event['reply'] as SendPort;
            try {
              final payload = event['payload'];
              if (payload is! Map ||
                  payload['operation'] is! String ||
                  payload['arguments'] is! Map) {
                throw const FormatException('Invalid script host request');
              }
              if (host == null) {
                throw StateError(
                  'This source does not provide the requested host capability',
                );
              }
              reply.send(
                await host(
                  payload['operation'] as String,
                  Map<String, dynamic>.from(payload['arguments'] as Map),
                ),
              );
            } catch (error) {
              reply.send({'__error': '$error'});
            }
          case 'result':
            if (!completed.isCompleted) {
              committed = event['committed'] == true;
              completed.complete(event['value']);
            }
          case 'format_error':
            if (!completed.isCompleted) {
              completed.completeError(FormatException('${event['message']}'));
            }
          case 'cancelled':
            if (!completed.isCompleted) {
              completed.completeError(const TaskCancelled());
            }
          case 'error':
            if (!completed.isCompleted) {
              completed.completeError(
                ManifestSourceException('script_error', '${event['message']}'),
              );
            }
        }
      });
      cancellation = Timer.periodic(const Duration(milliseconds: 80), (_) {
        if (task?.isCancelled == true) control?.send('cancel');
      });
      final result = await completed.future.timeout(timeout);
      if (!committed) task?.checkCancelled();
      return result;
    } on TimeoutException {
      control?.send('cancel');
      throw const ManifestSourceException(
        'script_error',
        'Manifest script exceeded its execution deadline',
      );
    } finally {
      cancellation?.cancel();
      control?.send('cancel');
      try {
        if (worker != null && !exited.isCompleted) {
          try {
            await exited.future.timeout(
              executionTimeout + const Duration(seconds: 5),
            );
          } on TimeoutException {
            worker.kill(priority: Isolate.immediate);
            await exited.future.timeout(
              const Duration(seconds: 2),
              onTimeout: () {},
            );
          }
        }
      } finally {
        await subscription?.cancel();
        events.close();
      }
    }
  }
}

Future<void> _runManifestScript(Map<String, Object?> message) async {
  final events = message['events'] as SendPort;
  final control = ReceivePort();
  final cancelled = Completer<void>();
  final replies = <ReceivePort>{};
  final subscription = control.listen((dynamic value) {
    if (value == 'cancel' && !cancelled.isCompleted) cancelled.complete();
  });
  events.send({'type': 'ready', 'control': control.sendPort});
  JavascriptRuntime? runtime;
  ScriptDatabaseSession? database;
  Timer? pump;
  void checkCancelled() {
    if (cancelled.isCompleted) throw const TaskCancelled();
  }

  Future<Object?> bridge(String type, dynamic arguments) async {
    checkCancelled();
    final reply = ReceivePort();
    replies.add(reply);
    events.send({'type': type, 'payload': arguments, 'reply': reply.sendPort});
    try {
      return await Future.any<Object?>([
        reply.first,
        cancelled.future.then<Object?>((_) => throw const TaskCancelled()),
      ]);
    } finally {
      replies.remove(reply);
      reply.close();
    }
  }

  try {
    final context = message['database'] as ScriptDatabaseContext?;
    database = context?.open();
    final engine = getJavascriptRuntime(
      stackSize: 512 * 1024,
      timeout: message['executionTimeout'] as int,
      memoryLimit: 256 * 1024 * 1024,
      webApis: const JsWebApis(
        modules: {JsWebModule.core, JsWebModule.encoding, JsWebModule.url},
      ),
    );
    (engine as QuickJsRuntime2).autoExecutePendingJobs = false;
    runtime = engine;
    engine.onMessage('manifestLog', (dynamic args) {
      if (!cancelled.isCompleted) {
        events.send({'type': 'log', 'message': '$args'});
      }
      return null;
    });
    engine.onMessage('manifestHttp', (dynamic args) => bridge('http', args));
    engine.onMessage('manifestHost', (dynamic args) => bridge('host', args));
    engine.onMessage('manifestCrypto', (dynamic args) async {
      checkCancelled();
      try {
        if (args is! Map || args['operation'] is! String) {
          throw const FormatException('Invalid script crypto operation');
        }
        return await Future.any<Object?>([
          ManifestCryptoHost().invoke(
            args['operation'] as String,
            args['argument'],
          ),
          cancelled.future.then<Object?>((_) => throw const TaskCancelled()),
        ]);
      } catch (_) {
        return {'__error': 'Cryptographic operation failed'};
      }
    });
    engine.onMessage('manifestDatabase', (dynamic args) {
      try {
        checkCancelled();
        if (database == null) {
          return jsonEncode({
            'ok': false,
            'error': 'This source does not provide database storage',
            'errorKind': 'not_configured',
          });
        }
        if (args is! Map ||
            args['operation'] is! String ||
            args['arguments'] is! Map) {
          throw const FormatException('Invalid script database operation');
        }
        return jsonEncode({
          'ok': true,
          'value': database.invoke(
            args['operation'] as String,
            Map<String, dynamic>.from(args['arguments'] as Map),
          ),
        });
      } catch (error) {
        return jsonEncode({
          'ok': false,
          'error': '$error',
          'errorKind': error is FormatException
              ? 'invalid_response'
              : error is TaskCancelled
              ? 'cancelled'
              : 'storage_error',
        });
      }
    });
    final loaded = engine.evaluate(message['script'] as String);
    if (loaded.isError) throw StateError(loaded.stringResult);
    final function = message['function'] as String;
    if (!const {
      'test',
      'download',
      'update',
      'query',
      'authorization',
      'authorize',
      'convert',
    }.contains(function)) {
      throw ArgumentError('Unknown manifest entry point');
    }
    final parameters = jsonEncode(message['params']);
    final environment = jsonEncode(message['environment']);
    final pending = await engine.evaluateAsync('''
      (async () => {
        const environment = JSON.parse(${jsonEncode(environment)});
        function databaseRequest(operation, arguments) {
          const response = JSON.parse(sendMessage('manifestDatabase', JSON.stringify({operation, arguments})));
          if (!response.ok) {
            const error = new Error(response.error);
            error.errorKind = response.errorKind;
            throw error;
          }
          return response.value;
        }
        function materializeDatabase(value) {
          Object.defineProperty(ctx, 'database', {value, writable: true, enumerable: true, configurable: true});
          return value;
        }
        const ctx = {
          params: JSON.parse(${jsonEncode(parameters)}),
          locale: environment.locale || 'en',
          now: environment.now == null ? Date.now() : environment.now,
          session: environment.session || {},
          input: environment.input || {},
          get database() {
            return materializeDatabase(Object.prototype.hasOwnProperty.call(environment, 'database')
              ? environment.database || {} : ${context == null ? '{}' : "databaseRequest('snapshot', {})"});
          },
          set database(value) { materializeDatabase(value); },
          storage: {
            get: async (collection, key) => databaseRequest('get', {collection, key: String(key)}),
            getMany: async (collection, keys) => databaseRequest('getMany', {collection, keys: keys.map(String)}),
            all: async collection => databaseRequest('all', {collection}),
            count: async collection => databaseRequest('count', {collection}),
            replace: async (collection, records) => {
              const keys = Object.keys(records);
              databaseRequest('replaceBegin', {collection});
              for (let offset = 0; offset < keys.length; offset += 2000) {
                const batch = Object.create(null);
                for (let index = offset; index < Math.min(offset + 2000, keys.length); index++) {
                  batch[keys[index]] = records[keys[index]];
                }
                databaseRequest('replaceBatch', {collection, records: batch});
              }
              return databaseRequest('replaceEnd', {collection});
            }
          },
          log: message => sendMessage('manifestLog', JSON.stringify(String(message))),
          crypto: Object.fromEntries([
            'randomHex', 'sha256', 'hmacSha256', 'verifyEd25519',
            'encryptChaCha20Poly1305', 'decryptChaCha20Poly1305',
            'decryptAesCbc', 'decryptAesGcm'
          ].map(operation => [operation, async argument => {
            const result = await sendMessage('manifestCrypto', JSON.stringify({operation, argument}));
            if (result && result.__error) throw new Error(result.__error);
            return result;
          }])),
          http: {
            get: (url, options = {}) => request('GET', url, options),
            post: (url, options = {}) => request('POST', url, options)
          },
          steam: {
            getAppInfo: async (appId, options = {}) => {
              const result = await sendMessage('manifestHost', JSON.stringify({
                operation: 'steam.appInfo', arguments: {...options, appId}
              }));
              if (result && result.__error) throw new Error(result.__error);
              return result;
            }
          }
        };
        async function request(method, url, options) {
          const response = await sendMessage('manifestHttp', JSON.stringify({method, url, options}));
          if (response && response.__error) throw new Error(response.__error);
          return response;
        }
        if (typeof $function !== 'function') throw new Error('Missing async function $function(ctx)');
        return JSON.stringify(await $function(ctx));
      })();
    ''');
    if (pending.isError) throw StateError(pending.stringResult);
    pump = Timer.periodic(const Duration(milliseconds: 4), (_) {
      if (!cancelled.isCompleted) engine.executePendingJobs(maxJobs: 64);
    });
    final raw = await Future.any<Object?>([
      pending.rawResult is Future
          ? pending.rawResult as Future
          : Future<Object?>.value(pending.rawResult),
      cancelled.future.then<Object?>((_) => throw const TaskCancelled()),
    ]);
    final output = raw == null ? null : jsonDecode(raw as String);
    await Future<void>.delayed(Duration.zero);
    checkCancelled();
    final value = database == null ? output : database.finish(output);
    events.send({
      'type': 'result',
      'value': value,
      'committed':
          context?.writable == true &&
          !(output is Map && output['error'] is String),
    });
  } on TaskCancelled {
    events.send({'type': 'cancelled'});
  } on FormatException catch (error) {
    events.send({'type': 'format_error', 'message': error.message});
  } catch (error) {
    events.send({'type': 'error', 'message': '$error'});
  } finally {
    if (!cancelled.isCompleted) cancelled.complete();
    pump?.cancel();
    for (final reply in replies.toList()) {
      reply.close();
    }
    try {
      database?.close();
    } finally {
      try {
        runtime?.dispose();
      } finally {
        await subscription.cancel();
        control.close();
      }
    }
  }
}
