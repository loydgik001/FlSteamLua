import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_authorization.dart';
import 'package:fl_steam_lua/features/manifests/encrypted_secret_store.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:fl_steam_lua/features/manifests/manifest_source_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

class _MemorySecrets implements SecretValueStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _LoopbackHttpOverrides extends HttpOverrides {}

class _AuthorizationRunner implements ManifestScriptRunner {
  final calls =
      <({String source, String function, Map<String, Object?> environment})>[];
  Completer<void>? authorizeGate;
  final authorizeStarted = Completer<void>();
  DateTime expiresAt = DateTime.now().toUtc().add(const Duration(days: 1));
  Map<String, dynamic>? downloadResult;
  Map<String, Object?>? browser;
  Object? authorizeError;
  Map<String, dynamic>? authorizeResult;
  final authorizeReturned = Completer<void>();
  TaskContext? authorizationTask;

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
    final source = RegExp(r'@id (\w+)').firstMatch(script)!.group(1)!;
    calls.add((
      source: source,
      function: function,
      environment: Map<String, Object?>.from(
        jsonDecode(jsonEncode(environment)) as Map,
      ),
    ));
    final session = Map<String, dynamic>.from(environment['session'] as Map);
    final input = Map<String, dynamic>.from(environment['input'] as Map);
    if (function == 'authorization') {
      final status = <String, dynamic>{
        'authorized': session['ticket'] != null,
        'expiresAt': session['expiresAt'],
      };
      if (input['refresh'] != true) return status;
      await request({
        'method': 'GET',
        'url': 'https://fixture.test/$source/qr',
      });
      return {
        ...status,
        'link': 'https://fixture.test/$source/code',
        'publishedAt': '2026-11-28T00:00:00Z',
        'description': 'Fixture source verification',
        if (browser != null) 'browser': browser,
      };
    }
    if (function == 'authorize') {
      authorizationTask = task;
      await request({
        'method': 'POST',
        'url': 'https://fixture.test/$source/authorize',
        'options': {
          'body': {'code': input['code']},
        },
      });
      if (!authorizeStarted.isCompleted) authorizeStarted.complete();
      await authorizeGate?.future;
      final callback = input['callback'];
      if (callback is Map) log('Callback token: ${callback['token']}');
      if (!authorizeReturned.isCompleted) authorizeReturned.complete();
      if (authorizeError != null) throw authorizeError!;
      return authorizeResult ??
          <String, dynamic>{
            'authorized': true,
            'expiresAt': expiresAt.toIso8601String(),
            'session': <String, dynamic>{
              'ticket': '$source-private-ticket',
              'deviceSecret': '$source-private-device-secret',
              'expiresAt': expiresAt.toIso8601String(),
            },
          };
    }
    if (function == 'download') {
      log('ticket=${session['ticket']}');
      return downloadResult ??
          <String, dynamic>{
            'filename': '${params['appid']}.lua',
            'encoding': 'text',
            'content': 'addappid(${params['appid']})',
          };
    }
    throw StateError('Unexpected fixture function');
  }
}

Future<String> _fixtureAsset(String path) async {
  final id = p.basenameWithoutExtension(path);
  return '''
// @id $id
// @type query
// @name Fixture $id
// @param region type=text default=global
async function download(ctx) { return {}; }
${id == 'luatools' || id == 'ryuu' ? '''
async function authorization(ctx) { return {}; }
async function authorize(ctx) { return {}; }
''' : ''}
''';
}

