import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:fl_steam_lua/features/steam_protocol/app_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

String protect(String value) => base64Encode(utf8.encode(value));
String unprotect(String value) => utf8.decode(base64Decode(value));
String key(String character) => List.filled(64, character).join();

class _ConfigurationProtector {
  bool fail = false;

  String call(String value) {
    if (fail && value.startsWith('{"sources":')) {
      throw StateError('Fixture config protection failed');
    }
    return protect(value);
  }
}

class _DynamicScriptRunner implements ManifestScriptRunner {
  _DynamicScriptRunner(this.result);
  final Object? result;
  String? executedScript;

  @override
  Future<Object?> invoke({
    required String script,
    required String function,
    required Map<String, Object?> params,
    required ManifestRequestHandler request,
    required void Function(String) log,
    Map<String, Object?> environment = const {},
    TaskContext? task,
  }) async {
    executedScript = script;
    final value = result;
    if (value is Exception) throw value;
    return result;
  }
}

void main() {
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
    DateTime Function()? now,
    ManifestScriptRunner? dynamicRunner,
  }) {
    final value = KeyCacheService(
      paths: paths,
      settings: settings,
      protect: protect,
      unprotect: unprotect,
      dynamicScriptRunner: dynamicRunner,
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

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fl-key-cache-');
    paths = AppPaths(directory.path);
    settings = SettingsStore(paths);
    invalidTokens = false;
    networkCalls = 0;
    depotPayload = null;
    tokenPayload = null;
  });

  tearDown(() async {
    for (final service in services) {
      service.dispose();
    }
    services.clear();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  const custom = KeyCacheSubscription(
    id: 'custom',
    name: 'Fixture source',
    depotKeysUrl: 'https://fixtures.invalid/depotkeys.json?token=secret',
    tokenKeysUrl: 'https://fixtures.invalid/appaccesstokens.json',
    intervalHours: 12,
  );

  test('defaults load without network or pretending cache exists', () async {
    final cache = service();
    await cache.load();
    expect(cache.subscriptions.length, 2);
    final defaultSource = cache.subscriptions.firstWhere(
      (source) => source.id == 'default',
    );
    final toolboxSource = cache.subscriptions.firstWhere(
      (source) => source.id == 'steam-toolbox',
    );
    expect(toolboxSource.name, 'SteamToolbox');
    expect(toolboxSource.addressMode, KeySubscriptionAddressMode.script);
    expect(toolboxSource.depotKeysUrl, isEmpty);
    expect(toolboxSource.tokenKeysUrl, isEmpty);
    expect(
      defaultSource.depotKeysUrl,
      'https://api.993499094.xyz/depotkeys.json',
    );
    expect(toolboxSource.dynamicScript, contains('toolbox2.txt'));
    expect(await cache.readCache('default'), isA<KeyCacheData>());
    expect((await cache.readCache('default')).depotKeys, isEmpty);
    expect(networkCalls, 0);
  });

  test(
    'dynamic address scripts provide current URLs before download',
    () async {
      const dynamic = KeyCacheSubscription(
        id: 'dynamic',
        name: 'Dynamic source',
        depotKeysUrl: '',
        tokenKeysUrl: '',
        dynamicScript: '''
async function download(ctx) {
  return {
    depotKeysUrl: "https://dynamic.invalid/depotkeys.json",
    tokenKeysUrl: "https://dynamic.invalid/appaccesstokens.json"
  };
}
''',
        addressMode: KeySubscriptionAddressMode.script,
      );
      final runner = _DynamicScriptRunner({
        'depotKeysUrl': 'https://dynamic.invalid/depotkeys.json',
        'tokenKeysUrl': 'https://dynamic.invalid/appaccesstokens.json',
      });
      final cache = service(dynamicRunner: runner);
      await cache.upsert(dynamic);
      await cache.update(dynamic.id);
      expect(runner.executedScript, contains('function download'));
      final resolved = cache.subscriptions.firstWhere(
        (source) => source.id == dynamic.id,
      );
      expect(resolved.depotKeysUrl, 'https://dynamic.invalid/depotkeys.json');
      expect(
        resolved.tokenKeysUrl,
        'https://dynamic.invalid/appaccesstokens.json',
      );
      expect((await cache.readCache(dynamic.id)).depotKeys[11], key('b'));
    },
  );

  test(
    'persisted SteamToolbox source upgrades to the dynamic script',
    () async {
      final legacy = KeyCacheSubscription(
        id: 'steam-toolbox',
        name: 'SteamToolbox 兼容缓存',
        depotKeysUrl: 'https://legacy.invalid/depotkeys.json',
        tokenKeysUrl: 'https://legacy.invalid/appaccesstokens.json',
      );
      final file = File(paths.file('data/key-cache-subscriptions.json'));
      await file.parent.create(recursive: true);
      await file.writeAsString(
        protect(
          jsonEncode({
            'sources': [legacy.toJson()],
          }),
        ),
      );

      final cache = service();
      await cache.load();
      final upgraded = cache.subscriptions.single;
      expect(upgraded.name, 'SteamToolbox');
      expect(upgraded.addressMode, KeySubscriptionAddressMode.script);
      expect(upgraded.dynamicScript, contains('toolbox2.txt'));
      expect(upgraded.depotKeysUrl, isEmpty);
      expect(upgraded.tokenKeysUrl, isEmpty);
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
    'completed reads release their table and load the next snapshot',
    () async {
      final cache = service();
      await cache.upsert(custom);
      await cache.update(custom.id);
      final first = await cache.readCache(custom.id);
      final second = await cache.readCache(custom.id);
      expect(second, isNot(same(first)));
      expect(second.depotKeys, first.depotKeys);
      expect(second.appTokens, first.appTokens);

      final encrypted = File(
        paths.file('cache/key-subscriptions/custom/keys.json.dpapi'),
      );
      await encrypted.writeAsString(
        protect(
          jsonEncode({
            'depotKeys': {'11': key('c')},
            'appTokens': {'10': '111'},
          }),
        ),
      );
      final replaced = await cache.readCache(custom.id);
      expect(replaced.depotKeys, {11: key('c')});
      expect(replaced.appTokens, {10: '111'});
      expect(first.depotKeys[11], key('b'));
    },
  );

  test('overlapping reads share one table only while loading', () async {
    final cache = service();
    await cache.upsert(custom);
    final encrypted = File(
      paths.file('cache/key-subscriptions/custom/keys.json.dpapi'),
    );
    await encrypted.parent.create(recursive: true);
    await encrypted.writeAsString(
      protect(
        jsonEncode({
          'depotKeys': {'11': key('b')},
          'appTokens': {'10': '111'},
        }),
      ),
    );

    final reads = await Future.wait([
      cache.readCache(custom.id),
      cache.readCache(custom.id),
    ]);
    expect(reads[1], same(reads[0]));
    expect(reads[0].depotKeys, {11: key('b')});
    expect(() => reads[0].depotKeys[12] = key('c'), throwsUnsupportedError);
    expect(await cache.readCache(custom.id), isNot(same(reads[0])));
  });

  test('a failed shared read does not retain the failed load', () async {
    final cache = service();
    await cache.upsert(custom);
    final encrypted = File(
      paths.file('cache/key-subscriptions/custom/keys.json.dpapi'),
    );
    await encrypted.parent.create(recursive: true);
    await encrypted.writeAsString(protect('{'));
    await expectLater(cache.readCache(custom.id), throwsFormatException);
    await encrypted.writeAsString(
      protect(
        jsonEncode({
          'depotKeys': {'11': key('b')},
          'appTokens': {'10': '111'},
        }),
      ),
    );
    expect((await cache.readCache(custom.id)).depotKeys, {11: key('b')});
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
      await cache.remove('default');
      await cache.remove('steam-toolbox');
      await cache.upsert(custom);
      const second = KeyCacheSubscription(
        id: 'second',
        name: 'Second fixture',
        depotKeysUrl: 'https://second.invalid/depotkeys.json',
        tokenKeysUrl: 'https://second.invalid/appaccesstokens.json',
      );
      await cache.upsert(second);
      final firstFile = File(
        paths.file('cache/key-subscriptions/custom/keys.json.dpapi'),
      );
      final secondFile = File(
        paths.file('cache/key-subscriptions/second/keys.json.dpapi'),
      );
      await firstFile.parent.create(recursive: true);
      await secondFile.parent.create(recursive: true);
      await firstFile.writeAsString(
        protect(
          jsonEncode({
            'depotKeys': {'11': key('a')},
            'appTokens': <String, String>{},
          }),
        ),
      );
      await secondFile.writeAsString(
        protect(
          jsonEncode({
            'depotKeys': {'11': key('b'), '12': key('c')},
            'appTokens': <String, String>{},
          }),
        ),
      );

      expect(await cache.cachedDepotKeys([11]), {11: key('a')});
      expect(await cache.cachedDepotKeys([11, 12]), {
        11: key('b'),
        12: key('c'),
      });
      await firstFile.writeAsString(protect('{'));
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
      await expectLater(cache.update(custom.id), throwsFormatException);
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
        '12': 123,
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
      tokenPayload = jsonEncode({'10': '123', '11': '255', '12': '300'});
      final cache = service();
      await cache.upsert(custom);
      final first = await cache.update(custom.id);
      expect(first.depotKeys.added, 3);
      expect(first.appTokens.added, 3);
      await cache.upsert(
        cache.subscriptions.last.copyWith(depotCount: 999, tokenCount: 999),
      );
      final encrypted = File(
        paths.file('cache/key-subscriptions/custom/keys.json.dpapi'),
      );
      final persisted =
          jsonDecode(unprotect(await encrypted.readAsString())) as Map;
      (persisted['depotKeys'] as Map)['10'] = key('A');
      await encrypted.writeAsString(protect(jsonEncode(persisted)));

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
      final encrypted = File(
        paths.file('cache/key-subscriptions/custom/keys.json.dpapi'),
      );
      final content = await encrypted.readAsString();
      for (final payload in [
        '[]',
        '{',
        jsonEncode({'10': '123', '010': '456'}),
        jsonEncode({'10': '-1', '010': '456'}),
        jsonEncode({'10': '-1'}),
      ]) {
        tokenPayload = payload;
        await expectLater(cache.update(custom.id), throwsFormatException);
        final retained = await cache.readCache(custom.id);
        expect(retained.depotKeys, previous.depotKeys);
        expect(retained.appTokens, previous.appTokens);
        expect(cache.subscriptions.last.lastUpdated, stamp);
        expect(await encrypted.readAsString(), content);
      }
      tokenPayload = '{"10":"123"}';
      depotPayload = '{"11":"invalid"}';
      await expectLater(cache.update(custom.id), throwsFormatException);
      expect(await encrypted.readAsString(), content);
    },
  );

  test(
    'persisted cache still rejects invalid entries instead of skipping',
    () async {
      final cache = service();
      await cache.upsert(custom);
      final encrypted = File(
        paths.file('cache/key-subscriptions/custom/keys.json.dpapi'),
      );
      await encrypted.parent.create(recursive: true);
      for (final token in ['invalid', '+123', ' 123 ']) {
        await encrypted.writeAsString(
          protect(
            jsonEncode({
              'depotKeys': {'11': key('a')},
              'appTokens': {'10': '123', '8000001': token},
            }),
          ),
        );
        cache.clearMemoryCache();
        await expectLater(cache.readCache(custom.id), throwsFormatException);
      }
    },
  );

  test(
    'configuration save failure restores previous encrypted cache',
    () async {
      final protector = _ConfigurationProtector();
      var updated = false;
      final cache = KeyCacheService(
        paths: paths,
        settings: settings,
        protect: protector.call,
        unprotect: unprotect,
        httpClient: MockClient(
          (request) async => http.Response(
            request.url.path.endsWith('depotkeys.json')
                ? jsonEncode({'11': key(updated ? 'b' : 'a')})
                : jsonEncode({'10': updated ? '456' : '123'}),
            200,
          ),
        ),
      );
      services.add(cache);
      await cache.upsert(custom);
      await cache.update(custom.id);
      final previous = await cache.readCache(custom.id);
      final stamp = cache.subscriptions.last.lastUpdated;
      final encrypted = File(
        paths.file('cache/key-subscriptions/custom/keys.json.dpapi'),
      );
      final content = await encrypted.readAsString();
      updated = true;
      protector.fail = true;
      await expectLater(cache.update(custom.id), throwsStateError);
      expect((await cache.readCache(custom.id)).appTokens, previous.appTokens);
      expect((await cache.readCache(custom.id)).depotKeys, previous.depotKeys);
      expect(cache.subscriptions.last.lastUpdated, stamp);
      expect(await encrypted.readAsString(), content);
      cache.clearMemoryCache();
      expect((await cache.readCache(custom.id)).appTokens, previous.appTokens);
    },
  );

  test(
    'due updates return source results and keep every completion summary',
    () async {
      final cache = service();
      await cache.load();
      await cache.remove('default');
      await cache.remove('steam-toolbox');
      await cache.upsert(custom);
      await cache.upsert(
        const KeyCacheSubscription(
          id: 'other',
          name: 'Other fixture',
          depotKeysUrl: 'https://fixtures.invalid/depotkeys.json',
          tokenKeysUrl: 'https://fixtures.invalid/appaccesstokens.json',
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

  test(
    'source boundary rejects traversal, plaintext transport and userinfo',
    () async {
      final cache = service();
      await expectLater(
        cache.upsert(
          const KeyCacheSubscription(
            id: '../outside',
            name: 'Bad',
            depotKeysUrl: 'https://x.invalid/a',
            tokenKeysUrl: 'https://x.invalid/b',
          ),
        ),
        throwsFormatException,
      );
      await expectLater(
        cache.upsert(custom.copyWith(depotKeysUrl: 'http://x.invalid/a')),
        throwsFormatException,
      );
      await expectLater(
        cache.upsert(
          custom.copyWith(tokenKeysUrl: 'https://user:pass@x.invalid/a'),
        ),
        throwsFormatException,
      );
      expect(networkCalls, 0);
    },
  );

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
      await cache.remove('default');
      await cache.remove('steam-toolbox');
      await cache.upsert(custom);
      await cache.update(custom.id);
      final calls = networkCalls;
      await cache.updateDue();
      expect(networkCalls, calls);
      await cache.upsert(cache.subscriptions.single.copyWith(intervalHours: 0));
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
    'offline generation only reads cached metadata and saving is explicit',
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
        cache.generateOffline(10, sourceId: custom.id),
        throwsStateError,
      );
      await cache.refreshAppMetadata(10, sourceId: custom.id);
      final calls = networkCalls;
      final unpinned = await cache.generateOffline(
        10,
        sourceId: custom.id,
        dlcIds: {20},
      );
      expect(unpinned.lua, contains('--setManifestid(11,"123456789012345",0)'));
      final preview = await cache.generateOffline(
        10,
        sourceId: custom.id,
        dlcIds: {20},
        pinManifests: true,
      );
      expect(networkCalls, calls);
      expect(metadataCalls, 3);
      expect(preview.lua, contains('addappid(20)'));
      expect(preview.lua, isNot(contains('addappid(30)')));
      expect(preview.lua, isNot(contains('addappid(31, 1,')));
      expect(preview.lua, contains('setManifestid(11,"123456789012345",0)'));
      expect(preview.skippedDlcIds, isEmpty);
      final file = File(p.join(directory.path, '10.lua'));
      expect(await file.exists(), isFalse);
      await cache.savePreview(preview, file);
      expect(await file.readAsString(), preview.lua);
      await expectLater(
        cache.savePreview(preview, file),
        throwsA(isA<FileSystemException>()),
      );
      expect(await file.readAsString(), preview.lua);
    },
  );

  test('keyless selected DLC remains in generated Lua as an AppID', () {
    final preview = buildKeyCacheLua(
      main: SteamAppInfo(
        appId: 10,
        name: 'Fixture game',
        depots: const [],
        dlcAppIds: const [20],
        data: const {},
      ),
      dlcs: [
        SteamAppInfo(
          appId: 20,
          name: 'Fixture DLC',
          depots: const [SteamDepotInfo(depotId: 200, appId: 20)],
          dlcAppIds: const [],
          data: const {},
        ),
      ],
      cache: KeyCacheData(depotKeys: {99: key('a')}),
      sourceName: 'Fixture source',
      dlcIds: const {20},
      pinManifests: false,
    );

    expect(preview.lua, contains('addappid(20)'));
    expect(preview.lua, isNot(contains('addappid(200')));
    expect(preview.missingDepotIds, [200]);
    expect(preview.skippedDlcIds, isEmpty);
  });

  test('cache parser preserves 64-bit tokens without numeric precision loss', () {
    final data = parseKeyCache(
      '{"10":"${key('a')}"}',
      '{"0":"0","10":"18446744073709551615","11":"'
          '0000000000000000000000000000000000000000000000000000000000000001"}',
    );
    expect(data.appTokens[0], '0');
    expect(data.appTokens[10], '18446744073709551615');
    expect(data.appTokens[11], '1');
    expect(
      () => parseKeyCache('{"10":"not-a-key"}', '{}'),
      throwsFormatException,
    );
    expect(
      () => parseKeyCache('{}', '{"10":"18446744073709551616"}'),
      throwsFormatException,
    );
    expect(() => parseKeyCache('{}', '{"10":123}'), throwsFormatException);
    expect(
      () => parseKeyCache('{"0":"${key('a')}"}', '{}'),
      throwsFormatException,
    );
  });

  test('explicit sources keep keys, metadata and tokens independent', () async {
    final tokens = <String?>[];
    final cache = KeyCacheService(
      paths: paths,
      settings: settings,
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
    const second = KeyCacheSubscription(
      id: 'second',
      name: 'Second source',
      depotKeysUrl: 'https://second.invalid/depotkeys.json',
      tokenKeysUrl: 'https://second.invalid/appaccesstokens.json',
    );
    await cache.upsert(custom);
    await cache.upsert(second);
    await cache.update(custom.id);
    await cache.update(second.id);

    await cache.refreshAppMetadata(10, sourceId: custom.id);
    await cache.refreshAppMetadata(10, sourceId: second.id);
    expect(tokens, ['111', '222']);
    final first = await cache.generateOffline(10, sourceId: custom.id);
    final other = await cache.generateOffline(10, sourceId: second.id);
    expect(first.sourceName, custom.name);
    expect(first.name, 'Game from token 111');
    expect(first.lua, contains(key('a')));
    expect(first.lua, contains('addtoken(10, "111")'));
    expect(other.sourceName, second.name);
    expect(other.name, 'Game from token 222');
    expect(other.lua, contains(key('b')));
    expect(other.lua, contains('addtoken(10, "222")'));
    expect((await cache.readCache(second.id)).appTokens[10], '222');
    expect((await cache.readCache(custom.id)).appTokens[10], '111');

    final restored = service();
    await restored.load();
    expect(
      (await restored.generateOffline(10, sourceId: second.id)).name,
      'Game from token 222',
    );
  });

  test('subscriptions persist without a global active source', () async {
    final cache = service();
    await cache.load();
    await cache.remove('default');
    await cache.remove('steam-toolbox');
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
