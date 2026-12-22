const lanTransferEngineProtocol = 'flsteamlua-engine/2';
const lanTransferProtocol = 'localsend/2.2+flsteamlua/1';
const lanTransferPort = 47821;
const lanTransferMulticastAddress = '224.0.0.167';
const lanTransferHistoryCapacity = 120;

class LanTransferSettings {
  const LanTransferSettings({
    required this.displayName,
    required this.port,
    required this.discoveryPort,
    required this.multicastAddress,
    required this.parallelStreams,
    required this.autoAcceptTrusted,
    this.reportEnabled = false,
  });

  final String displayName;
  final int port;
  final int discoveryPort;
  final String multicastAddress;
  final int parallelStreams;
  final bool autoAcceptTrusted;
  final bool reportEnabled;

  bool hasSameNetwork(LanTransferSettings other) =>
      port == other.port &&
      discoveryPort == other.discoveryPort &&
      multicastAddress == other.multicastAddress;
}

enum TransferDirection { send, receive }

enum TransferSessionStatus {
  queued,
  preparing,
  waitingForApproval,
  transferring,
  paused,
  verifying,
  waitingForSteamExit,
  committing,
  completed,
  failed,
  rejected,
  cancelled,
}

class LanPeer {
  const LanPeer({
    required this.id,
    required this.alias,
    required this.address,
    required this.port,
    required this.fingerprint,
    required this.trusted,
    this.lastSeen,
  });

  final String id;
  final String alias;
  final String address;
  final int port;
  final String fingerprint;
  final bool trusted;
  final DateTime? lastSeen;
}

class LanTransferOptionalFile {
  const LanTransferOptionalFile({
    required this.id,
    required this.relativePath,
    required this.size,
    required this.category,
  });

  final String id;
  final String relativePath;
  final int size;
  final String category;

  factory LanTransferOptionalFile.fromJson(Map<String, dynamic> json) =>
      LanTransferOptionalFile(
        id: '${json['id']}',
        relativePath: '${json['relativePath']}',
        size: (json['size'] as num?)?.toInt() ?? 0,
        category: '${json['category']}',
      );
}

class LanTransferPatchedFile {
  const LanTransferPatchedFile({
    required this.id,
    required this.relativePath,
    required this.size,
    required this.expectedSize,
    required this.actualSize,
    required this.reason,
  });

  final String id;
  final String relativePath;
  final int size;
  final int expectedSize;
  final int actualSize;
  final String reason;

  factory LanTransferPatchedFile.fromJson(Map<String, dynamic> json) =>
      LanTransferPatchedFile(
        id: '${json['id'] ?? ''}',
        relativePath: '${json['relativePath'] ?? ''}',
        size: (json['size'] as num?)?.toInt() ?? 0,
        expectedSize: (json['expectedSize'] as num?)?.toInt() ?? 0,
        actualSize: (json['actualSize'] as num?)?.toInt() ?? 0,
        reason: '${json['reason'] ?? ''}',
      );
}

class LanTransferPlanSummary {
  const LanTransferPlanSummary({
    required this.planId,
    required this.appId,
    required this.gameName,
    required this.installDir,
    required this.coverUrl,
    required this.luaAvailable,
    required this.luaEnabled,
    required this.manifestAvailable,
    required this.selectedBytes,
    required this.officialBytes,
    required this.manifestBytes,
    required this.optionalBytes,
    required this.officialFiles,
    required this.manifestFiles,
    required this.chunkCount,
    required this.warnings,
    required this.optionalFiles,
    this.patchedBytes = 0,
    this.patchedFiles = const [],
  });

  final String planId;
  final int appId;
  final String gameName;
  final String installDir;
  final String? coverUrl;
  final bool luaAvailable;
  final bool luaEnabled;
  final bool manifestAvailable;
  final int selectedBytes;
  final int officialBytes;
  final int manifestBytes;
  final int optionalBytes;
  final int officialFiles;
  final int manifestFiles;
  final int chunkCount;
  final List<String> warnings;
  final List<LanTransferOptionalFile> optionalFiles;
  final int patchedBytes;
  final List<LanTransferPatchedFile> patchedFiles;

