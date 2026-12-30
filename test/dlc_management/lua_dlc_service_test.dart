import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_resolver.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_registry.dart';
import 'package:fl_steam_lua/features/dlc_management/lua_dlc_service.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/steam_protocol/app_info.dart';
import 'package:fl_steam_lua/features/store/store_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

String _protect(String value) => base64Encode(utf8.encode(value));
String _unprotect(String value) => utf8.decode(base64Decode(value));
String _key(String character) => List.filled(64, character).join();

class _Library extends LibraryService {
  _Library({required super.paths, required super.settings});

  final List<GameEntry> entries = [];
  String lua = '';
  String? saved;
  int saves = 0;
  bool failSave = false;
  LuaValidationResult validation = const LuaValidationResult(
    LuaValidationStatus.requested,
  );

  @override
  List<GameEntry> get games => List.unmodifiable(entries);

  @override
  Future<String> readLua(int appId) async => lua;

  @override
  Future<LuaValidationResult> saveLua(int appId, String content) async {
    saves++;
    if (failSave) throw const FileSystemException('Fixture save failure');
    saved = content;
    lua = content;
    return validation;
  }
}

class _Store extends StoreService {
  final requestedIds = <int>[];
  final requestedTypeIds = <List<int>>[];

  @override
  Future<StoreGameDetails> details(int appId, {Future<void>? cancelled}) async {
    requestedIds.add(appId);
    throw StateError('DLC metadata must not use the Store');
  }

  @override
  Future<Map<int, String>> typesForIds(
    Iterable<int> appIds, {
    Future<void>? cancelled,
  }) async {
    requestedTypeIds.add(appIds.toList());
    throw StateError('DLC metadata must not use the Store');
  }
}

class _Registry implements ContentSourceRegistry {
  _Registry(this.keyCache);

  @override
  final KeyCacheService keyCache;
  final Map<String, ContentSourceDefinition> definitions = {};
  final Map<String, ContentSourcePayload> payloads = {};
  final requestedDlcIds = <Set<int>>[];
  final requestedKeyIds = <(Set<int>?, Set<int>?)>[];

  @override
  ContentSourceDefinition source(String id) => definitions[id]!;

  @override
  Future<ContentSourcePayload> fetch(
    String sourceId,
    int appId, {
    required Set<ContentCapability> requestedCapabilities,
    ({int depotId, String manifestId})? manifestRequest,
    List<ManifestPin> manifestPins = const [],
    Set<int> dlcIds = const {},
    bool pinManifests = false,
    bool refreshMetadata = true,
    TaskContext? task,
  }) async {
    requestedDlcIds.add(Set.of(dlcIds));
    return payloads[sourceId]!;
  }

  @override
  Future<bool> hasKeyCache(String sourceId) =>
      keyCache.hasDatabase(sourceId.substring(sourceId.indexOf(':') + 1));

  @override
  Future<KeyCacheData> readKeyCache(
    String sourceId, {
    Iterable<int>? depotIds,
    Iterable<int>? appIds,
  }) {
    requestedKeyIds.add((depotIds?.toSet(), appIds?.toSet()));
    final id = sourceId.substring(sourceId.indexOf(':') + 1);
    return depotIds == null && appIds == null
        ? keyCache.readCache(id)
        : keyCache.queryKeys(
            id,
            depotIds: depotIds ?? const [],
            appIds: appIds ?? const [],
          );
  }