void main() {
  late Directory temp;
  late AppPaths paths;
  late _MemorySecrets secrets;
  late _AuthorizationRunner runner;
  late ManifestSourceService service;
  late http.Client client;
  late List<http.Request> requests;

  ManifestSourceService create({SecretValueStore? secretStore}) =>
      ManifestSourceService(
        paths: paths,
        secrets: secretStore ?? secrets,
        runner: runner,
        client: client,
        assetLoader: _fixtureAsset,
      );

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('manifest-authorization-');
    paths = AppPaths(temp.path);
    await paths.initialize();
    secrets = _MemorySecrets();
    runner = _AuthorizationRunner();
    requests = [];
    client = MockClient((request) async {
      requests.add(request);
      return http.Response('{}', 200);
    });
    service = create();
  });

  tearDown(() async {
    service.dispose();
    client.close();
    await temp.delete(recursive: true);
  });

  Future<ContentSourceVerification> prepareBrowser() async {
    final available = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final port = available.port;
    await available.close(force: true);
    runner.browser = {
      'port': port,
      'origin': 'https://fixture.test',
      'callbackPath': '/bind',
      'probes': {
        '/ping': {'ok': true},
      },
    };
    await service.initialize();
    return service.authorizationFor('luatools')!.fetchVerification();
  }

  Future<bool> bindBrowser(
    ContentSourceVerification verification, {
    String token = 'new-private-callback-token',
  }) async {
    final local = IOClient(_LoopbackHttpOverrides().createHttpClient(null));
    try {
      final response = await local.post(
        Uri.parse('http://127.0.0.1:${verification.browser!.port}/bind'),
        headers: {
          'Origin': 'https://fixture.test',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'steamid': '76561198000000001',
          'token': token,
          'persona': 'Fixture',
        }),
      );
      expect(response.statusCode, 200);
      return true;
    } finally {
      local.close();
    }
  }

  test(
    'browser callback is verified by the source and its session is isolated',
    () async {
      final verification = await prepareBrowser();
      final authorization = service.authorizationFor('luatools')!;
      expect(verification.browser!.origin, 'https://fixture.test');
      await authorization.authorizeInBrowser(
        verification,
        openBrowser: (_) => bindBrowser(verification),
        cancelled: Completer<void>().future,
      );
      expect(authorization.authorized, isTrue);
      expect(secrets.values.keys, ['luatools.authorization']);
      expect(service.authorizationFor('ryuu')!.authorized, isFalse);
      expect(runner.authorizationTask!.task.logs, [
        'Callback token: [redacted]',
      ]);
      final call = runner.calls.lastWhere(
        (call) => call.function == 'authorize',
      );
      expect((call.environment['input'] as Map)['callback'], {
        'steamid': '76561198000000001',
        'token': 'new-private-callback-token',
        'persona': 'Fixture',
      });
      final rebound = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        verification.browser!.port,
      );
      await rebound.close(force: true);
    },
  );

  test(
    'cancellation during callback verification prevents a late session save',
    () async {
      final verification = await prepareBrowser();
      runner.authorizeGate = Completer<void>();
      final cancelled = Completer<void>();
      final authorization = service.authorizationFor('luatools')!;
      final pending = authorization.authorizeInBrowser(
        verification,
        openBrowser: (_) => bindBrowser(verification),
        cancelled: cancelled.future,
      );
      final stopped = expectLater(pending, throwsA(isA<TaskCancelled>()));
      await runner.authorizeStarted.future;
      cancelled.complete();
      await stopped;
      runner.authorizeGate!.complete();
      await runner.authorizeReturned.future;
      await authorization.fetchVerification();
      expect(authorization.authorized, isFalse);
      expect(secrets.values, isEmpty);
    },
  );

  for (final returnedError in [false, true]) {
    test(
      'pasted API keys are trimmed and redacted from ${returnedError ? 'returned' : 'thrown'} validation errors',
      () async {
        await service.initialize();
        const apiKey = 'new-api-key/with?private=value';
        final message =
            'Key $apiKey or ${Uri.encodeComponent(apiKey)} rejected';
        if (returnedError) {
          runner.authorizeResult = {
            'error': message,
            'errorKind': 'invalid_key',
          };
        } else {
          runner.authorizeError = StateError(message);
        }

        await expectLater(
          service.authorizationFor('luatools')!.authorize('  $apiKey\n'),
          throwsA(
            isA<ManifestSourceException>().having(
              (error) => error.message,
              'redacted error',
              allOf(
                isNot(contains(apiKey)),
                isNot(contains(Uri.encodeComponent(apiKey))),
                contains('Key [redacted] or [redacted] rejected'),
              ),
            ),
          ),
        );
        expect((runner.calls.last.environment['input'] as Map)['code'], apiKey);
        expect(service.authorizationFor('luatools')!.authorized, isFalse);
        expect(secrets.values, isEmpty);
      },
    );

    test(
      'new browser credentials are redacted from ${returnedError ? 'returned' : 'thrown'} validation errors',
      () async {
        final verification = await prepareBrowser();
        const token = 'new-callback-token/with?private=value';
        final message =
            'Token $token or ${Uri.encodeComponent(token)} rejected';
        if (returnedError) {
          runner.authorizeResult = {
            'error': message,
            'errorKind': 'invalid_key',
          };
        } else {
          runner.authorizeError = StateError(message);
        }
        await expectLater(
          service
              .authorizationFor('luatools')!
              .authorizeInBrowser(
                verification,
                openBrowser: (_) => bindBrowser(verification, token: token),
                cancelled: Completer<void>().future,
              ),
          throwsA(
            isA<ManifestSourceException>().having(
              (error) => error.message,
              'redacted error',
              allOf(
                isNot(contains(token)),
                isNot(contains(Uri.encodeComponent(token))),
                contains('[redacted]'),
              ),
            ),
          ),
        );
        expect(secrets.values, isEmpty);
      },
    );
  }

  test(
    'initialization restores isolated sessions without network requests',
    () async {
      secrets.values['luatools.authorization'] = jsonEncode({
        'ticket': 'already-authorized-private-ticket',
        'expiresAt': runner.expiresAt.toIso8601String(),
      });

      await service.initialize();

      expect(requests, isEmpty);
      expect(service.authorizationFor('luatools')!.authorized, isTrue);
      expect(service.authorizationFor('ryuu')!.authorized, isFalse);
      expect(service.authorizationFor('hubcap'), isNull);
      expect(runner.calls.map((call) => call.source), ['luatools', 'ryuu']);
      expect(
        runner.calls.every(
          (call) =>
              call.function == 'authorization' &&
              (call.environment['input'] as Map)['refresh'] == false,
        ),
        isTrue,
      );
      expect((runner.calls.last.environment['session'] as Map), isEmpty);
    },
  );

  test(
    'refresh fetches the selected source QR and preserves authorization',
    () async {
      await service.initialize();
      final authorization = service.authorizationFor('luatools')!;

      final verification = await authorization.fetchVerification();

      expect(requests.map((request) => request.url.path), ['/luatools/qr']);
      expect(
        verification.link.toString(),
        'https://fixture.test/luatools/code',
      );
      expect(verification.publishedAt, DateTime.utc(2026, 11, 28));
      expect(verification.description, 'Fixture source verification');
      expect(authorization.authorized, isFalse);
      expect(secrets.values, isEmpty);
    },
  );

  test(
    'authorize stores only source secrets and supplies session to downloads',
    () async {
      await service.initialize();
      await service.saveConfig('luatools', {'region': 'cn'});
      final authorization = service.authorizationFor('luatools')!;
      await authorization.authorize('fixture-daily-code');

      expect(authorization.authorized, isTrue);
      expect(authorization.expiresAt, runner.expiresAt);
      expect(requests.single.method, 'POST');
      expect(jsonDecode(requests.single.body), {'code': 'fixture-daily-code'});
      expect(secrets.values.keys, ['luatools.authorization']);
      expect(
        jsonDecode(secrets.values['luatools.authorization']!)['ticket'],
        'luatools-private-ticket',
      );
      expect(service.authorizationFor('ryuu')!.authorized, isFalse);
      expect(service.configFor('luatools').values, {'region': 'cn'});
      final publicConfig = await File(paths.file('data/manifest-sources.json'))
          .readAsString();
      expect(publicConfig, isNot(contains('private-ticket')));
      expect(publicConfig, isNot(contains('private-device-secret')));
      expect(publicConfig, isNot(contains('fixture-daily-code')));
      expect(publicConfig, isNot(contains('session')));

      final download = await service.downloadContent('luatools', 440);
      expect(download.artifacts.single.filename, '440.lua');
      expect(download.logs, ['ticket=[redacted]']);
      final downloadCall = runner.calls.last;
      expect(
        (downloadCall.environment['session'] as Map)['ticket'],
        'luatools-private-ticket',
      );
      await service.authorizationFor('ryuu')!.fetchVerification();
      expect(runner.calls.last.environment['session'], isEmpty);

      service.dispose();
      service = create();
      final requestCount = requests.length;
      await service.initialize();
      expect(requests, hasLength(requestCount));
      expect(service.authorizationFor('luatools')!.authorized, isTrue);
    },
  );

  for (final clearSession in [false, true]) {
    test(
      'failed reauthorization updates status while the source ${clearSession ? 'clears' : 'retains'} its session',
      () async {
        await service.initialize();
        final authorization = service.authorizationFor('luatools')!;
        await authorization.authorize('valid-fixture-code');
        final previousSession = secrets.values['luatools.authorization'];
        var changes = 0;
        authorization.addListener(() => changes++);
        runner.authorizeResult = {
          'authorized': false,
          'error': 'API Key expired',
          'errorKind': 'invalid_key',
          'statusCode': 401,
          if (clearSession) 'session': null,
        };

        await expectLater(
          authorization.authorize('expired-fixture-code'),
          throwsA(
            isA<ManifestSourceException>()
                .having((error) => error.kind, 'error kind', 'invalid_key')
                .having((error) => error.message, 'message', 'API Key expired')
                .having((error) => error.statusCode, 'HTTP status', 401),
          ),
        );

        expect(authorization.authorized, isFalse);
        expect(authorization.expiresAt, isNull);
        expect(changes, 1);
        expect(
          secrets.values['luatools.authorization'],
          clearSession ? isNull : previousSession,
        );
      },
    );
  }

  test(
    'signOut removes one source session and leaves other authorization intact',
    () async {
      await service.initialize();
      final first = service.authorizationFor('luatools')!;
      final second = service.authorizationFor('ryuu')!;
      await first.authorize('first-code');
      await second.authorize('second-code');
      final requestCount = requests.length;

      await first.signOut();

      expect(first.authorized, isFalse);
      expect(first.expiresAt, isNull);
      expect(second.authorized, isTrue);
      expect(secrets.values.keys, ['ryuu.authorization']);
      expect(requests, hasLength(requestCount));
      await first.fetchVerification();
      expect(runner.calls.last.environment['session'], isEmpty);
    },
  );

  test('late authorization completion cannot undo signOut', () async {
    await service.initialize();
    runner.authorizeGate = Completer<void>();
    final authorization = service.authorizationFor('luatools')!;
    final pending = authorization.authorize('fixture-code');
    final settled = pending.then<Object?>(
      (_) => null,
      onError: (Object error) => error,
    );
    await runner.authorizeStarted.future;

    await authorization.signOut();
    runner.authorizeGate!.complete();
    expect(await settled, isA<TaskCancelled>());

    expect(authorization.authorized, isFalse);
    expect(authorization.expiresAt, isNull);
    expect(secrets.values.containsKey('luatools.authorization'), isFalse);
  });

  test('already expired authorization response is rejected', () async {
    await service.initialize();
    runner.expiresAt = DateTime.now().toUtc().subtract(
      const Duration(seconds: 1),
    );
    final authorization = service.authorizationFor('luatools')!;

    await expectLater(
      authorization.authorize('fixture-code'),
      throwsA(isA<ManifestSourceException>()),
    );

    expect(authorization.authorized, isFalse);
  });

  test(
    'download can clear authorization without leaking the old ticket',
    () async {
      await service.initialize();
      final authorization = service.authorizationFor('luatools')!;
      await authorization.authorize('fixture-code');
      runner.downloadResult = {
        'session': null,
        'errorKind': 'invalid_key',
        'error': 'Expired ticket luatools-private-ticket',
      };

      await expectLater(
        service.downloadContent('luatools', 440),
        throwsA(
          isA<ManifestSourceException>()
              .having((error) => error.kind, 'error kind', 'invalid_key')
              .having(
                (error) => error.message,
                'redacted message',
                'Expired ticket [redacted]',
              ),
        ),
      );

      expect(authorization.authorized, isFalse);
      expect(authorization.expiresAt, isNull);
      expect(secrets.values.containsKey('luatools.authorization'), isFalse);
      expect(runner.calls.last.function, 'authorization');
      expect(runner.calls.last.environment['session'], isEmpty);
    },
  );

  test(
    'Windows authorization sessions persist encrypted and reload offline',
    () async {
      service.dispose();
      final encrypted = EncryptedManifestSecretStore(paths);
      service = create(secretStore: encrypted);
      await service.initialize();
      await service
          .authorizationFor('luatools')!
          .authorize('private-fixture-code');

      final persisted = await File(paths.file('data/manifest-secrets.json'))
          .readAsString();
      expect(persisted, contains('luatools.authorization'));
      expect(persisted, isNot(contains('luatools-private-ticket')));
      expect(persisted, isNot(contains('luatools-private-device-secret')));
      expect(persisted, isNot(contains('private-fixture-code')));
      expect(
        jsonDecode((await encrypted.read('luatools.authorization'))!)['ticket'],
        'luatools-private-ticket',
      );

      service.dispose();
      service = create(secretStore: EncryptedManifestSecretStore(paths));
      final requestCount = requests.length;
      await service.initialize();
      expect(requests, hasLength(requestCount));
      expect(service.authorizationFor('luatools')!.authorized, isTrue);
      await service.authorizationFor('luatools')!.signOut();
      expect(await encrypted.read('luatools.authorization'), isNull);
    },
    skip: !Platform.isWindows,
  );
}
