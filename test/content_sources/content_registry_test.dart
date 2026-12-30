import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_registry.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_parser.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:fl_steam_lua/features/manifests/manifest_source_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Secrets implements SecretValueStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _Runner implements ManifestScriptRunner {
  Object? output;
  Map<String, Object?>? params;
  @override
  Future<Object?> invoke({
    required String script,
    required String function,
    required Map<String, Object?> params,
    required ManifestRequestHandler request,
    required void Function(String) log,
    Map<String, Object?> environment = const {},
    TaskContext? task,
    ManifestHostHandler? host,
    ScriptDatabaseContext? database,
  }) async {
    if (function == 'authorization') return {'authorized': false};
    this.params = params;
    return output;
  }
}

const _databaseScript = '''
// @id imported
// @type database
// @name Imported database
// @provides lua
// @param endpoint type=text default="https://fixtures.invalid/data"
async function update(ctx) { return {}; }
async function query(ctx) { return {}; }
async function download(ctx) { return {}; }
''';

const _queryScript = '''
// @id imported
// @type query
// @name Imported query
// @provides lua
async function download(ctx) { return {}; }
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'capability declarations distinguish Lua, IDs, files, codes and defaults',
    () {
      const prefix = '// @id fixture\n// @type query\n';
      expect(ManifestScriptParser.parse(prefix).capabilities, {
        ContentCapability.manifestFiles,
      });
      expect(
        ManifestScriptParser.parse('$prefix// @provides lua').capabilities,
        {ContentCapability.lua},
      );
      expect(
        ManifestScriptParser.parse(
          '$prefix// @provides lua,manifest\n'
          '// @manifest-types ids,files,codes',
        ).capabilities,
        ContentCapability.values.toSet(),
      );
      for (final declaration in [
        '// @provides manifest',
        '// @provides lua\n// @manifest-types files',
        '// @provides other',
        '// @provides manifest\n// @manifest-types something',
        '// @provides lua\n// @provides manifest',
        '// @manifest-types ids',
      ]) {
        expect(
          () => ManifestScriptParser.parse('$prefix$declaration'),
          throwsFormatException,
        );
      }
    },
  );

  late Directory directory;
  late SettingsStore settings;
  late KeyCacheService subscriptions;
  late ManifestSourceService scripts;
  late ContentSourceRegistry registry;
  late _Runner runner;
  late MockClient client;
  var downloadedScript = '';
  var templateLineEnding = '\n';
  Future<String> loadAsset(String path) async {
    final text = await File(path).readAsString(encoding: utf8);
    return path.startsWith('assets/content_source_templates/')
        ? text.replaceAll('\r\n', '\n').replaceAll('\n', templateLineEnding)
        : text;
  }

  setUp(() async {
    templateLineEnding = '\n';
    directory = await Directory.systemTemp.createTemp('fl-content-registry-');
    final paths = AppPaths(directory.path);
    settings = SettingsStore(paths);
    subscriptions = KeyCacheService(
      paths: paths,
      settings: settings,
      assetLoader: loadAsset,
      protect: (text) => text,
      unprotect: (text) => text,
    );
    runner = _Runner();
    downloadedScript = '';
    client = MockClient(
      (request) async => http.Response(downloadedScript, 200),
    );
    scripts = ManifestSourceService(
      paths: paths,
      settings: settings,
      runner: runner,
      secrets: _Secrets(),
      client: client,
      assetLoader: loadAsset,
    );
    registry = ContentSourceRegistry(
      manifests: scripts,
      keyCache: subscriptions,
      settings: settings,
      assetLoader: loadAsset,
    );
    await registry.initialize();
  });
  tearDown(() async {
    registry.dispose();
    scripts.dispose();
    client.close();
    await subscriptions.shutdown();
    subscriptions.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  test('Liushuile is a built-in Lua source awaiting browser authorization', () {
    final source = registry.source('script:liushuile');
    expect(source.name, '听雨的蛙云清单');
    expect(source.kind, ContentSourceKind.query);
    expect(source.builtIn, isTrue);
    expect(source.capabilities, {ContentCapability.lua});
    expect(source.configurationComplete, isFalse);
    final definition = scripts.sources.singleWhere(
      (value) => value.id == 'liushuile',
    );
    expect(definition.parameters.map((parameter) => parameter.key), ['appid']);
    expect(registry.authorizationFor(source.id), isNotNull);
    expect(registry.authorizationFor(source.id)!.authorized, isFalse);
  });

  test('public web sources are registered with their actual capabilities', () {
    final capabilities = <String, Set<ContentCapability>>{
      'trionine': {ContentCapability.lua, ContentCapability.manifestFiles},
      'steamtoolsapp': {ContentCapability.lua},
      'maniluahub': {ContentCapability.lua},
    };
    for (final entry in capabilities.entries) {
      final source = registry.source('script:${entry.key}');
      expect(source.kind, ContentSourceKind.query);
      expect(source.builtIn, isTrue);
      expect(source.name, isNotEmpty);
      expect(source.capabilities, entry.value);
      expect(source.enabled, isTrue);
      expect(source.configurationComplete, isTrue);
      expect(registry.authorizationFor(source.id), isNull);
      final definition = scripts.sources.singleWhere(
        (value) => value.id == entry.key,
      );
      expect(definition.parameters.map((parameter) => parameter.key), [
        'appid',
      ]);
    }
    expect(registry.source('script:manifesthub2').capabilities, {
      ContentCapability.manifestFiles,
    });
  });

  test('file and URL imports route both explicit source types', () async {
    for (final entry in {
      ContentSourceKind.database: _databaseScript,
      ContentSourceKind.query: _queryScript,
    }.entries) {
      final fixture = File('${directory.path}/${entry.key.name}.js');
      await fixture.writeAsString(entry.value, encoding: utf8);
      final imported = await registry.importScriptFile(fixture);
      final namespace = entry.key == ContentSourceKind.database
          ? 'subscription'
          : 'script';
      expect(imported.id, '$namespace:imported');
      expect(imported.kind, entry.key);
      expect(imported.capabilities, {ContentCapability.lua});

      downloadedScript = entry.value.replaceFirst('@id imported', '@id remote');
      final remote = await registry.importScriptUrl(
        'https://fixtures.invalid/${entry.key.name}.js',
      );
      expect(remote.id, '$namespace:remote');
      expect(remote.kind, entry.key);
    }
    final database = subscriptions.subscriptions.singleWhere(
      (source) => source.id == 'imported',
    );
    expect(database.script, _databaseScript);
    expect(database.values, isEmpty);
    expect(subscriptions.parametersFor(database), {
      'endpoint': 'https://fixtures.invalid/data',
    });
    expect(scripts.scriptFor('imported'), _queryScript);
    expect(await scripts.scriptFileFor('remote').exists(), isTrue);
  });

  test(
    'concurrent duplicate imports reject without overwriting either type',
    () async {
      final fixture = File('${directory.path}/duplicate.js');
      for (final script in [_databaseScript, _queryScript]) {
        await fixture.writeAsString(script, encoding: utf8);
        final first = registry.importScriptFile(fixture);
        final duplicate = expectLater(
          registry.importScriptFile(fixture),
          throwsFormatException,
        );
        await first;
        await duplicate;
      }
      expect(
        registry.sources.where((source) => source.id.endsWith(':imported')),
        hasLength(2),
      );
      expect(
        subscriptions.subscriptions
            .singleWhere((source) => source.id == 'imported')
            .script,
        _databaseScript,
      );
      expect(scripts.scriptFor('imported'), _queryScript);
    },
  );

  test(
    'blank and configured templates create independent ordinary sources',
    () async {
      for (final lineEnding in ['\n', '\r\n']) {
        templateLineEnding = lineEnding;
        for (final entry in {
          'database': ContentSourceKind.database,
          'query': ContentSourceKind.query,
          'key_subscription': ContentSourceKind.database,
          'repository': ContentSourceKind.query,
        }.entries) {
          final asset = 'assets/content_source_templates/${entry.key}.js';
          final first = await registry.createFromTemplate(
            asset,
            name: 'Custom ${entry.key}',
          );
          final second = await registry.createFromTemplate(asset);
          expect(first.kind, entry.value);
          expect(second.kind, entry.value);
          expect(first.id, isNot(second.id));
          expect(first.name, 'Custom ${entry.key}');
          expect(first.builtIn, isFalse);
          expect(second.builtIn, isFalse);
          expect(registry.source(first.id).name, first.name);
          await registry.remove(first.id);
          expect(
            registry.sources.any((source) => source.id == first.id),
            isFalse,
          );
          expect(registry.source(second.id).id, second.id);
        }
      }
    },
  );

  test(
    'template names reject metadata injection without adding a source',
    () async {
      final count = registry.sources.length;
      for (final asset in ['database', 'query']) {
        await expectLater(
          registry.createFromTemplate(
            'assets/content_source_templates/$asset.js',
            name: 'Injected\n// @type query',
          ),
          throwsFormatException,
        );
      }
      expect(registry.sources, hasLength(count));
    },
  );

  test(
    'source identity is namespaced and script enabled state persists',
    () async {
      final fixture = File('${directory.path}/fixture.js');
      await fixture.writeAsString(
        '// @id default\n// @type query\n// @provides lua',
        encoding: utf8,
      );
      await scripts.importScript(fixture);
      expect(
        registry.source('subscription:default').kind,
        ContentSourceKind.database,
      );
      expect(registry.source('script:default').kind, ContentSourceKind.query);
      await registry.setEnabled('script:default', false);
      expect(registry.source('script:default').enabled, isFalse);
      await settings.load();
      expect(registry.source('script:default').enabled, isFalse);
      expect(registry.source('subscription:default').enabled, isTrue);
      await expectLater(
        registry.fetch(
          'script:default',
          440,
          requestedCapabilities: {ContentCapability.lua},
        ),
        throwsStateError,
      );
      await registry.remove('script:default');
      expect(
        registry.sources.any((source) => source.id == 'script:default'),
        isFalse,
      );
      expect(
        subscriptions.subscriptions.any((source) => source.id == 'default'),
        isTrue,
      );
    },
  );

  test('DLC key-cache access uses unified subscription identities', () async {
    expect(
      registry.keyCacheSources.map((source) => source.id),
      contains('subscription:default'),
    );
    final cache = await registry.readKeyCache('subscription:default');
    expect(cache.depotKeys, isEmpty);
    expect(await registry.hasKeyCache('subscription:default'), isFalse);
    final key = List.filled(64, 'a').join();
    final keyFile = File('${directory.path}/data/key-cache-db-key.dpapi');
    final keyHex =
        (jsonDecode(await keyFile.readAsString(encoding: utf8)) as Map)['key']
            as String;
    final session = ScriptDatabaseContext(
      path: '${directory.path}/cache/key-subscriptions/content.sqlite',
      keyHex: keyHex,
      sourceId: 'default',
      updatedAt: DateTime.utc(2026, 12, 1),
    ).open();
    const changes = {
      'total': 2,
      'added': 0,
      'removed': 0,
      'changed': 0,
      'skipped': 0,
    };
    try {
      session.finish({
        'data': {
          'depotKeys': {'101': key, '102': key},
          'appTokens': {'100': '123', '200': '456'},
        },
        'statistics': {'depotKeys': changes, 'appTokens': changes},
      });
    } finally {
      session.close();
    }
    expect(await registry.hasKeyCache('subscription:default'), isTrue);
    final depots = await registry.readKeyCache(
      'subscription:default',
      depotIds: [101],
    );
    expect(depots.depotKeys, {101: key});
    expect(depots.appTokens, isEmpty);
    final tokens = await registry.readKeyCache(
      'subscription:default',
      appIds: [200],
    );
    expect(tokens.depotKeys, isEmpty);
    expect(tokens.appTokens, {200: '456'});
    final full = await registry.readKeyCache('subscription:default');
    expect(full.depotKeys, {101: key, 102: key});
    expect(full.appTokens, {100: '123', 200: '456'});
    expect(() => registry.readKeyCache('script:luatools'), throwsArgumentError);
    expect(() => registry.hasKeyCache('script:luatools'), throwsArgumentError);
  });

  test('structured pins retain exact 64-bit IDs and requested capabilities reach scripts', () async {
    final fixture = File('${directory.path}/fixture.js');
    await fixture.writeAsString(
      '// @id ids\n// @type query\n// @provides manifest\n// @manifest-types ids',
    );
    await scripts.importScript(fixture);
    runner.output = {
      'manifestPins': [
        {'depotId': 441, 'manifestId': '18446744073709551615'},
      ],
    };
    final payload = await registry.fetch(
      'script:ids',
      440,
      requestedCapabilities: {ContentCapability.manifestIds},
    );
    expect(payload.pins.single.manifestId, '18446744073709551615');
    expect(payload.pins.single.sourceId, 'script:ids');
    expect(runner.params!['requestedCapabilities'], ['manifestIds']);
    await expectLater(
      registry.fetch(
        'script:ids',
        440,
        requestedCapabilities: {ContentCapability.lua},
      ),
      throwsStateError,
    );
    for (final invalid in [42, '18446744073709551616', '-1', '0']) {
      runner.output = {
        'manifestPins': [
          {'depotId': 441, 'manifestId': invalid},
        ],
      };
      await expectLater(
        registry.fetch(
          'script:ids',
          440,
          requestedCapabilities: {ContentCapability.manifestIds},
        ),
        throwsA(isA<ManifestSourceException>()),
      );
    }
  });

  test(
    'manifest files receive exact target IDs in the script context',
    () async {
      final fixture = File('${directory.path}/files.js');
      await fixture.writeAsString(
        '// @id files\n// @type query\n// @provides manifest\n// @manifest-types files',
      );
      await scripts.importScript(fixture);
      runner.output = {
        'filename': '441_9007199254740993.manifest',
        'content': 'AA==',
        'encoding': 'base64',
        'capability': 'manifestFiles',
      };

      await registry.fetch(
        'script:files',
        440,
        requestedCapabilities: {ContentCapability.manifestFiles},
        manifestPins: const [
          ManifestPin(
            depotId: 441,
            manifestId: '9007199254740993',
            sourceId: 'script:lua',
          ),
          ManifestPin(
            depotId: 442,
            manifestId: '18446744073709551615',
            sourceId: 'script:lua',
          ),
        ],
      );

      expect(runner.params!['appid'], 440);
      expect(runner.params!['requestedCapabilities'], ['manifestFiles']);
      expect(runner.params!['manifestPins'], [
        {'depotId': 441, 'manifestId': '9007199254740993'},
        {'depotId': 442, 'manifestId': '18446744073709551615'},
      ]);
    },
  );

  test('content sources can return kernel manifest request codes', () async {
    final fixture = File('${directory.path}/request-codes.js');
    await fixture.writeAsString(
      '// @id request-codes\n'
      '// @type query\n'
      '// @provides manifest\n'
      '// @manifest-types codes',
    );
    await scripts.importScript(fixture);
    runner.output = {
      'manifestRequestCodes': [
        {
          'depotId': 441,
          'manifestId': '9007199254740993',
          'requestCode': '18446744073709551615',
        },
      ],
    };
    final payload = await registry.fetch(
      'script:request-codes',
      440,
      requestedCapabilities: {ContentCapability.manifestRequestCodes},
    );
    expect(payload.requestCodes.single.depotId, 441);
    expect(payload.requestCodes.single.manifestId, '9007199254740993');
    expect(payload.requestCodes.single.requestCode, '18446744073709551615');
    expect(payload.requestCodes.single.sourceId, 'script:request-codes');
  });

  test(
    'script can return Lua and manifests together without losing logs',
    () async {
      final fixture = File('${directory.path}/fixture.js');
      await fixture.writeAsString(
        '// @id combined\n// @type query\n// @provides lua,manifest\n// @manifest-types files',
      );
      await scripts.importScript(fixture);
      runner.output = {
        'artifacts': [
          {
            'filename': '440.lua',
            'content': 'addappid(440)',
            'capability': 'lua',
          },
          {
            'filename': '441_12.manifest',
            'content': 'AA==',
            'encoding': 'base64',
            'capability': 'manifestFiles',
          },
        ],
      };
      final payload = await registry.fetch(
        'script:combined',
        440,
        requestedCapabilities: {
          ContentCapability.lua,
          ContentCapability.manifestFiles,
        },
      );
      expect(payload.artifacts.map((value) => value.filename), [
        '440.lua',
        '441_12.manifest',
      ]);
      expect(payload.artifacts.map((value) => value.capability), [
        ContentCapability.lua,
        ContentCapability.manifestFiles,
      ]);
      expect(
        payload.artifacts.every((value) => value.sourceId == 'script:combined'),
        isTrue,
      );
    },
  );
}
