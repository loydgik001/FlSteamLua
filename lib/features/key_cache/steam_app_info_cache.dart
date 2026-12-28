import '../steam_protocol/app_info.dart';

enum SteamAppInfoSource {
  pics('pics'),
  steamCmd('steamcmd'),
  legacy('legacy');

  const SteamAppInfoSource(this.wireName);

  final String wireName;

  static SteamAppInfoSource fromName(Object? value) => switch (value) {
    'pics' => SteamAppInfoSource.pics,
    'steamcmd' => SteamAppInfoSource.steamCmd,
    'legacy' => SteamAppInfoSource.legacy,
    _ => throw const FormatException('Unknown app metadata cache source'),
  };
}

class SteamAppInfoCacheRecord {
  const SteamAppInfoCacheRecord({
    required this.appId,
    required this.info,
    required this.source,
    required this.updatedAt,
    this.localAppInfoStamp,
  });

  static const schema = 1;
  static const ttl = Duration(hours: 24);

  final int appId;
  final SteamAppInfo info;
  final SteamAppInfoSource source;
  final DateTime updatedAt;
  final String? localAppInfoStamp;

  bool isFresh(DateTime now, Duration ttl) {
    final age = now.toUtc().difference(updatedAt.toUtc());
    return !age.isNegative && age < ttl;
  }

  Map<String, Object?> toJson() => {
    'schema': schema,
    'appId': appId,
    'source': source.wireName,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'localAppInfoStamp': localAppInfoStamp,
    'data': info.data,
  };

  static SteamAppInfoCacheRecord? fromJson(int appId, Object? value) {
    if (value is! Map<String, dynamic>) return null;
    if (!value.containsKey('schema')) {
      if (value.containsKey('data') ||
          value.containsKey('source') ||
          value.containsKey('updatedAt')) {
        throw const FormatException('App metadata cache schema is missing');
      }
      return null;
    }
    if (value['schema'] != schema) {
      throw const FormatException('Unsupported app metadata cache schema');
    }
    if (value['appId'] != appId) {
      throw const FormatException('App metadata cache AppID mismatch');
    }
    final source = value['source'];
    final updatedAt = DateTime.tryParse('${value['updatedAt'] ?? ''}');
    final data = value['data'];
    if (source is! String ||
        updatedAt == null ||
        data is! Map<String, dynamic> ||
        data.isEmpty ||
        (data['common'] != null && data['common'] is! Map) ||
        (data['depots'] != null && data['depots'] is! Map) ||
        (data['config'] != null && data['config'] is! Map) ||
        (data['ufs'] != null && data['ufs'] is! Map) ||
        (data['extended'] != null && data['extended'] is! Map)) {
      throw const FormatException('Invalid app metadata cache record');
    }
    final localStamp = value['localAppInfoStamp'];
    if (localStamp != null && localStamp is! String) {
      throw const FormatException('Invalid local appinfo stamp');
    }
    return SteamAppInfoCacheRecord(
      appId: appId,
      info: SteamAppInfo.fromData(appId, data),
      source: SteamAppInfoSource.fromName(source),
      updatedAt: updatedAt.toUtc(),
      localAppInfoStamp: localStamp as String?,
    );
  }
}
