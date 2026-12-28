// Functional reference: Fluent-Steam-Lua KeyCacheSubscriptionService and
// SteamDepotService. zlib notice: assets/licenses/Fluent-Steam-Lua-zlib.txt.
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/download_manager.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../../platform/windows/dpapi.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../steam_protocol/app_info.dart';
import '../manifests/manifest_http_host.dart';
import '../manifests/manifest_script_runner.dart';
import '../network/network_preferences.dart';
import 'key_cache_models.dart';
import 'key_cache_update_summary.dart';
import 'steam_app_info_cache.dart';

export 'key_cache_models.dart';
export 'steam_app_info_cache.dart';

const steamToolboxDynamicScript = r'''
async function download(ctx) {
  const response = await ctx.http.get(
    "https://gitee.com/biaogeNB/SteamToolbox/raw/master/toolbox2.txt",
    { responseType: "text", timeout: 30, allowNonSuccess: true }
  );
  if (!response.ok) {
    throw new Error("SteamToolbox address script returned HTTP " + response.status);
  }
  const lines = String(response.text || "").split(/\r?\n/);
  function findUrl(label) {
    for (const raw of lines) {
      const line = raw.trim();
      const ascii = line.indexOf(":");
      const fullWidth = line.indexOf("：");
      const candidates = [ascii, fullWidth].filter((value) => value >= 0);
      const index = candidates.length > 0 ? Math.min(...candidates) : -1;
      if (index < 0) continue;
      if (line.slice(0, index).trim().toLowerCase() !== label) continue;
      return line.slice(index + 1).trim();
    }
    return "";
  }
  const depotKeysUrl = findUrl("depotkeys");
  const tokenKeysUrl = findUrl("appaccesstokens");
  if (!depotKeysUrl || !tokenKeysUrl) {
    throw new Error("SteamToolbox address script did not return both key URLs");
  }
  return { depotKeysUrl, tokenKeysUrl };
}
''';

const steamToolboxName = 'SteamToolbox';

typedef KeyCacheMetadataLoader = Future<SteamAppInfo> Function(
  int appId,
  String? accessToken,
);
typedef PicsAppInfoLoader = Future<SteamAppInfo> Function(
  int appId,
  BigInt? accessToken,
  TaskContext? task,
);

class KeyCacheService extends ChangeNotifier {
  KeyCacheService({
    required this.paths,
    required this.settings,
    http.Client? httpClient,
    ManifestScriptRunner? dynamicScriptRunner,
    String Function(String)? protect,
    String Function(String)? unprotect,
    this.metadataLoader,
    this.picsLoader,
    DateTime Function()? now,
  }) : _http = httpClient ?? NetworkHttpClient(settings: settings),
       _ownsHttp = httpClient == null,
       _dynamicScriptRunner =
           dynamicScriptRunner ?? const QuickJsManifestRunner(),
       _protect = protect ?? _protectData,
       _unprotect = unprotect ?? _unprotectData,
       _now = now ?? DateTime.now;

  final AppPaths paths;
  final SettingsStore settings;
  final http.Client _http;
  late final DownloadManager _downloads = DownloadManager(_http);
  final bool _ownsHttp;
  final ManifestScriptRunner _dynamicScriptRunner;
  final String Function(String) _protect;
  final String Function(String) _unprotect;
  final KeyCacheMetadataLoader? metadataLoader;
  final PicsAppInfoLoader? picsLoader;
  final DateTime Function() _now;
  final List<KeyCacheSubscription> _subscriptions = [];
  final Map<String, Future<KeyCacheData>> _cacheLoads = {};
  final Map<int, SteamAppInfoCacheRecord> _publicMetadataRecords = {};
  final Map<int, Future<SteamAppInfo>> _publicMetadataLoads = {};
  Future<void>? _loading;
  Future<void> _operations = Future.value();
  bool _disposed = false;

  List<KeyCacheSubscription> get subscriptions =>
      List.unmodifiable(_subscriptions);
  String get _configPath => paths.file('data/key-cache-subscriptions.json');
  String _cachePath(String id) =>
      paths.file('cache/key-subscriptions/$id/keys.json.dpapi');
  String _metadataPath(int appId, String sourceId) =>
      paths.file('cache/key-subscriptions/$sourceId/apps/$appId.json');
  String _publicMetadataPath(int appId) =>
      paths.file('cache/steam-appinfo/$appId.json');

