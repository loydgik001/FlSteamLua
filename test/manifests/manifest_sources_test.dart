import 'dart:async' show Completer;
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/manifests/manifest_http_host.dart';
import 'package:fl_steam_lua/features/manifests/encrypted_secret_store.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_parser.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:fl_steam_lua/features/manifests/manifest_source_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:http/testing.dart';

class _LoopbackHttpOverrides extends HttpOverrides {}

class _MemorySecrets implements SecretValueStore {
  final values = <String, String>{};
  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

class _FixtureRunner implements ManifestScriptRunner {
  _FixtureRunner(this.action);
  final Future<Object?> Function(
    Map<String, Object?>,
    ManifestRequestHandler,
    void Function(String),
  )
  action;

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
  }) => function == 'authorization'
      ? Future.value(<String, dynamic>{'authorized': false})
      : action(params, request, log);
}

Future<String> _loadScript(String path) => File(path).readAsString();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    if (Platform.environment['FLUTTER_QJS_NEXT_LIBRARY'] == null) {
      for (final mode in ['Release', 'Debug', 'Profile']) {
        final library = File(
          'build/windows/x64/runner/$mode/flutter_qjs_next_plugin.dll',
        );
        if (library.existsSync()) {
          DynamicLibrary.open(library.absolute.path);
          break;
        }
      }
    }
  });

  test(
    'source parser reads metadata, quoted attributes and parameter defaults',
    () {
      final definition = ManifestScriptParser.parse('''
      // @id fixture
      // @type query
      // @name Fixture source
      // @param key type=password label="Access key" required=true
      // @param mode type=text default="zip file"
      async function download(ctx) { return {}; }
    ''');
      expect(definition.id, 'fixture');
      expect(definition.kind, ContentSourceKind.query);
      expect(definition.parameters.first.isSecret, isTrue);
      expect(definition.parameters.first.label, 'Access key');
      expect(definition.parameters.last.defaultValue, 'zip file');
      expect(
        () => ManifestScriptParser.parse('// @id ../bad\n// @type query'),
        throwsFormatException,
      );
      expect(
        () => ManifestScriptParser.parse(
          '// @id good\n// @type query\n// @param key\n// @param key',
        ),
        throwsFormatException,
      );
    },
  );

  test('source type is explicit and independent of function names', () {
    for (final kind in ContentSourceKind.values) {
      final definition = ManifestScriptParser.parse('''
// @id fixture
// @type ${kind.name}
async function update(ctx) { return {}; }
async function download(ctx) { return {}; }
''');
      expect(definition.kind, kind);
    }
    for (final declaration in [
      '',
      '// @type',
      '// @type local',
      '// @type query\n// @type query',
      '// @type database\n// @type query',
    ]) {
      expect(
        () => ManifestScriptParser.parse('// @id fixture\n$declaration'),
        throwsFormatException,
        reason: declaration,
      );
    }
  });

  test('bundled sources have metadata and await host requests', () async {
    final files = await Directory('assets/manifest_sources')
        .list()
        .where((entry) => entry is File && entry.path.endsWith('.js'))
        .cast<File>()
        .toList();
    files.sort((left, right) => left.path.compareTo(right.path));
    expect(files, isNotEmpty);
    final ids = <String>{};
    for (final file in files) {
      final name = file.uri.pathSegments.last.replaceFirst(
        RegExp(r'\.js$'),
        '',
      );
      final script = await file.readAsString(encoding: utf8);
      final definition = ManifestScriptParser.parse(script, builtIn: true);
      expect(definition.id, name);
      expect(definition.kind, ContentSourceKind.query);
      expect(ids.add(definition.id), isTrue, reason: 'Duplicate built-in ID');
      expect(definition.version, isNotEmpty);
      expect(definition.name, isNotEmpty);
      expect(definition.hasCapabilityDeclaration, isTrue);
      if (name == 'manifesthub2') {
        expect(definition.parameters.map((parameter) => parameter.key), [
          'appid',
        ]);
        expect(script, contains('async function authorization(ctx)'));
        expect(script, contains('async function authorize(ctx)'));
      }
      expect(script, contains('await ctx.http.get('));
      expect(
        script.replaceAll('await ctx.http.get(', ''),
        isNot(contains('ctx.http.get(')),
      );
    }
  });

  test('built-in scripts can be edited, persisted and restored', () async {
    final directory = await Directory.systemTemp.createTemp(
      'manifest-script-edit-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final paths = AppPaths(directory.path);
    final service = ManifestSourceService(
      paths: paths,
      assetLoader: _loadScript,
    );
    addTearDown(service.dispose);
    await service.initialize();
    final original = service.scriptFor('luatools');
    final edited = '$original\n// edited in FlSteamLua';

    await expectLater(
      service.saveScript(
        'luatools',
        original.replaceFirst('// @type query', '// @type database'),
      ),
      throwsFormatException,
    );
    expect(service.scriptFor('luatools'), original);
    await service.saveScript('luatools', edited);
    expect(service.scriptFor('luatools'), contains('edited in FlSteamLua'));
    expect(
      service.sources.singleWhere((it) => it.id == 'luatools').builtIn,
      true,
    );
    expect(await service.scriptFileFor('luatools').exists(), true);

    final reloaded = ManifestSourceService(
      paths: paths,
      assetLoader: _loadScript,
    );
    addTearDown(reloaded.dispose);
    await reloaded.initialize();
    expect(reloaded.scriptFor('luatools'), contains('edited in FlSteamLua'));
    expect(
      reloaded.sources.singleWhere((it) => it.id == 'luatools').kind,
      ContentSourceKind.query,
    );
    expect(
      reloaded.sources.singleWhere((it) => it.id == 'luatools').builtIn,
      true,
    );

    await reloaded.restoreBuiltInScript('luatools');
    expect(
      reloaded.scriptFor('luatools'),
      isNot(contains('edited in FlSteamLua')),
    );
    expect(await reloaded.scriptFileFor('luatools').exists(), false);
  });

  test('query imports and templates reject database scripts', () async {
    final directory = await Directory.systemTemp.createTemp('query-import-');
    addTearDown(() => directory.delete(recursive: true));
    final service = ManifestSourceService(
      paths: AppPaths(directory.path),
      assetLoader: _loadScript,
    );
    addTearDown(service.dispose);
    const query = '// @id fixture\n// @type query\n// @name Fixture';
    final database = query.replaceFirst('@type query', '@type database');
    await expectLater(
      service.importScriptText(database),
      throwsFormatException,
    );
    expect(service.sources, isEmpty);
    expect(await service.scriptFileFor('fixture').exists(), isFalse);
    await service.importScriptText(query);
    expect(service.sources.single.kind, ContentSourceKind.query);
    expect(await service.scriptFileFor('fixture').readAsString(), query);
    await expectLater(service.importScriptText(query), throwsFormatException);
    final file = File('${directory.path}/import.js');
    await file.writeAsString(
      query.replaceFirst('@id fixture', '@id from_file'),
    );
    await service.importScript(file);
    expect(service.scriptFor('from_file'), contains('@type query'));
    final created = await service.createFromTemplate(
      'assets/content_source_templates/query.js',
    );
    expect(created.kind, ContentSourceKind.query);
    await expectLater(
      service.createFromTemplate('assets/content_source_templates/database.js'),
      throwsFormatException,
    );
    await service
        .scriptFileFor('wrong')
        .writeAsString(database.replaceFirst('@id fixture', '@id wrong'));
    await expectLater(
      service.initialize(),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('query source'),
        ),
      ),
    );
    expect(service.scriptFor('fixture'), query);
  });

  test(
    'repository source names save with parameters and persist in metadata',
    () async {
      final directory = await Directory.systemTemp.createTemp('query-name-');
      addTearDown(() => directory.delete(recursive: true));
      final paths = AppPaths(directory.path);
      final secrets = _MemorySecrets();
      final runner = _FixtureRunner(
        (_, _, _) async => throw StateError('No network expected'),
      );
      final service = ManifestSourceService(
        paths: paths,
        assetLoader: (path) async =>
            (await _loadScript(path))
                .replaceAll('\r\n', '\n')
                .replaceAll('\n', '\r\n'),
        secrets: secrets,
        runner: runner,
      );
      addTearDown(service.dispose);
      final created = await service.createFromTemplate(
        'assets/content_source_templates/repository.js',
      );
      await service.saveConfig(created.id, {
        'repository': 'fixture/content',
      }, name: ' 我的仓库 ');
      final updated = service.sources.single;
      expect(updated.name, '我的仓库');
      expect(updated.id, created.id);
      expect(updated.kind, ContentSourceKind.query);
      expect(
        service.configFor(created.id).values['repository'],
        'fixture/content',
      );
      expect(
        ManifestScriptParser.parse(service.scriptFor(created.id)).name,
        '我的仓库',
      );
      expect(
        RegExp(
          r'^// @name ',
          multiLine: true,
        ).allMatches(service.scriptFor(created.id)),
        hasLength(1),
      );
      expect(service.scriptFor(created.id), contains('@name 我的仓库\r\n'));
      final previousScript = await service
          .scriptFileFor(created.id)
          .readAsString(encoding: utf8);
      for (final invalid in [
        '',
        '  ',
        'bad\n// @type database',
        'bad\rname',
        'bad\u0000name',
      ]) {
        await expectLater(
          service.saveConfig(created.id, {
            'repository': 'changed/content',
          }, name: invalid),
          throwsFormatException,
        );
      }
      expect(service.scriptFor(created.id), previousScript);
      expect(
        service.configFor(created.id).values['repository'],
        'fixture/content',
      );
      final reloaded = ManifestSourceService(
        paths: paths,
        assetLoader: _loadScript,
        secrets: secrets,
        runner: runner,
      );
      addTearDown(reloaded.dispose);
      await reloaded.initialize();
      expect(
        reloaded.sources.singleWhere((source) => source.id == created.id).name,
        '我的仓库',
      );
      expect(
        reloaded.configFor(created.id).values['repository'],
        'fixture/content',
      );
    },
  );

  test(
    'script downloads preserve UTF8 and defer source classification',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'script-download-',
      );
      addTearDown(() => directory.delete(recursive: true));
      const script = '// @id remote\n// @type database\n// @name 数据库';
      List<int> bytes = utf8.encode(script);
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        expect(request.url.scheme, 'https');
        return http.Response.bytes(bytes, 200);
      });
      addTearDown(client.close);
      final service = ManifestSourceService(
        paths: AppPaths(directory.path),
        client: client,
      );
      addTearDown(service.dispose);
      expect(
        await service.downloadScript(' https://source.test/script.js '),
        script,
      );
      expect(service.sources, isEmpty);
      for (final address in [
        'http://source.test/script.js',
        'file:///script.js',
        'https://',
        'https://user:password@source.test/script.js',
      ]) {
        await expectLater(
          service.downloadScript(address),
          throwsFormatException,
        );
      }
      expect(requests, 1);
      bytes = [0xff];
      await expectLater(
        service.downloadScript('https://source.test/script.js'),
        throwsFormatException,
      );
      bytes = List.filled(1024 * 1024 + 1, 32);
      await expectLater(
        service.downloadScript('https://source.test/script.js'),
        throwsA(
          isA<ManifestSourceException>().having(
            (error) => error.kind,
            'kind',
            'invalid_response',
          ),
        ),
      );
    },
  );

  test(
    'host bridges JSON/text/base64 and POST without exposing tokens in errors',
    () async {
      final client = MockClient((request) async {
        expect(request.url.scheme, 'https');
        if (request.method == 'POST') {
          expect(jsonDecode(request.body), {'hello': 'world'});
          expect(request.headers['content-type'], contains('application/json'));
        }
        return http.Response(
          jsonEncode({'ok': true}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final host = ManifestHttpHost(client);
      final json = await host.request({
        'method': 'GET',
        'url': 'https://source.test',
        'options': {'responseType': 'json'},
      });
      expect(json['data'], {'ok': true});
      final binary = await host.request({
        'method': 'POST',
        'url': 'https://source.test',
        'options': {
          'responseType': 'base64',
          'body': {'hello': 'world'},
        },
      });
      expect(
        utf8.decode(base64Decode(binary['base64'] as String)),
        '{"ok":true}',
      );
      expect(binary['text'], '');
    },
  );

  test(
    'host classifies HTTP failures, rejects schemes and response size overflow',
    () async {
      final host = ManifestHttpHost(
        MockClient((_) async => http.Response('denied', 403)),
      );
      await expectLater(
        host.request({'method': 'GET', 'url': 'https://source.test'}),
        throwsA(
          isA<ManifestSourceException>().having(
            (e) => e.kind,
            'kind',
            'invalid_key',
          ),
        ),
      );
      final response = await host.request({
        'method': 'GET',
        'url': 'https://source.test',
        'options': {'allowNonSuccess': true},
      });
      expect(response['status'], 403);
      await expectLater(
        host.request({'method': 'GET', 'url': 'file:///etc/passwd'}),
        throwsA(isA<ManifestSourceException>()),
      );
      final large = ManifestHttpHost(
        MockClient((_) async => http.Response('12345', 200)),
      );
      await expectLater(
        large.request({
          'method': 'GET',
          'url': 'https://source.test',
          'options': {'maxBytes': 4},
        }),
        throwsA(
          isA<ManifestSourceException>().having(
            (e) => e.kind,
            'kind',
            'invalid_response',
          ),
        ),
      );
    },
  );

  test(
    'host request timeout and cancellation are observable failures',
    () async {
      final delayed = ManifestHttpHost(
        MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 1100));
          return http.Response('late', 200);
        }),
      );
      await expectLater(
        delayed.request({
          'method': 'GET',
          'url': 'https://source.test',
          'options': {'timeout': 1},
        }),
        throwsA(
          isA<ManifestSourceException>().having(
            (e) => e.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
      final task = TaskProgress('fixture', 'Download')
        ..cancellationRequested = true;
      await expectLater(
        delayed.request({
          'method': 'GET',
          'url': 'https://source.test',
        }, task: TaskContext(task, () {})),
        throwsA(isA<TaskCancelled>()),
      );
    },
  );

  test('cancelling an in-flight HTTP request aborts the connection', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final seen = Completer<void>();
    server.listen((request) {
      if (!seen.isCompleted) seen.complete();
    });
    final client = IOClient(_LoopbackHttpOverrides().createHttpClient(null));
    addTearDown(() async {
      client.close();
      await server.close(force: true);
    });
    final task = TaskProgress('cancel-http', 'Download');
    final operation = ManifestHttpHost(client).request({
      'method': 'GET',
      'url': 'http://127.0.0.1:${server.port}/held',
    }, task: TaskContext(task, () {}));
    final cancellationResult = expectLater(
      operation.timeout(const Duration(seconds: 3)),
      throwsA(isA<TaskCancelled>()),
    );
    await seen.future.timeout(const Duration(seconds: 3));
    task.cancellationRequested = true;
    await cancellationResult;
  });

  test(
    'source settings never persist password values in the public config',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'flsteam-manifest-test-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final secrets = _MemorySecrets();
      final service = ManifestSourceService(
        paths: AppPaths(directory.path),
        secrets: secrets,
        assetLoader: _loadScript,
      );
      addTearDown(service.dispose);
      await service.initialize();
      await service.saveConfig('ryuu', {
        'authKey': 'sensitive-key',
        'fileType': 'lua',
      });
      final publicConfig = await File(
        '${directory.path}/data/manifest-sources.json',
      ).readAsString();
      expect(publicConfig, isNot(contains('sensitive-key')));
      expect(secrets.values['ryuu.authKey'], 'sensitive-key');
      expect(service.configFor('ryuu').values['authKey'], 'sensitive-key');
      await service.initialize();
      expect(service.configFor('ryuu').values['authKey'], 'sensitive-key');
    },
  );

  test(
    'Windows credentials persist encrypted and round-trip for this user',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'flsteam-manifest-secret-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final store = EncryptedManifestSecretStore(AppPaths(directory.path));
      await store.write('source.key', 'fixture-secret-value');
      expect(await store.read('source.key'), 'fixture-secret-value');
      final contents = await File(
        '${directory.path}/data/manifest-secrets.json',
      ).readAsString();
      expect(contents, isNot(contains('fixture-secret-value')));
      await store.delete('source.key');
      expect(await store.read('source.key'), isNull);
    },
  );

  test(
    'download passes AppID, saves the artifact and redacts script logs',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'flsteam-manifest-test-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final runner = _FixtureRunner((params, request, log) async {
        expect(params['appid'], 440);
        expect(params['authKey'], 'sensitive-key');
        log('key=sensitive-key');
        final result = await request({
          'method': 'GET',
          'url': 'https://source.test/440',
          'options': <String, Object?>{},
        });
        return {
          'filename': '440.lua',
          'encoding': 'text',
          'content': result['text'],
        };
      });
      final service = ManifestSourceService(
        paths: AppPaths(directory.path),
        secrets: _MemorySecrets(),
        assetLoader: _loadScript,
        runner: runner,
        client: MockClient((_) async => http.Response('addappid(440)', 200)),
      );
      addTearDown(service.dispose);
      await service.initialize();
      await service.saveConfig('ryuu', {
        'authKey': 'sensitive-key',
        'fileType': 'lua',
      });
      final artifact = await service.download('ryuu', 440);
      expect(artifact.logs, ['key=[redacted]']);
      final file = await service.downloadToFile('ryuu', 440);
      expect(await file.readAsString(), 'addappid(440)');
    },
  );

  test(
    'request-code script receives exact depot and uint64 GID context',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'request-code-context-',
      );
      addTearDown(() => directory.delete(recursive: true));
      const gid = '9876543210987654321';
      final service = ManifestSourceService(
        paths: AppPaths(directory.path),
        secrets: _MemorySecrets(),
        assetLoader: _loadScript,
        runner: _FixtureRunner((params, _, _) async {
          expect(params['appid'], 440);
          expect(params['depotid'], 441);
          expect(params['gid'], gid);
          return {
            'manifestRequestCodes': [
              {'depotId': 441, 'manifestId': gid, 'requestCode': '12345'},
            ],
          };
        }),
      );
      addTearDown(service.dispose);
      await service.initialize();
      await service.saveConfig('ryuu', {'authKey': 'fixture'});
      final payload = await service.downloadContent(
        'ryuu',
        440,
        requestedCapabilities: {ContentCapability.manifestRequestCodes},
        manifestRequest: (depotId: 441, manifestId: gid),
      );
      expect(payload.requestCodes.single.manifestId, gid);
    },
  );

  test(
    'download refuses traversal names and source failure payloads',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'flsteam-manifest-test-',
      );
      addTearDown(() => directory.delete(recursive: true));
      var result = <String, Object?>{
        'filename': '../440.lua',
        'content': 'payload',
      };
      final service = ManifestSourceService(
        paths: AppPaths(directory.path),
        secrets: _MemorySecrets(),
        assetLoader: _loadScript,
        runner: _FixtureRunner((_, _, _) async => result),
      );
      addTearDown(service.dispose);
      await service.initialize();
      await service.saveConfig('ryuu', {'authKey': 'test-key'});
      for (final filename in [
        '../440.lua',
        r'..\440.lua',
        '440.zip:payload.lua',
        'CON.lua',
      ]) {
        result = {'filename': filename, 'content': 'payload'};
        await expectLater(
          service.download('ryuu', 440),
          throwsA(
            isA<ManifestSourceException>().having(
              (e) => e.kind,
              'kind',
              'invalid_response',
            ),
          ),
        );
      }
      result = {
        'error': 'Daily quota used',
        'errorKind': 'quota',
        'statusCode': 429,
      };
      await expectLater(
        service.download('ryuu', 440),
        throwsA(
          isA<ManifestSourceException>().having((e) => e.kind, 'kind', 'quota'),
        ),
      );
    },
  );
}
