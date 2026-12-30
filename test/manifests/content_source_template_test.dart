import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fl_steam_lua/core/script_database.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _text(String value) => {
  'status': 200,
  'ok': true,
  'text': value,
  'headers': <String, String>{},
};

Future<ScriptDatabaseContext> _subscriptionDatabase(
  Map<String, Object?> data,
) async {
  final taskDirectory = Directory(
    '.temp/subscription-worker-performance-20261230',
  );
  await taskDirectory.create(recursive: true);
  final directory = await taskDirectory.createTemp('template-');
  addTearDown(() async => directory.delete(recursive: true));
  final path = File('${directory.path}/content.sqlite').absolute.path;
  const key =
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
  initializeScriptDatabase(path, key);
  final writer = ScriptDatabaseContext(
    path: path,
    keyHex: key,
    sourceId: 'subscription',
    updatedAt: DateTime.utc(2026, 12, 1),
  ).open();
  try {
    writer.finish({'data': data, 'statistics': <String, Object?>{}});
  } finally {
    writer.close();
  }
  return ScriptDatabaseContext(
    path: path,
    keyHex: key,
    sourceId: 'subscription',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String subscription;
  late String repository;
  late String toolbox;
  final keyA = 'a' * 64;
  final keyB = 'b' * 64;
  final keyC = 'c' * 64;
  final commitSha = '1' * 40;
  final treeSha = '2' * 40;
  const maxUint64 = '18446744073709551615';

  setUpAll(() async {
    subscription = await File(
      'assets/content_source_templates/key_subscription.js',
    ).readAsString(encoding: utf8);
    repository = await File('assets/content_source_templates/repository.js')
        .readAsString(encoding: utf8);
    toolbox = await File('assets/subscription_sources/steamtoolbox.js')
        .readAsString(encoding: utf8);
    if (Platform.environment['FLUTTER_QJS_NEXT_LIBRARY'] != null) return;
    for (final mode in ['Release', 'Debug', 'Profile']) {
      final library = File(
        'build/windows/x64/runner/$mode/flutter_qjs_next_plugin.dll',
      );
      if (library.existsSync()) {
        DynamicLibrary.open(library.absolute.path);
        break;
      }
    }
  });

  test('subscription normalizes data without rounding uint64 tokens', () async {
    final database = await _subscriptionDatabase({
      'depotKeys': {'1': keyA, '4': keyC},
      'appTokens': {'440': '1', '441': '2'},
    });
    final result = await const QuickJsManifestRunner().invoke(
      script: subscription,
      function: 'update',
      params: {
        'depotKeysUrl': 'https://fixtures.invalid/depotkeys.json',
        'tokenKeysUrl': 'https://fixtures.invalid/appaccesstokens.json',
      },
      database: ScriptDatabaseContext(
        path: database.path,
        keyHex: database.keyHex,
        sourceId: database.sourceId,
        updatedAt: DateTime.utc(2026, 12, 2),
      ),
      request: (payload) async {
        final url = payload['url'] as String;
        if (url.endsWith('/depotkeys.json')) {
          return _text(
            jsonEncode({
              '1': keyA.toUpperCase(),
              '2': keyB,
              'bad': keyC,
              '3': 'invalid-key',
            }),
          );
        }
        expect(url, 'https://fixtures.invalid/appaccesstokens.json');
        return _text('''
          {"440": $maxUint64, "0": "000000000000000f", "442": "+9",
           "443": false, "444": "18446744073709551616"}
        ''');
      },
      log: (_) {},
    ) as Map;
    expect(result, isNot(contains('data')));
    expect(result['statistics'], {
      'depotKeys': {
        'total': 2,
        'added': 1,
        'removed': 1,
        'changed': 0,
        'skipped': 2,
      },
      'appTokens': {
        'total': 3,
        'added': 2,
        'removed': 1,
        'changed': 1,
        'skipped': 2,
      },
    });
    final reader = database.open();
    try {
      expect(reader.snapshot(), {
        'depotKeys': {'1': keyA, '2': keyB},
        'appTokens': {'0': '15', '440': maxUint64, '442': '9'},
      });
    } finally {
      reader.close();
    }
    final projection = await const QuickJsManifestRunner().invoke(
      script: subscription,
      function: 'query',
      params: const {},
      database: database,
      environment: {
        'input': {
          'depotIds': [2],
          'appIds': [440],
        },
      },
      request: (_) async => fail('A cached query must not make HTTP requests'),
      log: (_) {},
    );
    expect(projection, {
      'depotKeys': {'2': keyB},
      'appTokens': {'440': maxUint64},
    });
  });

  test(
    'subscription rejects damaged persisted data during complete queries',
    () async {
      for (final data in [
        {
          'depotKeys': {'1': 'invalid'},
          'appTokens': {'440': '1'},
        },
        {
          'depotKeys': {'1': keyA},
          'appTokens': {'440': '18446744073709551616'},
        },
        {
          'depotKeys': {'01': keyA, '1': keyB},
          'appTokens': {'440': '1'},
        },
      ]) {
        final database = await _subscriptionDatabase(data);
        final result = await const QuickJsManifestRunner().invoke(
          script: subscription,
          function: 'query',
          params: const {},
          database: database,
          host: (_, _) async =>
              fail('A cached query must not access Steam metadata'),
          request: (_) async =>
              fail('A cached query must not make HTTP requests'),
          log: (_) {},
        ) as Map;
        expect(result['errorKind'], 'invalid_response');
        expect(result, isNot(contains('depotKeys')));
        expect(result, isNot(contains('appTokens')));
      }
    },
  );

  test(
    'subscription generates selected DLC Lua through the Steam host',
    () async {
      final requests = <int>[];
      final database = await _subscriptionDatabase({
        'depotKeys': {'100': keyA, '101': keyB, '102': keyC},
        'appTokens': {'440': maxUint64, '502': '9'},
      });
      final result = await const QuickJsManifestRunner().invoke(
        script: subscription,
        function: 'download',
        params: const {'appid': 440},
        database: database,
        environment: {
          'input': {
            'dlcIds': [502],
            'pinManifests': true,
            'refreshMetadata': true,
          },
        },
        host: (operation, arguments) async {
          expect(operation, 'steam.appInfo');
          expect(arguments['refresh'], isTrue);
          final appId = arguments['appId'] as int;
          requests.add(appId);
          expect(arguments['accessToken'], appId == 440 ? maxUint64 : '9');
          Map<String, Object?> depot(
            int id,
            String name,
            int? dlcId,
            String gid,
          ) => {
            'depotId': id,
            'appId': appId,
            'name': name,
            'dlcAppId': dlcId,
            'manifestGid': gid,
            'hasContent': true,
          };
          return {
            'appId': appId,
            'name': appId == 440 ? 'Main game' : 'Extra',
            'dlcAppIds': appId == 440 ? [501, 502] : <int>[],
            'depots': appId == 440
                ? [
                    depot(100, 'Base\ngame', null, maxUint64),
                    depot(101, 'Unselected', 501, '3'),
                    depot(102, 'Selected', 502, '4'),
                    depot(103, 'Missing', null, '5'),
                  ]
                : [depot(102, 'Selected', 502, '4')],
          };
        },
        request: (_) async =>
            fail('The script must use the Steam metadata host'),
        log: (_) {},
      ) as Map;
      expect(requests, [440, 502]);
      expect(result['filename'], '440.lua');
      expect(result['content'], '''
-- Generated by FlSteamLua from a local key cache.
addappid(440) -- Main game
addtoken(440, "$maxUint64")
addappid(100, 1, "$keyA") -- Base game
setManifestid(100,"$maxUint64",0)
addappid(102, 1, "$keyC") -- Selected
setManifestid(102,"4",0)
addappid(502) -- Extra
addtoken(502, "9")
''');
      expect(result['logs'], ['Depots without keys: 103']);
    },
  );

  test(
    'database scripts fail only for missing selected DLC content depots',
    () async {
      final database = await _subscriptionDatabase({
        'depotKeys': {'999': keyA},
        'appTokens': {'440': '1'},
      });
      for (final script in [subscription, toolbox]) {
        for (final scenario in [
          (depotId: 101, hasContent: true, fails: true),
          (depotId: 101, hasContent: false, fails: false),
          (depotId: 100, hasContent: true, fails: false),
        ]) {
          final result = await const QuickJsManifestRunner().invoke(
            script: script,
            function: 'download',
            params: const {'appid': 440},
            database: database,
            environment: const {
              'input': {
                'dlcIds': [501],
              },
            },
            host: (operation, arguments) async {
              expect(operation, 'steam.appInfo');
              final appId = arguments['appId'] as int;
              return {
                'appId': appId,
                'name': appId == 440 ? 'Main game' : 'DLC',
                'dlcAppIds': appId == 440 ? [501] : <int>[],
                'depots': [
                  {
                    'depotId': appId == 440 ? 100 : scenario.depotId,
                    'appId': appId,
                    'name': 'Depot',
                    'dlcAppId': null,
                    'manifestGid': null,
                    'hasContent': appId == 440 || scenario.hasContent,
                  },
                ],
              };
            },
            request: (_) async => fail('Download must use the local database'),
            log: (_) {},
          ) as Map;
          if (scenario.fails) {
            expect(result['errorKind'], 'not_found');
            expect(result['error'], contains('501'));
            expect(result['error'], contains('101'));
            expect(result, isNot(contains('content')));
          } else {
            expect(result, isNot(contains('error')));
            expect(result['content'], contains('addappid(501)'));
          }
        }
      }
    },
  );

  Future<Map<String, dynamic>> fetchRepository({
    required List<Map<String, Object?>> files,
    required List<String> capabilities,
    required List<Map<String, dynamic>> requests,
    bool truncated = false,
  }) async => await const QuickJsManifestRunner().invoke(
    script: repository,
    function: 'download',
    params: {
      'appid': 440,
      'repository': 'fixtures/repository',
      'token': 'fixture-token',
      'requestedCapabilities': capabilities,
    },
    request: (payload) async {
      requests.add(payload);
      final options = payload['options'] as Map;
      expect(
        (options['headers'] as Map)['Authorization'],
        'Bearer fixture-token',
      );
      final url = payload['url'] as String;
      if (url ==
          'https://api.github.com/repos/fixtures/repository/branches/440') {
        return _text(
          jsonEncode({
            'commit': {
              'sha': commitSha,
              'commit': {
                'tree': {'sha': treeSha},
              },
            },
          }),
        );
      }
      if (url ==
          'https://api.github.com/repos/fixtures/repository/git/trees/$treeSha?recursive=1') {
        return _text(jsonEncode({'truncated': truncated, 'tree': files}));
      }
      expect(
        url,
        startsWith(
          'https://raw.githubusercontent.com/fixtures/repository/$commitSha/',
        ),
      );
      if (url.endsWith('/key.vdf')) {
        return _text(
          '"depots" { "42" { "DecryptionKey" "${keyA.toUpperCase()}" } }',
        );
      }
      if (url.endsWith('.lua')) return _text('addappid(440)\n');
      expect(options['responseType'], 'base64');
      return {
        ..._text(''),
        'base64': base64Encode([1, 2, 3]),
      };
    },
    log: (_) {},
  ) as Map<String, dynamic>;

  test('repository derives Lua and pins without downloading manifest files', () async {
    final requests = <Map<String, dynamic>>[];
    final result = await fetchRepository(
      files: [
        {'type': 'blob', 'path': 'key.vdf'},
        {'type': 'blob', 'path': '42_$maxUint64.manifest'},
        {'type': 'blob', 'path': 'README.md'},
      ],
      capabilities: ['lua', 'manifestIds'],
      requests: requests,
    );
    expect(requests.map((request) => request['url']), [
      'https://api.github.com/repos/fixtures/repository/branches/440',
      'https://api.github.com/repos/fixtures/repository/git/trees/$treeSha?recursive=1',
      'https://raw.githubusercontent.com/fixtures/repository/$commitSha/key.vdf',
    ]);
    expect(result['manifestPins'], [
      {'depotId': 42, 'manifestId': maxUint64},
    ]);
    expect((result['artifacts'] as List).single, {
      'filename': '440.lua',
      'capability': 'lua',
      'encoding': 'text',
      'content':
          '''
-- Generated by FlSteamLua from a repository.
addappid(440)
addappid(42, 1, "$keyA")
--setManifestid(42,"$maxUint64",0)
''',
    });
  });

  test('repository prefers existing Lua and downloads only requested artifacts', () async {
    for (final capabilities in [
      ['lua', 'manifestFiles'],
      ['manifestFiles'],
      ['manifestIds'],
    ]) {
      final requests = <Map<String, dynamic>>[];
      final result = await fetchRepository(
        files: [
          {'type': 'blob', 'path': '440.lua'},
          {'type': 'blob', 'path': 'key.vdf'},
          {'type': 'blob', 'path': 'manifests/42_$maxUint64.manifest'},
        ],
        capabilities: capabilities,
        requests: requests,
      );
      final artifactNames = (result['artifacts'] as List).map(
        (artifact) => (artifact as Map)['filename'],
      );
      expect(artifactNames, [
        if (capabilities.contains('lua')) '440.lua',
        if (capabilities.contains('manifestFiles')) '42_$maxUint64.manifest',
      ]);
      expect(
        result['manifestPins'],
        capabilities.contains('manifestIds')
            ? [
                {'depotId': 42, 'manifestId': maxUint64},
              ]
            : <Object>[],
      );
      final rawRequests = requests
          .skip(2)
          .map((request) => request['url'] as String);
      expect(rawRequests, [
        if (capabilities.contains('lua'))
          'https://raw.githubusercontent.com/fixtures/repository/$commitSha/440.lua',
        if (capabilities.contains('manifestFiles'))
          'https://raw.githubusercontent.com/fixtures/repository/$commitSha/manifests/42_$maxUint64.manifest',
      ]);
    }
  });

  test(
    'repository rejects incomplete trees and paths that escape the branch',
    () async {
      for (final path in ['../440.lua', '440.lua']) {
        final requests = <Map<String, dynamic>>[];
        final result = await fetchRepository(
          files: [
            {'type': 'blob', 'path': path},
          ],
          capabilities: ['lua'],
          truncated: path == '440.lua',
          requests: requests,
        );
        expect(result['errorKind'], 'invalid_response');
        expect(result, isNot(contains('artifacts')));
        expect(requests, hasLength(2));
      }
    },
  );

  test('repository selects matching or unique Lua without guessing among games', () async {
    final scenarios = [
      (paths: ['440.lua', '115.lua', 'key.vdf'], rawPath: '440.lua'),
      (paths: ['release.lua'], rawPath: 'release.lua'),
      (paths: ['115.lua', '116.lua', 'key.vdf'], rawPath: 'key.vdf'),
      (paths: ['115.lua', '116.lua'], rawPath: null),
    ];
    for (final scenario in scenarios) {
      final requests = <Map<String, dynamic>>[];
      final result = await fetchRepository(
        files: [
          for (final path in scenario.paths) {'type': 'blob', 'path': path},
        ],
        capabilities: ['lua'],
        requests: requests,
      );
      if (scenario.rawPath == null) {
        expect(result['errorKind'], 'not_found');
        expect(result, isNot(contains('artifacts')));
        expect(requests, hasLength(2));
      } else {
        expect(requests, hasLength(3));
        expect(
          requests.last['url'],
          'https://raw.githubusercontent.com/fixtures/repository/$commitSha/${scenario.rawPath}',
        );
        final artifact = (result['artifacts'] as List).single as Map;
        expect(artifact['filename'], '440.lua');
        expect(artifact['content'], contains('addappid(440)\n'));
        if (scenario.rawPath == 'key.vdf') {
          expect(artifact['content'], contains('addappid(42, 1, "$keyA")'));
        }
      }
    }
  });

  test(
    'repository isolates existing Lua and files from unrequested pin conflicts',
    () async {
      for (final capabilities in [
        ['lua'],
        ['manifestFiles'],
        ['lua', 'manifestFiles'],
        ['manifestIds'],
      ]) {
        final requests = <Map<String, dynamic>>[];
        final result = await fetchRepository(
          files: [
            {'type': 'blob', 'path': '440.lua'},
            {'type': 'blob', 'path': '42_1.manifest'},
            {'type': 'blob', 'path': '42_2.manifest'},
          ],
          capabilities: capabilities,
          requests: requests,
        );
        if (capabilities.contains('manifestIds')) {
          expect(result['errorKind'], 'invalid_response');
          expect(requests, hasLength(2));
          continue;
        }
        expect(result, isNot(contains('error')));
        expect(result['manifestPins'], isEmpty);
        expect(
          (result['artifacts'] as List).map(
            (artifact) => (artifact as Map)['filename'],
          ),
          [
            if (capabilities.contains('lua')) '440.lua',
            if (capabilities.contains('manifestFiles')) ...[
              '42_1.manifest',
              '42_2.manifest',
            ],
          ],
        );
        expect(
          requests,
          hasLength(
            2 +
                (capabilities.contains('lua') ? 1 : 0) +
                (capabilities.contains('manifestFiles') ? 2 : 0),
          ),
        );
      }
    },
  );
}