  static String _protectData(String value) =>
      WindowsDpapi.protectString(value, entropy: 'FlSteamLua:key-cache');
  static String _unprotectData(String value) =>
      WindowsDpapi.unprotectString(value, entropy: 'FlSteamLua:key-cache');

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() => _loading ??= _load();

  void clearMemoryCache() {
    _cacheLoads.clear();
    _publicMetadataRecords.clear();
  }

  Future<void> _load() async {
    final file = File(_configPath);
    if (!await file.exists()) {
      _subscriptions.addAll(const [
        KeyCacheSubscription(
          id: 'default',
          name: '默认缓存',
          depotKeysUrl: 'https://api.993499094.xyz/depotkeys.json',
          tokenKeysUrl: 'https://api.993499094.xyz/appaccesstokens.json',
        ),
        KeyCacheSubscription(
          id: 'steam-toolbox',
          name: steamToolboxName,
          depotKeysUrl: '',
          tokenKeysUrl: '',
          dynamicScript: steamToolboxDynamicScript,
          addressMode: KeySubscriptionAddressMode.script,
        ),
      ]);
    } else {
      final raw = jsonDecode(_unprotect(await file.readAsString()));
      if (raw is! Map<String, dynamic> || raw['sources'] is! List) {
        throw const FormatException('Invalid key subscription configuration');
      }
      final ids = <String>{};
      var changed = false;
      for (final item in raw['sources'] as List) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid key subscription configuration');
        }
        var source = KeyCacheSubscription.fromJson(item);
        _validateSubscription(source);
        if (!ids.add(source.id)) {
          throw const FormatException('Duplicate key subscription ID');
        }
        if (source.id == 'steam-toolbox' &&
            source.dynamicScript.trim().isEmpty) {
          source = source.copyWith(
            name: source.name.contains('兼容缓存') ? steamToolboxName : source.name,
            depotKeysUrl: '',
            tokenKeysUrl: '',
            dynamicScript: steamToolboxDynamicScript,
            addressMode: KeySubscriptionAddressMode.script,
          );
          changed = true;
        }
        _subscriptions.add(source);
      }
      if (changed) {
        await _writeAtomic(
          File(_configPath),
          _protect(
            jsonEncode({
              'sources': _subscriptions
                  .map((source) => source.toJson())
                  .toList(),
            }),
          ),
        );
      }
    }
    _changed();
  }

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final result = _operations.then((_) => operation());
    _operations = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> _saveConfig(List<KeyCacheSubscription> sources) async {
    final content = jsonEncode({
      'sources': sources.map((source) => source.toJson()).toList(),
    });
    await _writeAtomic(File(_configPath), _protect(content));
    _subscriptions
      ..clear()
      ..addAll(sources);
    _changed();
  }

  Future<void> upsert(KeyCacheSubscription source) => _serialize(() async {
    await load();
    _validateSubscription(source);
    final list = [..._subscriptions];
    final index = list.indexWhere((item) => item.id == source.id);
    if (index < 0) {
      list.add(source);
    } else {
      list[index] = source;
    }
    await _saveConfig(list);
  });

  Future<void> remove(String id) => _serialize(() async {
    await load();
    _source(id);
    final list = _subscriptions.where((source) => source.id != id).toList();
    await _saveConfig(list);
    _cacheLoads.remove(id);
    final cache = Directory(p.dirname(_cachePath(id)));
    if (await cache.exists()) await cache.delete(recursive: true);
  });

  Future<KeyCacheUpdateResult> update(
    String id, {
    TaskContext? task,
  }) => _serialize(() async {
    await load();
    var source = _source(id);
    if (!source.enabled) throw StateError('This subscription is disabled');
    if (source.addressMode == KeySubscriptionAddressMode.script) {
      task?.report('Running dynamic key subscription address script');
      try {
        final host = ManifestHttpHost(_http);
        final output = await _dynamicScriptRunner.invoke(
          script: source.dynamicScript,
          function: 'download',
          params: const {},
          task: task,
          request: (request) => host.request(request, task: task),
          log: task?.report ?? (_) {},
        );
        if (output is! Map) {
          throw const FormatException(
            'Dynamic address script must return an object',
          );
        }
        final depotKeysUrl = output['depotKeysUrl'];
        final tokenKeysUrl = output['tokenKeysUrl'];
        if (depotKeysUrl is! String || tokenKeysUrl is! String) {
          throw const FormatException(
            'Dynamic address script must return depotKeysUrl and tokenKeysUrl',
          );
        }
        _validateUrl(depotKeysUrl);
        _validateUrl(tokenKeysUrl);
        source = source.copyWith(
          depotKeysUrl: depotKeysUrl,
          tokenKeysUrl: tokenKeysUrl,
        );
      } catch (error) {
        if (source.depotKeysUrl.isEmpty || source.tokenKeysUrl.isEmpty) {
          rethrow;
        }
        task?.report(
          'Dynamic subscription unavailable; using saved fallback addresses',
        );
      }
    }
    task?.reportProgress('Downloading depot keys');
    final downloads = await Future.wait([
      _download(Uri.parse(source.depotKeysUrl), task),
      _download(Uri.parse(source.tokenKeysUrl), task),
    ]);
    task?.report('Validating key cache');
    final cacheFile = File(_cachePath(id));
    final previousProtected = await cacheFile.exists()
        ? await cacheFile.readAsString()
        : null;
    final prepared = await _prepareCacheUpdateAsync(
      source,
      downloads[0],
      downloads[1],
      previousProtected,
      _protect,
      _unprotect,
    );
    task?.checkCancelled();
    final result = prepared.result;
    await _writeAtomic(cacheFile, prepared.encrypted);
    final updated = source.copyWith(
      lastUpdated: DateTime.now().toUtc(),
      depotCount: result.depotKeys.total,
      tokenCount: result.appTokens.total,
    );
    try {
      await _saveConfig([
        for (final value in _subscriptions) value.id == id ? updated : value,
      ]);
    } catch (_) {
      if (previousProtected == null) {
        await cacheFile.delete();
      } else {
        await _writeAtomic(cacheFile, previousProtected);
      }
      rethrow;
    } finally {
      // Readers already in progress may finish with their earlier snapshot.
      // Reads after this update must use its final persisted version.
      _cacheLoads.remove(id);
    }
    final summary = formatKeyCacheUpdateSummary(
      result,
      localizationsFor(settings.language),
    );
    task?.setResultSummary(summary);
    task?.report(summary, 1);
    task?.log(summary);
    return result;
  });

  Future<List<KeyCacheUpdateResult>> updateDue({TaskContext? task}) async {
    await load();
    final now = DateTime.now().toUtc();
    final results = <KeyCacheUpdateResult>[];
    for (final source in [..._subscriptions]) {
      task?.checkCancelled();
      if (source.enabled &&
          source.intervalHours > 0 &&
          (source.lastUpdated == null ||
              now.difference(source.lastUpdated!).inHours >=
                  source.intervalHours)) {
        results.add(await update(source.id, task: task));
      }
    }
    if (results.isNotEmpty) {
      final l10n = localizationsFor(settings.language);
      final summary = results
          .map((result) => formatKeyCacheUpdateSummary(result, l10n))
          .join('\n\n');
      task?.setResultSummary(summary);
      task?.report(summary, 1);
    }
    return List.unmodifiable(results);
  }

  Future<KeyCacheData> readCache(String sourceId) async {
    await load();
    if (!_source(sourceId).enabled) {
      throw StateError('This subscription is disabled');
    }
    return _readCache(sourceId);
  }

  Future<Map<int, String>> cachedDepotKeys(Iterable<int> depotIds) async {
    await load();
    final wanted = depotIds.toSet();
    final result = <int, String>{};
    for (final source in _subscriptions.where((value) => value.enabled)) {
      try {
        final cache = await _readCache(source.id);
        for (final id in wanted) {
          final key = cache.depotKeys[id];
          if (key != null) result[id] = key;
        }
        if (result.length == wanted.length) break;
      } on Object {
        // A damaged optional cache source must not block other local sources.
      }
    }
    return result;
  }

  Future<KeyCacheData> _readCache(String id) async {
    final pending = _cacheLoads[id];
    if (pending != null) return pending;
    late final Future<KeyCacheData> loading;
    loading = _loadCache(id).whenComplete(() {
      if (identical(_cacheLoads[id], loading)) _cacheLoads.remove(id);
    });
    _cacheLoads[id] = loading;
    return loading;
  }

  Future<KeyCacheData> _loadCache(String id) async {
    final file = File(_cachePath(id));
    if (!await file.exists()) return const KeyCacheData();
    final encrypted = await file.readAsString();
    return _decodeCacheAsync(encrypted, _unprotect);
  }

  Future<String> _download(Uri uri, TaskContext? task) async {
    _validateUrl(uri.toString());
    const maximum = 256 * 1024 * 1024;
    final bytes = await _downloads.bytes(
      uri,
      task: task,
      headers: const {'User-Agent': 'FlSteamLua/0.1.0'},
      maxBytes: maximum,
      label: 'Downloading depot keys',
      validateRedirect: (_, target) => _validateUrl(target.toString()),
    );
    return utf8.decode(bytes);
  }

  /// Reads public app metadata without fetching it or selecting a subscription.
  Future<SteamAppInfoCacheRecord?> cachedPublicAppMetadataRecord(
    int appId,
  ) async {
    _validateId(appId);
    final memory = _publicMetadataRecords[appId];
    if (memory != null) return memory;
    final file = File(_publicMetadataPath(appId));
    try {
      if (!await file.exists()) return null;
      final record = await _parseAppInfoRecordAsync(
        appId,
        await file.readAsString(encoding: utf8),
        (await file.stat()).modified.toUtc(),
      );
      return _publicMetadataRecords.putIfAbsent(appId, () => record);
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<SteamAppInfo?> cachedPublicAppMetadata(int appId) async =>
      (await cachedPublicAppMetadataRecord(appId))?.info;

  /// Reuses public metadata by AppID and fetches a missing record without a token.
  Future<SteamAppInfo> loadPublicAppMetadata(
    int appId, {
    TaskContext? task,
    bool forceRefresh = false,
    String? localAppInfoStamp,
  }) async {
    task?.checkCancelled();
    if (!forceRefresh) {
      final cached = await cachedPublicAppMetadataRecord(appId);
      task?.checkCancelled();
      if (cached != null) return cached.info;
    }
    // Only actual network loads occupy this map. An explicit refresh may join
    // an ongoing fetch, but never an ordinary read of an older cached record.
    final metadata = await (_publicMetadataLoads[appId] ??=
        _loadPublicAppMetadata(
          appId,
          task: task,
          localAppInfoStamp: localAppInfoStamp,
        ).whenComplete(() {
          _publicMetadataLoads.remove(appId);
        }));
    task?.checkCancelled();
    return metadata;
  }

  Future<SteamAppInfo> _loadPublicAppMetadata(
    int appId, {
    TaskContext? task,
    String? localAppInfoStamp,
  }) async {
    _validateId(appId);
    task?.checkCancelled();
    final fetched = await _fetchApp(appId, null, task);
    task?.checkCancelled();
    final record = SteamAppInfoCacheRecord(
      appId: appId,
      info: fetched.info,
      source: fetched.source,
      updatedAt: _now().toUtc(),
      localAppInfoStamp: localAppInfoStamp,
    );
    await _writeAtomic(
      File(_publicMetadataPath(appId)),
      jsonEncode(record.toJson()),
    );
    _publicMetadataRecords[appId] = record;
    return record.info;
  }

  Future<void> refreshAppMetadata(
    int appId, {
    required String sourceId,
    KeyCacheData? cache,
    Set<int>? dlcIds,
    TaskContext? task,
  }) async {
    _validateId(appId);
    final keys = cache ?? await readCache(sourceId);
    task?.report('Loading app $appId metadata');
    final main = await _fetchApp(appId, keys.appTokens[appId], task);
    final values = <({SteamAppInfo info, SteamAppInfoSource source})>[main];
    final selectedDlcIds = dlcIds ?? main.info.dlcAppIds.toSet();
    for (final id in main.info.dlcAppIds) {
      if (selectedDlcIds.contains(id)) {
        task?.checkCancelled();
        task?.report('Loading DLC $id metadata');
        values.add(await _fetchApp(id, keys.appTokens[id], task));
      }
    }
    // Each app record is independent; failed DLC requests never replace a
    // previously valid cached record or imply that the DLC has no depots.
    for (final value in values) {
      task?.checkCancelled();
      final record = SteamAppInfoCacheRecord(
        appId: value.info.appId,
        info: value.info,
        source: value.source,
        updatedAt: _now().toUtc(),
      );
      await _writeAtomic(
        File(_metadataPath(value.info.appId, sourceId)),
        jsonEncode(record.toJson()),
      );
    }
  }

  Future<({SteamAppInfo info, SteamAppInfoSource source})> _fetchApp(
    int appId,
    String? token,
    TaskContext? task,
  ) async {
    final pics = picsLoader;
    if (pics != null) {
      task?.checkCancelled();
      try {
        final accessToken = token == null ? null : BigInt.tryParse(token);
        final info = await pics(appId, accessToken, task);
        task?.checkCancelled();
        return (info: info, source: SteamAppInfoSource.pics);
      } on TaskCancelled {
        rethrow;
      } on Exception {
        // Steam PICS may require permission for some packages; use the
        // public fallback without discarding an already valid cache.
      }
    }
    task?.checkCancelled();
    final fallback = metadataLoader;
    if (fallback != null) {
      final info = await fallback(appId, token);
      return (info: info, source: SteamAppInfoSource.steamCmd);
    }
    final uri = Uri.https('api.steamcmd.net', '/v1/info/$appId');
    final text = await _download(uri, task);
    final info = await _parseRemoteAppAsync(appId, text);
    return (info: info, source: SteamAppInfoSource.steamCmd);
  }

  Future<SteamAppInfo> _readApp(int appId, String sourceId) async {
    final file = File(_metadataPath(appId, sourceId));
    if (!await file.exists()) {
      throw StateError(
        'App $appId metadata is not cached. Refresh metadata online first.',
      );
    }
    final text = await file.readAsString();
    return (await _parseAppInfoRecordAsync(
      appId,
      text,
      (await file.stat()).modified.toUtc(),
    )).info;
  }

  Future<KeyCacheLuaPreview> generateOffline(
    int appId, {
    required String sourceId,
    KeyCacheData? cache,
    Set<int> dlcIds = const {},
    bool pinManifests = false,
  }) async {
    _validateId(appId);
    final keys = cache ?? await readCache(sourceId);
    if (keys.depotKeys.isEmpty && keys.appTokens.isEmpty) {
      throw StateError('Update this key cache subscription first');
    }
    final main = await _readApp(appId, sourceId);
    final dlcs = <SteamAppInfo>[];
    for (final id in main.dlcAppIds) {
      if (dlcIds.contains(id)) {
        dlcs.add(await _readApp(id, sourceId));
      }
    }
    final sourceName = _source(sourceId).name;
    return buildKeyCacheLua(
      main: main,
      dlcs: dlcs,
      cache: keys,
      sourceName: sourceName,
      dlcIds: dlcIds,
      pinManifests: pinManifests,
    );
  }

  Future<File> savePreview(
    KeyCacheLuaPreview preview,
    File target, {
    bool replace = false,
    TaskContext? task,
  }) async {
    if (p.extension(target.path).toLowerCase() != '.lua') {
      throw const FormatException('The output filename must end in .lua');
    }
    task?.checkCancelled();
    if (!replace && await target.exists()) {
      throw FileSystemException('The output file already exists', target.path);
    }
    await _writeAtomic(target, preview.lua);
    task?.report('Saved ${target.path}', 1);
    return target;
  }

  KeyCacheSubscription _source(String id) => _subscriptions.firstWhere(
    (source) => source.id == id,
    orElse: () => throw StateError('Unknown key subscription'),
  );

  static void _validateSubscription(KeyCacheSubscription source) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(source.id) ||
        source.name.trim().isEmpty ||
        source.intervalHours < 0 ||
        source.intervalHours > 8760 ||
        source.depotCount < 0 ||
        source.tokenCount < 0) {
      throw const FormatException('Invalid key subscription fields');
    }
    switch (source.addressMode) {
      case KeySubscriptionAddressMode.script:
        if (!RegExp(r'\bfunction\s+download\s*\(')
            .hasMatch(source.dynamicScript)) {
          throw const FormatException(
            'Dynamic address script must define async function download(ctx)',
          );
        }
      case KeySubscriptionAddressMode.links:
        if (source.depotKeysUrl.isEmpty || source.tokenKeysUrl.isEmpty) {
          throw const FormatException(
            'Key subscription link mode requires both key URLs',
          );
        }
        _validateUrl(source.depotKeysUrl);
        _validateUrl(source.tokenKeysUrl);
    }
  }

  static void _validateUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw const FormatException(
        'Key subscription URLs must be HTTPS without embedded user credentials',
      );
    }
  }

  static void _validateId(int id) {
    if (id <= 0 || id > 0xffffffff) throw ArgumentError.value(id, 'AppID');
  }

  static Future<void> _writeAtomic(File file, String content) async {
    await file.parent.create(recursive: true);
    final temp = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temp.writeAsString(content, flush: true);
      await temp.rename(file.path);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_ownsHttp) _http.close();
    super.dispose();
  }
}

