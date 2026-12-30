import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fl_steam_lua/core/script_database.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:flutter_test/flutter_test.dart';

Object? _decodeDatabaseStatistics(Object? value) =>
    (value as Map)['statistics'];

Future<Map<String, Object?>> _noDatabaseHttp(Map<String, dynamic> _) async =>
    throw StateError('No HTTP request expected');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String steamToolboxResolverScript;
  setUpAll(() async {
    final script = await File('assets/subscription_sources/steamtoolbox.js')
        .readAsString(encoding: utf8);
    steamToolboxResolverScript =
        '''
$script
async function test(ctx) { return resolveSubscriptionUrls(ctx); }
''';
    if (Platform.environment['FLUTTER_QJS_NEXT_LIBRARY'] != null) return;
    for (final mode in ['Release', 'Debug', 'Profile']) {
      final file = File(
        'build/windows/x64/runner/$mode/flutter_qjs_next_plugin.dll',
      );
      if (file.existsSync()) {
        // Windows shares loaded native modules across the test worker isolates.
        DynamicLibrary.open(file.absolute.path);
        return;
      }
    }
  });
  test('QuickJS worker awaits Dart HTTP and returns JSON', () async {
    final result = await const QuickJsManifestRunner().invoke(
      script: '''
        async function download(ctx) {
          ctx.log('requesting');
          const response = await ctx.http.get('https://fixture.test/' + ctx.params.appid);
          return {filename: ctx.params.appid + '.lua', encoding: 'text', content: response.text};
        }
      ''',
      function: 'download',
      params: {'appid': 440},
      request: (payload) async {
        expect(payload['url'], 'https://fixture.test/440');
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return {'text': 'addappid(440)', 'status': 200, 'ok': true};
      },
      log: (_) {},
    );
    expect(result, {
      'filename': '440.lua',
      'encoding': 'text',
      'content': 'addappid(440)',
    });
  });

  test('worker preserves database JSON keys as data', () async {
    final result = await const QuickJsManifestRunner().invoke(
      script: '''
        async function download(ctx) {
          return {
            ownKey: Object.prototype.hasOwnProperty.call(ctx.database, '__proto__'),
            value: ctx.database.__proto__.value,
            ordinaryPrototype: Object.getPrototypeOf(ctx.database) === Object.prototype
          };
        }
      ''',
      function: 'download',
      params: const {},
      environment: const {
        'database': {
          '__proto__': {'value': 'stored data'},
        },
      },
      request: (_) async => throw StateError('No HTTP request expected'),
      log: (_) {},
    );
    expect(result, {
      'ownKey': true,
      'value': 'stored data',
      'ordinaryPrototype': true,
    });
  });

  test('SteamToolbox subscription resolves current key addresses', () async {
    final result = await const QuickJsManifestRunner().invoke(
      script: steamToolboxResolverScript,
      function: 'test',
      params: const {},
      request: (payload) async {
        expect(
          payload['url'],
          'https://gitee.com/biaogeNB/SteamToolbox/raw/master/toolbox2.txt',
        );
        return {
          'status': 200,
          'ok': true,
          'text': '''
appaccesstokens：https://pan.invalid/current/appaccesstokens.json
depotkeys：https://pan.invalid/current/depotkeys.json
''',
        };
      },
      log: (_) {},
    );
    expect(result, {
      'depotKeysUrl': 'https://pan.invalid/current/depotkeys.json',
      'tokenKeysUrl': 'https://pan.invalid/current/appaccesstokens.json',
    });
  });

  group('SteamToolbox encrypted configuration', () {
    late Map<String, dynamic> fixture;

    setUpAll(() async {
      fixture = jsonDecode(
        await File('test/key_cache/fixtures/steamtoolbox_config_vectors.json')
            .readAsString(encoding: utf8),
      ) as Map<String, dynamic>;
    });

    Future<Object?> resolve(String text) =>
        const QuickJsManifestRunner().invoke(
          script: steamToolboxResolverScript,
          function: 'test',
          params: const {},
          request: (payload) async {
            expect(payload['method'], 'GET');
            expect(
              payload['url'],
              'https://gitee.com/biaogeNB/SteamToolbox/raw/master/toolbox2.txt',
            );
            return {'status': 200, 'ok': true, 'text': text};
          },
          log: (_) => fail('Configuration values must not be logged'),
        );

    test('resolves independent AES-GCM envelopes and plaintext', () async {
      for (final field in ['envelope', 'wrappedEnvelope', 'plain']) {
        expect(await resolve(fixture[field] as String), fixture['expected']);
      }
    });

    test(
      'rejects damaged envelopes and invalid authenticated content',
      () async {
        for (final item in fixture['invalid'] as List) {
          final vector = item as Map<String, dynamic>;
          final envelope = vector['envelope'] as String;
          await expectLater(
            resolve(envelope),
            throwsA(
              isA<Exception>().having(
                (error) => error.toString(),
                'redacted error',
                isNot(contains(envelope)),
              ),
            ),
            reason: vector['name'] as String,
          );
        }
      },
    );
  });

  for (final source in ['ryuu', 'hubcap']) {
    test(
      '$source async script downloads through its existing endpoint',
      () async {
        final script = await File('assets/manifest_sources/$source.js')
            .readAsString();
        final result = await const QuickJsManifestRunner().invoke(
          script: script,
          function: 'download',
          params: {
            'appid': 440,
            'token': 'fixture-token',
            'authKey': 'fixture-token',
            'apiKey': 'fixture-token',
            'apikey': 'fixture-token',
            'fileType': 'zip',
          },
          request: (payload) async {
            expect(payload['method'], 'GET');
            final uri = Uri.parse(payload['url'] as String);
            expect(uri.scheme, 'https');
            expect(uri.toString(), contains('440'));
            return {
              'status': 200,
              'ok': true,
              'contentType': 'application/zip',
              'base64': base64Encode([80, 75, 3, 4]),
              'text': '',
            };
          },
          log: (_) {},
        );
        expect(result, isA<Map<Object?, Object?>>());
        final artifact = result as Map<Object?, Object?>;
        expect(artifact['filename'], '440.zip');
        expect(artifact['encoding'], 'base64');
        expect(artifact['content'], base64Encode([80, 75, 3, 4]));
      },
    );
  }

  for (final source in ['ryuu', 'hubcap']) {
    test(
      '$source fetches requested Lua and files in one source invocation',
      () async {
        final script = await File('assets/manifest_sources/$source.js')
            .readAsString();
        final responseTypes = <String>[];
        final result = await const QuickJsManifestRunner().invoke(
          script: script,
          function: 'download',
          params: {
            'appid': 440,
            'authKey': 'fixture-token',
            'apiKey': 'fixture-token',
            'fileType': 'zip',
            'requestedCapabilities': ['lua', 'manifestFiles'],
          },
          request: (payload) async {
            final options = payload['options'] as Map<Object?, Object?>;
            final responseType = options['responseType'] as String;
            responseTypes.add(responseType);
            return {
              'status': 200,
              'ok': true,
              'contentType': responseType == 'text'
                  ? 'text/plain'
                  : 'application/zip',
              'text': responseType == 'text' ? 'addappid(440)' : '',
              'base64': responseType == 'base64'
                  ? base64Encode([80, 75, 3, 4])
                  : '',
            };
          },
          log: (_) {},
        );
        expect(responseTypes, ['text', 'base64']);
        final artifacts =
            (result as Map<Object?, Object?>)['artifacts'] as List;
        expect(
          artifacts.map(
            (value) => (value as Map<Object?, Object?>)['filename'],
          ),
          ['440.lua', '440.zip'],
        );
        expect(
          (artifacts.first as Map<Object?, Object?>)['content'],
          'addappid(440)',
        );
        expect(
          artifacts.map(
            (value) => (value as Map<Object?, Object?>)['capability'],
          ),
          ['lua', 'manifestFiles'],
        );
      },
    );
  }

  group('SQLite script storage', () {
    late Directory directory;
    late String databasePath;
    final key = 'a' * 64;

    setUp(() async {
      final parent = await Directory(
        '.temp/subscription-worker-performance-20261230/sqlite-runtime-tests',
      ).create(recursive: true);
      directory = await parent.createTemp('run-');
      databasePath = '${directory.path}/content.sqlite';
      initializeScriptDatabase(databasePath, key);
    });

    tearDown(() async {
      await directory.delete(recursive: true);
    });

    ScriptDatabaseContext context({
      bool writable = false,
      Object? Function(Object?)? decode,
    }) => ScriptDatabaseContext(
      path: databasePath,
      keyHex: key,
      sourceId: 'storage-fixture',
      updatedAt: writable ? DateTime.utc(2026, 12, 30) : null,
      decode: decode,
    );

    test('batches replacement, returns indexed values and supports explicit legacy snapshots', () async {
      final result = await const QuickJsManifestRunner().invoke(
        script: '''
          async function update(ctx) {
            const records = Object.create(null);
            for (let index = 0; index < 2003; index++) records[String(index)] = 'record-' + index;
            records.max = '18446744073709551615';
            records.__error = 'stored value';
            records.__proto__ = 'owned prototype key';
            const changes = await ctx.storage.replace('records', records);
            return {statistics: {records: changes}};
          }
        ''',
        function: 'update',
        params: const {},
        database: context(writable: true, decode: _decodeDatabaseStatistics),
        request: _noDatabaseHttp,
        log: (_) {},
      ) as Map;
      expect((result['records'] as Map)['total'], 2006);
      expect((result['records'] as Map)['added'], 2006);
      final projection = await const QuickJsManifestRunner().invoke(
        script: '''
          async function query(ctx) {
            const lookup = await ctx.storage.get('records', 'max');
            const values = await ctx.storage.getMany('records', [0, 2002, 'max', '__error', '__proto__', 'missing']);
            const count = await ctx.storage.count('records');
            const first = ctx.database;
            const same = first === ctx.database;
            ctx.database = {local: true};
            return {lookup, values, count, same, legacy: first.records.max, replacement: ctx.database,
              ownPrototypeKey: Object.prototype.hasOwnProperty.call(values, '__proto__'),
              ordinaryPrototype: Object.getPrototypeOf(values) === Object.prototype};
          }
        ''',
        function: 'query',
        params: const {},
        database: context(),
        request: _noDatabaseHttp,
        log: (_) {},
      );
      expect(projection, {
        'lookup': {'found': true, 'value': '18446744073709551615'},
        'values': {
          '0': 'record-0',
          '2002': 'record-2002',
          'max': '18446744073709551615',
          '__error': 'stored value',
          '__proto__': 'owned prototype key',
        },
        'count': 2006,
        'same': true,
        'legacy': '18446744073709551615',
        'replacement': {'local': true},
        'ownPrototypeKey': true,
        'ordinaryPrototype': true,
      });
    });

    test(
      'cancellation rolls back staged replacements and releases database locks',
      () async {
        await const QuickJsManifestRunner().invoke(
          script: '''
          async function update(ctx) {
            const changes = await ctx.storage.replace('records', {original: 'kept'});
            return {statistics: {records: changes}};
          }
        ''',
          function: 'update',
          params: const {},
          database: context(writable: true),
          request: _noDatabaseHttp,
          log: (_) {},
        );
        final started = Completer<void>();
        final response = Completer<Map<String, Object?>>();
        final progress = TaskProgress(
          'cancel-sqlite-update',
          'Cancel SQLite update',
        );
        final pending = const QuickJsManifestRunner().invoke(
          script: '''
          async function update(ctx) {
            const changes = await ctx.storage.replace('records', {replacement: 'cancelled'});
            await ctx.http.get('https://fixtures.invalid/gate');
            return {statistics: {records: changes}};
          }
        ''',
          function: 'update',
          params: const {},
          database: context(writable: true),
          task: TaskContext(progress, () {}),
          log: (_) {},
          request: (_) {
            started.complete();
            return response.future;
          },
        );
        Future<Object?> read() => const QuickJsManifestRunner().invoke(
          script: "async function query(ctx) { return await ctx.storage.all('records'); }",
          function: 'query',
          params: const {},
          database: context(),
          request: _noDatabaseHttp,
          log: (_) {},
        );
        await started.future;
        expect(await read(), {'original': 'kept'});
        final cancelled = expectLater(pending, throwsA(isA<TaskCancelled>()));
        progress.cancellationRequested = true;
        await cancelled;
        response.complete({'status': 200, 'ok': true, 'text': 'late response'});
        expect(await read(), {'original': 'kept'});
      },
    );
  });
}