  @override
  Future<void> update(String sourceId, {TaskContext? task}) => keyCache.update(
    sourceId.substring(sourceId.indexOf(':') + 1),
    task: task,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory directory;
  late AppPaths paths;
  late SettingsStore settings;
  late _Library library;
  late _Store store;
  late KeyCacheService keyCache;
  late _Registry registry;
  late ContentResolver resolver;
  late LuaDlcService service;
  late Map<int, Map<String, dynamic>> metadataById;
  late Map<String, Map<String, String>> depotKeysByHost;
  late Map<String, Map<String, String>> tokensByHost;
  late List<(int, String?)> metadataCalls;
  late List<Uri> httpCalls;

  const game = GameEntry(
    appId: 100,
    name: 'Fixture game',
    luaPath: 'C:/FixtureSteam/config/lua/100.lua',
  );
  const lua = 'addappid(100)\naddappid(200)\n';
  final key = _key('a');
  final otherKey = _key('b');
  final sameIdKey = _key('c');

  void officialDlcIds(List<int> ids) {
    metadataById[100]!['extended'] = {'listofdlc': ids.join(',')};
  }

  Future<void> selectSource(String id, ContentSourceKind kind) async {
    registry.definitions[id] = ContentSourceDefinition(
      id: id,
      name: 'Fixture source',
      kind: kind,
      capabilities: const {ContentCapability.lua},
    );
    if (kind == ContentSourceKind.database) return;
    registry.payloads[id] = ContentSourcePayload(
      artifacts: [
        ContentArtifact(
          filename: '100.lua',
          bytes: utf8.encode(
            'addappid(100)\n'
            'addappid(200)\n'
            'addappid(201)\n'
            'addappid(2101, 1, "$key")\n'
            'addappid(2202, 1, "$key")\n',
          ),
          capability: ContentCapability.lua,
          sourceId: id,
        ),
      ],
    );
  }

  Future<LuaDlcSaveResult> addAndSave(
    LuaDlcSnapshot snapshot,
    Iterable<LuaDlcEntry> entries, {
    bool manual = false,
  }) async {
    final changed = service.stageAdd(snapshot, entries, manual: manual);
    final result = await service.saveDraft(snapshot);
    return LuaDlcSaveResult(
      snapshot: result.snapshot,
      changed: changed,
      validation: result.validation,
    );
  }

  Future<LuaDlcSaveResult> addCandidatesAndSave(
    LuaDlcSnapshot snapshot,
    Iterable<DlcAttachmentCandidate> candidates, {
    bool manual = false,
  }) async {
    final changed = service.stageAddCandidates(
      snapshot,
      candidates,
      manual: manual,
    );
    final result = await service.saveDraft(snapshot);
    return LuaDlcSaveResult(
      snapshot: result.snapshot,
      changed: changed,
      validation: result.validation,
    );
  }

  Future<void> addSubscription(
    String id, {
    required Map<String, String> depotKeys,
    required Map<String, String> tokens,
    bool update = true,
  }) async {
    final host = '$id.invalid';
    depotKeysByHost[host] = depotKeys;
    tokensByHost[host] = tokens;
    await keyCache.upsert(
      KeyCacheSubscription(
        id: id,
        name: '$id source',
        script: await File(
          'assets/content_source_templates/key_subscription.js',
        ).readAsString(encoding: utf8),
        values: {
          'depotKeysUrl': 'https://$host/depotkeys.json',
          'tokenKeysUrl': 'https://$host/tokens.json',
        },
      ),
    );
    await selectSource('subscription:$id', ContentSourceKind.database);
    if (update) await keyCache.update(id);
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fl-lua-dlc-service-');
    paths = AppPaths(p.join(directory.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    library = _Library(paths: paths, settings: settings)
      ..entries.add(game)
      ..lua = lua;
    store = _Store();
    metadataCalls = [];
    httpCalls = [];
    metadataById = {
      100: {
        'common': {'name': 'Fixture game'},
        'extended': {'listofdlc': '200,200'},
        'depots': {
          '2101': {
            'dlcappid': '200',
            'manifests': {
              'public': {'gid': '1'},
            },
          },
        },
      },
      200: {
        'common': {'name': 'Fixture DLC', 'type': 'DLC'},
        'extended': {'dlcforappid': '100'},
        'depots': {
          '2202': {
            'manifests': {
              'public': {'gid': '1'},
            },
          },
        },
      },
      201: {
        'common': {'name': 'Second fixture DLC', 'type': 'DLC'},
        'extended': {'dlcforappid': '100'},
        'depots': <String, dynamic>{},
      },
    };
    depotKeysByHost = {
      'fixture.invalid': {'200': sameIdKey, '2101': key, '2202': key},
    };
    tokensByHost = {
      'fixture.invalid': {'100': '123', '200': '456'},
    };
    keyCache = KeyCacheService(
      paths: paths,
      settings: settings,
      protect: _protect,
      unprotect: _unprotect,
      assetLoader: (path) => File(path).readAsString(encoding: utf8),
      metadataLoader: (id, token) async {
        metadataCalls.add((id, token));
        final data = metadataById[id];
        if (data == null) throw const FormatException('Unavailable AppInfo');
        return SteamAppInfo.fromData(id, data);
      },
      httpClient: MockClient((request) async {
        httpCalls.add(request.url);
        return http.Response(
          request.url.path.endsWith('depotkeys.json')
              ? jsonEncode(depotKeysByHost[request.url.host]!)
              : jsonEncode(tokensByHost[request.url.host]!),
          200,
        );
      }),
    );
    await keyCache.upsert(
      KeyCacheSubscription(
        id: 'fixture',
        name: 'Fixture source',
        script: await File(
          'assets/content_source_templates/key_subscription.js',
        ).readAsString(encoding: utf8),
        values: const {
          'depotKeysUrl': 'https://fixture.invalid/depotkeys.json',
          'tokenKeysUrl': 'https://fixture.invalid/tokens.json',
        },
      ),
    );
    await keyCache.update('fixture');
    registry = _Registry(keyCache);
    resolver = ContentResolver(registry);
    service = LuaDlcService(
      library: library,
      store: store,
      sources: registry,
      resolver: resolver,
    );
    httpCalls.clear();
  });

  tearDown(() async {
    await keyCache.shutdown();
    keyCache.dispose();
    library.dispose();
    store.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  test('loads the SteamCMD DLC list and classifies the current Lua', () async {
    final snapshot = await service.load(game);

    expect(snapshot.officialDlcIds, [200]);
    expect(snapshot.canEdit, isTrue);
    expect(snapshot.source, lua);
    expect(snapshot.document.entries.map((entry) => entry.appId), [200]);
    expect(snapshot.officialDlc.first.appId, 200);
  });

  test(
    'unused depot links keep the DLC and allow AppID-only draft additions',
    () async {
      metadataById[100]!['depots'] = {
        '2101': {'dlcappid': '200'},
      };
      metadataById[200]!.remove('depots');
      library.lua = 'addappid(100)\n';
      final snapshot = await service.load(game);
      await service.resolveMetadata(snapshot);
      final candidates = await service.candidates(snapshot);

      expect(snapshot.officialDlcIds, [200]);
      expect(snapshot.infoFor(200).depotKind, DlcDepotKind.shared);
      expect(snapshot.dlcDepotIds[200] ?? const <int>{}, isEmpty);
      expect(candidates.single.canAdd, isTrue);
      expect(candidates.single.hasKey, isFalse);
      expect(snapshot.missingDepotKeys(candidates.single.luaEntry), isEmpty);

      final changed = service.stageAddCandidates(snapshot, candidates);

      expect(changed, 1);
      expect(snapshot.document.source, 'addappid(100)\naddappid(200)\n');
      expect(snapshot.document.source, isNot(contains('2101')));
      expect(
        snapshot.missingDepotKeys(snapshot.document.entries.single),
        isEmpty,
      );
      expect(snapshot.isDirty, isTrue);
      expect(library.lua, 'addappid(100)\n');
      expect(library.saves, 0);
    },
  );

  test(
    'does not convert a SteamCMD lookup failure into an empty list',
    () async {
      metadataById.remove(100);

      await expectLater(service.load(game), throwsA(isA<FormatException>()));
    },
  );

  test(
    'script content sources supply DLC candidates without depot metadata',
    () async {
      await selectSource('script:fixture', ContentSourceKind.query);
      registry.payloads['script:fixture'] = ContentSourcePayload(
        artifacts: [
          ContentArtifact(
            filename: '100.lua',
            bytes: utf8.encode('addappid(100)\naddappid(200, 1, "$key")\n'),
            capability: ContentCapability.lua,
            sourceId: 'script:fixture',
          ),
        ],
      );
      final snapshot = await service.load(game);

      final candidates = await service.candidates(
        snapshot,
        sourceId: 'script:fixture',
      );

      expect(registry.requestedDlcIds, [
        <int>{200},
      ]);
      expect(candidates.map((candidate) => candidate.appId), [200]);
      expect(candidates.single.hasKey, isTrue);
    },
  );

  test(
    'adds related off-list DLC and remembers its identity after reloading',
    () async {
      metadataById[300] = {
        'common': {'name': 'Unlisted DLC', 'type': 'DLC'},
        'extended': {'dlcforappid': '100'},
        'depots': <String, dynamic>{},
      };
      metadataById[301] = {
        'common': {'name': 'Other game DLC', 'type': 'DLC'},
        'extended': {'dlcforappid': '999'},
      };
      metadataById[302] = {
        'common': {'name': 'Ordinary app', 'type': 'Game'},
        'extended': {'dlcforappid': '100'},
      };
      await selectSource('script:fixture', ContentSourceKind.query);
      registry.payloads['script:fixture'] = ContentSourcePayload(
        artifacts: [
          ContentArtifact(
            filename: '100.lua',
            bytes: utf8.encode(
              'addappid(100)\n'
              'addappid(300)\n'
              'addappid(301)\n'
              'addappid(302)\n'
              // Unavailable AppInfo must not turn an unknown ID into a DLC.
              'addappid(303)\n',
            ),
            capability: ContentCapability.lua,
            sourceId: 'script:fixture',
          ),
        ],
      );
      final snapshot = await service.load(game);

      final candidates = await service.candidates(
        snapshot,
        sourceId: 'script:fixture',
      );

      expect(candidates.map((candidate) => candidate.appId), [300]);
      expect(store.requestedTypeIds, isEmpty);
      expect(store.requestedIds, isEmpty);
      expect(
        metadataCalls.map((call) => call.$1),
        containsAll([100, 300, 301, 302, 303]),
      );
      final added = await addAndSave(
        snapshot,
        candidates.map((candidate) => candidate.luaEntry),
      );
      expect(added.changed, 1);
      expect(library.lua, contains('addappid(300)'));

      final refreshed = await service.load(game);
      expect(refreshed.document.entries.map((entry) => entry.appId), [
        200,
        300,
      ]);
    },
  );

  test(
    'subscription candidates use SteamCMD IDs and cached associations only',
    () async {
      await selectSource('subscription:fixture', ContentSourceKind.database);
      final snapshot = await service.load(game);
      final storeRequests = List<int>.of(store.requestedIds);

      final initial = await service.candidates(
        snapshot,
        sourceId: 'subscription:fixture',
      );

      expect(initial.map((candidate) => candidate.appId), [200]);
      expect(initial.single.key, isNull);
      expect(initial.single.depotKeys, {2101: key});
      expect(initial.single.hasKey, isTrue);
      expect(initial.single.canAdd, isTrue);
      expect(initial.single.luaEntry.token, '456');
      expect(registry.requestedKeyIds, hasLength(1));
      expect(registry.requestedKeyIds.first.$1, {2101});
      expect(registry.requestedKeyIds.first.$2, {200});
      expect(metadataCalls, [(100, null)]);
      expect(httpCalls, isEmpty);
      expect(registry.requestedDlcIds, isEmpty);
      expect(store.requestedIds, storeRequests);
      expect(store.requestedTypeIds, isEmpty);

      await service.supplementKeys(snapshot);
      expect(metadataCalls, unorderedEquals([(100, null), (200, null)]));
      metadataCalls.clear();
      final cached = await service.candidates(
        snapshot,
        sourceId: 'subscription:fixture',
      );

      expect(cached.map((candidate) => candidate.appId), [200]);
      expect(cached.single.key, isNull);
      expect(cached.single.depotKeys, {2101: key, 2202: key});
      expect(cached.single.luaEntry.token, '456');
      expect(registry.requestedKeyIds, hasLength(2));
      expect(registry.requestedKeyIds.last.$1, {2101, 2202});
      expect(registry.requestedKeyIds.last.$2, {200});
      expect(snapshot.dlcDepotIds[200], {2101, 2202});
      expect(snapshot.document.entries.single.depotKeys, isEmpty);
      expect(snapshot.document.entries.single.hasKey, isFalse);
      expect(metadataCalls, isEmpty);
      expect(httpCalls, isEmpty);
      expect(registry.requestedDlcIds, isEmpty);
      expect(store.requestedIds, storeRequests);
      expect(library.lua, lua);
      expect(library.saved, isNull);
    },
  );

  test(
    'an uncached subscription downloads once and uses the updated cache',
    () async {
      await addSubscription(
        'fresh',
        depotKeys: {'200': sameIdKey},
        tokens: {'100': '700', '200': '789'},
        update: false,
      );
      final snapshot = await service.load(game);

      final initial = await service.candidates(
        snapshot,
        sourceId: 'subscription:fresh',
      );
      final repeated = await service.candidates(
        snapshot,
        sourceId: 'subscription:fresh',
      );

      expect(initial.single.luaEntry.token, '789');
      expect(repeated.single.luaEntry.token, '789');
      expect(initial.single.hasKey, isFalse);
      expect(httpCalls, hasLength(2));
      expect(httpCalls.map((uri) => uri.host).toSet(), {'fresh.invalid'});
      expect(httpCalls.map((uri) => uri.path).toList()..sort(), [
        '/depotkeys.json',
        '/tokens.json',
      ]);
      expect(metadataCalls, [(100, null)]);
      expect(registry.requestedDlcIds, isEmpty);
      expect(store.requestedIds, isEmpty);
      expect(store.requestedTypeIds, isEmpty);
      expect(library.saved, isNull);
    },
  );

  test(
    'an updated subscription without matching DLC IDs stays local',
    () async {
      await addSubscription(
        'unmatched',
        depotKeys: {'9001': key},
        tokens: {'9000': '123'},
      );
      final snapshot = await service.load(game);
      httpCalls.clear();

      for (var attempt = 0; attempt < 2; attempt++) {
        final candidates = await service.candidates(
          snapshot,
          sourceId: 'subscription:unmatched',
        );
        expect(candidates.single.hasKey, isFalse);
        expect(candidates.single.luaEntry.token, isNull);
      }
      expect(httpCalls, isEmpty);
    },
  );

  test(
    'public associations are reused across sources and fresh snapshots',
    () async {
      officialDlcIds([200, 201]);
      await selectSource('subscription:fixture', ContentSourceKind.database);
      await addSubscription(
        'other',
        depotKeys: {'2101': otherKey, '2202': otherKey},
        tokens: {'100': '900', '200': '987', '201': '654'},
      );
      httpCalls.clear();
      final snapshot = await service.load(game);

      await service.supplementKeys(snapshot);
      final first = await service.candidates(
        snapshot,
        sourceId: 'subscription:fixture',
      );
      final second = await service.candidates(
        snapshot,
        sourceId: 'subscription:other',
      );
      final official = await service.candidates(snapshot);

      expect(
        metadataCalls,
        unorderedEquals([(100, null), (200, null), (201, null)]),
      );
      expect(first.map((candidate) => candidate.appId), [200, 201]);
      expect(first.first.depotKeys, {2101: key, 2202: key});
      expect(first.first.luaEntry.token, '456');
      expect(second.first.depotKeys, {2101: otherKey, 2202: otherKey});
      expect(second.first.luaEntry.token, '987');
      expect(second.last.hasKey, isFalse);
      expect(second.last.luaEntry.token, '654');
      expect(official.map((candidate) => candidate.appId), [200, 201]);
      expect(official.every((candidate) => !candidate.hasKey), isTrue);
      expect(
        official.every((candidate) => candidate.luaEntry.token == null),
        isTrue,
      );
      expect(snapshot.dlcDepotIds[200], {2101, 2202});
      expect((await keyCache.cachedPublicAppMetadata(201))!.depots, isEmpty);

      final refreshed = await service.load(game);
      await service.supplementKeys(refreshed);
      final reused = await service.candidates(
        refreshed,
        sourceId: 'subscription:other',
      );

      expect(reused.first.depotKeys, {2101: otherKey, 2202: otherKey});
      expect(refreshed.dlcDepotIds[200], {2101, 2202});
      expect(
        metadataCalls,
        unorderedEquals([(100, null), (200, null), (201, null)]),
      );
      expect(httpCalls, isEmpty);
      expect(registry.requestedDlcIds, isEmpty);
      expect(store.requestedIds, isEmpty);
      expect(store.requestedTypeIds, isEmpty);
      expect(library.lua, lua);
      expect(library.saved, isNull);
    },
  );

  test('only a verified same-ID depot becomes a direct DLC key', () async {
    metadataById[200] = {
      'common': {'name': 'Fixture DLC', 'type': 'DLC'},
      'extended': {'dlcforappid': '100'},
      'depots': {
        '200': {
          'manifests': {
            'public': {'gid': '1'},
          },
        },
        '2202': {
          'manifests': {
            'public': {'gid': '1'},
          },
        },
      },
    };
    await selectSource('subscription:fixture', ContentSourceKind.database);
    final snapshot = await service.load(game);
    await service.supplementKeys(snapshot);

    final candidates = await service.candidates(
      snapshot,
      sourceId: 'subscription:fixture',
    );
    final candidate = candidates.single;
    expect(candidate.key, sameIdKey);
    expect(candidate.depotKeys[2101], key);
    expect(candidate.depotKeys[2202], key);

    final added = await addAndSave(snapshot, [candidate.luaEntry]);
    expect(added.changed, 1);
    expect(library.lua, contains('addappid(200, 1, "$sameIdKey")'));
    expect(library.lua, contains('addappid(2101, 1, "$key")'));
    expect(library.lua, contains('addappid(2202, 1, "$key")'));
    expect(added.snapshot.document.entries.single.key, sameIdKey);
  });

  test(
    'batch protects depot keys and manual AppID-only application clears them',
    () async {
      await selectSource('subscription:fixture', ContentSourceKind.database);
      final snapshot = await service.load(game);
      await service.supplementKeys(snapshot);
      final keyed = await service.candidates(
        snapshot,
        sourceId: 'subscription:fixture',
      );
      final added = await addAndSave(
        snapshot,
        keyed.map((candidate) => candidate.luaEntry),
      );

      expect(added.changed, 1);
      expect(added.validation.status, LuaValidationStatus.requested);
      expect(library.lua, contains('addappid(200)'));
      expect(library.lua, isNot(contains('addappid(200, 1')));
      expect(library.lua, contains('addappid(2101, 1, "$key")'));
      expect(library.lua, contains('addappid(2202, 1, "$key")'));
      expect(library.lua, contains('addtoken(200, "456")'));
      final keyedLua = library.lua;
      final official = await service.candidates(added.snapshot);
      final protected = await addAndSave(
        added.snapshot,
        official.map((candidate) => candidate.luaEntry),
      );

      expect(protected.changed, 0);
      expect(library.lua, keyedLua);
      final manual = await addAndSave(
        protected.snapshot,
        official.map((candidate) => candidate.luaEntry),
        manual: true,
      );

      expect(manual.changed, 1);
      expect(library.lua, contains('addappid(200)'));
      expect(library.lua, isNot(contains('addappid(2101')));
      expect(library.lua, isNot(contains('addappid(2202')));
      expect(library.lua, contains('addtoken(200, "456")'));
      expect(manual.snapshot.document.entries.single.hasKey, isFalse);
    },
  );

  test('a missing DLC cache token preserves the existing Lua token', () async {
    tokensByHost['fixture.invalid']!.remove('200');
    await keyCache.update('fixture');
    await selectSource('subscription:fixture', ContentSourceKind.database);
    library.lua = '${lua}addtoken(200, "789")\n';
    final snapshot = await service.load(game);
    await service.supplementKeys(snapshot);

    final candidates = await service.candidates(
      snapshot,
      sourceId: 'subscription:fixture',
    );
    expect(candidates.single.luaEntry.token, isNull);
    final added = await addAndSave(
      snapshot,
      candidates.map((candidate) => candidate.luaEntry),
      manual: true,
    );

    expect(added.changed, 1);
    expect(library.lua, contains('addtoken(200, "789")'));
    expect(library.lua, isNot(contains('addtoken(200, "123")')));
    expect(RegExp(r'addtoken\(200').allMatches(library.lua), hasLength(1));
  });

  test(
    'add and remove save through library validation and refresh the snapshot',
    () async {
      officialDlcIds([200, 201]);
      final snapshot = await service.load(game);
      await selectSource('subscription:fixture', ContentSourceKind.database);
      await service.candidates(snapshot, sourceId: 'subscription:fixture');
      final added = await addAndSave(snapshot, const [LuaDlcEntry(appId: 201)]);

      expect(added.changed, 1);
      expect(library.saved, contains('addappid(201)'));
      expect(added.validation.status, LuaValidationStatus.requested);
      expect(added.snapshot.source, library.saved);

      service.stageRemove(added.snapshot, 200);
      final removed = await service.saveDraft(added.snapshot);
      expect(removed.changed, 1);
      expect(library.saved, isNot(contains('addappid(200)')));
    },
  );

  test('stale Lua is rejected before a write', () async {
    final snapshot = await service.load(game);
    library.lua = '$lua-- changed externally\n';

    await expectLater(
      addAndSave(snapshot, const [LuaDlcEntry(appId: 200)]),
      throwsA(equals(LuaDlcSaveException.sourceChanged)),
    );
    expect(library.saved, isNull);
  });

  test(
    'SteamCMD additions skip independent depots for manual and batch',
    () async {
      officialDlcIds([200, 201]);
      final snapshot = await service.load(game);
      await service.resolveMetadata(snapshot);
      final candidates = await service.candidates(snapshot);

      expect(candidates.first.canAdd, isFalse);
      expect(candidates.last.canAdd, isTrue);
      expect(snapshot.missingDepotKeys(snapshot.document.entries.single), {
        2101,
        2202,
      });
      final refused = await addCandidatesAndSave(snapshot, [
        candidates.first,
      ], manual: true);
      expect(refused.changed, 0);
      expect(library.saved, isNull);

      final added = await addCandidatesAndSave(snapshot, candidates);
      expect(added.changed, 1);
      expect(library.lua, contains('addappid(201)'));
      expect(library.lua, isNot(contains('addappid(2101')));
    },
  );

  test(
    'subscription requires every associated Depot key, not its AppID key',
    () async {
      await selectSource('subscription:fixture', ContentSourceKind.database);
      await addSubscription(
        'partial',
        depotKeys: {'200': sameIdKey, '2101': key},
        tokens: {'200': '456'},
      );
      final snapshot = await service.load(game);
      await service.resolveMetadata(snapshot);
      final partial = await service.candidates(
        snapshot,
        sourceId: 'subscription:partial',
      );

      expect(partial.single.key, isNull);
      expect(partial.single.hasKey, isTrue);
      expect(partial.single.canAdd, isFalse);
      expect((await addCandidatesAndSave(snapshot, partial)).changed, 0);
      expect(
        (await addCandidatesAndSave(snapshot, partial, manual: true)).changed,
        0,
      );
      final complete = await service.candidates(
        snapshot,
        sourceId: 'subscription:fixture',
      );
      expect(complete.single.canAdd, isTrue);
      final added = await addCandidatesAndSave(snapshot, complete);
      expect(added.changed, 1);
      expect(
        added.snapshot.missingDepotKeys(added.snapshot.document.entries.single),
        isEmpty,
      );
    },
  );

  test(
    'main depot association permits a matching key even if child lookup fails',
    () async {
      metadataById.remove(200);
      await selectSource('subscription:fixture', ContentSourceKind.database);
      final snapshot = await service.load(game);
      await service.resolveMetadata(snapshot);
      final candidates = await service.candidates(
        snapshot,
        sourceId: 'subscription:fixture',
      );

      expect(snapshot.infoFor(200).depotKind, DlcDepotKind.separate);
      expect(snapshot.infoFor(200).metadataResolved, isFalse);
      expect(candidates.single.canAdd, isTrue);
      final added = await addCandidatesAndSave(snapshot, candidates);
      expect(added.changed, 1);
      expect(library.lua, contains('addappid(2101, 1, "$key")'));
    },
  );

  test(
    'query Lua sources refuse AppID-only additions for separate depots',
    () async {
      await selectSource('script:fixture', ContentSourceKind.query);
      registry.payloads['script:fixture'] = ContentSourcePayload(
        artifacts: [
          ContentArtifact(
            filename: '100.lua',
            bytes: utf8.encode('addappid(100)\naddappid(200)\n'),
            capability: ContentCapability.lua,
            sourceId: 'script:fixture',
          ),
        ],
      );
      library.lua = 'addappid(100)\n';
      final snapshot = await service.load(game);
      final candidates = await service.candidates(
        snapshot,
        sourceId: 'script:fixture',
      );

      expect(candidates.single.canAdd, isFalse);
      expect(candidates.single.status, DlcAttachmentStatus.missingDepotKeys);
      expect(candidates.single.missingDepotIds, {2101});
      expect(candidates.single.hasKey, isFalse);
      expect(
        (await addCandidatesAndSave(
          snapshot,
          candidates,
          manual: true,
        )).changed,
        0,
      );
      expect(library.lua, isNot(contains('addappid(200)')));
    },
  );

  test('games without a Lua file are readable but cannot be edited', () async {
    library.entries.clear();
    final snapshot = await service.load(game);

    expect(snapshot.canEdit, isFalse);
    expect(snapshot.source, isEmpty);
    expect(snapshot.officialDlcIds, [200]);
    await expectLater(
      addAndSave(snapshot, const [LuaDlcEntry(appId: 200)]),
      throwsA(equals(LuaDlcSaveException.missingLua)),
    );
  });

  test(
    'several draft edits cause no writes and save performs one write',
    () async {
      officialDlcIds([200, 201]);
      final snapshot = await service.load(game);
      await service.resolveMetadata(snapshot);
      final candidates = await service.candidates(snapshot);

      expect(service.stageAddCandidates(snapshot, [candidates.last]), 1);
      expect(service.stageRemove(snapshot, 200), 1);
      expect(snapshot.source, lua);
      expect(snapshot.document.source, contains('addappid(201)'));
      expect(snapshot.document.source, isNot(contains('addappid(200)')));
      expect(snapshot.isDirty, isTrue);
      expect(library.lua, lua);
      expect(library.saves, 0);

      final saved = await service.saveDraft(snapshot);
      expect(library.saves, 1);
      expect(library.lua, snapshot.document.source);
      expect(saved.validation.status, LuaValidationStatus.requested);
      expect(saved.snapshot.isDirty, isFalse);
      expect(saved.snapshot.source, library.lua);
      await service.saveDraft(saved.snapshot);
      expect(library.saves, 1);
    },
  );

  test(
    'metadata updates preserve unsaved Lua additions and removals',
    () async {
      officialDlcIds([200, 201]);
      final snapshot = await service.load(game);
      service.stageAdd(snapshot, const [LuaDlcEntry(appId: 201)]);
      service.stageRemove(snapshot, 200);
      final draft = snapshot.document.source;

      await service.resolveMetadata(snapshot);

      expect(snapshot.document.source, draft);
      expect(snapshot.document.entries.map((entry) => entry.appId), [201]);
      expect(snapshot.source, lua);
      expect(snapshot.isDirty, isTrue);
      expect(library.saves, 0);
    },
  );

  test(
    'refreshed depot associations replace old IDs without changing the draft',
    () async {
      final snapshot = await service.load(game);
      await service.resolveMetadata(snapshot);
      service.stageAdd(snapshot, [
        LuaDlcEntry(appId: 200, depotKeys: {2101: key, 2202: key}),
      ]);
      final draft = snapshot.document.source;
      metadataById[200]!['depots'] = {
        '2501': {
          'manifests': {
            'public': {'gid': '1'},
          },
        },
      };

      await service.resolveMetadata(snapshot, forceRefresh: true);

      expect(snapshot.dlcDepotIds[200], {2101, 2501});
      expect(snapshot.missingDepotKeys(snapshot.document.entries.single), {
        2501,
      });
      expect(snapshot.document.source, draft);
      expect(snapshot.document.source, contains('addappid(2202, 1, "$key")'));
      expect(snapshot.isDirty, isTrue);
      expect(snapshot.source, lua);
      expect(library.lua, lua);
      expect(library.saves, 0);
    },
  );

  test('external Lua changes reject draft save and retain the draft', () async {
    final snapshot = await service.load(game);
    service.stageRemove(snapshot, 200);
    final draft = snapshot.document.source;
    library.lua = '$lua-- external update\n';

    await expectLater(
      service.saveDraft(snapshot),
      throwsA(equals(LuaDlcSaveException.sourceChanged)),
    );

    expect(snapshot.document.source, draft);
    expect(snapshot.isDirty, isTrue);
    expect(library.saves, 0);
    expect(library.lua, '$lua-- external update\n');
  });

  test('failed save retains the draft and permits retry', () async {
    final snapshot = await service.load(game);
    service.stageRemove(snapshot, 200);
    final draft = snapshot.document.source;
    library.failSave = true;

    await expectLater(
      service.saveDraft(snapshot),
      throwsA(isA<FileSystemException>()),
    );

    expect(snapshot.document.source, draft);
    expect(snapshot.source, lua);
    expect(snapshot.isDirty, isTrue);
    expect(library.lua, lua);
    library.failSave = false;
    final saved = await service.saveDraft(snapshot);
    expect(saved.snapshot.isDirty, isFalse);
    expect(library.lua, draft);
    expect(library.saves, 2);
  });
}