Future<({KeyCacheUpdateResult result, String encrypted})>
_prepareCacheUpdateAsync(
  KeyCacheSubscription source,
  String depots,
  String tokens,
  String? previousEncrypted,
  String Function(String) protect,
  String Function(String) unprotect,
) => Isolate.run(() {
  final parsed = _parseKeyCache(depots, tokens, downloaded: true);
  if (parsed.data.depotKeys.isEmpty || parsed.data.appTokens.isEmpty) {
    throw const FormatException(
      'A subscription must contain depot keys and app access tokens',
    );
  }
  final previous = previousEncrypted == null
      ? const KeyCacheData()
      : _decodeCache(previousEncrypted, unprotect);
  final result = _summarizeUpdate(source, previous, parsed);
  return (result: result, encrypted: protect(_encodeCache(parsed.data)));
});

String _encodeCache(KeyCacheData data) {
  final output = StringBuffer('{"depotKeys":{');
  void writeValues(Map<int, String> values) {
    var first = true;
    for (final entry in values.entries) {
      if (!first) output.write(',');
      first = false;
      // Parsing already restricts IDs and values to numeric or hexadecimal
      // characters. Write them without creating a second string-keyed map.
      output
        ..write('"')
        ..write(entry.key)
        ..write('":"')
        ..write(entry.value)
        ..write('"');
    }
  }

  writeValues(data.depotKeys);
  output.write('},"appTokens":{');
  writeValues(data.appTokens);
  output.write('}}');
  return output.toString();
}

