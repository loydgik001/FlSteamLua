import '../../core/task_center.dart';
import '../key_cache/key_cache_service.dart';
import 'app_info.dart';

enum DlcDepotKind { shared, separate, unknown }

class SteamDlcInfo {
  const SteamDlcInfo({
    required this.appId,
    this.name = '',
    this.imageUrl = '',
    this.depotKind = DlcDepotKind.unknown,
    this.depotIds = const {},
    this.unusedDepotIds = const {},
    this.type = '',
    this.parentAppId,
    this.localizedNames = const {},
    this.metadataResolved = false,
  });

  final int appId;
  final String name;
  final String imageUrl;
  final DlcDepotKind depotKind;
  final Set<int> depotIds;
  final Set<int> unusedDepotIds;
  final String type;
  final int? parentAppId;
  final Map<String, String> localizedNames;
  final bool metadataResolved;

  String localizedName(String language) {
    final steamLanguage = switch (language) {
      'zh' || 'zh_CN' || 'zh-CN' => 'schinese',
      'en' => 'english',
      _ => language,
    };
    return localizedNames[steamLanguage] ?? name;
  }
}

class SteamDlcCatalog {
  SteamDlcCatalog({
    required this.main,
    required Iterable<int> dlcIds,
    required Map<int, SteamDlcInfo> dlcs,
    required Iterable<int> baseDepotIds,
    Iterable<int> knownDepotIds = const [],
    Map<int, SteamAppInfo> metadata = const {},
  }) : dlcIds = List.unmodifiable(dlcIds),
       dlcs = Map.unmodifiable(dlcs),
       baseDepotIds = Set.unmodifiable(baseDepotIds),
       _knownDepotIds = Set.unmodifiable(knownDepotIds),
       _metadata = Map.unmodifiable(metadata);

  final SteamAppInfo main;
  int get appId => main.appId;
  final List<int> dlcIds;
  final Map<int, SteamDlcInfo> dlcs;
  final Set<int> baseDepotIds;
  final Set<int> _knownDepotIds;
  final Map<int, SteamAppInfo> _metadata;

  Map<int, Set<int>> get dlcDepotIds => {
    for (final info in dlcs.values)
      if (info.depotKind == DlcDepotKind.separate) info.appId: info.depotIds,
  };

  Set<int> get knownDepotIds => {
    ..._knownDepotIds,
    ...baseDepotIds,
    for (final info in dlcs.values) ...info.depotIds,
  };
}

/// One public AppInfo cache supplies both import analysis and DLC management.
/// Depot ownership under the base AppID is distinct from sharing its files.
class SteamDlcCatalogService {
  const SteamDlcCatalogService({required this.keyCache});

  final KeyCacheService keyCache;

  SteamDlcCatalog fromMetadata(SteamAppInfo main) =>
      _build(main, _listedDlcIds(main), const {});

  Future<SteamDlcCatalog> load(
    int appId, {
    TaskContext? task,
    bool forceRefresh = false,
  }) async {
    final main = await keyCache.loadPublicAppMetadata(
      appId,
      task: task,
      forceRefresh: forceRefresh,
    );
    final ids = _listedDlcIds(main);
    final metadata = <int, SteamAppInfo>{};
    for (final id in ids) {
      task?.checkCancelled();
      final cached = await keyCache.cachedPublicAppMetadata(id);
      if (cached != null) metadata[id] = cached;
    }
    return _build(main, ids, metadata);
  }

  Future<SteamDlcCatalog> resolve(
    SteamDlcCatalog catalog, {
    Iterable<int>? ids,
    TaskContext? task,
    bool forceRefresh = false,
  }) async {
    final wanted = (ids ?? catalog.dlcIds)
        .where(catalog.dlcs.containsKey)
        .toSet();
    final metadata = {...catalog._metadata};
    await _fetch(
      forceRefresh ? wanted : wanted.difference(metadata.keys.toSet()),
      metadata,
      task,
      forceRefresh: forceRefresh,
    );
    return _build(catalog.main, catalog.dlcIds, metadata);
  }

  SteamDlcCatalog merge(SteamDlcCatalog current, SteamDlcCatalog updated) =>
      _build(
        current.main,
        {...current.dlcIds, ...updated.dlcIds},
        {...current._metadata, ...updated._metadata},
      );

  /// A Lua entry outside the main list becomes a DLC only when AppInfo
  /// explicitly identifies its type and this base game as its parent.
  Future<SteamDlcCatalog> classify(
    SteamDlcCatalog catalog,
    Iterable<int> ids, {
    TaskContext? task,
  }) async {
    final wanted = ids.toSet()
      ..remove(catalog.appId)
      ..removeAll(catalog.dlcIds)
      ..removeAll(catalog.knownDepotIds);
    final metadata = {...catalog._metadata};
    await _fetch(wanted.difference(metadata.keys.toSet()), metadata, task);
    final known = catalog.dlcIds.toSet();
    for (final id in wanted) {
      final info = metadata[id];
      if (info == null) continue;
      final common = _map(info.data['common']);
      final extended = _map(info.data['extended']);
      if ('${common['type'] ?? ''}'.toLowerCase() == 'dlc' &&
          _id(extended['dlcforappid']) == catalog.appId) {
        known.add(id);
      }
    }
    return _build(catalog.main, known, metadata);
  }