  factory LanTransferPlanSummary.fromJson(
    Map<String, dynamic> json,
  ) => LanTransferPlanSummary(
    planId: '${json['id']}',
    appId: (json['appId'] as num?)?.toInt() ?? 0,
    gameName: '${json['gameName'] ?? ''}',
    installDir: '${json['installDir'] ?? ''}',
    coverUrl: json['coverUrl']?.toString(),
    luaAvailable: json['luaAvailable'] == true,
    luaEnabled: json['luaEnabled'] == true,
    manifestAvailable: json['manifestAvailable'] != false,
    selectedBytes: (json['selectedBytes'] as num?)?.toInt() ?? 0,
    officialBytes: (json['officialBytes'] as num?)?.toInt() ?? 0,
    manifestBytes: (json['manifestBytes'] as num?)?.toInt() ?? 0,
    optionalBytes: (json['optionalBytes'] as num?)?.toInt() ?? 0,
    officialFiles: (json['officialFiles'] as num?)?.toInt() ?? 0,
    manifestFiles: (json['manifestFiles'] as num?)?.toInt() ?? 0,
    chunkCount: (json['chunkCount'] as num?)?.toInt() ?? 0,
    warnings: (json['warnings'] as List? ?? const [])
        .map((value) => '$value')
        .toList(growable: false),
    optionalFiles: (json['optionalFiles'] as List? ?? const [])
        .whereType<Map<Object?, Object?>>()
        .map(
          (value) =>
              LanTransferOptionalFile.fromJson(value.cast<String, dynamic>()),
        )
        .toList(growable: false),
    patchedFiles: (json['patchedFiles'] as List? ?? const [])
        .whereType<Map<Object?, Object?>>()
        .map(
          (value) =>
              LanTransferPatchedFile.fromJson(value.cast<String, dynamic>()),
        )
        .toList(growable: false),
    patchedBytes: (json['patchedBytes'] as num?)?.toInt() ?? 0,
  );
}

class LanTransferOffer {
  const LanTransferOffer({
    required this.sessionId,
    required this.bundleId,
    required this.appId,
    required this.gameName,
    required this.installDir,
    required this.coverUrl,
    required this.totalBytes,
    required this.selectedBytes,
    required this.fileCount,
    required this.chunkCount,
    required this.luaEnabled,
    required this.manifestAvailable,
    required this.warnings,
    required this.peer,
    required this.trusted,
    required this.receivedAt,
  });

  final String sessionId;
  final String bundleId;
  final int appId;
  final String gameName;
  final String installDir;
  final String? coverUrl;
  final int totalBytes;
  final int selectedBytes;
  final int fileCount;
  final int chunkCount;
  final bool luaEnabled;
  final bool manifestAvailable;
  final List<String> warnings;
  final LanPeer peer;
  final bool trusted;
  final DateTime receivedAt;