class _ParsedKeyCache {
  const _ParsedKeyCache(this.data, this.skippedDepots, this.skippedTokens);

  final KeyCacheData data;
  final int skippedDepots;
  final int skippedTokens;
}

KeyCacheUpdateResult _summarizeUpdate(
  KeyCacheSubscription source,
  KeyCacheData previous,
  _ParsedKeyCache parsed,
) {
  KeyCacheChanges compare(
    Map<int, String> before,
    Map<int, String> after,
    int skipped, {
    bool hexadecimal = false,
  }) {
    var added = 0;
    var changed = 0;
    var removed = 0;
    for (final entry in after.entries) {
      final old = before[entry.key];
      if (old == null) {
        added++;
      } else if (old != entry.value &&
          (!hexadecimal || old.toLowerCase() != entry.value.toLowerCase())) {
        changed++;
      }
    }
    for (final id in before.keys) {
      if (!after.containsKey(id)) removed++;
    }
    return KeyCacheChanges(
      total: after.length,
      added: added,
      removed: removed,
      changed: changed,
      skipped: skipped,
    );
  }

  return KeyCacheUpdateResult(
    sourceId: source.id,
    sourceName: source.name,
    depotKeys: compare(
      previous.depotKeys,
      parsed.data.depotKeys,
      parsed.skippedDepots,
      hexadecimal: true,
    ),
    appTokens: compare(
      previous.appTokens,
      parsed.data.appTokens,
      parsed.skippedTokens,
    ),
  );
}

