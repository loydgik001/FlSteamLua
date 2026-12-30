import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/collection_groups.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../key_cache/key_cache_service.dart';
import '../manifests/manifest_script_parser.dart';
import '../manifests/manifest_source_service.dart';
import 'adapters/database_content_source.dart';
import 'adapters/query_content_source.dart';
import 'content_models.dart';
import 'content_source_authorization.dart';

export 'content_models.dart';

class ContentImportSelection {
  const ContentImportSelection({this.luaSourceId, this.manifestSourceId});

  final String? luaSourceId;
  final String? manifestSourceId;
}

class ContentSourceRegistry extends ChangeNotifier {
  ContentSourceRegistry({
    required this.manifests,
    required this.keyCache,
    required this.settings,
    Future<String> Function(String)? assetLoader,
  }) : _loadAsset = assetLoader ?? rootBundle.loadString {
    manifests.addListener(notifyListeners);
    keyCache.addListener(notifyListeners);
    settings.addListener(notifyListeners);
  }

  final ManifestSourceService manifests;
  final KeyCacheService keyCache;
  final SettingsStore settings;
  final Future<String> Function(String) _loadAsset;
  final Map<String, ContentSourceTestResult> _tests = {};
  final Map<String, DateTime> _updated = {};
  Future<void> _imports = Future.value();

  Future<void> initialize() async {
    await manifests.initialize();
    await keyCache.load();
  }

  Future<ContentSourceDefinition> importScriptFile(File file) =>
      _serializeImport(
        () async => _importScriptText(await file.readAsString(encoding: utf8)),
      );

  Future<ContentSourceDefinition> importScriptUrl(String address) =>
      _serializeImport(
        () async => _importScriptText(await manifests.downloadScript(address)),
      );

  Future<ContentSourceDefinition> _importScriptText(String script) async {
    final definition = ManifestScriptParser.parse(script);
    if (definition.kind == ContentSourceKind.query) {
      await manifests.importScriptText(script);
      return source('script:${definition.id}');
    }
    await keyCache.load();
    if (keyCache.subscriptions.any((value) => value.id == definition.id)) {
      throw const FormatException('A source with this ID already exists');
    }
    await keyCache.upsert(
      KeyCacheSubscription(
        id: definition.id,
        name: definition.name,
        script: script,
      ),
    );
    return source('subscription:${definition.id}');
  }

  Future<ContentSourceDefinition> createFromTemplate(
    String templateAsset, {
    String? name,
  }) => _serializeImport(() async {
    var script = await _loadAsset(templateAsset);
    final template = ManifestScriptParser.parse(script);
    if (template.kind == ContentSourceKind.query) {
      final definition = await manifests.createFromTemplate(
        templateAsset,
        name: name,
      );
      return source('script:${definition.id}');
    }
    await keyCache.load();
    var suffix = DateTime.now().microsecondsSinceEpoch;
    var id = '${template.id}_$suffix';
    while (keyCache.subscriptions.any((value) => value.id == id)) {
      id = '${template.id}_${++suffix}';
    }
    script = script.replaceFirst(
      RegExp(r'^[ \t]*//[ \t]*@id[ \t]+[^\r\n]+', multiLine: true),
      '// @id $id',
    );
    if (name != null) {
      if (name.trim().isEmpty || name.contains(RegExp(r'[\r\n]'))) {
        throw const FormatException('Invalid content source name');
      }
      script = script.replaceFirst(
        RegExp(r'^[ \t]*//[ \t]*@name[ \t]+[^\r\n]+', multiLine: true),
        '// @name ${name.trim()}',
      );
    }
    return _importScriptText(script);
  });

