// Functional reference: Fluent-Steam-Lua KeyCacheSubscriptionService and
// SteamDepotService. zlib notice: assets/licenses/Fluent-Steam-Lua-zlib.txt.
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../../core/app_paths.dart';
import '../../core/atomic_file.dart';
import '../../core/download_manager.dart';
import '../../core/settings_store.dart';
import '../../core/script_database.dart';
import '../../core/task_center.dart';
import '../../platform/windows/dpapi.dart';
import '../../l10n/localization.dart';
import '../content_sources/content_models.dart';
import '../steam_protocol/app_info.dart';
import '../manifests/manifest_http_host.dart';
import '../manifests/manifest_models.dart';
import '../manifests/manifest_script_parser.dart';
import '../manifests/manifest_script_runner.dart';
import '../network/network_preferences.dart';
import 'key_cache_models.dart';
import 'key_cache_update_summary.dart';
import 'steam_app_info_cache.dart';

export 'key_cache_models.dart';
export 'steam_app_info_cache.dart';

const _bundledDatabaseAssets = [
  'assets/content_source_templates/key_subscription.js',
  'assets/subscription_sources/steamtoolbox.js',
];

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
    ManifestScriptRunner? scriptRunner,
    Future<String> Function(String)? assetLoader,
    String Function(String)? protect,
    String Function(String)? unprotect,
    this.metadataLoader,
    this.picsLoader,
    DateTime Function()? now,
  }) : _http = httpClient ?? NetworkHttpClient(settings: settings),
       _ownsHttp = httpClient == null,
       _scriptRunner =
           scriptRunner ??
           const QuickJsManifestRunner(executionTimeout: Duration(seconds: 30)),
       _loadAsset = assetLoader ?? rootBundle.loadString,
       _protect = protect ?? _protectData,
       _unprotect = unprotect ?? _unprotectData,
       _now = now ?? DateTime.now;

  final AppPaths paths;
  final SettingsStore settings;
  final http.Client _http;
  late final DownloadManager _downloads = DownloadManager(_http);
  final bool _ownsHttp;
  final ManifestScriptRunner _scriptRunner;
  final Future<String> Function(String) _loadAsset;
  final String Function(String) _protect;
  final String Function(String) _unprotect;
  final KeyCacheMetadataLoader? metadataLoader;
  final PicsAppInfoLoader? picsLoader;
  final DateTime Function() _now;
  final List<KeyCacheSubscription> _subscriptions = [];
  final Map<String, String> _bundledScripts = {};
  final Map<String, Future<KeyCacheData>> _cacheLoads = {};
  final Set<_ScriptCall> _scriptCalls = {};
  final Set<Future<bool>> _databaseChecks = {};
  final Set<Future<KeyCacheDatabaseDetails>> _databaseDetailsReads = {};
  Future<String>? _databaseKey;
  KeyCacheConfigurationException? _configurationError;
  Future<void>? _shuttingDown;
  bool _closed = false;
  final Map<int, SteamAppInfoCacheRecord> _publicMetadataRecords = {};
  final Map<int, Future<SteamAppInfo>> _publicMetadataLoads = {};
  Future<void>? _loading;
  Future<void> _operations = Future.value();
  bool _disposed = false;

  List<KeyCacheSubscription> get subscriptions =>
      List.unmodifiable(_subscriptions);
  KeyCacheConfigurationException? get configurationError => _configurationError;
  String get _configPath => paths.file('data/key-cache-subscriptions.json');
  String get _databasePath =>
      paths.file('cache/key-subscriptions/content.sqlite');
  String get _databaseKeyPath => paths.file('data/key-cache-db-key.dpapi');
  File _scriptOverride(String id) =>
      File(paths.file('data/database-scripts/$id.js'));
  String _metadataPath(int appId, String sourceId) =>
      paths.file('cache/key-subscriptions/$sourceId/apps/$appId.json');
  String _publicMetadataPath(int appId) =>
      paths.file('cache/steam-appinfo/$appId.json');

  static String _protectData(String value) =>
      WindowsDpapi.protectString(value, entropy: 'FlSteamLua:key-cache');
  static String _unprotectData(String value) =>
      WindowsDpapi.unprotectString(value, entropy: 'FlSteamLua:key-cache');

  ManifestSourceDefinition definitionFor(KeyCacheSubscription source) =>
      ManifestScriptParser.parse(source.script);

  Map<String, Object?> parametersFor(KeyCacheSubscription source) {
    final result = <String, Object?>{};
    for (final parameter in definitionFor(
      source,
    ).parameters.where((value) => !value.isAppId)) {
      final value = source.values[parameter.key] ?? parameter.defaultValue;
      if (parameter.required && value.trim().isEmpty) {
        throw ManifestSourceException(
          parameter.isSecret ? 'missing_key' : 'not_configured',
          'Missing ${parameter.label}',
        );
      }
      result[parameter.key] = switch (parameter.type) {
        ManifestParameterType.number =>
          value.isEmpty
              ? null
              : num.tryParse(value) ??
                    (throw FormatException(
                      'Invalid number: ${parameter.label}',
                    )),
        ManifestParameterType.boolean =>
          value.toLowerCase() == 'true' || value == '1',
        _ => value,
      };
    }
    return result;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() {
    _ensureOpen();
    final pending = _loading;
    if (pending != null) return pending;
    late final Future<void> loading;
    loading = _load().catchError((Object error, StackTrace stack) {
      if (identical(_loading, loading)) _loading = null;
      Error.throwWithStackTrace(error, stack);
    });
    _loading = loading;
    return loading;
  }

  void clearMemoryCache() {
    _cacheLoads.clear();
    _databaseKey = null;
    _publicMetadataRecords.clear();
  }

  Future<void> _load() async {
    final file = File(_configPath);
    final sources = <String, KeyCacheSubscription>{};
    final bundledScripts = <String, String>{};
    for (final asset in _bundledDatabaseAssets) {
      final script = await _loadAsset(asset);
      final definition = ManifestScriptParser.parse(script);
      final override = _scriptOverride(definition.id);
      final source = KeyCacheSubscription(
        id: definition.id,
        name: definition.name,
        script: await override.exists()
            ? await override.readAsString(encoding: utf8)
            : script,
        builtIn: true,
      );
      _validateSubscription(source);
      sources[source.id] = source;
      bundledScripts[source.id] = script;
    }
    if (await file.exists()) {
      sources.addAll(await _readConfiguredSources(file, sources));
    }
    _configurationError = null;
    if (await File(_databasePath).exists()) {
      final key = await _loadDatabaseKey();
      final databasePath = _databasePath;
      final states = await Isolate.run(
        () => readScriptDatabaseStates(databasePath, key),
      );
      for (final source in sources.values.toList()) {
        final state = states[source.id];
        if (state != null) {
          sources[source.id] = _withDatabaseState(source, state);
        }
      }
    }
    _ensureOpen();
    _bundledScripts.addAll(bundledScripts);
    _subscriptions.addAll(sources.values);
    _changed();
  }

  Future<Map<String, KeyCacheSubscription>> _readConfiguredSources(
    File file,
    Map<String, KeyCacheSubscription> bundledSources,
  ) async {
    try {
      final raw = jsonDecode(
        _unprotect(await file.readAsString(encoding: utf8)),
      );
      if (raw is! Map<String, dynamic> ||
          raw['version'] != 2 ||
          raw['sources'] is! List) {
        throw const FormatException('Invalid database source configuration');
      }
      final configured = <String, KeyCacheSubscription>{};
      for (final item in raw['sources'] as List) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid database source configuration');
        }
        final bundled = bundledSources[item['id']];
        final source = KeyCacheSubscription.fromJson(
          item,
          script: bundled?.script,
          builtIn: bundled != null,
        );
        _validateSubscription(source);
        if (configured.containsKey(source.id)) {
          throw const FormatException('Duplicate database source ID');
        }
        configured[source.id] = source;
      }
      return configured;
    } on FormatException catch (error, stack) {
      final configurationError = KeyCacheConfigurationException(
        file.path,
        error.message,
      );
      _configurationError = configurationError;
      _changed();
      Error.throwWithStackTrace(configurationError, stack);
    }
  }

  Future<void> removeIncompatibleConfiguration() => _serialize(() async {
    _ensureOpen();
    if (_configurationError == null) {
      throw StateError('No incompatible database source configuration');
    }
    final file = File(_configPath);
    if (await file.exists()) await file.delete();
    _loading = null;
    await load();
  });

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final result = _operations.then((_) => operation());
    _operations = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<void> _writeConfig(List<KeyCacheSubscription> sources) =>
      writeStringAtomic(
        File(_configPath),
        _protect(
          jsonEncode({
            'version': 2,
            'sources': sources.map((value) => value.toJson()).toList(),
          }),
        ),
      );

  Future<void> _saveConfig(List<KeyCacheSubscription> sources) async {
    await _writeConfig(sources);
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
    final existing = index < 0 ? null : list[index];
    source = source.copyWith(builtIn: existing?.builtIn ?? false);
    File? override;
    String? previousScript;
    if (source.builtIn && !_sameScript(source.script, existing!.script)) {
      override = _scriptOverride(source.id);
      previousScript = await override.exists()
          ? await override.readAsString(encoding: utf8)
          : null;
      await writeStringAtomic(override, source.script);
    }
    if (index < 0) {
      list.add(source);
    } else {
      list[index] = source;
    }
    try {
      await _saveConfig(list);
    } catch (_) {
      if (override != null) {
        if (previousScript == null) {
          await override.delete();
        } else {
          await writeStringAtomic(override, previousScript);
        }
      }
      rethrow;
    }
    _cacheLoads.remove(source.id);
    if (!source.enabled) await _cancelSourceCalls(source.id);
  });

  Future<void> remove(String id) => _serialize(() async {
    await load();
    if (_source(id).builtIn) {
      throw StateError('Bundled database sources can be disabled, not deleted');
    }
    await _saveConfig(
      _subscriptions.where((source) => source.id != id).toList(),
    );
    await _cancelSourceCalls(id);
    _cacheLoads.remove(id);
    if (await File(_databasePath).exists()) {
      final key = await _loadDatabaseKey();
      final context = ScriptDatabaseContext(
        path: _databasePath,
        keyHex: key,
        sourceId: id,
      );
      await _removeDatabaseSource(context);
    }
    final cache = Directory(paths.file('cache/key-subscriptions/$id'));
    if (await cache.exists()) await cache.delete(recursive: true);
  });

  Future<void> restoreBuiltInScript(String id) => _serialize(() async {
    await load();
    final source = _source(id);
    if (!source.builtIn) {
      throw StateError('Only bundled database scripts can be restored');
    }
    final restored = source.copyWith(script: _bundledScripts[id]!);
    final override = _scriptOverride(id);
    if (await override.exists()) await override.delete();
    _subscriptions[_subscriptions.indexWhere((value) => value.id == id)] =
        restored;
    _cacheLoads.remove(id);
    _changed();
  });

  static bool _sameScript(String first, String second) =>
      first.replaceAll('\r\n', '\n').trim() ==
      second.replaceAll('\r\n', '\n').trim();

  Future<KeyCacheUpdateResult> update(String id, {TaskContext? task}) =>
      _serialize(() async {
        await load();
        final source = _checkedSource(id);
        final updatedAt = _now().toUtc();
        final output = await _invoke(
          source,
          'update',
          task: task,
          updatedAt: updatedAt,
          decode: _SubscriptionUpdateBoundary(source).call,
        );
        final result = output as KeyCacheUpdateResult;
        final index = _subscriptions.indexWhere((value) => value.id == id);
        _subscriptions[index] = source.copyWith(
          lastUpdated: updatedAt,
          depotCount: result.depotKeys.total,
          tokenCount: result.appTokens.total,
        );
        _cacheLoads.remove(id);
        _changed();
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
    final now = _now().toUtc();
    final results = <KeyCacheUpdateResult>[];
    for (final source in [..._subscriptions]) {
      task?.checkCancelled();
      if (source.enabled &&
          source.intervalHours > 0 &&
          (source.lastUpdated == null ||
              now.difference(source.lastUpdated!).inHours >=
                  source.intervalHours ||
              !await hasDatabase(source.id))) {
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
    final source = _checkedSource(sourceId);
    final pending = _cacheLoads[sourceId];
    if (pending != null) return pending;
    late final Future<KeyCacheData> loading;
    loading = _query(source).whenComplete(() {
      if (identical(_cacheLoads[sourceId], loading)) {
        _cacheLoads.remove(sourceId);
      }
    });
    _cacheLoads[sourceId] = loading;
    return loading;
  }

  Future<KeyCacheData> queryKeys(
    String sourceId, {
    Iterable<int> depotIds = const [],
    Iterable<int> appIds = const [],
  }) async {
    await load();
    return _query(
      _checkedSource(sourceId),
      input: {'depotIds': depotIds.toList(), 'appIds': appIds.toList()},
    );
  }

  Future<bool> hasDatabase(String sourceId) {
    _ensureOpen();
    late final Future<bool> checking;
    checking = _hasDatabase(sourceId).whenComplete(() {
      _databaseChecks.remove(checking);
    });
    _databaseChecks.add(checking);
    return checking;
  }

  Future<bool> _hasDatabase(String sourceId) async {
    await load();
    final context = await _databaseContext(_checkedSource(sourceId));
    _ensureOpen();
    return Isolate.run(() {
      final session = context.open();
      try {
        return session.state != null;
      } finally {
        session.close();
      }
    });
  }

  Future<KeyCacheDatabaseDetails> databaseDetails(String sourceId) {
    _ensureOpen();
    late final Future<KeyCacheDatabaseDetails> reading;
    reading = _readDatabaseDetails(sourceId).whenComplete(() {
      _databaseDetailsReads.remove(reading);
    });
    _databaseDetailsReads.add(reading);
    return reading;
  }

  Future<KeyCacheDatabaseDetails> _readDatabaseDetails(String sourceId) async {
    await load();
    _ensureOpen();
    final source = _source(sourceId);
    final path = _databasePath;
    final stat = await File(path).stat();
    if (stat.type == FileSystemEntityType.notFound) {
      return KeyCacheDatabaseDetails(source: source, path: path, fileBytes: 0);
    }
    if (stat.type != FileSystemEntityType.file) {
      throw const FormatException('Invalid content database file');
    }
    final key = await _readStoredDatabaseKey(File(_databaseKeyPath));
    _ensureOpen();
    _source(sourceId);
    final result = await _inspectKeyCacheDatabase(
      source,
      ScriptDatabaseContext(path: path, keyHex: key, sourceId: sourceId),
      stat.size,
    );
    _ensureOpen();
    _source(sourceId);
    return result;
  }

  Future<Map<int, String>> cachedDepotKeys(Iterable<int> depotIds) async {
    await load();
    final wanted = depotIds.toSet();
    final result = <int, String>{};
    if (wanted.isEmpty) return result;
    for (final source in _subscriptions.where((value) => value.enabled)) {
      try {
        final cache = await _query(
          source,
          input: {'depotIds': wanted.toList(), 'appIds': <int>[]},
        );
        result.addAll(cache.depotKeys);
        if (wanted.every(result.containsKey)) break;
      } on Object {
        // A damaged optional source must not block the other local sources.
      }
    }
    return result;
  }

  Future<KeyCacheData> _query(
    KeyCacheSubscription source, {
    Map<String, Object?> input = const {},
  }) async {
    final output = await _invoke(
      source,
      'query',
      input: input,
      offline: true,
      decode: _decodeKeyCacheQuery,
    );
    return output as KeyCacheData;
  }

  Future<ContentSourcePayload> fetch(
    String id,
    int appId, {
    Set<int> dlcIds = const {},
    bool pinManifests = false,
    bool refreshMetadata = true,
    TaskContext? task,
  }) async {
    _validateId(appId);
    await load();
    _checkedSource(id);
    if (refreshMetadata && !await hasDatabase(id)) await update(id, task: task);
    final source = _checkedSource(id);
    final logs = <String>[];
    final output = await _invoke(
      source,
      'download',
      params: {'appid': appId},
      input: {
        'dlcIds': dlcIds.toList(),
        'pinManifests': pinManifests,
        'refreshMetadata': refreshMetadata,
      },
      offline: !refreshMetadata,
      logs: logs,
      task: task,
    );
    task?.checkCancelled();
    return _parseSubscriptionContent(id, appId, output, logs);
  }

  Future<Object?> _invoke(
    KeyCacheSubscription source,
    String function, {
    Map<String, Object?> params = const {},
    Map<String, Object?> input = const {},
    bool offline = false,
    List<String>? logs,
    TaskContext? task,
    DateTime? updatedAt,
    Object? Function(Object?)? decode,
  }) async {
    _ensureOpen();
    _checkedSource(source.id);
    final call = _ScriptCall(
      source.id,
      task ??
          TaskContext(
            TaskProgress('${source.id}-$function', 'Subscription script'),
            () {},
          ),
    );
    _scriptCalls.add(call);
    final httpHost = ManifestHttpHost(_http);
    final definition = definitionFor(source);
    String redact(String value) {
      for (final parameter in definition.parameters.where(
        (value) => value.isSecret,
      )) {
        final secret = source.values[parameter.key] ?? parameter.defaultValue;
        if (secret.isNotEmpty) {
          value = value
              .replaceAll(secret, '[redacted]')
              .replaceAll(Uri.encodeComponent(secret), '[redacted]');
        }
      }
      return value;
    }

    Future<Map<String, Object?>> request(Map<String, dynamic> request) {
      if (offline) {
        throw StateError(
          'Network access is unavailable in offline subscription queries',
        );
      }
      return httpHost.request(request, task: call.task);
    }

    Future<Object?> host(String operation, Map<String, dynamic> arguments) =>
        _scriptHost(
          source.id,
          operation,
          arguments,
          offline: offline,
          task: call.task,
        );
    void log(String message) {
      final safe = redact(message);
      logs?.add(safe);
      task?.report(safe);
    }

    try {
      call.task.checkCancelled();
      final database = await _databaseContext(
        source,
        updatedAt: updatedAt,
        decode: decode,
      );
      call.task.checkCancelled();
      _ensureOpen();
      final current = _checkedSource(source.id);
      if (current.script != source.script ||
          !mapEquals(current.values, source.values)) {
        throw const TaskCancelled();
      }
      final output = await _scriptRunner.invoke(
        script: source.script,
        function: function,
        params: {...parametersFor(source), ...params},
        environment: {
          'input': input,
          'locale': settings.language,
          'now': _now().millisecondsSinceEpoch,
        },
        request: request,
        host: host,
        log: log,
        task: call.task,
        database: database,
      );
      if (updatedAt == null || output is Map && output['error'] is String) {
        call.task.checkCancelled();
      }
      if (output is Map && output['error'] is String) {
        throw ManifestSourceException(
          output['errorKind'] is String
              ? output['errorKind'] as String
              : 'script_error',
          redact(output['error'] as String),
          statusCode: output['statusCode'] is int
              ? output['statusCode'] as int
              : null,
        );
      }
      if (output is Map && output['logs'] is List) {
        return {
          ...output,
          'logs': [
            for (final message in output['logs'] as List)
              message is String ? redact(message) : message,
          ],
        };
      }
      return output;
    } on TaskCancelled {
      rethrow;
    } on FormatException {
      rethrow;
    } catch (error) {
      call.task.checkCancelled();
      throw ManifestSourceException(
        error is ManifestSourceException ? error.kind : 'script_error',
        redact('$error'),
        statusCode: error is ManifestSourceException ? error.statusCode : null,
      );
    } finally {
      _scriptCalls.remove(call);
      call.done.complete();
    }
  }

  KeyCacheSubscription _checkedSource(String id) {
    final source = _source(id);
    if (!source.enabled) throw StateError('This subscription is disabled');
    return source;
  }

  void _ensureOpen() {
    if (_closed) throw StateError('Key cache service is closed');
  }

  Future<String> _loadDatabaseKey() {
    final pending = _databaseKey;
    if (pending != null) return pending;
    late final Future<String> loading;
    loading = _readDatabaseKey().catchError((Object error, StackTrace stack) {
      if (identical(_databaseKey, loading)) _databaseKey = null;
      Error.throwWithStackTrace(error, stack);
    });
    _databaseKey = loading;
    return loading;
  }

  Future<String> _readDatabaseKey() async {
    final keyFile = File(_databaseKeyPath);
    final databasePath = _databasePath;
    final String key;
    if (await keyFile.exists()) {
      key = await _readStoredDatabaseKey(keyFile);
    } else {
      if (await File(databasePath).exists()) {
        throw const FormatException(
          'The protected content database key is missing',
        );
      }
      final random = Random.secure();
      key = List.generate(
        32,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      await writeStringAtomic(keyFile, _protect(jsonEncode({'key': key})));
    }
    await Isolate.run(() => initializeScriptDatabase(databasePath, key));
    return key;
  }

  Future<String> _readStoredDatabaseKey(File file) async {
    final raw = jsonDecode(_unprotect(await file.readAsString(encoding: utf8)));
    if (raw is! Map<String, dynamic> ||
        raw['key'] is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(raw['key'] as String)) {
      throw const FormatException('Invalid content database key');
    }
    return raw['key'] as String;
  }

  Future<ScriptDatabaseContext> _databaseContext(
    KeyCacheSubscription source, {
    DateTime? updatedAt,
    Object? Function(Object?)? decode,
  }) async {
    final key = await _loadDatabaseKey();
    _ensureOpen();
    _checkedSource(source.id);
    return ScriptDatabaseContext(
      path: _databasePath,
      keyHex: key,
      sourceId: source.id,
      updatedAt: updatedAt,
      decode: decode,
    );
  }

  KeyCacheSubscription _withDatabaseState(
    KeyCacheSubscription source,
    ScriptDatabaseState state,
  ) {
    final result = _parseUpdateStatistics(source, {
      'statistics': state.statistics,
    });
    return source.copyWith(
      lastUpdated: state.updatedAt,
      depotCount: result.depotKeys.total,
      tokenCount: result.appTokens.total,
    );
  }

  Future<void> _cancelSourceCalls(String id) async {
    final calls = _scriptCalls.where((call) => call.sourceId == id).toList();
    for (final call in calls) {
      call.task.task.cancellationRequested = true;
    }
    await Future.wait(calls.map((call) => call.done.future));
  }

  Future<void> shutdown() => _shuttingDown ??= _shutdown();

  Future<void> _shutdown() async {
    _closed = true;
    final calls = _scriptCalls.toList();
    for (final call in calls) {
      call.task.task.cancellationRequested = true;
    }
    _cacheLoads.clear();
    if (_ownsHttp) _http.close();
    await _operations;
    await Future.wait(calls.map((call) => call.done.future));
    await _databaseKey?.then<void>((_) {}, onError: (Object _) {});
    await Future.wait(
      _databaseChecks.map(
        (checking) => checking.then<void>((_) {}, onError: (Object _) {}),
      ),
    );
    await Future.wait(
      _databaseDetailsReads.map(
        (reading) => reading.then<void>((_) {}, onError: (Object _) {}),
      ),
    );
  }

  Future<Object?> _scriptHost(
    String sourceId,
    String operation,
    Map<String, dynamic> arguments, {
    required bool offline,
    TaskContext? task,
  }) async {
    if (operation != 'steam.appInfo' ||
        arguments['appId'] is! int ||
        (arguments['refresh'] != null && arguments['refresh'] is! bool) ||
        (arguments['accessToken'] != null &&
            arguments['accessToken'] is! String)) {
      throw const FormatException('Invalid Steam app information request');
    }
    final appId = arguments['appId'] as int;
    _validateId(appId);
    final token = arguments['accessToken'] as String?;
    if (token != null && (!_isUint64(token))) {
      throw const FormatException('Invalid Steam access token');
    }
    final refresh = arguments['refresh'] == true;
    if (offline && refresh) {
      throw StateError('Steam metadata refresh is unavailable offline');
    }
    task?.checkCancelled();
    final SteamAppInfo info;
    if (refresh) {
      final fetched = await _fetchApp(appId, token, task);
      task?.checkCancelled();
      _ensureOpen();
      info = fetched.info;
      final record = SteamAppInfoCacheRecord(
        appId: appId,
        info: info,
        source: fetched.source,
        updatedAt: _now().toUtc(),
      );
      await writeStringAtomic(
        File(_metadataPath(appId, sourceId)),
        jsonEncode(record.toJson()),
      );
    } else {
      info = await _readApp(appId, sourceId);
    }
    return {
      'appId': info.appId,
      'name': info.name,
      'dlcAppIds': info.dlcAppIds,
      'depots': [
        for (final depot in info.depots)
          {
            'depotId': depot.depotId,
            'appId': depot.appId,
            'hasContent': depot.hasContent,
            'name': depot.name,
            'dlcAppId': depot.dlcAppId,
            'manifestGid': depot.manifestGid?.toString(),
          },
      ],
    };
  }

  Future<String> _downloadMetadata(Uri uri, TaskContext? task) async {
    final bytes = await _downloads.bytes(
      uri,
      task: task,
      headers: const {'User-Agent': 'FlSteamLua/0.1.0'},
      maxBytes: 128 * 1024 * 1024,
      label: 'Downloading Steam app information',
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
    await writeStringAtomic(
      File(_publicMetadataPath(appId)),
      jsonEncode(record.toJson()),
    );
    _publicMetadataRecords[appId] = record;
    return record.info;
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
    final text = await _downloadMetadata(uri, task);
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

  KeyCacheSubscription _source(String id) => _subscriptions.firstWhere(
    (source) => source.id == id,
    orElse: () => throw StateError('Unknown key subscription'),
  );

  void _validateSubscription(KeyCacheSubscription source) {
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$').hasMatch(source.id) ||
        source.name.trim().isEmpty ||
        source.intervalHours < 0 ||
        source.intervalHours > 8760 ||
        source.depotCount < 0 ||
        source.tokenCount < 0 ||
        source.script.length > 1024 * 1024) {
      throw const FormatException('Invalid key subscription fields');
    }
    for (final function in const ['update', 'query', 'download']) {
      if (!RegExp('\\bfunction\\s+$function\\s*\\(').hasMatch(source.script)) {
        throw FormatException('Subscription script must define $function(ctx)');
      }
    }
    if (definitionFor(source).kind != ContentSourceKind.database) {
      throw const FormatException(
        'Database source must declare @type database',
      );
    }
  }

  static void _validateId(int id) {
    if (id <= 0 || id > 0xffffffff) throw ArgumentError.value(id, 'AppID');
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(shutdown());
    super.dispose();
  }
}

class _ScriptCall {
  _ScriptCall(this.sourceId, this.task);
  final String sourceId;
  final TaskContext task;
  final done = Completer<void>();
}

Future<void> _removeDatabaseSource(ScriptDatabaseContext context) =>
    Isolate.run(() => removeScriptDatabaseSource(context));

Future<KeyCacheDatabaseDetails> _inspectKeyCacheDatabase(
  KeyCacheSubscription source,
  ScriptDatabaseContext context,
  int fileBytes,
) => Isolate.run(() {
  final inspection = readScriptDatabaseInspection(context);
  final state = inspection.state;
  return KeyCacheDatabaseDetails(
    source: source,
    path: context.path,
    fileBytes: fileBytes,
    updatedAt: state?.updatedAt,
    revision: state?.revision,
    collections: inspection.collections,
    lastUpdate: state == null
        ? null
        : _parseUpdateStatistics(source, {'statistics': state.statistics}),
  );
});

class _SubscriptionUpdateBoundary {
  const _SubscriptionUpdateBoundary(this.source);
  final KeyCacheSubscription source;
  Object? call(Object? output) {
    if (output is Map && output['error'] is String) return output;
    return _parseUpdateStatistics(source, output);
  }
}

Object? _decodeKeyCacheQuery(Object? output) {
  if (output is Map && output['error'] is String) return output;
  return _parseQueryResult(output);
}

KeyCacheUpdateResult _parseUpdateStatistics(
  KeyCacheSubscription source,
  Object? output,
) {
  if (output is! Map || output['statistics'] is! Map) {
    throw const FormatException('Subscription update must return statistics');
  }
  KeyCacheChanges changes(Object? raw) {
    if (raw is! Map ||
        const [
          'total',
          'added',
          'removed',
          'changed',
          'skipped',
        ].any((key) => raw[key] is! int || (raw[key] as int) < 0)) {
      throw const FormatException('Invalid subscription update statistics');
    }
    return KeyCacheChanges(
      total: raw['total'] as int,
      added: raw['added'] as int,
      removed: raw['removed'] as int,
      changed: raw['changed'] as int,
      skipped: raw['skipped'] as int,
    );
  }

  final statistics = output['statistics'] as Map;
  return KeyCacheUpdateResult(
    sourceId: source.id,
    sourceName: source.name,
    depotKeys: changes(statistics['depotKeys']),
    appTokens: changes(statistics['appTokens']),
  );
}

bool _isUint64(String value) =>
    RegExp(r'^(?:0|[1-9]\d{0,19})$').hasMatch(value) &&
    BigInt.parse(value) <= (BigInt.one << 64) - BigInt.one;

KeyCacheData _parseQueryResult(Object? raw) {
  if (raw is! Map) {
    throw const FormatException('Subscription query must return a key view');
  }
  Map<int, String> values(Object? raw, {required bool token}) {
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('Invalid subscription key view');
    }
    final result = <int, String>{};
    for (final entry in raw.entries) {
      final id = int.tryParse(entry.key);
      final value = entry.value;
      if (id == null ||
          id < (token ? 0 : 1) ||
          id > 0xffffffff ||
          value is! String ||
          (token
              ? !_isUint64(value)
              : !RegExp(r'^[A-Fa-f0-9]{64}$').hasMatch(value)) ||
          result.containsKey(id)) {
        throw const FormatException('Invalid subscription key ID or value');
      }
      result[id] = value;
    }
    return UnmodifiableMapView(result);
  }

  return KeyCacheData(
    depotKeys: values(raw['depotKeys'], token: false),
    appTokens: values(raw['appTokens'], token: true),
  );
}

ContentSourcePayload _parseSubscriptionContent(
  String id,
  int appId,
  Object? output,
  List<String> logs,
) {
  if (output is! Map ||
      output['filename'] != '$appId.lua' ||
      output['content'] is! String ||
      (output['content'] as String).trim().isEmpty) {
    throw const FormatException(
      'Subscription download must return a Lua file for the requested AppID',
    );
  }
  final encoding = output['encoding'] ?? 'text';
  if (encoding != 'text' && encoding != 'base64') {
    throw const FormatException('Invalid subscription content encoding');
  }
  final bytes = encoding == 'base64'
      ? base64Decode(output['content'] as String)
      : utf8.encode(output['content'] as String);
  if (bytes.isEmpty || bytes.length > 128 * 1024 * 1024) {
    throw const FormatException('Subscription Lua file exceeds the size limit');
  }
  final messages = output['logs'];
  if (messages != null &&
      (messages is! List || messages.any((value) => value is! String))) {
    throw const FormatException('Invalid subscription content logs');
  }
  return ContentSourcePayload(
    artifacts: [
      ContentArtifact(
        filename: '$appId.lua',
        bytes: bytes,
        capability: ContentCapability.lua,
        sourceId: 'subscription:$id',
      ),
    ],
    logs: List.unmodifiable([
      ...logs,
      if (messages is List) ...messages.cast<String>(),
    ]),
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