Future<KeyCacheData> _decodeCacheAsync(
  String encrypted,
  String Function(String) unprotect,
) => Isolate.run(() => _decodeCache(encrypted, unprotect));

KeyCacheData _decodeCache(String encrypted, String Function(String) unprotect) {
  final raw = jsonDecode(unprotect(encrypted));
  if (raw is! Map<String, dynamic>) {
    throw const FormatException('Invalid protected key cache');
  }
  return KeyCacheData(
    depotKeys: _parseCacheValues(raw['depotKeys'], token: false).$1,
    appTokens: _parseCacheValues(raw['appTokens'], token: true).$1,
  );
}

Future<SteamAppInfo> _parseRemoteAppAsync(int appId, String text) =>
    Isolate.run(() {
      final decoded = jsonDecode(text);
      if (decoded is! Map || decoded['data'] is! Map) {
        throw const FormatException('Invalid app metadata response');
      }
      return _parseApp(appId, (decoded['data'] as Map)['$appId']);
    });

Future<SteamAppInfoCacheRecord> _parseAppInfoRecordAsync(
  int appId,
  String text,
  DateTime modified,
) => Isolate.run(() {
  final decoded = jsonDecode(text);
  final envelope = SteamAppInfoCacheRecord.fromJson(appId, decoded);
  if (envelope != null) return envelope;
  final info = _parseApp(appId, decoded);
  return SteamAppInfoCacheRecord(
    appId: appId,
    info: info,
    source: SteamAppInfoSource.legacy,
    updatedAt: modified.toUtc(),
  );
});

