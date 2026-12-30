import '../../../core/task_center.dart';
import '../../key_cache/key_cache_service.dart';
import '../content_models.dart';

class DatabaseContentSourceAdapter {
  const DatabaseContentSourceAdapter(this.service);
  final KeyCacheService service;

  Future<ContentSourcePayload> fetch(
    String id,
    int appId, {
    Set<int> dlcIds = const {},
    bool pinManifests = false,
    bool refreshMetadata = true,
    TaskContext? task,
  }) => service.fetch(
    id,
    appId,
    dlcIds: dlcIds,
    pinManifests: pinManifests,
    refreshMetadata: refreshMetadata,
    task: task,
  );
}