  Future<void> _fetch(
    Iterable<int> ids,
    Map<int, SteamAppInfo> metadata,
    TaskContext? task, {
    bool forceRefresh = false,
  }) async {
    final pending = ids.toList(growable: false);
    for (var offset = 0; offset < pending.length; offset += 4) {
      task?.checkCancelled();
      await Future.wait([
        for (final id in pending.skip(offset).take(4))
          () async {
            try {
              metadata[id] = await keyCache.loadPublicAppMetadata(
                id,
                task: task,
                forceRefresh: forceRefresh,
              );
            } on TaskCancelled {
              rethrow;
            } on Exception {
              // An unavailable child must not turn into a shared depot or
              // prevent the already-known main DLC list from being displayed.
            }
          }(),
      ]);
    }
  }

  static SteamDlcCatalog _build(
    SteamAppInfo main,
    Iterable<int> dlcIds,
    Map<int, SteamAppInfo> metadata,
  ) {
    final mainDepots = _depotRecords(main);
    final baseDepots = {
      for (final depot in mainDepots.entries)
        if (_id(depot.value['dlcappid']) == null && _hasContent(depot.value))
          depot.key,
    };
    final linked = <int, Set<int>>{};
    final unused = <int, Set<int>>{};
    for (final depot in mainDepots.entries) {
      final dlcId = _id(depot.value['dlcappid']);
      if (dlcId != null) {
        final target = _hasContent(depot.value) ? linked : unused;
        target.putIfAbsent(dlcId, () => {}).add(depot.key);
      }
    }
    final ids = {...dlcIds, ...linked.keys, ...unused.keys}..remove(main.appId);
    final infos = <int, SteamDlcInfo>{};
    for (final id in ids) {
      final detail = metadata[id];
      final separate = {...?linked[id]};
      final shared = <int>{};
      final unusedIds = {...?unused[id]};
      if (detail != null) {
        for (final depot in _depotRecords(detail).entries) {
          // The same DepotID is the same file repository, even if the DLC
          // exposes it as a depotfromapp link to the base game.
          if (baseDepots.contains(depot.key)) {
            shared.add(depot.key);
          } else if (!_hasContent(depot.value)) {
            unusedIds.add(depot.key);
          } else {
            separate.add(depot.key);
          }
        }
      }
      unusedIds.removeAll({...separate, ...shared});
      final common = _map(detail?.data['common']);
      final extended = _map(detail?.data['extended']);
      final localized = _map(common['name_localized']);
      infos[id] = SteamDlcInfo(
        appId: id,
        name: detail?.name ?? '',
        imageUrl:
            'https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/$id/header.jpg',
        depotKind: separate.isNotEmpty
            ? DlcDepotKind.separate
            : detail == null ||
                  main.data['depots'] is! Map ||
                  main.data['_missing_token'] == true ||
                  detail.data['_missing_token'] == true
            ? DlcDepotKind.unknown
            : DlcDepotKind.shared,
        depotIds: Set.unmodifiable(separate.isNotEmpty ? separate : shared),
        unusedDepotIds: Set.unmodifiable(unusedIds),
        type: '${common['type'] ?? ''}'.toLowerCase(),
        parentAppId: _id(extended['dlcforappid']),
        localizedNames: Map.unmodifiable({
          for (final entry in localized.entries)
            if (entry.value is String && (entry.value as String).isNotEmpty)
              '${entry.key}': entry.value as String,
        }),
        metadataResolved: detail != null,
      );
    }
    return SteamDlcCatalog(
      main: main,
      dlcIds: ids,
      dlcs: infos,
      baseDepotIds: baseDepots,
      knownDepotIds: {
        ...mainDepots.keys,
        for (final detail in metadata.values) ..._depotRecords(detail).keys,
      },
      metadata: metadata,
    );
  }

  static Set<int> _listedDlcIds(SteamAppInfo main) => {
    ...main.dlcAppIds,
    for (final depot in _depotRecords(main).values) ?_id(depot['dlcappid']),
  }..remove(main.appId);

  static Map<int, Map<Object?, Object?>> _depotRecords(SteamAppInfo app) => {
    for (final depot in _map(app.data['depots']).entries)
      if (_id(depot.key) case final id?)
        if (depot.value is Map) id: depot.value as Map,
  };

  // A registered DepotID alone is an unused placeholder. Published content
  // can live on any branch, be encrypted, or be hosted by another AppID.
  static bool _hasContent(Map<Object?, Object?> depot) =>
      _map(depot['manifests']).isNotEmpty ||
      _map(depot['encryptedmanifests']).isNotEmpty ||
      _id(depot['depotfromapp']) != null;

  static Map<Object?, Object?> _map(Object? value) =>
      value is Map ? value : const {};

  static int? _id(Object? value) {
    final id = int.tryParse('$value');
    return id != null && id > 0 && id <= 0xffffffff ? id : null;
  }
}
