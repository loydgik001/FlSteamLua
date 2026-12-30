import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_registry.dart';
import 'package:fl_steam_lua/features/dlc_management/dlc_attachment_service.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/steam_protocol/app_info.dart';
import 'package:flutter_test/flutter_test.dart';

String _key(String character) => List.filled(64, character).join();

SteamDlcCatalog _catalog(Map<int, SteamDlcInfo> infos) => SteamDlcCatalog(
  main: SteamAppInfo.fromData(100, {
    'common': {'name': 'Fixture game'},
    'depots': <String, dynamic>{},
  }),
  dlcIds: infos.keys,
  dlcs: infos,
  baseDepotIds: const {101},
);

class _Keys implements KeyCacheService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sources implements ContentSourceRegistry {
  @override
  final KeyCacheService keyCache = _Keys();
  bool cached = false;
  int updates = 0;
  final depotQueries = <Set<int>>[];
  final appQueries = <Set<int>>[];
  KeyCacheData data = const KeyCacheData();

  @override
  Future<bool> hasKeyCache(String sourceId) async => cached;

  @override
  Future<void> update(String sourceId, {TaskContext? task}) async {
    updates++;
    cached = true;
  }

  @override
  Future<KeyCacheData> readKeyCache(
    String sourceId, {
    Iterable<int>? depotIds,
    Iterable<int>? appIds,
  }) async {
    final depots = depotIds!.toSet();
    final apps = appIds!.toSet();
    depotQueries.add(depots);
    appQueries.add(apps);
    return KeyCacheData(
      depotKeys: {for (final id in depots) id: ?data.depotKeys[id]},
      appTokens: {for (final id in apps) id: ?data.appTokens[id]},
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Catalogs extends SteamDlcCatalogService {
  _Catalogs(KeyCacheService keyCache) : super(keyCache: keyCache);

  final requestedIds = <Set<int>>[];
  SteamDlcCatalog? resolved;

  @override
  Future<SteamDlcCatalog> resolve(
    SteamDlcCatalog catalog, {
    Iterable<int>? ids,
    TaskContext? task,
    bool forceRefresh = false,
  }) async {
    requestedIds.add(ids!.toSet());
    return resolved ?? catalog;
  }
}

void main() {
  test('shared content is ready and unknown metadata stays pending', () {
    final shared = DlcAttachmentCandidate(
      info: const SteamDlcInfo(
        appId: 200,
        depotKind: DlcDepotKind.shared,
        depotIds: {101},
      ),
      luaEntry: const LuaDlcEntry(appId: 200),
    );
    expect(shared.status, DlcAttachmentStatus.ready);
    expect(shared.canAdd, isTrue);
    expect(shared.missingDepotIds, isEmpty);
    final unknown = DlcAttachmentCandidate(
      info: const SteamDlcInfo(appId: 201),
      luaEntry: LuaDlcEntry(appId: 201, key: _key('a')),
    );
    expect(unknown.status, DlcAttachmentStatus.metadataPending);
    expect(unknown.canAdd, isFalse);
  });

  test('separate content requires every metadata-associated depot key', () {
    const info = SteamDlcInfo(
      appId: 200,
      depotKind: DlcDepotKind.separate,
      depotIds: {2101, 2102},
    );
    final partial = DlcAttachmentCandidate(
      info: info,
      luaEntry: LuaDlcEntry(
        appId: 200,
        key: _key('b'),
        depotKeys: {2101: _key('a')},
      ),
    );
    expect(partial.status, DlcAttachmentStatus.missingDepotKeys);
    expect(partial.missingDepotIds, {2102});
    expect(partial.canAdd, isFalse);
    final complete = DlcAttachmentCandidate(
      info: info,
      luaEntry: LuaDlcEntry(
        appId: 200,
        depotKeys: {2101: _key('a'), 2102: _key('b')},
      ),
    );
    expect(complete.status, DlcAttachmentStatus.ready);
  });

  test('plans retain DLC ownership and reject unavailable selections', () {
    final candidates = [
      DlcAttachmentCandidate(
        info: const SteamDlcInfo(appId: 200, depotKind: DlcDepotKind.shared),
        luaEntry: const LuaDlcEntry(appId: 200),
      ),
      DlcAttachmentCandidate(
        info: const SteamDlcInfo(
          appId: 201,
          depotKind: DlcDepotKind.separate,
          depotIds: {201, 2102},
        ),
        luaEntry: LuaDlcEntry(
          appId: 201,
          key: _key('a'),
          depotKeys: {2102: _key('b')},
          token: '123',
        ),
      ),
      DlcAttachmentCandidate(
        info: const SteamDlcInfo(appId: 202),
        luaEntry: const LuaDlcEntry(appId: 202),
      ),
    ];
    final result = DlcAttachmentResult(
      catalog: _catalog({
        for (final candidate in candidates) candidate.appId: candidate.info,
      }),
      sourceId: 'subscription:fixture',
      candidates: candidates,
    );
    expect(result.addableIds, {200, 201});
    final plan = result.planFor([200, 201, 201]);
    expect(plan.appId, 100);
    expect(plan.sourceId, 'subscription:fixture');
    expect(plan.selectedAppIds, {200, 201});
    expect(plan.entries.map((entry) => entry.appId), [200, 201]);
    expect(plan.requiredDepotKeys, {
      200: <int, String>{},
      201: {201: _key('a'), 2102: _key('b')},
    });
    expect(plan.entries.last.token, '123');
    expect(() => plan.selectedAppIds.add(2102), throwsUnsupportedError);
    expect(
      () => plan.requiredDepotKeys[201]![2102] = _key('c'),
      throwsUnsupportedError,
    );
    expect(
      () => plan.entries.last.depotKeys[2102] = _key('c'),
      throwsUnsupportedError,
    );
    expect(() => result.planFor([202]), throwsA(isA<DlcAttachmentException>()));
    expect(
      () => result.planFor([2102]),
      throwsA(isA<DlcAttachmentException>()),
    );
  });

  test(
    'database attachment resolves unknowns and reads only DLC projections',
    () async {
      final sources = _Sources()
        ..data = KeyCacheData(
          depotKeys: {101: _key('c'), 200: _key('c'), 2101: _key('a')},
          appTokens: {100: '999', 200: '123', 201: '456'},
        );
      final initial = _catalog({
        200: const SteamDlcInfo(
          appId: 200,
          depotKind: DlcDepotKind.shared,
          depotIds: {101},
        ),
        201: const SteamDlcInfo(
          appId: 201,
          depotKind: DlcDepotKind.separate,
          depotIds: {2101, 2102},
        ),
        202: const SteamDlcInfo(appId: 202),
      });
      final catalogs = _Catalogs(sources.keyCache)
        ..resolved = _catalog({
          ...initial.dlcs,
          202: const SteamDlcInfo(
            appId: 202,
            depotKind: DlcDepotKind.shared,
            metadataResolved: true,
          ),
        });
      final service = DlcAttachmentService(
        sources: sources,
        catalogs: catalogs,
      );
      final result = await service.load(
        initial,
        sourceId: 'subscription:fixture',
      );
      expect(catalogs.requestedIds, [
        {202},
      ]);
      expect(sources.updates, 1);
      expect(sources.depotQueries.single, {2101, 2102});
      expect(sources.appQueries.single, {200, 201, 202});
      expect(result.addableIds, {200, 202});
      expect(result.candidates.first.key, isNull);
      expect(result.candidates.first.token, '123');
      expect(result.candidates[1].missingDepotIds, {2102});
      expect(result.candidates[1].depotKeys, {2101: _key('a')});
      expect(result.candidates[1].token, '456');

      final pending = await service.load(
        initial,
        sourceId: 'subscription:fixture',
        resolveMetadata: false,
      );
      expect(catalogs.requestedIds, hasLength(1));
      expect(sources.updates, 1);
      expect(
        pending.candidates.last.status,
        DlcAttachmentStatus.metadataPending,
      );
    },
  );
}