  factory LanTransferOffer.fromJson(Map<String, dynamic> json) {
    final peer = json['peer'] is Map
        ? Map<String, dynamic>.from(json['peer'] as Map)
        : const <String, dynamic>{};
    return LanTransferOffer(
      sessionId: '${json['sessionId']}',
      bundleId: '${json['bundleId']}',
      appId: (json['appId'] as num?)?.toInt() ?? 0,
      gameName: '${json['gameName'] ?? ''}',
      installDir: '${json['installDir'] ?? ''}',
      coverUrl: json['coverUrl']?.toString(),
      totalBytes: (json['totalBytes'] as num?)?.toInt() ?? 0,
      selectedBytes: (json['selectedBytes'] as num?)?.toInt() ?? 0,
      fileCount: (json['fileCount'] as num?)?.toInt() ?? 0,
      chunkCount: (json['chunkCount'] as num?)?.toInt() ?? 0,
      luaEnabled: json['luaEnabled'] == true,
      manifestAvailable: json['manifestAvailable'] != false,
      warnings: (json['warnings'] as List? ?? const [])
          .map((value) => '$value')
          .toList(growable: false),
      peer: LanTransferPeerJson.fromEngineJson(peer),
      trusted: json['trusted'] == true,
      receivedAt: DateTime.fromMillisecondsSinceEpoch(
        (json['receivedAt'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}

class TransferSession {
  TransferSession({
    required this.id,
    required this.bundleId,
    required this.appId,
    required this.gameName,
    required this.direction,
    required this.peer,
    required this.status,
    required this.totalBytes,
    required this.createdAt,
    this.revision = 0,
    this.batchId,
    this.batchSize = 0,
    this.coverUrl,
    this.transferredBytes = 0,
    this.networkBytes = 0,
    this.rawNetworkBytes = 0,
    this.compressionEnabled = false,
    this.diskBytes = 0,
    this.diskSpeed = 0,
    this.installedBytes = 0,
    this.installedFiles = 0,
    this.totalFiles = 0,
    this.speed = 0,
    this.peakSpeed = 0,
    this.message = '',
    this.error,
    this.targetLibraryRoot,
    this.canPause = false,
    this.totalChunks = 0,
    this.completedChunks = 0,
    this.cachedChunks = 0,
    this.patchedBytes = 0,
    this.patchFiles = const [],
    this.calculationFile = '',
    List<double>? speedSamples,
    List<double>? diskSpeedSamples,
    this.sampleRevision = 0,
  }) : speedSamples = List.of(speedSamples ?? const <double>[]),
       diskSpeedSamples = List.of(diskSpeedSamples ?? const <double>[]);

  final String id;
  final String bundleId;
  final int revision;
  final String? batchId;
  final int batchSize;
  final int appId;
  final String gameName;
  final String? coverUrl;
  final TransferDirection direction;
  final LanPeer peer;
  final int totalBytes;
  final DateTime createdAt;
  final String? targetLibraryRoot;
  final bool canPause;
  final bool compressionEnabled;
  int totalChunks;
  int completedChunks;
  int cachedChunks;
  int patchedBytes;
  List<LanTransferPatchedFile> patchFiles;
  String calculationFile;
  TransferSessionStatus status;
  int transferredBytes;
  int networkBytes;
  int rawNetworkBytes;
  int diskBytes;
  double diskSpeed;
  int installedBytes;
  int installedFiles;
  int totalFiles;
  double speed;
  double peakSpeed;
  String message;
  Object? error;
  final List<double> speedSamples;
  final List<double> diskSpeedSamples;
  int sampleRevision;

  double get progress =>
      totalBytes <= 0 ? 0 : (transferredBytes / totalBytes).clamp(0, 1);

  double get installProgress => totalBytes > 0
      ? (installedBytes / totalBytes).clamp(0, 1)
      : totalFiles <= 0
      ? 0
      : (installedFiles / totalFiles).clamp(0, 1);

  bool get isTerminal => switch (status) {
    TransferSessionStatus.completed ||
    TransferSessionStatus.failed ||
    TransferSessionStatus.rejected ||
    TransferSessionStatus.cancelled => true,
    _ => false,
  };

  bool get belongsToSendBatch =>
      direction == TransferDirection.send && batchId != null;

  bool get canRetry =>
      direction == TransferDirection.send &&
      (status == TransferSessionStatus.failed ||
          status == TransferSessionStatus.rejected);
}

/// A view of child sessions. Completion remains owned by each child session.
class SessionBatch {
  SessionBatch({required this.id, required List<TransferSession> sessions})
    : sessions = List.unmodifiable(sessions);

  final String id;
  final List<TransferSession> sessions;

  String get gameName => sessions.first.gameName;
  int get appId => sessions.first.appId;
  DateTime get createdAt => sessions.first.createdAt;
  int get deviceCount => sessions.fold(
    sessions.length,
    (count, session) => session.batchSize > count ? session.batchSize : count,
  );
  int get completedCount => sessions
      .where((session) => session.status == TransferSessionStatus.completed)
      .length;
  List<TransferSession> get failedSessions => sessions
      .where((session) => session.status == TransferSessionStatus.failed)
      .toList(growable: false);
  int get failedCount => failedSessions.length;
  int get rejectedCount => sessions
      .where((session) => session.status == TransferSessionStatus.rejected)
      .length;
  int get cancelledCount => sessions
      .where((session) => session.status == TransferSessionStatus.cancelled)
      .length;
  int get activeCount =>
      deviceCount -
      completedCount -
      failedCount -
      rejectedCount -
      cancelledCount;
  bool get isFinished => activeCount == 0;
  bool get allCompleted => completedCount == deviceCount;
  bool get canPause => sessions.any(
    (session) =>
        !session.isTerminal && session.status != TransferSessionStatus.paused,
  );
  bool get canResume =>
      sessions.any((session) => session.status == TransferSessionStatus.paused);
  double get speed => sessions
      .where((session) => session.status == TransferSessionStatus.transferring)
      .fold(0.0, (sum, session) => sum + session.speed);
  int get totalBytes =>
      sessions.fold(0, (sum, session) => sum + session.totalBytes);
  int get transferredBytes =>
      sessions.fold(0, (sum, session) => sum + session.transferredBytes);
  double get progress =>
      totalBytes == 0 ? 0 : (transferredBytes / totalBytes).clamp(0, 1);
}

class BatchSessionError {
  const BatchSessionError({required this.sessionId, required this.error});

  final String sessionId;
  final String error;
}

class BatchActionResult {
  const BatchActionResult({
    required this.batchId,
    required this.sessions,
    this.errors = const [],
  });

  final String batchId;
  final List<TransferSession> sessions;
  final List<BatchSessionError> errors;

  factory BatchActionResult.fromEngineJson(Map<String, dynamic> json) =>
      BatchActionResult(
        batchId: json['batchId'] as String,
        sessions: (json['sessions'] as List)
            .map(
              (value) => transferSessionFromEngine(
                Map<String, dynamic>.from(value as Map),
              ),
            )
            .toList(growable: false),
        errors: (json['errors'] as List? ?? const [])
            .map(
              (value) => BatchSessionError(
                sessionId: (value as Map)['sessionId'] as String,
                error: value['error'] as String,
              ),
            )
            .toList(growable: false),
      );
}

extension LanTransferPeerJson on LanPeer {
  static LanPeer fromEngineJson(Map<String, dynamic> json) {
    final lastSeen = (json['lastSeen'] as num?)?.toInt() ?? 0;
    return LanPeer(
      id: '${json['id'] ?? json['fingerprint'] ?? ''}',
      alias: '${json['alias'] ?? json['id'] ?? 'FlSteamLua'}',
      address: '${json['address'] ?? ''}',
      port: (json['port'] as num?)?.toInt() ?? lanTransferPort,
      fingerprint: '${json['fingerprint'] ?? json['id'] ?? ''}',
      trusted: json['trusted'] == true,
      lastSeen: lastSeen == 0
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastSeen),
    );
  }
}

TransferSessionStatus transferSessionStatusFromEngine(String value) =>
    switch (value) {
      'queued' => TransferSessionStatus.queued,
      'preparing' => TransferSessionStatus.preparing,
      'waitingForApproval' => TransferSessionStatus.waitingForApproval,
      'transferring' => TransferSessionStatus.transferring,
      'paused' => TransferSessionStatus.paused,
      'verifying' => TransferSessionStatus.verifying,
      'waitingForSteamExit' => TransferSessionStatus.waitingForSteamExit,
      'committing' => TransferSessionStatus.committing,
      'completed' => TransferSessionStatus.completed,
      'failed' => TransferSessionStatus.failed,
      'rejected' => TransferSessionStatus.rejected,
      'cancelled' => TransferSessionStatus.cancelled,
      _ => TransferSessionStatus.preparing,
    };

TransferSession transferSessionFromEngine(Map<String, dynamic> json) {
  final direction = '${json['direction']}' == 'receive'
      ? TransferDirection.receive
      : TransferDirection.send;
  return TransferSession(
    id: '${json['id']}',
    bundleId: '${json['bundleId']}',
    revision: (json['revision'] as num?)?.toInt() ?? 0,
    batchId: json['batchId'] as String?,
    batchSize: (json['batchSize'] as num?)?.toInt() ?? 0,
    appId: (json['appId'] as num?)?.toInt() ?? 0,
    gameName: '${json['gameName'] ?? ''}',
    coverUrl: json['coverUrl']?.toString(),
    direction: direction,
    peer: LanPeer(
      id: '${json['peerId'] ?? ''}',
      alias: '${json['peerAlias'] ?? ''}',
      address: '${json['peerAddress'] ?? ''}',
      port: lanTransferPort,
      fingerprint: '${json['peerFingerprint'] ?? ''}',
      trusted: false,
    ),
    status: transferSessionStatusFromEngine('${json['status']}'),
    totalBytes: (json['totalBytes'] as num?)?.toInt() ?? 0,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      ((json['createdAt'] as num?)?.toInt() ?? 0) * 1000,
    ),
    transferredBytes: (json['transferredBytes'] as num?)?.toInt() ?? 0,
    networkBytes: (json['networkBytes'] as num?)?.toInt() ?? 0,
    rawNetworkBytes: (json['rawNetworkBytes'] as num?)?.toInt() ?? 0,
    compressionEnabled: json['compressionEnabled'] == true,
    diskBytes: (json['diskBytes'] as num?)?.toInt() ?? 0,
    diskSpeed: (json['diskSpeed'] as num?)?.toDouble() ?? 0,
    installedBytes: (json['installedBytes'] as num?)?.toInt() ?? 0,
    installedFiles: (json['installedFiles'] as num?)?.toInt() ?? 0,
    totalFiles: (json['totalFiles'] as num?)?.toInt() ?? 0,
    speed: (json['speed'] as num?)?.toDouble() ?? 0,
    peakSpeed: (json['peakSpeed'] as num?)?.toDouble() ?? 0,
    message: '${json['message'] ?? ''}',
    error: json['error']?.toString(),
    targetLibraryRoot: json['targetLibrary']?.toString(),
    canPause: json['canPause'] == true,
    totalChunks: (json['totalChunks'] as num?)?.toInt() ?? 0,
    completedChunks: (json['completedChunks'] as num?)?.toInt() ?? 0,
    cachedChunks: (json['cachedChunks'] as num?)?.toInt() ?? 0,
    patchedBytes: (json['patchedBytes'] as num?)?.toInt() ?? 0,
    patchFiles: (json['patchFiles'] as List? ?? const [])
        .whereType<Map<Object?, Object?>>()
        .map(
          (value) =>
              LanTransferPatchedFile.fromJson(value.cast<String, dynamic>()),
        )
        .toList(growable: false),
    calculationFile: '${json['calculationFile'] ?? ''}',
  );
}