  Future<ContentSourceDefinition> _serializeImport(
    Future<ContentSourceDefinition> Function() operation,
  ) {
    final result = _imports.then((_) => operation());
    _imports = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  List<ContentSourceDefinition> get sources => [
    for (final value in keyCache.subscriptions)
      ContentSourceDefinition(
        id: 'subscription:${value.id}',
        name: value.name,
        kind: ContentSourceKind.database,
        capabilities: const {ContentCapability.lua},
        builtIn: value.builtIn,
        enabled: value.enabled,
        description: keyCache.definitionFor(value).description,
        version: keyCache.definitionFor(value).version,
        lastUpdated: value.lastUpdated,
        configurationComplete: keyCache
            .definitionFor(value)
            .parameters
            .where((parameter) => parameter.required && !parameter.isAppId)
            .every(
              (parameter) =>
                  (value.values[parameter.key] ?? parameter.defaultValue)
                      .trim()
                      .isNotEmpty,
            ),
        lastTestSucceeded: _tests['subscription:${value.id}']?.success,
        lastTestMessage: _tests['subscription:${value.id}']?.message,
      ),
    for (final value in manifests.sources)
      ContentSourceDefinition(
        id: 'script:${value.id}',
        name: value.name,
        kind: ContentSourceKind.query,
        capabilities: value.capabilities,
        description: value.description,
        version: value.version,
        builtIn: value.builtIn,
        enabled: _sourceEnabled('script:${value.id}'),
        configurationComplete:
            (manifests.authorizationFor(value.id)?.authorized ?? true) &&
            value.parameters
                .where((parameter) => parameter.required && !parameter.isAppId)
                .every(
                  (parameter) =>
                      (manifests.configFor(value.id).values[parameter.key] ??
                              parameter.defaultValue)
                          .trim()
                          .isNotEmpty,
                ),
        lastUpdated: _updated['script:${value.id}'],
        lastTestSucceeded:
            _tests['script:${value.id}']?.success ??
            manifests.configFor(value.id).lastTestSucceeded,
        lastTestMessage:
            _tests['script:${value.id}']?.message ??
            manifests.configFor(value.id).lastTestMessage,
      ),
  ];

  bool _sourceEnabled(String id) {
    final disabled = settings.get<List<dynamic>>('disabledContentSources', []);
    return !disabled.contains(id);
  }

  ContentSourceAuthorization? authorizationFor(String id) =>
      id.startsWith('script:')
      ? manifests.authorizationFor(_nativeId(id))
      : null;

  ContentSourceDefinition source(String id) => sources.firstWhere(
    (value) => value.id == id,
    orElse: () =>
        throw ArgumentError.value(id, 'sourceId', 'Unknown content source'),
  );

  List<ContentSourceDefinition> get keyCacheSources => sources
      .where((source) => source.kind == ContentSourceKind.database)
      .toList(growable: false);

  Future<void> loadKeyCacheSources() => keyCache.load();

  Future<bool> hasKeyCache(String sourceId) =>
      keyCache.hasDatabase(_keyCacheId(sourceId));

  Future<KeyCacheData> readKeyCache(
    String sourceId, {
    Iterable<int>? depotIds,
    Iterable<int>? appIds,
  }) {
    final id = _keyCacheId(sourceId);
    if (depotIds == null && appIds == null) return keyCache.readCache(id);
    return keyCache.queryKeys(
      id,
      depotIds: depotIds ?? const [],
      appIds: appIds ?? const [],
    );
  }

  String _keyCacheId(String sourceId) {
    final value = source(sourceId);
    if (value.kind != ContentSourceKind.database) {
      throw ArgumentError.value(
        sourceId,
        'sourceId',
        'The content source does not provide depot keys',
      );
    }
    return _nativeId(sourceId);
  }

  String _nativeId(String id) => id.substring(id.indexOf(':') + 1);

  ContentImportSelection? importSelection() {
    final value = settings.get<Object?>('contentImportSelection', null);
    if (value is! Map) return null;
    final lua = value['luaSourceId'];
    final manifest = value['manifestSourceId'];
    return ContentImportSelection(
      luaSourceId: lua is String && lua.isNotEmpty ? lua : null,
      manifestSourceId: manifest is String && manifest.isNotEmpty
          ? manifest
          : null,
    );
  }

  Future<void> rememberImportSelection(ContentImportSelection selection) =>
      settings.set('contentImportSelection', {
        'luaSourceId': selection.luaSourceId,
        'manifestSourceId': selection.manifestSourceId,
      });

  Future<void> setEnabled(String id, bool enabled) async {
    final value = source(id);
    final nativeId = _nativeId(id);
    if (value.kind == ContentSourceKind.database) {
      final subscription = keyCache.subscriptions.firstWhere(
        (item) => item.id == nativeId,
      );
      await keyCache.upsert(subscription.copyWith(enabled: enabled));
    } else {
      final disabled = settings
          .get<List<dynamic>>('disabledContentSources', [])
          .whereType<String>()
          .toSet();
      enabled ? disabled.remove(id) : disabled.add(id);
      await settings.set('disabledContentSources', disabled.toList());
    }
  }

  Future<ContentSourceTestResult> testSource(
    String id, {
    TaskContext? task,
  }) async {
    final value = source(id);
    final nativeId = _nativeId(id);
    late ContentSourceTestResult result;
    if (value.kind == ContentSourceKind.query) {
      final tested = await manifests.testSource(nativeId, task: task);
      result = ContentSourceTestResult(
        success: tested.success,
        message: tested.message,
      );
    } else {
      try {
        await keyCache.update(nativeId, task: task);
        result = const ContentSourceTestResult(
          success: true,
          message: 'Database updated',
        );
      } on TaskCancelled {
        rethrow;
      } catch (error) {
        result = ContentSourceTestResult(success: false, message: '$error');
      }
    }
    _tests[id] = result;
    notifyListeners();
    return result;
  }

  Future<void> update(String id, {TaskContext? task}) async {
    final value = source(id);
    if (!value.enabled) throw StateError('This content source is disabled');
    final nativeId = _nativeId(id);
    if (value.kind == ContentSourceKind.database) {
      await keyCache.update(nativeId, task: task);
    } else {
      await manifests.initialize();
      _updated[id] = DateTime.now();
      notifyListeners();
    }
  }

  Future<void> remove(String id) async {
    final value = source(id);
    final nativeId = _nativeId(id);
    if (value.kind == ContentSourceKind.database) {
      await keyCache.remove(nativeId);
    } else {
      await manifests.removeScript(nativeId);
    }
    _tests.remove(id);
    _updated.remove(id);
    notifyListeners();
    final scope = GroupScope.contentSources;
    final groups = settings.groups(scope);
    if (groups.names.any((name) => groups.contains(name, id))) {
      await settings.updateGroups(scope, (groups) => groups.removeItem(id));
    }
  }

  Future<ContentSourcePayload> fetch(
    String sourceId,
    int appId, {
    required Set<ContentCapability> requestedCapabilities,
    ({int depotId, String manifestId})? manifestRequest,
    List<ManifestPin> manifestPins = const [],
    Set<int> dlcIds = const {},
    bool pinManifests = false,
    bool refreshMetadata = true,
    TaskContext? task,
  }) async {
    final value = source(sourceId);
    if (!value.enabled) throw StateError('This content source is disabled');
    if (!value.capabilities.containsAll(requestedCapabilities)) {
      throw StateError(
        'The source does not provide the requested capabilities',
      );
    }
    final nativeId = _nativeId(sourceId);
    if (value.kind == ContentSourceKind.query) {
      return QueryContentSourceAdapter(manifests).fetch(
        nativeId,
        appId,
        requestedCapabilities: requestedCapabilities,
        manifestRequest: manifestRequest,
        manifestPins: manifestPins,
        task: task,
      );
    }
    return DatabaseContentSourceAdapter(keyCache).fetch(
      nativeId,
      appId,
      dlcIds: dlcIds,
      pinManifests: pinManifests,
      refreshMetadata: refreshMetadata,
      task: task,
    );
  }

  @override
  void dispose() {
    manifests.removeListener(notifyListeners);
    keyCache.removeListener(notifyListeners);
    settings.removeListener(notifyListeners);
    super.dispose();
  }
}
