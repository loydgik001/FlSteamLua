import '../../../core/task_center.dart';
import '../../manifests/manifest_source_service.dart';
import '../content_models.dart';

class QueryContentSourceAdapter {
  const QueryContentSourceAdapter(this.service);
  final ManifestSourceService service;

  Future<ContentSourcePayload> fetch(
    String id,
    int appId, {
    required Set<ContentCapability> requestedCapabilities,
    ({int depotId, String manifestId})? manifestRequest,
    List<ManifestPin> manifestPins = const [],
    TaskContext? task,
  }) async {
    final result = await service.downloadContent(
      id,
      appId,
      requestedCapabilities: requestedCapabilities,
      manifestRequest: manifestRequest,
      manifestPins: manifestPins,
      task: task,
    );
    return ContentSourcePayload(
      artifacts: [
        for (final artifact in result.artifacts)
          ContentArtifact(
            filename: artifact.filename,
            bytes: artifact.bytes,
            capability: artifact.capability,
            sourceId: 'script:$id',
          ),
      ],
      pins: result.manifestPins,
      requestCodes: result.requestCodes,
      logs: result.logs,
    );
  }
}