KeyCacheData parseKeyCache(String depotJson, String tokenJson) =>
    _parseKeyCache(depotJson, tokenJson, downloaded: false).data;

_ParsedKeyCache _parseKeyCache(
  String depotJson,
  String tokenJson, {
  required bool downloaded,
}) {
  (Map<int, String>, int) parse(String text, {required bool token}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const FormatException('Invalid key cache JSON');
    }
    return _parseCacheValues(decoded, token: token, downloaded: downloaded);
  }

  final depots = parse(depotJson, token: false);
  final tokens = parse(tokenJson, token: true);
  return _ParsedKeyCache(
    KeyCacheData(depotKeys: depots.$1, appTokens: tokens.$1),
    depots.$2,
    tokens.$2,
  );
}

(Map<int, String>, int) _parseCacheValues(
  Object? decoded, {
  required bool token,
  bool downloaded = false,
}) {
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Key cache must be a JSON object');
  }
  final result = <int, String>{};
  final ids = <int>{};
  var skipped = 0;
  for (final entry in decoded.entries) {
    final id = int.tryParse(entry.key);
    if (id == null || id < (token ? 0 : 1) || id > 0xffffffff) {
      if (downloaded) {
        skipped++;
        continue;
      }
      throw const FormatException('Invalid key cache ID or value type');
    }
    if (!ids.add(id)) {
      throw const FormatException('Duplicate normalized cache ID');
    }
    if (entry.value is! String) {
      if (downloaded) {
        skipped++;
        continue;
      }
      throw const FormatException('Invalid key cache ID or value type');
    }
    var rawValue = entry.value as String;
    if (downloaded) {
      rawValue = rawValue.trim();
      if (token && RegExp(r'^\+\d{1,20}$').hasMatch(rawValue)) {
        rawValue = rawValue.substring(1);
      }
    }
    final value = token ? _normalizeToken(rawValue) : rawValue;
    if (value == null ||
        (!token && !RegExp(r'^[A-Fa-f0-9]{64}$').hasMatch(value))) {
      if (downloaded) {
        skipped++;
        continue;
      }
      throw FormatException(
        'Invalid ${token ? 'app token' : 'depot key'} for $id',
      );
    }
    result[id] = !token && downloaded ? value.toLowerCase() : value;
  }
  return (UnmodifiableMapView(result), skipped);
}

