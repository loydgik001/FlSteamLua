import '../../core/task_center.dart';
import '../content_sources/content_source_registry.dart';
import 'dlc_attachment.dart';

export 'dlc_attachment.dart';

class DlcAttachmentService {
  DlcAttachmentService({
    required this.sources,
    SteamDlcCatalogService? catalogs,
  }) : catalogs =
           catalogs ?? SteamDlcCatalogService(keyCache: sources.keyCache);

  final ContentSourceRegistry sources;
  final SteamDlcCatalogService catalogs;

  Future<DlcAttachmentResult> load(
    SteamDlcCatalog catalog, {
    required String sourceId,
    bool resolveMetadata = true,
    TaskContext? task,
  }) async {
    task?.checkCancelled();
    if (resolveMetadata) {
      final unknown = catalog.dlcIds.where(
        (id) => catalog.dlcs[id]?.depotKind == DlcDepotKind.unknown,
      );
      if (unknown.isNotEmpty) {
        catalog = await catalogs.resolve(catalog, ids: unknown, task: task);
      }
    }
    task?.checkCancelled();
    if (!await sources.hasKeyCache(sourceId)) {
      await sources.update(sourceId, task: task);
    }
    final cache = await sources.readKeyCache(
      sourceId,
      appIds: catalog.dlcIds,
      depotIds: {
        for (final info in catalog.dlcs.values)
          if (info.depotKind == DlcDepotKind.separate) ...info.depotIds,
      },
    );
    task?.checkCancelled();
    final candidates = <DlcAttachmentCandidate>[];
    for (final id in catalog.dlcIds) {
      final info = catalog.dlcs[id] ?? SteamDlcInfo(appId: id);
      final keys = <int, String>{
        if (info.depotKind == DlcDepotKind.separate)
          for (final depotId in info.depotIds)
            depotId: ?cache.depotKeys[depotId],
      };
      candidates.add(
        DlcAttachmentCandidate(
          info: info,
          luaEntry: LuaDlcEntry(
            appId: id,
            key: keys[id],
            depotKeys: keys,
            token: cache.appTokens[id],
          ),
        ),
      );
    }
    return DlcAttachmentResult(
      catalog: catalog,
      sourceId: sourceId,
      candidates: candidates,
    );
  }
}
