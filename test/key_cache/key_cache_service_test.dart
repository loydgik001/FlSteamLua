import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/script_database.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/content_sources/content_models.dart';
import 'package:fl_steam_lua/features/manifests/manifest_models.dart';
import 'package:fl_steam_lua/features/steam_protocol/app_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

String protect(String value) => base64Encode(utf8.encode(value));
String unprotect(String value) => utf8.decode(base64Decode(value));
String key(String character) => List.filled(64, character).join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String subscriptionScript;
  late KeyCacheSubscription custom;
  setUpAll(() async {
    if (Platform.environment['FLUTTER_QJS_NEXT_LIBRARY'] == null) {
      for (final mode in ['Release', 'Debug', 'Profile']) {
        final file = File(
          'build/windows/x64/runner/$mode/flutter_qjs_next_plugin.dll',
        );
        if (file.existsSync()) {
          DynamicLibrary.open(file.absolute.path);
          break;
        }
      }
    }
    subscriptionScript = await File(
      'assets/content_source_templates/key_subscription.js',
    ).readAsString(encoding: utf8);
  });
  String lua(ContentSourcePayload payload) =>
      utf8.decode(payload.artifacts.single.bytes);
  late Directory directory;
  late AppPaths paths;
  late SettingsStore settings;
  final services = <KeyCacheService>[];
  var invalidTokens = false;
  var networkCalls = 0;
  String? depotPayload;
  String? tokenPayload;

  KeyCacheService service({
    KeyCacheMetadataLoader? loader,
    PicsAppInfoLoader? picsLoader,
    Future<String> Function(String)? assetLoader,
    String Function(String)? decryptConfiguration,
    DateTime Function()? now,
  }) {
    final value = KeyCacheService(
      paths: paths,
      settings: settings,
      assetLoader:
          assetLoader ?? (path) => File(path).readAsString(encoding: utf8),
      protect: protect,
      unprotect: decryptConfiguration ?? unprotect,
      metadataLoader: loader,
      picsLoader: picsLoader,
      now: now,
      httpClient: MockClient((request) async {
        networkCalls++;
        return http.Response(
          request.url.path.endsWith('depotkeys.json')
              ? depotPayload ??
                    jsonEncode({'10': key('a'), '11': key('b'), '31': key('c')})
              : tokenPayload ??
                    (invalidTokens
                        ? '{"10":"not-a-token"}'
                        : '{"10":"18446744073709551615"}'),
          200,
        );
      }),
    );
    services.add(value);
    return value;
  }

  Future<void> disableBundledSources(KeyCacheService cache) async {
    for (final source in cache.subscriptions.where(
      (source) => source.builtIn,
    )) {
      await cache.upsert(source.copyWith(enabled: false));
    }
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fl-key-cache-');
    paths = AppPaths(directory.path);
    settings = SettingsStore(paths);
    invalidTokens = false;
    networkCalls = 0;
    depotPayload = null;
    tokenPayload = null;
    custom = KeyCacheSubscription(
      id: 'custom',
      name: 'Fixture source',
      script: subscriptionScript,
      values: const {
        'depotKeysUrl': 'https://fixtures.invalid/depotkeys.json?token=secret',
        'tokenKeysUrl': 'https://fixtures.invalid/appaccesstokens.json',
      },
      intervalHours: 12,
    );
  });

  tearDown(() async {
    for (final service in services) {
      await service.shutdown();
      service.dispose();
    }
    services.clear();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  Future<String> databaseKey() async {
    final file = File(paths.file('data/key-cache-db-key.dpapi'));
    if (await file.exists()) {
      return (jsonDecode(unprotect(await file.readAsString(encoding: utf8)))
              as Map)['key']
          as String;
    }
    const value =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    await file.parent.create(recursive: true);
    await file.writeAsString(
      protect(jsonEncode({'key': value})),
      encoding: utf8,
    );
    return value;
  }

  Future<void> writeData(String sourceId, Map<String, dynamic> data) async {
    final path = paths.file('cache/key-subscriptions/content.sqlite');
    final keyHex = await databaseKey();
    if (!await File(path).exists()) initializeScriptDatabase(path, keyHex);
    final session = ScriptDatabaseContext(
      path: path,
      keyHex: keyHex,
      sourceId: sourceId,
      updatedAt: DateTime.utc(2026, 12, 1),
    ).open();
    Map<String, Object> changes(String collection) => {
      'total': data[collection] is Map ? (data[collection] as Map).length : 0,
      'added': 0,
      'removed': 0,
      'changed': 0,
      'skipped': 0,
    };
    try {
      session.finish({
        'data': data,
        'statistics': {
          'depotKeys': changes('depotKeys'),
          'appTokens': changes('appTokens'),
        },
      });
    } finally {
      session.close();
    }
  }

  Future<({Map<String, Object?> data, ScriptDatabaseState? state})> storedData(
    String sourceId,
  ) async {
    final session = ScriptDatabaseContext(
      path: paths.file('cache/key-subscriptions/content.sqlite'),
      keyHex: await databaseKey(),
      sourceId: sourceId,
    ).open();
    try {
      return (data: session.snapshot(), state: session.state);
    } finally {
      session.close();
    }
  }

  test(
    'defaults load scripts without network or a fabricated database',
    () async {
      final cache = service();
      await cache.load();
      expect(cache.subscriptions.map((source) => source.id), [
        'default',
        'steam-toolbox',
      ]);
      expect(
        cache.subscriptions.every((source) => source.script.isNotEmpty),
        isTrue,
      );
      expect(
        cache.subscriptions
            .singleWhere((source) => source.id == 'steam-toolbox')
            .name,
        'SteamToolbox',
      );
      expect((await cache.readCache('default')).depotKeys, isEmpty);
      expect(networkCalls, 0);
    },
  );

  test('per-source script parameters and custom text persist', () async {
    final cache = service();
    final changed = custom.copyWith(
      script: '$subscriptionScript\n// customized\n',
    );
    await cache.upsert(changed);
    final restored = service();
    await restored.load();
    expect(restored.subscriptions.last.toJson(), changed.toJson());
    expect(networkCalls, 0);
  });

  test('database details read committed counts for disabled sources without creating data', () async {
    final cache = service();
    await cache.upsert(custom);
    final empty = await cache.databaseDetails(custom.id);
    expect(empty.hasDatabase, isFalse);
    expect(empty.totalRecords, 0);
    expect(empty.collections, isEmpty);
    expect(empty.lastUpdate, isNull);
    expect(await File(empty.path).exists(), isFalse);
    expect(
      await File(paths.file('data/key-cache-db-key.dpapi')).exists(),
      isFalse,
    );
    expect(networkCalls, 0);

    final update = await cache.update(custom.id);
    await writeData('unrelated-source', {
      'depotKeys': {'100': key('f')},
      'appTokens': {'100': '999'},
    });
    await cache.upsert(
      cache.subscriptions.last.copyWith(
        enabled: false,
        depotCount: 999,
        tokenCount: 999,
      ),
    );
    final requestsBefore = networkCalls;
    final details = await cache.databaseDetails(custom.id);
    expect(details.source.enabled, isFalse);
    expect(details.hasDatabase, isTrue);
    expect(details.revision, 1);
    expect(details.updatedAt, isNotNull);
    expect(details.totalRecords, 4);
    expect(details.collections.map((value) => value.name), [
      'appTokens',
      'depotKeys',
    ]);
    expect(details.collections.map((value) => value.recordCount), [1, 3]);
    expect(details.totalValueBytes, greaterThan(0));
    expect(details.fileBytes, await File(details.path).length());
    expect(details.lastUpdate!.depotKeys.total, update.depotKeys.total);
    expect(details.lastUpdate!.appTokens.added, update.appTokens.added);
    expect(networkCalls, requestsBefore);
  });

  test(
    'configured bundled sources load current scripts and retain settings',
    () async {
      final config = File(paths.file('data/key-cache-subscriptions.json'));
      await config.parent.create(recursive: true);
      const values = {
        'depotKeysUrl': 'https://fixtures.invalid/depotkeys.json',
        'tokenKeysUrl': 'https://fixtures.invalid/appaccesstokens.json',
      };
      final previous = protect(
        jsonEncode({
          'version': 2,
          'sources': [
            {
              'id': 'default',
              'name': 'Configured database',
              'script': subscriptionScript.replaceFirst(
                '// @type database',
                '// @type query',
              ),
              'values': values,
              'intervalHours': 7,
              'enabled': false,
            },
          ],
        }),
      );
      await config.writeAsString(previous, encoding: utf8);
      final cache = service();
      await cache.load();
      expect(cache.subscriptions.map((source) => source.id), [
        'default',
        'steam-toolbox',
      ]);
      expect(cache.subscriptions.every((source) => source.builtIn), isTrue);
      final configured = cache.subscriptions.first;
      expect(configured.name, 'Configured database');
      expect(configured.values, values);
      expect(configured.intervalHours, 7);
      expect(configured.enabled, isFalse);
      expect(configured.script, subscriptionScript);
      expect(cache.definitionFor(configured).kind, ContentSourceKind.database);
      expect(await config.readAsString(encoding: utf8), previous);
      expect(
        await File(paths.file('data/database-scripts/default.js')).exists(),
        isFalse,
      );
      expect(networkCalls, 0);
    },
  );

  test(
    'bundled overrides persist and restore without freezing settings or data',
    () async {
      var bundledScript = subscriptionScript;
      Future<String> loadAsset(String path) =>
          path.endsWith('/key_subscription.js')
          ? Future.value(bundledScript)
          : File(path).readAsString(encoding: utf8);
      final cache = service(assetLoader: loadAsset);
      await cache.load();
      await cache.upsert(
        cache.subscriptions.first.copyWith(
          name: 'Configured database',
          values: const {
            'depotKeysUrl': 'https://fixtures.invalid/depotkeys.json',
          },
          intervalHours: 9,
        ),
      );
      final override = File(paths.file('data/database-scripts/default.js'));
      expect(await override.exists(), isFalse);

      bundledScript = '$subscriptionScript\n// packaged revision two\n';
      final updated = service(assetLoader: loadAsset);
      await updated.load();
      expect(updated.subscriptions.first.script, bundledScript);
      final editedScript = '$bundledScript\n// explicit user edit\n';
      await updated.upsert(
        updated.subscriptions.first.copyWith(script: editedScript),
      );
      await updated.upsert(
        updated.subscriptions.first.copyWith(name: 'Renamed database'),
      );
      expect(await override.readAsString(encoding: utf8), editedScript);
      final persisted = jsonDecode(
        unprotect(
          await File(paths.file('data/key-cache-subscriptions.json'))
              .readAsString(encoding: utf8),
        ),
      ) as Map<String, dynamic>;
      expect(
        (persisted['sources'] as List)
            .whereType<Map<String, dynamic>>()
            .where(
              (source) =>
                  source['id'] == 'default' || source['id'] == 'steam-toolbox',
            )
            .every((source) => !source.containsKey('script')),
        isTrue,
      );
      await writeData('default', {
        'depotKeys': {'11': key('a')},
        'appTokens': {'10': '123'},
      });
      bundledScript = '$subscriptionScript\n// packaged revision three\n';
      final reloaded = service(assetLoader: loadAsset);
      await reloaded.load();
      final before = reloaded.subscriptions.first;
      expect(before.script, editedScript);
      expect(before.name, 'Renamed database');
      final databaseBefore = await storedData('default');
      await reloaded.restoreBuiltInScript('default');
      final restored = reloaded.subscriptions.first;
      expect(await override.exists(), isFalse);
      expect(restored.script, bundledScript);
      expect(restored.builtIn, isTrue);
      expect(restored.name, before.name);
      expect(restored.values, before.values);
      expect(restored.enabled, before.enabled);
      expect(restored.intervalHours, before.intervalHours);
      expect(restored.lastUpdated, before.lastUpdated);
      expect(restored.depotCount, before.depotCount);
      expect(restored.tokenCount, before.tokenCount);
      final databaseAfter = await storedData('default');
      expect(databaseAfter.data, databaseBefore.data);
      expect(databaseAfter.state!.revision, databaseBefore.state!.revision);
      expect(databaseAfter.state!.updatedAt, databaseBefore.state!.updatedAt);
      expect(networkCalls, 0);
    },
  );

  test(
    'a failed bundled load retries on the same service without partial sources',
    () async {
      var fail = true;
      final cache = service(
        assetLoader: (path) {
          if (fail && path.endsWith('/steamtoolbox.js')) {
            throw const FormatException('Fixture bundled asset failure');
          }
          return File(path).readAsString(encoding: utf8);
        },
      );
      await expectLater(cache.load(), throwsFormatException);
      expect(cache.subscriptions, isEmpty);
      fail = false;
      await cache.load();
      expect(cache.subscriptions.map((source) => source.id), [
        'default',
        'steam-toolbox',
      ]);
      await cache.load();
      expect(cache.subscriptions, hasLength(2));
      expect(networkCalls, 0);
    },
  );

  test(
    'bundled sources reject deletion while custom deletion persists',
    () async {
      final cache = service();
      await cache.load();
      for (final id in ['default', 'steam-toolbox']) {
        await expectLater(cache.remove(id), throwsStateError);
      }
      await cache.upsert(custom);
      await cache.remove(custom.id);
      final reloaded = service();
      await reloaded.load();
      expect(reloaded.subscriptions.map((source) => source.id), [
        'default',
        'steam-toolbox',
      ]);
      expect(reloaded.subscriptions.every((source) => source.builtIn), isTrue);
      expect(networkCalls, 0);
    },
  );

  test(
    'scripts own their database format, queries and generated content',
    () async {
      final cache = service();
      await cache.upsert(
        custom.copyWith(
          script:
              '''
// @id custom_database
// @type database
// @provides lua
async function update(ctx) {
  const existed = !!ctx.database.records;
  const changes = {total: 1, added: existed ? 0 : 1, removed: 0, changed: 0, skipped: 0};
  return {
    data: {records: [{id: 10, key: "${key('a')}", token: "18446744073709551615"}]},
    statistics: {depotKeys: changes, appTokens: changes}
  };
}
async function query(ctx) {
  const record = ctx.database.records[0];
  return {depotKeys: {[record.id]: record.key}, appTokens: {[record.id]: record.token}};
}
async function download(ctx) {
  const record = ctx.database.records[0];
  return {filename: ctx.params.appid + ".lua", encoding: 'base64', content: btoa('addappid(' + record.id + ',1,"' + record.key + '")\\n')};
}
''',
        ),
      );
      final first = await cache.update(custom.id);
      expect(first.depotKeys.added, 1);
      final view = await cache.readCache(custom.id);
      expect(view.depotKeys, {10: key('a')});
      expect(view.appTokens, {10: '18446744073709551615'});
      final payload = await cache.fetch(custom.id, 10, refreshMetadata: false);
      expect(lua(payload), 'addappid(10,1,"${key('a')}")\n');
      final stored = (await storedData(custom.id)).data;
      expect(stored.keys, ['records']);
      final second = await cache.update(custom.id);
      expect(second.depotKeys.added, 0);
      expect(networkCalls, 0);
    },
  );

  test(
    'old configuration stays until explicit removal restores bundled sources',
    () async {
      final config = File(paths.file('data/key-cache-subscriptions.json'));
      await config.parent.create(recursive: true);
      final previous = protect(
        jsonEncode({
          'sources': [
            {
              'id': 'old-address-source',
              'name': 'Old source',
              'depotKeysUrl': 'https://fixtures.invalid/depotkeys.json',
              'tokenKeysUrl': 'https://fixtures.invalid/appaccesstokens.json',
              'intervalHours': 24,
              'enabled': true,
            },
          ],
        }),
      );
      await config.writeAsString(previous, encoding: utf8);
      final cache = service();
      await expectLater(
        cache.load(),
        throwsA(isA<KeyCacheConfigurationException>()),
      );
      expect(cache.configurationError!.path, config.path);
      expect(cache.subscriptions, isEmpty);
      expect(await config.readAsString(encoding: utf8), previous);
      expect(networkCalls, 0);
      expect(
        File(paths.file('cache/key-subscriptions/content.sqlite')).existsSync(),
        isFalse,
      );
      await cache.removeIncompatibleConfiguration();
      expect(await config.exists(), isFalse);
      expect(cache.configurationError, isNull);
      expect(cache.subscriptions.map((source) => source.id), [
        'default',
        'steam-toolbox',
      ]);
      expect(cache.subscriptions.every((source) => source.builtIn), isTrue);
      expect(networkCalls, 0);
      expect(
        File(paths.file('cache/key-subscriptions/content.sqlite')).existsSync(),
        isFalse,
      );
    },
  );

  test(
    'incompatible source entries can be removed without deleting database data',
    () async {
      final data = <String, dynamic>{
        'depotKeys': {'10': key('a')},
        'appTokens': {'10': '123'},
      };
      await writeData('default', data);
      final keyFile = File(paths.file('data/key-cache-db-key.dpapi'));
      final protectedKey = await keyFile.readAsString(encoding: utf8);
      final override = File(paths.file('data/database-scripts/default.js'));
      await override.parent.create(recursive: true);
      final script = '$subscriptionScript\n// fixture override\n';
      await override.writeAsString(script, encoding: utf8);
      final config = File(paths.file('data/key-cache-subscriptions.json'));
      final previous = protect(
        jsonEncode({
          'version': 2,
          'sources': [
            {
              'id': 'default',
              'name': 'Partially read name',
              'values': <String, String>{},
              'intervalHours': 7,
              'enabled': false,
            },
            'invalid source entry',
          ],
        }),
      );
      await config.writeAsString(previous, encoding: utf8);
      final cache = service();
      await expectLater(
        cache.load(),
        throwsA(isA<KeyCacheConfigurationException>()),
      );
      expect(cache.subscriptions, isEmpty);
      expect(await config.readAsString(encoding: utf8), previous);
      await cache.removeIncompatibleConfiguration();
      expect(await config.exists(), isFalse);
      expect(cache.configurationError, isNull);
      final restored = cache.subscriptions.first;
      expect(restored.name, isNot('Partially read name'));
      expect(restored.enabled, isTrue);
      expect(restored.intervalHours, 24);
      expect(restored.script, script);
      expect((await storedData('default')).data, data);
      expect(await keyFile.readAsString(encoding: utf8), protectedKey);
      expect(await override.readAsString(encoding: utf8), script);
      expect(networkCalls, 0);
    },
  );

  test(
    'configuration IO failures do not allow incompatible configuration removal',
    () async {
      final config = File(paths.file('data/key-cache-subscriptions.json'));
      await config.parent.create(recursive: true);
      const previous = 'protected configuration fixture';
      await config.writeAsString(previous, encoding: utf8);
      final cache = service(
        decryptConfiguration: (_) =>
            throw const FileSystemException('Fixture DPAPI failure'),
      );
      await expectLater(cache.load(), throwsA(isA<FileSystemException>()));
      expect(cache.configurationError, isNull);
      await expectLater(
        cache.removeIncompatibleConfiguration(),
        throwsStateError,
      );
      expect(await config.readAsString(encoding: utf8), previous);
      expect(networkCalls, 0);
    },
  );

  test('CRUD, encrypted configuration and per-source cache persist', () async {
    final cache = service();
    await cache.upsert(custom);
    expect(cache.subscriptions.last.name, 'Fixture source');
    final config = await File(paths.file('data/key-cache-subscriptions.json'))
        .readAsString();
    expect(config, isNot(contains('token=secret')));
    await cache.update(custom.id);
    final active = await cache.readCache(custom.id);
    expect(active.depotKeys[11], key('b'));
    expect(active.appTokens[10], '18446744073709551615');
    final restored = service();
    await restored.load();
    expect(
      (await restored.readCache(custom.id)).appTokens[10],
      '18446744073709551615',
    );
    expect(restored.subscriptions.last.lastUpdated, isNotNull);
    await cache.upsert(custom.copyWith(name: 'Edited fixture'));
    expect(cache.subscriptions.last.name, 'Edited fixture');
    await cache.remove(custom.id);
    await expectLater(cache.readCache(custom.id), throwsStateError);
  });

  test(
    'projections see new database commits and keep earlier results stable',
    () async {
      final cache = service();
      await cache.upsert(custom);
      await cache.update(custom.id);
      final first = await cache.queryKeys(
        custom.id,
        depotIds: [11],
        appIds: [10],
      );
      final second = await cache.queryKeys(
        custom.id,
        depotIds: [11],
        appIds: [10],
      );
      expect(second, isNot(same(first)));
      expect(second.depotKeys, first.depotKeys);
      expect(second.appTokens, first.appTokens);
      await writeData(custom.id, {
        'depotKeys': {'11': key('c')},
        'appTokens': {'10': '111'},
      });
      final replaced = await cache.queryKeys(
        custom.id,
        depotIds: [11],
        appIds: [10],
      );
      expect(replaced.depotKeys, {11: key('c')});
      expect(replaced.appTokens, {10: '111'});
      expect(first.depotKeys[11], key('b'));
      cache.clearMemoryCache();
      expect(
        (await cache.queryKeys(custom.id, depotIds: [11])).depotKeys,
        replaced.depotKeys,
      );
    },
  );

  test('overlapping reads share one table only while loading', () async {
    final cache = service();
    await cache.upsert(custom);
    await writeData(custom.id, {
      'depotKeys': {'11': key('b')},
      'appTokens': {'10': '111'},
    });

    final reads = await Future.wait([
      cache.readCache(custom.id),
      cache.readCache(custom.id),
    ]);
    expect(reads[1], same(reads[0]));
    expect(reads[0].depotKeys, {11: key('b')});
    expect(() => reads[0].depotKeys[12] = key('c'), throwsUnsupportedError);
    expect(await cache.readCache(custom.id), isNot(same(reads[0])));
  });

  test('old JSON caches are ignored and updates create indexed data', () async {
    final cache = service();
    await cache.upsert(custom);
    final encrypted = File(
      paths.file('cache/key-subscriptions/custom/keys.json.dpapi'),
    );
    await encrypted.parent.create(recursive: true);
    final previous = protect(
      jsonEncode({
        'depotKeys': {'11': key('c')},
        'appTokens': {'10': '111'},
      }),
    );
    await encrypted.writeAsString(previous, encoding: utf8);
    expect(await encrypted.exists(), isTrue);
    expect(await cache.hasDatabase(custom.id), isFalse);
    final empty = await cache.queryKeys(
      custom.id,
      depotIds: [11],
      appIds: [10],
    );
    expect(empty.depotKeys, isEmpty);
    expect(empty.appTokens, isEmpty);
    expect(networkCalls, 0);
    expect(await encrypted.readAsString(encoding: utf8), previous);

    await cache.update(custom.id);
    expect(await cache.hasDatabase(custom.id), isTrue);
    final current = await cache.queryKeys(
      custom.id,
      depotIds: [11],
      appIds: [10],
    );
    expect(current.depotKeys, {11: key('b')});
    expect(current.appTokens, {10: '18446744073709551615'});
    expect(networkCalls, 2);
    expect(await encrypted.readAsString(encoding: utf8), previous);
  });

  test(
    'reads during an update keep their snapshot and later reads see the update',
    () async {
      var updating = false;
      final downloadStarted = Completer<void>();
      final continueDownload = Completer<void>();
      final cache = KeyCacheService(
        paths: paths,
        settings: settings,
        assetLoader: (path) => File(path).readAsString(encoding: utf8),
        protect: protect,
        unprotect: unprotect,
        httpClient: MockClient((request) async {
          if (updating) {
            if (!downloadStarted.isCompleted) downloadStarted.complete();
            await continueDownload.future;
          }
          return http.Response(
            request.url.path.endsWith('depotkeys.json')
                ? jsonEncode({'11': key(updating ? 'c' : 'b')})
                : jsonEncode({'10': updating ? '222' : '111'}),
            200,
          );
        }),
      );
      services.add(cache);
      await cache.upsert(custom);
      await cache.update(custom.id);

      updating = true;
      final update = cache.update(custom.id);
      await downloadStarted.future;
      final earlier = await cache.readCache(custom.id);
      expect(earlier.depotKeys, {11: key('b')});
      expect(earlier.appTokens, {10: '111'});
      continueDownload.complete();
      await update;

      final latest = await cache.readCache(custom.id);
      expect(latest.depotKeys, {11: key('c')});
      expect(latest.appTokens, {10: '222'});
      expect(earlier.depotKeys, {11: key('b')});
      expect(earlier.appTokens, {10: '111'});
    },
  );

  test(
    'local depot lookups preserve source order and skip damaged sources',
    () async {
      final cache = service();
      await cache.load();
      await disableBundledSources(cache);
      await cache.upsert(custom);
      final second = KeyCacheSubscription(
        id: 'second',
        name: 'Second fixture',
        script: subscriptionScript,

        values: {
          'depotKeysUrl': 'https://second.invalid/depotkeys.json',
          'tokenKeysUrl': 'https://second.invalid/appaccesstokens.json',
        },
      );
      await cache.upsert(second);
      await writeData(custom.id, {
        'depotKeys': {'11': key('a')},
        'appTokens': <String, String>{},
      });
      await writeData(second.id, {
        'depotKeys': {'11': key('b'), '12': key('c')},
        'appTokens': <String, String>{},
      });

      expect(await cache.cachedDepotKeys([11]), {11: key('a')});
      expect(await cache.cachedDepotKeys([11, 12]), {
        11: key('b'),
        12: key('c'),
      });
      await writeData(custom.id, {
        'depotKeys': {'11': 'invalid'},
        'appTokens': <String, String>{},
      });
      expect(await cache.cachedDepotKeys([11]), {11: key('b')});
      expect(networkCalls, 0);
    },
  );

  test(
    'invalid downloaded pair does not replace previous valid cache',
    () async {
      final cache = service();
      await cache.upsert(custom);
      await cache.update(custom.id);
      final first = await cache.readCache(custom.id);
      invalidTokens = true;
      await expectLater(
        cache.update(custom.id),
        throwsA(isA<ManifestSourceException>()),
      );
      final after = await cache.readCache(custom.id);
      expect(after.depotKeys, first.depotKeys);
      expect(after.appTokens, first.appTokens);
    },
  );

  test(
    'downloaded invalid entries do not block valid keys or normalized tokens',
    () async {
      depotPayload = jsonEncode({
        '10': '  ${key('A')}  ',
        '11': 'invalid-depot-key',
        '12': 123,
        '-1': key('b'),
      });
      tokenPayload = jsonEncode({
        '8000001': key('f'),
        '10': ' +000123 ',
        '11': '00000000000000ff',
        '12': 123.5,
        '13': '-1',
        '14': '18446744073709551616',
      });
      final cache = service();
      await cache.upsert(custom);
      final task = TaskProgress('update', 'Fixture update');
      final result = await cache.update(
        custom.id,
        task: TaskContext(task, () {}),
      );
      final stored = await cache.readCache(custom.id);
      expect(result.sourceId, custom.id);
      expect(result.sourceName, custom.name);
      expect(result.depotKeys.total, 1);
      expect(result.depotKeys.added, 1);
      expect(result.depotKeys.removed, 0);
      expect(result.depotKeys.changed, 0);
      expect(result.depotKeys.skipped, 3);
      expect(result.appTokens.total, 2);
      expect(result.appTokens.added, 2);
      expect(result.appTokens.removed, 0);
      expect(result.appTokens.changed, 0);
      expect(result.appTokens.skipped, 4);
      expect(task.resultSummary, isNotEmpty);
      expect(task.logs, contains(task.resultSummary));
      expect(task.message, task.resultSummary);
      expect(task.logs.join('\n'), isNot(contains(key('f'))));
      expect(task.logs.join('\n'), isNot(contains(key('a'))));
      expect(stored.depotKeys, {10: key('a')});
      expect(stored.appTokens, {10: '123', 11: '255'});
      expect(cache.subscriptions.last.depotCount, 1);
      expect(cache.subscriptions.last.tokenCount, 2);
    },
  );

  test(
    'update compares IDs and values with the persisted previous cache',
    () async {
      depotPayload = jsonEncode({
        '10': key('a'),
        '11': key('b'),
        '12': key('c'),
      });
      tokenPayload = '{"10":123,"11":255,"12":300}';
      final cache = service();
      await cache.upsert(custom);
      final first = await cache.update(custom.id);
      expect(first.depotKeys.added, 3);
      expect(first.appTokens.added, 3);
      await cache.upsert(
        cache.subscriptions.last.copyWith(depotCount: 999, tokenCount: 999),
      );
      depotPayload = jsonEncode({
        '10': key('A'),
        '11': key('d'),
        '13': key('c'),
      });
      tokenPayload = jsonEncode({'10': ' +000123 ', '11': '256', '13': '300'});
      final restored = service();
      final result = await restored.update(custom.id);
      for (final changes in [result.depotKeys, result.appTokens]) {
        expect(changes.total, 3);
        expect(changes.added, 1);
        expect(changes.removed, 1);
        expect(changes.changed, 1);
        expect(changes.skipped, 0);
      }
      final unchanged = await restored.update(custom.id);
      for (final changes in [unchanged.depotKeys, unchanged.appTokens]) {
        expect(changes.total, 3);
        expect(changes.added, 0);
        expect(changes.removed, 0);
        expect(changes.changed, 0);
      }
    },
  );

  test(
    'invalid download structure and conflicting IDs retain prior cache',
    () async {
      final cache = service();
      await cache.upsert(custom);
      await cache.update(custom.id);
      final previous = await cache.readCache(custom.id);
      final stamp = cache.subscriptions.last.lastUpdated;
      final stored = await storedData(custom.id);
      for (final payload in [
        '[]',
        '{',
        jsonEncode({'10': '123', '010': '456'}),
        jsonEncode({'10': '-1', '010': '456'}),
        jsonEncode({'10': '-1'}),
      ]) {
        tokenPayload = payload;
        await expectLater(
          cache.update(custom.id),
          throwsA(isA<ManifestSourceException>()),
        );
        final retained = await cache.readCache(custom.id);
        expect(retained.depotKeys, previous.depotKeys);
        expect(retained.appTokens, previous.appTokens);
        expect(cache.subscriptions.last.lastUpdated, stamp);
        final retainedState = (await storedData(custom.id)).state!;
        expect(retainedState.revision, stored.state!.revision);
        expect(retainedState.updatedAt, stored.state!.updatedAt);
      }
      tokenPayload = '{"10":"123"}';
      depotPayload = '{"11":"invalid"}';
      await expectLater(
        cache.update(custom.id),
        throwsA(isA<ManifestSourceException>()),
      );
      expect((await storedData(custom.id)).data, stored.data);
    },
  );

  test(
    'persisted cache still rejects invalid entries instead of skipping',
    () async {
      final cache = service();
      await cache.upsert(custom);
      for (final token in ['invalid', '+123', ' 123 ']) {
        await writeData(custom.id, {
          'depotKeys': {'11': key('a')},
          'appTokens': {'10': '123', '8000001': token},
        });
        cache.clearMemoryCache();
        await expectLater(
          cache.readCache(custom.id),
          throwsA(isA<ManifestSourceException>()),
        );
      }
    },
  );

  test(
    'invalid script statistics roll back staged data and update metadata',
    () async {
      final cache = service();
      await cache.upsert(custom);
      await cache.update(custom.id);
      final previous = await cache.readCache(custom.id);
      final stamp = cache.subscriptions.last.lastUpdated;
      final stored = await storedData(custom.id);
      final changed = cache.subscriptions.last.copyWith(
        script:
            '''
$subscriptionScript
async function update(ctx) {
  const depots = await ctx.storage.replace("depotKeys", {"11": "${key('d')}"});
  const tokens = await ctx.storage.replace("appTokens", {"10": "456"});
  return {statistics: {
    depotKeys: {...depots, total: -1, skipped: 0},
    appTokens: {...tokens, skipped: 0}
  }};
}
''',
      );
      await cache.upsert(changed);
      await expectLater(cache.update(custom.id), throwsFormatException);
      expect((await cache.readCache(custom.id)).appTokens, previous.appTokens);
      expect((await cache.readCache(custom.id)).depotKeys, previous.depotKeys);
      expect(cache.subscriptions.last.lastUpdated, stamp);
      final retained = await storedData(custom.id);
      expect(retained.data, stored.data);
      expect(retained.state!.revision, stored.state!.revision);
      expect(retained.state!.updatedAt, stored.state!.updatedAt);
      final restored = service();
      await restored.load();
      expect(restored.subscriptions.last.lastUpdated, stamp);
      expect(
        (await restored.readCache(custom.id)).appTokens,
        previous.appTokens,
      );
    },
  );

  test(
    'due updates return source results and keep every completion summary',
    () async {
      final cache = service();
      await cache.load();
      await disableBundledSources(cache);
      await cache.upsert(custom);
      await cache.upsert(
        KeyCacheSubscription(
          id: 'other',
          name: 'Other fixture',
          script: subscriptionScript,

          values: {
            'depotKeysUrl': 'https://fixtures.invalid/depotkeys.json',
            'tokenKeysUrl': 'https://fixtures.invalid/appaccesstokens.json',
          },
        ),
      );
      final task = TaskProgress('due-update', 'Fixture scheduled update');
      final results = await cache.updateDue(task: TaskContext(task, () {}));
      expect(results.map((result) => result.sourceId), ['custom', 'other']);
      expect(task.resultSummary, contains('Fixture source'));
      expect(task.resultSummary, contains('Other fixture'));
      expect(
        task.logs.where((line) => line.contains('Fixture source')),
        hasLength(1),
      );
      expect(
        task.logs.where((line) => line.contains('Other fixture')),
        hasLength(1),
      );
      expect(await cache.updateDue(), isEmpty);
    },
  );

  test('source boundary rejects traversal and incomplete scripts', () async {
    final cache = service();
    await expectLater(
      cache.upsert(custom.copyWith(script: 'async function update(ctx) {}')),
      throwsFormatException,
    );
    await expectLater(
      cache.upsert(
        KeyCacheSubscription(
          id: '../outside',
          name: 'Bad',
          script: subscriptionScript,
        ),
      ),
      throwsFormatException,
    );
    expect(networkCalls, 0);
  });

  test('disabled sources cannot update or be read', () async {
    final cache = service();
    await cache.upsert(custom.copyWith(enabled: false));
    await expectLater(cache.update(custom.id), throwsStateError);
    await expectLater(cache.readCache(custom.id), throwsStateError);
    expect(networkCalls, 0);
  });

  test('cancelled update preserves the last successful cache', () async {
    final cache = service();
    await cache.upsert(custom);
    await cache.update(custom.id);
    final calls = networkCalls;
    final progress = TaskProgress('cancelled-update', 'Fixture update')
      ..cancellationRequested = true;
    await expectLater(
      cache.update(custom.id, task: TaskContext(progress, () {})),
      throwsA(isA<TaskCancelled>()),
    );
    expect(networkCalls, calls);
    expect((await cache.readCache(custom.id)).depotKeys[11], key('b'));
  });

  test(
    'updateDue honors the refresh interval and explicit disabled interval',
    () async {
      final cache = service();
      await cache.load();
      await disableBundledSources(cache);
      await cache.upsert(custom);
      await cache.update(custom.id);
      final calls = networkCalls;
      await cache.updateDue();
      expect(networkCalls, calls);
      await cache.upsert(
        cache.subscriptions
            .singleWhere((source) => source.id == custom.id)
            .copyWith(intervalHours: 0),
      );
      await cache.updateDue();
      expect(networkCalls, calls);
    },
  );

  test(
    'public metadata cache misses do not fetch source metadata or keys',
    () async {
      var metadataCalls = 0;
      final cache = service(
        loader: (id, token) async {
          metadataCalls++;
          throw StateError('A cache-only read must not fetch metadata');
        },
      );
      final sourceMetadata = File(
        paths.file('cache/key-subscriptions/custom/apps/10.json'),
      );
      await sourceMetadata.parent.create(recursive: true);
      await sourceMetadata.writeAsString(
        jsonEncode({
          'common': {'name': 'Source-only metadata'},
        }),
      );

      expect(await cache.cachedPublicAppMetadata(10), isNull);
      expect(metadataCalls, 0);
      expect(networkCalls, 0);
      expect(
        await File(paths.file('cache/steam-appinfo/10.json')).exists(),
        isFalse,
      );
    },
  );

  test(
    'public metadata is reused from memory and disk across services',
    () async {
      var metadataCalls = 0;
      final cache = service(
        loader: (id, token) async {
          metadataCalls++;
          return SteamAppInfo.fromData(id, {
            'common': {'name': 'Public fixture game'},
            'extended': {'listofdlc': '20'},
            'depots': {
              '11': {'dlcappid': '20'},
            },
          });
        },
      );

      final first = await cache.loadPublicAppMetadata(10);
      expect(await cache.loadPublicAppMetadata(10), same(first));
      expect(await cache.cachedPublicAppMetadata(10), same(first));
      cache.clearMemoryCache();
      final fromDisk = (await cache.cachedPublicAppMetadata(10))!;
      expect(fromDisk.name, 'Public fixture game');
      expect(fromDisk.dlcAppIds, [20]);
      expect(fromDisk.depots.single.depotId, 11);
      expect(fromDisk.depots.single.dlcAppId, 20);

      final restored = service(
        loader: (id, token) async {
          metadataCalls++;
          throw StateError('The persisted public record must be reused');
        },
      );
      expect((await restored.loadPublicAppMetadata(10)).name, first.name);
      expect(metadataCalls, 1);
      expect(networkCalls, 0);
    },
  );

  test(
    'public metadata caches empty depots without subscription tokens',
    () async {
      final tokens = <String?>[];
      final cache = service(
        loader: (id, token) async {
          tokens.add(token);
          return SteamAppInfo.fromData(id, {
            'common': {'name': 'DLC without dedicated depots'},
          });
        },
      );
      await cache.upsert(custom);
      await cache.update(custom.id);
      expect((await cache.readCache(custom.id)).appTokens[10], isNotNull);
      final calls = networkCalls;

      expect((await cache.loadPublicAppMetadata(10)).depots, isEmpty);
      expect((await cache.loadPublicAppMetadata(10)).depots, isEmpty);
      cache.clearMemoryCache();
      expect((await cache.loadPublicAppMetadata(10)).depots, isEmpty);
      expect(tokens, [null]);
      expect(networkCalls, calls);
    },
  );

  test('explicit public metadata refresh updates cache and preserves it on failure', () async {
    var calls = 0;
    var name = 'Original';
    var fail = false;
    final cache = service(
      loader: (id, token) async {
        calls++;
        expect(token, isNull);
        if (fail) throw const FormatException('Fixture unavailable');
        return SteamAppInfo.fromData(id, {
          'common': {'name': name},
          'depots': <String, dynamic>{},
        });
      },
    );
    expect((await cache.loadPublicAppMetadata(10)).name, 'Original');
    name = 'Updated';
    expect((await cache.loadPublicAppMetadata(10)).name, 'Original');
    expect(calls, 1);
    expect(
      (await cache.loadPublicAppMetadata(10, forceRefresh: true)).name,
      'Updated',
    );
    expect(calls, 2);
    cache.clearMemoryCache();
    expect((await cache.loadPublicAppMetadata(10)).name, 'Updated');
    expect(calls, 2);

    fail = true;
    await expectLater(
      cache.loadPublicAppMetadata(10, forceRefresh: true),
      throwsFormatException,
    );
    expect(calls, 3);
    cache.clearMemoryCache();
    expect((await cache.loadPublicAppMetadata(10)).name, 'Updated');
    expect(calls, 3);
  });

  test(
    'public metadata uses PICS first and persists complete data with freshness',
    () async {
      var now = DateTime.utc(2026, 1, 1);
      var picsCalls = 0;
      var fallbackCalls = 0;
      final data = <String, dynamic>{
        'common': {'name': 'PICS game'},
        'config': {
          'launch': {
            '0': {'executable': 'Game.exe', 'type': 'default'},
          },
        },
        'depots': {
          '11': {
            'manifests': {
              'public': {'gid': '123'},
            },
          },
        },
        'ufs': {'maxnumfiles': '20'},
      };
      final cache = service(
        picsLoader: (id, token, task) async {
          picsCalls++;
          expect(token, isNull);
          return SteamAppInfo.fromData(id, data);
        },
        loader: (id, token) async {
          fallbackCalls++;
          throw StateError('PICS success must not use SteamCMD');
        },
        now: () => now,
      );
      await cache.loadPublicAppMetadata(10, localAppInfoStamp: 'first');
      cache.clearMemoryCache();
      final first = (await cache.cachedPublicAppMetadataRecord(10))!;
      expect(first.source, SteamAppInfoSource.pics);
      expect(first.localAppInfoStamp, 'first');
      expect(first.info.data, data);
      expect(first.info.depots.single.manifestGid, BigInt.from(123));
      expect(first.isFresh(now, SteamAppInfoCacheRecord.ttl), isTrue);
      now = now.add(SteamAppInfoCacheRecord.ttl);
      expect(first.isFresh(now, SteamAppInfoCacheRecord.ttl), isFalse);
      expect(
        first.isFresh(
          first.updatedAt.subtract(const Duration(seconds: 1)),
          SteamAppInfoCacheRecord.ttl,
        ),
        isFalse,
      );
      await cache.loadPublicAppMetadata(
        10,
        forceRefresh: true,
        localAppInfoStamp: 'second',
      );
      final refreshed = (await cache.cachedPublicAppMetadataRecord(10))!;
      expect(refreshed.localAppInfoStamp, 'second');
      expect(refreshed.updatedAt, now);
      expect(picsCalls, 2);
      expect(fallbackCalls, 0);
      expect(networkCalls, 0);
    },
  );

  test(
    'public metadata falls back from PICS and remains available offline',
    () async {
      final calls = <String>[];
      var offline = false;
      final cache = service(
        picsLoader: (id, token, task) async {
          calls.add('pics');
          throw const FormatException('PICS unavailable');
        },
        loader: (id, token) async {
          calls.add('steamcmd');
          if (offline) throw const FormatException('SteamCMD unavailable');
          return SteamAppInfo.fromData(id, {
            'common': {'name': 'Fallback game'},
          });
        },
      );
      expect((await cache.loadPublicAppMetadata(10)).name, 'Fallback game');
      expect(calls, ['pics', 'steamcmd']);
      final record = (await cache.cachedPublicAppMetadataRecord(10))!;
      expect(record.source, SteamAppInfoSource.steamCmd);
      offline = true;
      await expectLater(
        cache.loadPublicAppMetadata(10, forceRefresh: true),
        throwsFormatException,
      );
      cache.clearMemoryCache();
      final restored = (await cache.cachedPublicAppMetadataRecord(10))!;
      expect(restored.info.name, 'Fallback game');
      expect(restored.updatedAt, record.updatedAt);
      expect(restored.source, SteamAppInfoSource.steamCmd);
      expect((await cache.loadPublicAppMetadata(10)).name, 'Fallback game');
      expect(calls, ['pics', 'steamcmd', 'pics', 'steamcmd']);
    },
  );

  test(
    'invalid public metadata cache records are misses and refreshable',
    () async {
      final info = SteamAppInfo.fromData(10, {
        'common': {'name': 'Valid data'},
      });
      final record = SteamAppInfoCacheRecord(
        appId: 10,
        info: info,
        source: SteamAppInfoSource.pics,
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      final file = File(paths.file('cache/steam-appinfo/10.json'));
      await file.parent.create(recursive: true);
      final invalid = <Object?>[
        {...record.toJson(), 'schema': 2},
        {...record.toJson(), 'appId': 11},
        {...record.toJson(), 'source': 'unknown'},
        {
          ...record.toJson(),
          'data': {'common': 'wrong type'},
        },
        {
          ...record.toJson(),
          'data': {'config': 'wrong type'},
        },
        {
          ...record.toJson(),
          'data': {'ufs': 'wrong type'},
        },
        {...record.toJson(), 'updatedAt': 'invalid'},
        {...record.toJson()}..remove('schema'),
      ];
      var calls = 0;
      final cache = service(
        picsLoader: (id, token, task) async {
          calls++;
          return info;
        },
      );
      for (final value in invalid) {
        await file.writeAsString(jsonEncode(value));
        cache.clearMemoryCache();
        expect(await cache.cachedPublicAppMetadataRecord(10), isNull);
        expect((await cache.loadPublicAppMetadata(10)).name, 'Valid data');
      }
      expect(calls, invalid.length);
      expect(networkCalls, 0);
    },
  );

  test(
    'offline generation keeps DLC and pins without writing or network',
    () async {
      var metadataCalls = 0;
      final cache = service(
        loader: (id, token) async {
          metadataCalls++;
          if (id == 10) expect(token, '18446744073709551615');
          return SteamAppInfo.fromData(
            id,
            id == 10
                ? {
                    'common': {'name': 'Fixture game'},
                    'extended': {'listofdlc': '20,30'},
                    'depots': {
                      '11': {
                        'manifests': {
                          'public': {'gid': '123456789012345'},
                        },
                      },
                    },
                  }
                : {
                    'common': {'name': 'DLC $id'},
                    if (id == 30) 'depots': {'31': <String, dynamic>{}},
                  },
          );
        },
      );
      await cache.upsert(custom);
      await cache.update(custom.id);
      await expectLater(
        cache.fetch(custom.id, 10, refreshMetadata: false),
        throwsA(isA<ManifestSourceException>()),
      );
      await cache.fetch(custom.id, 10, dlcIds: {20, 30});
      final calls = networkCalls;
      final unpinned = await cache.fetch(
        custom.id,
        10,
        dlcIds: {20},
        refreshMetadata: false,
      );
      expect(
        lua(unpinned),
        contains('--setManifestid(11,"123456789012345",0)'),
      );
      final pinned = await cache.fetch(
        custom.id,
        10,
        dlcIds: {20},
        pinManifests: true,
        refreshMetadata: false,
      );
      expect(networkCalls, calls);
      expect(metadataCalls, 3);
      expect(lua(pinned), contains('addappid(20)'));
      expect(lua(pinned), isNot(contains('addappid(30)')));
      expect(lua(pinned), isNot(contains('addappid(31, 1,')));
      expect(lua(pinned), contains('setManifestid(11,"123456789012345",0)'));
      expect(await File(p.join(directory.path, '10.lua')).exists(), isFalse);
    },
  );

  test(
    'selected DLC with a missing content depot key fails generation',
    () async {
      final cache = service(
        loader: (id, token) async => SteamAppInfo(
          appId: id,
          name: id == 10 ? 'Fixture game' : 'Fixture DLC',
          depots: id == 20
              ? const [
                  SteamDepotInfo(depotId: 200, appId: 20, hasContent: true),
                ]
              : const [],
          dlcAppIds: id == 10 ? const [20] : const [],
          data: const {},
        ),
      );
      await cache.upsert(custom);
      await cache.update(custom.id);
      await expectLater(
        cache.fetch(custom.id, 10, dlcIds: {20}),
        throwsA(
          isA<ManifestSourceException>()
              .having((error) => error.kind, 'kind', 'not_found')
              .having((error) => error.message, 'message', contains('200')),
        ),
      );
    },
  );

  test(
    'query preserves uint64 tokens and rejects invalid canonical views',
    () async {
      final cache = service();
      await cache.upsert(
        custom.copyWith(
          script: '''
// @id query_fixture
// @type database
async function update(ctx) { throw new Error("Query fixture only"); }
async function query(ctx) { return ctx.database; }
async function download(ctx) { throw new Error("Query fixture only"); }
''',
        ),
      );
      await writeData(custom.id, {
        'depotKeys': {'10': key('a')},
        'appTokens': {'0': '0', '10': '18446744073709551615', '11': '1'},
      });
      final data = await cache.readCache(custom.id);
      expect(data.appTokens, {0: '0', 10: '18446744073709551615', 11: '1'});
      for (final invalid in <Map<String, Object>>[
        {
          'depotKeys': {'10': 'not-a-key'},
          'appTokens': {'10': '123'},
        },
        {
          'depotKeys': {'10': key('a')},
          'appTokens': {'10': '18446744073709551616'},
        },
        {
          'depotKeys': {'10': key('a')},
          'appTokens': {'10': '000123'},
        },
        {
          'depotKeys': {'10': key('a')},
          'appTokens': {'10': 123},
        },
        {
          'depotKeys': {'0': key('a')},
          'appTokens': {'10': '123'},
        },
        {
          'depotKeys': {'10': key('a'), '010': key('b')},
          'appTokens': {'10': '123'},
        },
      ]) {
        await writeData(custom.id, invalid);
        await expectLater(cache.readCache(custom.id), throwsFormatException);
      }
      expect(networkCalls, 0);
    },
  );

  test('explicit sources keep keys, metadata and tokens independent', () async {
    final tokens = <String?>[];
    final cache = KeyCacheService(
      paths: paths,
      settings: settings,
      assetLoader: (path) => File(path).readAsString(encoding: utf8),
      protect: protect,
      unprotect: unprotect,
      metadataLoader: (id, token) async {
        tokens.add(token);
        return SteamAppInfo.fromData(id, {
          'common': {'name': 'Game from token $token'},
          'depots': {'11': <String, dynamic>{}},
        });
      },
      httpClient: MockClient((request) async {
        final second = request.url.host == 'second.invalid';
        return http.Response(
          request.url.path.endsWith('depotkeys.json')
              ? jsonEncode({'11': key(second ? 'b' : 'a')})
              : jsonEncode({'10': second ? '222' : '111'}),
          200,
        );
      }),
    );
    services.add(cache);
    final second = KeyCacheSubscription(
      id: 'second',
      name: 'Second source',
      script: subscriptionScript,

      values: {
        'depotKeysUrl': 'https://second.invalid/depotkeys.json',
        'tokenKeysUrl': 'https://second.invalid/appaccesstokens.json',
      },
    );
    await cache.upsert(custom);
    await cache.upsert(second);
    await cache.update(custom.id);
    await cache.update(second.id);

    await cache.fetch(custom.id, 10);
    await cache.fetch(second.id, 10);
    expect(tokens, ['111', '222']);
    final first = await cache.fetch(custom.id, 10, refreshMetadata: false);
    final other = await cache.fetch(second.id, 10, refreshMetadata: false);
    expect(lua(first), contains(key('a')));
    expect(lua(first), contains('addtoken(10, "111")'));
    expect(lua(other), contains(key('b')));
    expect(lua(other), contains('addtoken(10, "222")'));
    expect((await cache.readCache(second.id)).appTokens[10], '222');
    expect((await cache.readCache(custom.id)).appTokens[10], '111');

    final restored = service();
    await restored.load();
    expect(
      lua(await restored.fetch(second.id, 10, refreshMetadata: false)),
      contains(key('b')),
    );
  });

  test('subscriptions persist without a global active source', () async {
    final cache = service();
    await cache.load();
    await disableBundledSources(cache);
    await cache.upsert(custom);
    final persisted = jsonDecode(
      unprotect(
        await File(paths.file('data/key-cache-subscriptions.json'))
            .readAsString(),
      ),
    ) as Map;
    expect(persisted.containsKey('activeId'), isFalse);
    await cache.update(custom.id);
    expect((await cache.readCache(custom.id)).appTokens[10], isNotNull);
    await cache.upsert(custom.copyWith(enabled: false));
    await expectLater(cache.readCache(custom.id), throwsStateError);
    await expectLater(cache.readCache('missing'), throwsStateError);
  });
}