String? _normalizeToken(String value) {
  final maximum = BigInt.parse('18446744073709551615');
  BigInt? token;
  if (RegExp(r'^\d{1,20}$').hasMatch(value)) {
    token = BigInt.parse(value);
  } else if (RegExp(r'^[A-Fa-f0-9]{16}$').hasMatch(value) ||
      RegExp(r'^[A-Fa-f0-9]{64}$').hasMatch(value)) {
    token = BigInt.parse(value, radix: 16);
  }
  return token == null || token > maximum ? null : '$token';
}

SteamAppInfo _parseApp(int appId, dynamic data) {
  if (data is! Map<String, dynamic> ||
      (data['common'] != null && data['common'] is! Map) ||
      (data['depots'] != null && data['depots'] is! Map) ||
      (data['config'] != null && data['config'] is! Map) ||
      (data['ufs'] != null && data['ufs'] is! Map) ||
      (data['extended'] != null && data['extended'] is! Map) ||
      data.isEmpty) {
    throw FormatException('Invalid or unavailable app $appId metadata');
  }
  final normalized = Map<String, dynamic>.from(data);
  final depots = normalized['depots'];
  if (depots is Map) {
    for (final entry in depots.entries) {
      final id = int.tryParse('${entry.key}');
      if (id != null && (id <= 0 || id > 0xffffffff || entry.value is! Map)) {
        throw const FormatException('Invalid depot metadata');
      }
    }
  }
  final extended = normalized['extended'];
  if (extended is Map && extended['listofdlc'] is List) {
    normalized['extended'] = {
      ...extended,
      'listofdlc': (extended['listofdlc'] as List).join(','),
    };
  }
  return SteamAppInfo.fromData(appId, normalized);
}

