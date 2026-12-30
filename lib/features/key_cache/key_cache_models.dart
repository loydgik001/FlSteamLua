// Functional reference: Fluent-Steam-Lua KeyCacheSubscriptionService.
// Its zlib notice is retained in assets/licenses/Fluent-Steam-Lua-zlib.txt.
import '../../core/script_database.dart';

export '../../core/script_database.dart' show ScriptDatabaseCollectionInfo;

class KeyCacheConfigurationException extends FormatException {
  const KeyCacheConfigurationException(this.path, super.message);

  final String path;
}

class KeyCacheSubscription {
  const KeyCacheSubscription({
    required this.id,
    required this.name,
    required this.script,
    this.values = const {},
    this.intervalHours = 24,
    this.enabled = true,
    this.builtIn = false,
    this.lastUpdated,
    this.depotCount = 0,
    this.tokenCount = 0,
  });

  final String id;
  final String name;
  final String script;
  final Map<String, String> values;
  final int intervalHours;
  final bool enabled;
  final bool builtIn;
  final DateTime? lastUpdated;
  final int depotCount;
  final int tokenCount;

  KeyCacheSubscription copyWith({
    String? name,
    String? script,
    Map<String, String>? values,
    int? intervalHours,
    bool? enabled,
    bool? builtIn,
    DateTime? lastUpdated,
    int? depotCount,
    int? tokenCount,
  }) => KeyCacheSubscription(
    id: id,
    name: name ?? this.name,
    script: script ?? this.script,
    values: values ?? this.values,
    intervalHours: intervalHours ?? this.intervalHours,
    enabled: enabled ?? this.enabled,
    builtIn: builtIn ?? this.builtIn,
    lastUpdated: lastUpdated ?? this.lastUpdated,
    depotCount: depotCount ?? this.depotCount,
    tokenCount: tokenCount ?? this.tokenCount,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    if (!builtIn) 'script': script,
    'values': values,
    'intervalHours': intervalHours,
    'enabled': enabled,
  };

  factory KeyCacheSubscription.fromJson(
    Map<String, dynamic> data, {
    String? script,
    bool builtIn = false,
  }) {
    if (data['id'] is! String ||
        data['name'] is! String ||
        (script == null && data['script'] is! String) ||
        data['values'] is! Map<String, dynamic> ||
        data['intervalHours'] is! int ||
        data['enabled'] is! bool) {
      throw const FormatException('Invalid key cache subscription');
    }
    if ((data['values'] as Map).values.any((value) => value is! String)) {
      throw const FormatException('Invalid key subscription parameter value');
    }
    return KeyCacheSubscription(
      id: data['id'] as String,
      name: data['name'] as String,
      script: script ?? data['script'] as String,
      values: Map.unmodifiable(Map<String, String>.from(data['values'] as Map)),
      intervalHours: data['intervalHours'] as int,
      enabled: data['enabled'] as bool,
      builtIn: builtIn,
    );
  }
}

class KeyCacheData {
  const KeyCacheData({this.depotKeys = const {}, this.appTokens = const {}});
  final Map<int, String> depotKeys;
  final Map<int, String> appTokens;
}

class KeyCacheChanges {
  const KeyCacheChanges({
    required this.total,
    required this.added,
    required this.removed,
    required this.changed,
    required this.skipped,
  });

  final int total;
  final int added;
  final int removed;
  final int changed;
  final int skipped;
}

class KeyCacheUpdateResult {
  const KeyCacheUpdateResult({
    required this.sourceId,
    required this.sourceName,
    required this.depotKeys,
    required this.appTokens,
  });

  final String sourceId;
  final String sourceName;
  final KeyCacheChanges depotKeys;
  final KeyCacheChanges appTokens;
}

class KeyCacheDatabaseDetails {
  KeyCacheDatabaseDetails({
    required this.source,
    required this.path,
    required this.fileBytes,
    this.updatedAt,
    this.revision,
    Iterable<ScriptDatabaseCollectionInfo> collections = const [],
    this.lastUpdate,
  }) : collections = List.unmodifiable(collections);

  final KeyCacheSubscription source;
  final String path;
  final int fileBytes;
  final DateTime? updatedAt;
  final int? revision;
  final List<ScriptDatabaseCollectionInfo> collections;
  final KeyCacheUpdateResult? lastUpdate;

  bool get hasDatabase => revision != null;
  int get totalRecords => collections.fold(
    0,
    (count, collection) => count + collection.recordCount,
  );
  int get totalValueBytes =>
      collections.fold(0, (bytes, collection) => bytes + collection.valueBytes);
}