KeyCacheLuaPreview buildKeyCacheLua({
  required SteamAppInfo main,
  required List<SteamAppInfo> dlcs,
  required KeyCacheData cache,
  required String sourceName,
  required Set<int> dlcIds,
  required bool pinManifests,
}) {
  final out = StringBuffer(
    '-- Generated by FlSteamLua from a local key cache.\n',
  );
  final written = <int>{};
  final tokens = <int>{};
  final missing = <int>{};
  var matched = 0;
  String comment(String value) => value.replaceAll(RegExp(r'[\r\n]'), ' ');
  void app(int id, String name, {bool requireKey = false}) {
    final key = cache.depotKeys[id];
    if (key == null && requireKey) {
      missing.add(id);
      return;
    }
    if (!written.add(id)) return;
    out.write(key == null ? 'addappid($id)' : 'addappid($id, 1, "$key")');
    if (name.isNotEmpty) out.write(' -- ${comment(name)}');
    out.writeln();
    if (key != null) matched++;
  }

  void token(int id) {
    final value = cache.appTokens[id];
    if (value != null && tokens.add(id)) {
      out.writeln('addtoken($id, "$value")');
      matched++;
    }
  }

  final allDlcIds = main.dlcAppIds.toSet();
  final selectedDlcIds = allDlcIds.intersection(dlcIds);
  app(main.appId, main.name);
  token(main.appId);
  void depot(SteamDepotInfo value) {
    final linkedDlcId =
        value.dlcAppId ??
        (allDlcIds.contains(value.depotId) ? value.depotId : null);
    if (linkedDlcId != null && !selectedDlcIds.contains(linkedDlcId)) {
      return;
    }
    final alreadyWritten = written.contains(value.depotId);
    app(value.depotId, value.name, requireKey: true);
    if (!alreadyWritten &&
        written.contains(value.depotId) &&
        value.manifestGid != null) {
      final comment = pinManifests ? '' : '--';
      out.writeln(
        '${comment}setManifestid(${value.depotId},"${value.manifestGid}",0)',
      );
    }
  }

  for (final value in main.depots) {
    depot(value);
  }
  if (selectedDlcIds.isNotEmpty) {
    for (final dlc in dlcs) {
      app(dlc.appId, dlc.name);
      token(dlc.appId);
      for (final value in dlc.depots) {
        depot(value);
      }
    }
  }
  if (matched == 0 && selectedDlcIds.isEmpty) {
    throw StateError(
      'This subscription contains no matching keys or tokens for app ${main.appId}',
    );
  }
  return KeyCacheLuaPreview(
    appId: main.appId,
    name: main.name,
    lua: out.toString(),
    sourceName: sourceName,
    missingDepotIds: missing.toList()..sort(),
    skippedDlcIds: const [],
    dlcIds: selectedDlcIds.toList()..sort(),
  );
}
