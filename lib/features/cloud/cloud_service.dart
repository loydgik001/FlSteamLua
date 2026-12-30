// Reimplemented from Fluent-Steam-Lua cloud management (zlib).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_paths.dart';
import '../../core/async_setting.dart';
import '../../core/atomic_file.dart';
import '../../core/directory_rename.dart';
import '../../core/download_manager.dart';
import '../../core/path_links.dart';
import '../../core/release_repository.dart';
import '../../core/release_repository_client.dart';
import '../../core/resource_coordinator.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../../platform/windows/dpapi.dart';
import '../../platform/desktop/update_service.dart' show compareVersions;

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/process_observer.dart';
import 'remote/folder_store.dart';
import 'remote/cloud_http_requests.dart';
import 'remote/native_provider_store.dart';
import 'cloud_native_sync.dart';
import 'cloud_worker.dart';
import 'cloud_credentials.dart';
import '../kernel/kernel_config.dart';
import '../network/network_preferences.dart';
import 'cloud_models.dart';
import 'cloud_remote_data.dart';
import 'cloud_oauth.dart';
import 'remote/cloud_remote.dart';
import '../kernel/kernel_models.dart';

export 'cloud_credentials.dart' show CredentialCodec;
export 'cloud_models.dart';

part 'cloud_profile_operations.dart';
part 'cloud_backup_operations.dart';
part 'cloud_plugin_updates.dart';
part 'cloud_plugin_recovery.dart';
part 'cloud_steam760.dart';
part 'cloud_settings.dart';
part 'cloud_cache_reset.dart';
part 'cloud_resources.dart';

class CloudService extends ChangeNotifier {
  CloudService({
    required this.paths,
    required this.settings,
    http.Client? client,
    String? configDirectory,
    CredentialCodec? credentialCodec,
    Future<bool> Function(Uri)? openBrowser,
    RemoteStore? remoteStore,
    CloudNativeRunner? nativeRunner,
    CloudWorker? worker,
    CloudCapabilityProbe? capabilityProbe,
    Cloud760OperationRunner? steam760Runner,
    Future<List<RunningProcess>> Function()? processReader,
    String Function()? kernelRoot,
    ResourceCoordinator? coordinator,
  }) : client = client ?? NetworkHttpClient(settings: settings),
       _ownsClient = client == null,
       configDirectory =
           configDirectory ??
           p.join(
             Platform.environment['APPDATA'] ?? paths.root,
             'CloudRedirect',
           ),
       _remoteOverride = remoteStore,
       coordinator = coordinator ?? ResourceCoordinator.shared,
       _processReader = processReader ?? readRunningProcesses,
       _kernelRoot = kernelRoot ?? (() => settings.steamPath) {
    _worker =
        worker ?? CloudWorker(configurationDirectory: this.configDirectory);
    _capabilityProbe = capabilityProbe ?? _worker.probe;
    _steam760Runner = steam760Runner ?? _worker.steam760;
    _nativeRunner = nativeRunner ?? _worker.sync;
    credentials = CloudCredentialStore(
      this.configDirectory,
      credentialCodec ??
          CredentialCodec(
            protect: WindowsDpapi.protectBytes,
            unprotect: WindowsDpapi.unprotectBytes,
          ),
    );
    oauth = CloudOAuth(
      client: this.client,
      requests: _httpRequests,
      credentials: credentials,
      openBrowser:
          openBrowser ??
          (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
    );
    this.coordinator.addListener(_resourcesChanged);
  }

  final AppPaths paths;
  final SettingsStore settings;
  final ResourceCoordinator coordinator;
  final http.Client client;
  final bool _ownsClient;
  final CloudHttpRequests _httpRequests = CloudHttpRequests();
  // Foreground shutdown must still let interrupted writes restore their backup.
  final CloudHttpRequests _rollbackHttpRequests = CloudHttpRequests();
  late final DownloadManager _downloads = DownloadManager(client);
  final String configDirectory;
  final RemoteStore? _remoteOverride;
  late final CloudWorker _worker;
  late final CloudCapabilityProbe _capabilityProbe;
  late final Cloud760OperationRunner _steam760Runner;
  late final CloudCredentialStore credentials;
  late final CloudOAuth oauth;
  static const _pluginMetadataFile = 'data/cloud-redirect-plugin.json';
  CloudPluginRelease? _latestPluginRelease;
  final ValueNotifier<int> _pluginRevision = ValueNotifier(0);
  ValueListenable<int> get pluginRevision => _pluginRevision;
  final ValueNotifier<CloudPluginRelease?> _pluginReleaseChecked =
      ValueNotifier(null);
  ValueListenable<CloudPluginRelease?> get pluginReleaseChecked =>
      _pluginReleaseChecked;
  final Map<String, Future<CloudPluginRelease>> _pluginReleaseRequests = {};
  final Map<String, Future<CloudPluginRelease>> _pluginReleaseResults = {};
  static const providers = [
    'folder',
    'gdrive',
    'onedrive',
    'r2',
    's3',
    'webdav',
  ];
  // Native-only suppliers implement the common provider interface in the DLL.
  // Registration selects a backend; storage layout comes from the plugin.
  static const _nativeProviders = {'steam760'};
  bool usesNativeProvider(String kind) => _nativeProviders.contains(kind);
  bool providerAvailable(String kind) =>
      providers.contains(kind) || usesNativeProvider(kind) && supportsSteam760;
  bool get redirectAvailable =>
      pluginStatus?.installed == true && providerAvailable(provider);
  bool hasProviderCredentials(String kind) =>
      kind != 'folder' && !usesNativeProvider(kind);
  final Map<String, CloudProviderCapabilities> _providerCapabilities = {};
  bool repositoryStorage(String id) {
    final kind = storage(id).provider;
    return !usesNativeProvider(kind) ||
        _providerCapabilities[kind]?.layout == 'repository';
  }

  bool requiresSteamSession(String id) =>
      _providerCapabilities[storage(id).provider]?.requiresSteamSession ??
      false;
  List<CloudSave> _saves = [];
  List<CloudSave> get saves => List.unmodifiable(_saves);
  CloudStatus status = const CloudStatus(
    enabled: false,
    syncPath: '',
    provider: 'folder',
    configured: false,
  );
  CloudPluginStatus? pluginStatus;
  CloudPluginInstallation? pluginInstallation;
  CloudPluginSettings? pluginPreferences;
  late final syncAchievements = _booleanPreference(
    'sync_achievements',
    status.syncAchievements,
  );
  late final syncPlaytime = _booleanPreference(
    'sync_playtime',
    status.syncPlaytime,
  );
  late final parentalIgnorePlaytime = _booleanPreference(
    'parental_ignore_playtime',
    pluginPreferences?.parentalIgnorePlaytime ?? false,
  );
  late final parentalBypassPlaytime = _booleanPreference(
    'parental_bypass_playtime',
    pluginPreferences?.parentalBypassPlaytime ?? false,
  );
  late final achievementSyncMode = _preference<CloudAchievementSyncMode>(
    'achievement_sync_mode',
    status.achievementSyncMode,
    (value) => setAchievementSyncMode(value),
    () => status.achievementSyncMode,
  );
  late final redirectEnabled = AsyncSetting<bool>.prepared(
    status.enabled,
    coordinator: coordinator,
    prepare: (enabled) {
      final operation = _pluginOperation();
      return (
        resources: operation.resources,
        commit: () => runMutation(() async {
          await _checkPluginOperation(
            operation.root,
            operation.target,
            operation.appRoot,
          );
          if (enabled) {
            await _enableRedirect();
          } else {
            await _disableRedirect();
          }
          return status.enabled;
        }),
      );
    },
  )..addListener(_settingChanged);
  String get provider => status.provider;
  String get kernelRoot => _kernelRoot();
  String? lastError;
  bool loading = false;
  late final CloudNativeRunner _nativeRunner;
  final Future<List<RunningProcess>> Function() _processReader;
  final String Function() _kernelRoot;
  List<CloudStorageProfile> _profiles = [];
  int _profileRevision = 0;
  int _profileWrites = 0;
  String _activeStorageId = 'current';
  String? _browsingStorageId;
  CloudPluginCapabilities _capabilities = const CloudPluginCapabilities();
  String? _capabilityIdentity;
  String? _watchedPluginPath;
  int _capabilityGeneration = 0;
  bool _cloudClosed = false;
  bool _disposed = false;
  Future<void>? _shutdown;
  final Set<Future<void>> _acceptedWork = {};
  bool _storagePaused = false;
  bool _resumeStorageWatcher = false;
  StreamSubscription<FileSystemEvent>? _pluginWatcher;
  Timer? _probeDebounce;
  int _mutationCount = 0;
  int _refreshGeneration = 0;
  String? _inventoryIdentity;
  String? _requestedInventoryIdentity;
  String? _statusSignature;
  String? _operationSignature;
  Future<void> _statusTail = Future.value();
  final Set<int?> _inventoryScopes = {};
  final Map<(String, int?), Future<void>> _inventoryRequests = {};
  final Set<(String, int?)> _inventoryDirty = {};
  Future<void> _inventoryTail = Future.value();
  DateTime? checkedAt;
  final Map<String, CloudSyncResult> syncResults = {};
  final Map<String, String> locationErrors = {};
  final Map<String, List<CloudFileInfo>> fileDetails = {};
  AppLocalizations get _l10n => localizationsFor(settings.language);
  bool get busy => _mutationCount != 0;
  void _notify() => notifyListeners();

  Future<T> runMutation<T>(Future<T> Function() action) =>
      _trackWork(_runMutation(action));

  Future<T> _trackWork<T>(Future<T> work) {
    final settled = work.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _acceptedWork.add(settled);
    unawaited(settled.whenComplete(() => _acceptedWork.remove(settled)));
    return work;
  }

  Future<T> _runMutation<T>(Future<T> Function() action) async {
    _mutationCount++;
    notifyListeners();
    try {
      return await action();
    } finally {
      _mutationCount--;
      notifyListeners();
    }
  }

  File get _configFile => File(p.join(configDirectory, 'config.json'));
  String get syncPath => status.syncPath.isNotEmpty
      ? status.syncPath
      : settings.steamPath.isNotEmpty
      ? p.join(settings.steamPath, 'Cloud_Archiving')
      : paths.file('saves');

  Future<Map<String, dynamic>> _readConfig() async {
    if (!await _configFile.exists()) return {};
    final value = jsonDecode(await _configFile.readAsString());
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid CloudRedirect config');
    }
    return value;
  }

  Future<void> _writeConfig(Map<String, dynamic> values) => coordinator.run(
    [ResourceAccess.write(ResourceScope.file(_configFile.path))],
    () async {
      final config = await _readConfig();
      config.addAll(values);
      config['steam_path'] = settings.steamPath;
      config.remove('steam760_helper_path');
      config['flsteamlua_changed_at'] = DateTime.now()
          .toUtc()
          .toIso8601String();
      final running = await _processReader();
      config['flsteamlua_changed_pid'] = running
          .where(
            (v) => p.basename(v.executablePath).toLowerCase() == 'steam.exe',
          )
          .firstOrNull
          ?.pid;
      await writeBytesAtomic(
        _configFile,
        utf8.encode(const JsonEncoder.withIndent('  ').convert(config)),
      );
    },
  );

  Future<void> refreshStatus() {
    final result = _statusTail.then((_) => _refreshStatus());
    _statusTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<void> _refreshStatus() async {
    var config = await _readConfig();
    final savedAchievementMode = _achievementSyncMode(config);
    final selected = config['provider'] as String? ?? 'folder';
    await refreshPluginCapabilities();
    final available = providerAvailable(selected);
    final token =
        (config['token_paths'] as Map?)?[selected] as String? ??
        config['token_path'] as String?;
    final credential = CloudCredentialStore(
      configDirectory,
      credentials.codec,
      overrides: {selected: ?token},
    );
    final configured =
        available &&
        (selected == 'folder' ||
            usesNativeProvider(selected) ||
            _remoteOverride != null ||
            await credential.read(selected) != null);
    var plugin = await inspectPlugin();
    if (plugin.enabled && (!plugin.installed || !available)) {
      await coordinator.run(_redirectConfigResources, () async {
        await refreshPluginCapabilities();
        final currentPlugin = await inspectPlugin();
        final currentConfig = await _readConfig();
        final currentProvider =
            currentConfig['provider'] as String? ?? 'folder';
        if (currentPlugin.enabled &&
            (!currentPlugin.installed || !providerAvailable(currentProvider))) {
          await _setKernelEnabled(false);
        }
      });
      config = await _readConfig();
      plugin = await inspectPlugin();
    }
    pluginStatus = plugin;
    pluginInstallation = await installedPluginMetadata();
    pluginPreferences = CloudPluginSettings.fromJson(config);
    final processes = await _processReader();
    final steam = processes
        .where((v) => p.basename(v.executablePath).toLowerCase() == 'steam.exe')
        .firstOrNull;
    final oldPid = config['flsteamlua_changed_pid'];
    final pending =
        config['flsteamlua_changed_at'] != null &&
        (steam == null || oldPid == steam.pid);
    final root = _kernelRoot().isNotEmpty ? _kernelRoot() : settings.steamPath;
    final external = !p.equals(root, settings.steamPath);
    bool entryActive(InjectionEntry entry) =>
        root.isNotEmpty &&
        entry.files.any(
          (name) => File(p.joinAll([root, ...name.split('/')])).existsSync(),
        );
    final activeMain = [
      for (final entry in InjectionEntry.values)
        if (!entry.isBackup && entryActive(entry)) entry,
    ];
    final conflict = activeMain.length > 1;
    final backupActive = entryActive(InjectionEntry.xinput1_4);
    status = CloudStatus(
      enabled: plugin.enabled,
      pluginInstalled: plugin.installed,
      configured: configured,
      provider: selected,
      syncPath: config['sync_path'] as String? ?? '',
      syncAchievements: config['sync_achievements'] == true,
      achievementSyncMode: savedAchievementMode,
      syncPlaytime: config['sync_playtime'] == true,
      pendingRestart: pending,
      coreReady:
          root.isNotEmpty &&
          File(p.join(root, 'OpenSteamTool.dll')).existsSync() &&
          (external || !conflict && (activeMain.isNotEmpty || backupActive)),
    );
    await loadProfiles();
    syncAchievements.acceptConfirmed(status.syncAchievements);
    syncPlaytime.acceptConfirmed(status.syncPlaytime);
    parentalIgnorePlaytime.acceptConfirmed(
      pluginPreferences!.parentalIgnorePlaytime,
    );
    parentalBypassPlaytime.acceptConfirmed(
      pluginPreferences!.parentalBypassPlaytime,
    );
    achievementSyncMode.acceptConfirmed(status.achievementSyncMode);
    redirectEnabled.acceptConfirmed(status.enabled);
    final signature = jsonEncode([
      status.enabled,
      status.syncPath,
      status.provider,
      status.configured,
      status.pluginInstalled,
      status.syncAchievements,
      status.syncPlaytime,
      status.achievementSyncMode.name,
      status.pendingRestart,
      status.coreReady,
      plugin.path,
      plugin.size,
      plugin.modifiedAt?.microsecondsSinceEpoch,
      plugin.version,
      plugin.managedVersion,
      pluginInstallation?.tag,
      pluginPreferences!.parentalIgnorePlaytime,
      pluginPreferences!.parentalBypassPlaytime,
      activeStorageId,
      browsingStorageId,
      storageProfiles.map((profile) => profile.toJson()).toList(),
    ]);
    if (_statusSignature != signature) {
      _statusSignature = signature;
      notifyListeners();
    }
  }

  Future<void> _refreshAfterMutation({int? appId}) async {
    try {
      await _requestRefresh(appId: appId, force: true, afterChange: true);
    } catch (_) {
      /* refresh records the listing error without undoing a committed operation */
    }
  }

  Future<void> browseStorage(String id, {int? appId}) async {
    _browsingStorageId = id;
    await refresh(appId: appId);
  }

  Future<void> refresh({
    int? appId,
    TaskContext? context,
    bool includeRemote = true,
  }) => _requestRefresh(
    appId: appId,
    context: context,
    includeRemote: includeRemote,
    force: true,
  );

  /// Page entry reuses this session's inventory, including a failed attempt.
  /// The toolbar refresh remains the explicit way to retry or check changes.
  Future<void> refreshIfNeeded({int? appId, TaskContext? context}) =>
      _requestRefresh(appId: appId, context: context, force: false);

  Future<String> _inventoryCacheIdentity({TaskContext? context}) async {
    final selected = browsingStorage;
    final values = Map<String, dynamic>.from(await storageValues(selected.id));
    // Token renewal does not change the repository being browsed. Keep the
    // persistent account identity and all endpoint/root configuration instead.
    if (selected.provider == 'gdrive' || selected.provider == 'onedrive') {
      values.remove('access_token');
      values.remove('expires_at');
      if (values['remote_account_id'] != null) values.remove('refresh_token');
    }
    return sha256
        .convert(
          utf8.encode(
            jsonEncode([
              selected.id,
              selected.provider,
              values,
              if (usesNativeProvider(selected.provider) &&
                  providerAvailable(selected.provider))
                (await targetFor(selected.id, context: context)).fingerprint,
              activeStorageId,
              settings.steamPath,
              kernelRoot,
              syncPath,
            ]),
          ),
        )
        .toString();
  }

  Future<void> _requestRefresh({
    int? appId,
    TaskContext? context,
    bool includeRemote = true,
    required bool force,
    bool afterChange = false,
  }) async {
    if (!includeRemote) {
      await refreshStatus();
      return;
    }
    context?.checkCancelled();
    late final String identity;
    try {
      await refreshStatus();
      final selected = browsingStorage;
      if (!providerAvailable(selected.provider)) {
        if (usesNativeProvider(selected.provider)) {
          throw StateError(_l10n.cloud760Unsupported);
        }
        throw FormatException(_l10n.cloudUnknownStorage);
      }
      identity = await _inventoryCacheIdentity(context: context);
      _requestedInventoryIdentity = identity;
    } on TaskCancelled {
      rethrow;
    } catch (error) {
      lastError = error.toString();
      notifyListeners();
      rethrow;
    }
    context?.checkCancelled();
    final key = (identity, appId);
    final pendingKey = _inventoryRequests.containsKey(key)
        ? key
        : (identity, null);
    final pending = _inventoryRequests[pendingKey];
    if (pending != null) {
      if (afterChange) _inventoryDirty.add(pendingKey);
      await pending;
      context?.checkCancelled();
      return;
    }
    if (!force &&
        _inventoryIdentity == identity &&
        (_inventoryScopes.contains(null) || _inventoryScopes.contains(appId))) {
      return;
    }
    Future<void> execute() async {
      if (_requestedInventoryIdentity != identity) return;
      do {
        _inventoryDirty.remove(key);
        await _refreshInventory(
          appId: appId,
          context: context,
          generation: ++_refreshGeneration,
          identity: identity,
          showLoading: !afterChange,
        );
        if (_requestedInventoryIdentity != identity) return;
      } while (_inventoryDirty.remove(key));
    }

    final result = _inventoryTail.then(
      (_) => coordinator.run([ResourceAccess.read(_inventoryScope)], execute),
    );
    _inventoryTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _inventoryRequests[key] = result;
    try {
      await result;
    } finally {
      if (identical(_inventoryRequests[key], result)) {
        _inventoryRequests.remove(key);
      }
    }
  }

  Future<void> _refreshInventory({
    required int? appId,
    required TaskContext? context,
    required int generation,
    required String identity,
    required bool showLoading,
  }) async {
    loading = showLoading;
    lastError = null;
    var remember = true;
    if (showLoading) notifyListeners();
    try {
      final selected = browsingStorage;
      final storageId = selected.id;
      if (appId == null || _inventoryIdentity != identity) {
        fileDetails.clear();
        locationErrors.clear();
      } else {
        final ids = _saves
            .where((save) => save.appId == appId)
            .map((save) => save.id)
            .toSet();
        fileDetails.removeWhere((id, _) => ids.contains(id));
        locationErrors.removeWhere((id, _) => ids.contains(id));
      }
      final folderRoot = selected.provider == 'folder' ? selected.folder : null;
      final cacheStorageId = activeStorageId;
      final cacheRoot = _kernelRoot().isEmpty
          ? null
          : p.join(_kernelRoot(), 'cloud_redirect', 'storage');
      final includeCache =
          cacheRoot != null &&
          (folderRoot == null ||
              storageId != cacheStorageId ||
              !p.equals(cacheRoot, folderRoot));
      final local = await Isolate.run(
        () => [
          if (folderRoot != null)
            ..._scanLocalSaves(
              folderRoot,
              CloudSaveLocation.folder,
              appId: appId,
              storageId: storageId,
            ),
          if (includeCache)
            ..._scanLocalSaves(
              cacheRoot,
              CloudSaveLocation.cache,
              appId: appId,
              storageId: cacheStorageId,
            ),
        ],
      );
      if (generation != _refreshGeneration ||
          _requestedInventoryIdentity != identity) {
        return;
      }
      final keep = _saves
          .where(
            (v) => v.location == CloudSaveLocation.cache
                ? includeCache &&
                      v.storageId == cacheStorageId &&
                      appId != null &&
                      v.appId != appId &&
                      p.equals(p.dirname(p.dirname(v.path)), cacheRoot)
                : v.storageId == storageId &&
                      (selected.provider != 'folder' || !v.isRemote) &&
                      (v.isRemote || appId != null && v.appId != appId),
          )
          .toList();
      var updated = [...keep, ...local];
      if (selected.provider != 'folder' &&
          providerAvailable(selected.provider)) {
        final remote = await remoteFor(storageId, context: context);
        final found = <CloudSave>[];
        final accounts = await remote.list('');
        final accountPaths = accounts.map((account) => account.path).toSet();
        keep.removeWhere(
          (save) => save.isRemote && !accountPaths.contains(save.accountId),
        );
        for (final account in accounts) {
          context?.checkCancelled();
          if (!account.isDirectory ||
              int.tryParse(p.posix.basename(account.path)) == null) {
            continue;
          }
          final apps = await remote.list(account.path);
          for (final app in apps) {
            final id = int.tryParse(p.posix.basename(app.path));
            if (!app.isDirectory ||
                id == null ||
                id <= 0 ||
                appId != null && id != appId) {
              continue;
            }
            found.add(
              CloudSave(
                appId: id,
                accountId: p.posix.basename(account.path),
                path: app.path,
                location: CloudSaveLocation.remote,
                format:
                    remote is NativeProviderRemoteStore &&
                        remote.capabilities.layout == 'files'
                    ? CloudSaveFormat.files
                    : CloudSaveFormat.repository,
                storageId: storageId,
                detailsLoaded: false,
                modifiedAt:
                    remote is NativeProviderRemoteStore &&
                        remote.capabilities.layout == 'files'
                    ? app.modifiedAt
                    : await _remoteSaveModifiedAt(remote, app.path, context),
                checkedAt: DateTime.now(),
              ),
            );
          }
          if (generation != _refreshGeneration ||
              _requestedInventoryIdentity != identity) {
            return;
          }
        }
        if (generation != _refreshGeneration ||
            _requestedInventoryIdentity != identity) {
          return;
        }
        updated = [
          ...keep.where((v) => appId != null && v.appId != appId),
          ...local,
          ...found,
        ];
      }
      context?.checkCancelled();
      final changed = !_sameSaves(_saves, updated);
      _saves = updated;
      checkedAt = DateTime.now();
      if (changed && !showLoading) notifyListeners();
    } on TaskCancelled {
      remember = false;
      if (_inventoryIdentity == identity) _inventoryScopes.clear();
      rethrow;
    } catch (error) {
      if (generation == _refreshGeneration) lastError = error.toString();
      rethrow;
    } finally {
      if (generation == _refreshGeneration) {
        if (remember) {
          if (_inventoryIdentity != identity) _inventoryScopes.clear();
          _inventoryIdentity = identity;
          _inventoryScopes.add(appId);
        }
        loading = false;
        if (showLoading || lastError != null) notifyListeners();
      }
    }
  }

  Future<List<CloudFileInfo>> inspectSave(
    CloudSave save, {
    TaskContext? context,
  }) => _withSave(save, () => _inspectSave(save, context: context));

  Future<List<CloudFileInfo>> _inspectSave(
    CloudSave save, {
    TaskContext? context,
  }) async {
    try {
      final files = save.isRemote
          ? (await _remoteFiles(
                  await remoteFor(save.storageId, context: context),
                  save.path,
                  context,
                ))
                .map(
                  (v) => CloudFileInfo(
                    p.posix.relative(v.path, from: save.path),
                    v.size,
                    modifiedAt: v.modifiedAt,
                  ),
                )
                .toList()
          : await Isolate.run(
              () => Directory(save.path)
                  .listSync(recursive: true, followLinks: false)
                  .whereType<File>()
                  .map(
                    (v) => CloudFileInfo(
                      p.posix.joinAll(
                        p.split(p.relative(v.path, from: save.path)),
                      ),
                      v.lengthSync(),
                      modifiedAt: v.lastModifiedSync(),
                    ),
                  )
                  .toList(),
            );
      fileDetails[save.id] = files;
      locationErrors.remove(save.id);
      final fileModifiedAt = _latestModifiedAt(
        files
            .where((file) => !_isReservedCloudRedirectPath(file.path))
            .map((file) => file.modifiedAt),
      );
      final updated = CloudSave(
        appId: save.appId,
        accountId: save.accountId,
        path: save.path,
        location: save.location,
        format: save.format,
        storageId: save.storageId,
        fileCount: files.length,
        size: files.fold(0, (sum, v) => sum + v.size),
        checkedAt: DateTime.now(),
        modifiedAt: save.location == CloudSaveLocation.cache
            ? fileModifiedAt
            : save.format == CloudSaveFormat.files
            ? fileModifiedAt ?? save.modifiedAt
            : save.modifiedAt,
      );
      _saves = _saves.map((v) => v.id == save.id ? updated : v).toList();
      notifyListeners();
      return files;
    } catch (error) {
      locationErrors[save.id] = '$error';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> setSyncPath(String path, {TaskContext? context}) =>
      runMutation(() => _setSyncPathCoordinated(path, context: context));

  Future<void> _setSyncPathCoordinated(
    String path, {
    TaskContext? context,
  }) async {
    final source = await _resolveSavePath(syncPath);
    final destination = await _resolveSavePath(path);
    await _withProfile(
      [activeStorageId],
      () async {
        if (!p.equals(source, await _resolveSavePath(syncPath))) {
          throw StateError(_l10n.cloudBackupTargetChanged);
        }
        await _setSyncPath(path, context: context, refresh: false);
      },
      active: true,
      extra: [
        ResourceAccess.write(ResourceScope.file(source)),
        ResourceAccess.write(ResourceScope.file(destination)),
      ],
    );
    await _refreshAfterMutation();
  }

  Future<void> _setSyncPath(
    String path, {
    TaskContext? context,
    bool refresh = true,
  }) async {
    if (!p.isAbsolute(path)) throw ArgumentError('Save path must be absolute');
    final source = await _resolveSavePath(syncPath);
    final destination = await _resolveSavePath(path);
    final samePath = p.equals(source, destination);
    if (!samePath &&
        (p.isWithin(source, destination) || p.isWithin(destination, source))) {
      throw ArgumentError('Save folders cannot contain one another');
    }
    Directory? stage;
    Directory? previous;
    var promoted = false;
    try {
      if (!samePath) {
        context?.checkCancelled();
        context?.report('Copying saves; the original folder will be retained');
        final stagePath = await Isolate.run(
          () => _stageSavePath(source, destination),
        );
        stage = Directory(stagePath);
        context?.checkCancelled();
        final target = Directory(destination);
        if (await target.exists()) {
          if (!await target.list().isEmpty) {
            throw FileSystemException(
              'Destination changed during copying; nothing was overwritten',
              destination,
            );
          }
          previous = await target.rename('$stagePath.previous');
        }
        await stage.rename(destination);
        promoted = true;
      } else {
        await Directory(destination).create(recursive: true);
      }
      await _writeConfig({'sync_path': destination, 'auto_update_dll': false});
    } catch (_) {
      if (promoted) await Directory(destination).rename(stage!.path);
      if (previous != null) await previous.rename(destination);
      rethrow;
    } finally {
      if (stage != null && await stage.exists()) {
        await stage.delete(recursive: true);
      }
    }
    if (previous != null) await previous.delete();
    if (refresh) await _refreshAfterMutation();
    context?.report('Save folder changed. Restart Steam to apply it.');
  }

  Future<void> configureProvider(
    String selected,
    Map<String, dynamic> values,
  ) => _withProfile(
    ['current'],
    () => _configureProvider(selected, values),
    active: true,
  );

  Future<void> _configureProvider(
    String selected,
    Map<String, dynamic> values,
  ) async {
    if (usesNativeProvider(selected)) await _require760();
    if (!providerAvailable(selected)) {
      throw ArgumentError.value(selected, 'provider');
    }
    var storedValues = values;
    if (hasProviderCredentials(selected) &&
        selected != 'gdrive' &&
        selected != 'onedrive') {
      // Config constructors validate the external form before it is written for the DLL.
      if (selected == 'webdav') {
        final config = WebDavConfig.fromJson(values);
        WebDavRemoteStore(client, config);
        if (['basic', 'auto', 'digest'].contains(config.auth) &&
            config.username.isEmpty) {
          throw const FormatException('A WebDAV username is required');
        }
        if (config.auth == 'bearer' && config.bearerToken.isEmpty) {
          throw const FormatException('A WebDAV bearer token is required');
        }
        storedValues = config.toJson();
      } else {
        final normalized = selected == 'r2' ? _r2Config(values) : values;
        S3RemoteStore(client, S3Config.fromJson(normalized));
      }
      await credentials.write(selected, storedValues);
    }
    final config = await _readConfig();
    final tokenPaths = Map<String, dynamic>.from(
      config['token_paths'] as Map? ?? {},
    );
    if (hasProviderCredentials(selected)) {
      for (final provider in const [
        'gdrive',
        'onedrive',
        'r2',
        's3',
        'webdav',
      ]) {
        if (provider == selected || tokenPaths.containsKey(provider)) {
          tokenPaths[provider] = credentials.path(provider);
        }
      }
    }
    await _writeConfig({
      'provider': selected,
      'sync_path': syncPath,
      'auto_update_dll': false,
      'token_paths': tokenPaths,
      'flsteamlua_storage_id': 'current',
      if (hasProviderCredentials(selected))
        'token_path': credentials.path(selected),
    });
    await refresh(includeRemote: false);
  }

  Future<Map<String, dynamic>?> providerConfiguration(String selected) =>
      hasProviderCredentials(selected)
      ? credentials.read(selected)
      : Future.value(null);

  Future<void> authorize(String selected, {TaskContext? context}) async {
    if (usesNativeProvider(selected)) {
      throw StateError(_l10n.cloud760OAuthUnavailable);
    }
    final values = await oauth.authorizeDraft(selected, context: context);
    await _withProfile(['current'], () async {
      await credentials.write(selected, values);
      await _configureProvider(selected, {});
    }, active: true);
  }

  Future<void> signOut(String selected) async {
    await _withPlugin(
      () async {
        await credentials.signOut(selected);
        if (selected == provider) await _disableRedirect();
      },
      extra: [
        ResourceAccess.write(_profileScope('current')),
        ResourceAccess.write(_activeStorageScope),
      ],
    );
    await _refreshAfterMutation();
  }

  Future<void> testConnection() async => (await _remote()).testConnection();

  Future<CloudPluginStatus> inspectPlugin() async {
    if (_kernelRoot().isEmpty) {
      return const CloudPluginStatus(
        installed: false,
        enabled: false,
        path: '',
      );
    }
    final config = await _readKernelConfig();
    final target = _pluginTarget(config.$2);
    final file = File(target);
    if (!await file.exists()) {
      return CloudPluginStatus(
        installed: false,
        enabled: _tomlValue(config.$2, 'cloud', 'enabled') == 'true',
        path: target,
      );
    }
    final stat = await file.stat();
    final metadata = await installedPluginMetadata();
    return CloudPluginStatus(
      installed: true,
      enabled: _tomlValue(config.$2, 'cloud', 'enabled') == 'true',
      path: target,
      size: stat.size,
      modifiedAt: stat.modified,
      version: await _pluginVersion(file),
      managedVersion: metadata?.tag,
    );
  }

  DateTime? _versionStamp;
  String? _versionValue;
  String? _versionPath;
  Future<String?> _pluginVersion(File file) async {
    final stamp = await file.lastModified();
    if (_versionStamp == stamp && _versionPath == file.path) {
      return _versionValue;
    }
    _versionStamp = stamp;
    _versionPath = file.path;
    if (!Platform.isWindows) return null;
    final result = await Process.run(
      'powershell.exe',
      [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        r"(Get-Item -LiteralPath $env:FLSTEAM_CLOUD_DLL).VersionInfo.ProductVersion",
      ],
      environment: {'FLSTEAM_CLOUD_DLL': file.path},
    );
    if (result.exitCode != 0) return null;
    final version = '${result.stdout}'.trim();
    return _versionValue = version.isEmpty ? null : version;
  }

  Future<void> removePlugin({TaskContext? context}) async {
    await _withPlugin(() => _removePlugin(context: context));
    await refresh(includeRemote: false);
  }

  Future<void> _removePlugin({TaskContext? context}) async {
    final plugin = await inspectPlugin();
    if (!plugin.installed) {
      return;
    }
    final file = File(plugin.path);
    await _savePluginRecovery(file, reason: 'remove');
    final original = await _pluginRecoveryRollbackFiles(file);
    try {
      await _setKernelEnabled(false);
      context?.checkCancelled();
      await file.delete();
      await _restorePluginFile(File(paths.file(_pluginMetadataFile)), null);
    } catch (_) {
      await _rollbackPluginRecovery(original);
      rethrow;
    }
    _pluginRevision.value++;
  }

  Map<String, dynamic> _r2Config(Map<String, dynamic> value) => {
    ...value,
    'endpoint': (value['endpoint'] as String? ?? '').isNotEmpty
        ? value['endpoint']
        : 'https://${value['account_id']}.r2.cloudflarestorage.com',
    'region': 'auto',
  };

  Future<RemoteStore> _remote() async {
    await loadProfiles();
    return remoteFor(activeStorageId);
  }

  Future<void> enableRedirect({TaskContext? context}) =>
      _withPlugin(() => _enableRedirect(context: context));

  Future<void> _enableRedirect({TaskContext? context}) async {
    if (!providerAvailable(provider)) {
      throw StateError(_l10n.cloudSwitchProviderHint);
    }
    if (usesNativeProvider(provider)) await _require760();
    final plugin = await inspectPlugin();
    if (!plugin.installed) {
      throw StateError('Install the CloudRedirect plugin first');
    }
    await _setKernelEnabled(true);
    await refresh(includeRemote: false);
  }

  Future<void> disableRedirect() => _withPlugin(_disableRedirect);

  Future<void> _disableRedirect() async {
    await _setKernelEnabled(false);
    await refresh(includeRemote: false);
  }

  Future<(File, String)> _readKernelConfig() async {
    final root = _kernelRoot();
    if (root.isEmpty) {
      throw StateError('Steam directory is not configured');
    }
    final file = KernelConfig(root).file;
    return (
      file,
      await file.exists() ? await file.readAsString(encoding: utf8) : '',
    );
  }

  String _pluginTarget(String toml) {
    final root = _kernelRoot();
    final library = _tomlValue(toml, 'cloud', 'library');
    return library == null
        ? p.join(root, 'cloud_redirect.dll')
        : p.isAbsolute(library)
        ? library
        : p.join(root, library);
  }

  Future<void> _setKernelEnabled(bool enabled) async {
    await KernelConfig(_kernelRoot()).update('cloud', {'enabled': enabled});
    await _writeConfig({});
    final pin = File(p.join(_kernelRoot(), 'cloud_redirect', 'config.json'));
    if (await pin.exists()) {
      final value = jsonDecode(await pin.readAsString());
      if (value is! Map<String, dynamic>) {
        throw const FormatException('Invalid Steam CloudRedirect pin config');
      }
      value['cloud_redirect'] = enabled;
      await writeBytesAtomic(pin, utf8.encode(jsonEncode(value)));
    }
  }

  static String? _tomlValue(String source, String section, String key) {
    final table = KernelConfig.decode(source)[section];
    return table is Map ? table[key]?.toString() : null;
  }

  Future<void> setMetadataSync({
    required bool achievements,
    required bool playtime,
  }) => _coordinate([
    ..._redirectConfigResources,
  ], () => _setMetadataSync(achievements: achievements, playtime: playtime));

  Future<void> _setMetadataSync({
    required bool achievements,
    required bool playtime,
  }) async {
    if (usesNativeProvider(provider) && (achievements || playtime)) {
      await _require760();
    }
    await _writeConfig({
      'sync_achievements': achievements,
      'sync_playtime': playtime,
    });
    await refresh(includeRemote: false);
  }

  CloudAchievementSyncMode _achievementSyncMode(Map<String, dynamic> config) {
    if (!config.containsKey('achievement_sync_mode')) {
      return CloudAchievementSyncMode.json;
    }
    return switch (config['achievement_sync_mode']) {
      'json' => CloudAchievementSyncMode.json,
      'binary' => CloudAchievementSyncMode.binary,
      _ => throw FormatException(_l10n.cloudAchievementSyncModeInvalid),
    };
  }

  Future<void> setAchievementSyncMode(CloudAchievementSyncMode mode) async {
    await _writeConfig({'achievement_sync_mode': mode.name});
    await refresh(includeRemote: false);
  }

  Future<CloudDeletePreview> previewDelete(
    int appId, {
    CloudSave? selection,
    TaskContext? context,
  }) async {
    if (appId <= 0) throw ArgumentError.value(appId, 'appId');
    final targets = <CloudDeleteTarget>[];
    await loadProfiles();
    final profile = storage(selection?.storageId ?? browsingStorageId);
    final folder = profile.provider == 'folder' ? profile.folder : syncPath;
    final roots = <String, String>{'sync': folder};
    if (settings.steamPath.isNotEmpty) {
      roots['cache'] = p.join(_kernelRoot(), 'cloud_redirect', 'storage');
      roots['legacy-cache'] = p.join(_kernelRoot(), 'cloud_redirect', 'blobs');
      roots['userdata'] = p.join(settings.steamPath, 'userdata');
    }
    final selectedKind = selection == null
        ? null
        : switch (selection.location) {
            CloudSaveLocation.folder => 'sync',
            CloudSaveLocation.cache => 'cache',
            CloudSaveLocation.remote => 'remote',
          };
    for (final root in roots.entries) {
      if (selectedKind != null && selectedKind != root.key) continue;
      if (!await Directory(root.value).exists()) continue;
      await for (final account in Directory(
        root.value,
      ).list(followLinks: false)) {
        if (account is! Directory ||
            int.tryParse(p.basename(account.path)) == null) {
          continue;
        }
        if (selection != null &&
            p.basename(account.path) != selection.accountId) {
          continue;
        }
        final target = Directory(p.join(account.path, '$appId'));
        if (!await target.exists()) continue;
        final count = await Isolate.run(() => _countDirectory(target.path));
        targets.add(
          CloudDeleteTarget(
            kind: root.key,
            path: target.path,
            accountId: p.basename(account.path),
            fileCount: count.$1,
            size: count.$2,
          ),
        );
      }
    }
    if ((selectedKind == null || selectedKind == 'remote') &&
        profile.provider != 'folder' &&
        (!hasProviderCredentials(profile.provider) ||
            _remoteOverride != null ||
            (await storageValues(profile.id)).isNotEmpty)) {
      final remote = await remoteFor(profile.id, context: context);
      for (final account in await remote.list('')) {
        context?.checkCancelled();
        if (!account.isDirectory ||
            int.tryParse(p.posix.basename(account.path)) == null) {
          continue;
        }
        if (selection != null &&
            p.posix.basename(account.path) != selection.accountId) {
          continue;
        }
        final apps = await remote.list(account.path);
        for (final app in apps.where(
          (entry) =>
              entry.isDirectory && p.posix.basename(entry.path) == '$appId',
        )) {
          final files = await _remoteFiles(remote, app.path, context);
          targets.add(
            CloudDeleteTarget(
              kind: 'remote',
              path: app.path,
              accountId: p.posix.basename(account.path),
              fileCount: files.length,
              size: files.fold(0, (sum, file) => sum + file.size),
            ),
          );
        }
      }
    }
    return CloudDeletePreview(
      appId: appId,
      provider: profile.provider,
      target: targets.any((v) => v.kind == 'sync' || v.isRemote)
          ? await targetFor(profile.id)
          : null,
      selection: selection,
      targets: targets,
      backupDirectory: p.normalize(
        paths.file(
          'backups/cloud/$appId-${DateTime.now().microsecondsSinceEpoch}',
        ),
      ),
    );
  }

  Future<CloudBackup> backup(
    int appId, {
    CloudSave? selection,
    TaskContext? context,
  }) async {
    final preview = await previewDelete(
      appId,
      selection: selection,
      context: context,
    );
    return _coordinate(_previewResources(preview, write: false), () async {
      if (preview.target != null) await _assertTarget(preview.target);
      return _backupPreview(preview, context);
    });
  }

  Future<CloudBackup> _backupPreview(
    CloudDeletePreview preview,
    TaskContext? context, {
    String reason = 'manual',
  }) async {
    if (preview.targets.isEmpty) {
      throw StateError('No saves found for this game');
    }
    final records = <Map<String, dynamic>>[];
    var totalBytes = 0;
    for (var i = 0; i < preview.targets.length; i++) {
      context?.checkCancelled();
      final target = preview.targets[i];
      context?.report('Backing up ${target.path}', i / preview.targets.length);
      final targetDir = Directory(p.join(preview.backupDirectory, '$i'));
      await targetDir.create(recursive: true);
      final files = <Map<String, dynamic>>[];
      if (target.isRemote) {
        final remote = await remoteFor(
          preview.target!.storageId,
          context: context,
        );
        for (final file in await _remoteFiles(remote, target.path, context)) {
          context?.checkCancelled();
          final relative = p.posix.relative(file.path, from: target.path);
          _validateRelative(relative);
          final bytes = await remote.read(file.path);
          await writeBytesAtomic(
            File(p.join(targetDir.path, p.fromUri(Uri(path: relative)))),
            bytes,
          );
          files.add({
            'path': relative,
            'size': bytes.length,
            'sha256': sha256.convert(bytes).toString(),
          });
          totalBytes += bytes.length;
        }
      } else {
        for (final file in await _localFiles(target.path)) {
          context?.checkCancelled();
          final relative = p.posix.joinAll(
            p.split(p.relative(file.path, from: target.path)),
          );
          final bytes = await file.readAsBytes();
          await writeBytesAtomic(
            File(p.join(targetDir.path, p.fromUri(Uri(path: relative)))),
            bytes,
          );
          files.add({
            'path': relative,
            'size': bytes.length,
            'sha256': sha256.convert(bytes).toString(),
          });
          totalBytes += bytes.length;
        }
      }
      if (files.length != target.fileCount ||
          files.fold<int>(0, (sum, f) => sum + (f['size'] as int)) !=
              target.size) {
        throw StateError(
          'Save files changed since preview; refresh and try again. Backup retained.',
        );
      }
      records.add({
        'kind': target.kind,
        'path': target.path,
        'account_id': target.accountId,
        'files': files,
        'index': i,
      });
    }
    final created = DateTime.now().toUtc();
    await writeBytesAtomic(
      File(p.join(preview.backupDirectory, 'manifest.json')),
      utf8.encode(
        jsonEncode({
          'version': 1,
          'app_id': preview.appId,
          'provider': preview.provider,
          'target': preview.target?.toJson(),
          'reason': reason,
          'created_at': created.toIso8601String(),
          'targets': records,
        }),
      ),
    );
    return CloudBackup(
      path: preview.backupDirectory,
      appId: preview.appId,
      createdAt: created,
      fileCount: records.fold(0, (sum, r) => sum + (r['files'] as List).length),
      size: totalBytes,
      provider: preview.provider,
      target: preview.target,
      reason: reason,
      locations: [
        for (final target in preview.targets)
          CloudBackupLocation(
            kind: target.kind,
            accountId: target.accountId,
            sourcePath: target.path,
          ),
      ],
    );
  }

  Future<CloudBackup> delete(
    CloudDeletePreview preview, {
    TaskContext? context,
  }) async {
    final backup = await _coordinate(
      _previewResources(preview, write: true),
      () => _delete(preview, context: context),
    );
    await _refreshAfterMutation(appId: preview.appId);
    return backup;
  }

  Future<CloudBackup> _delete(
    CloudDeletePreview preview, {
    TaskContext? context,
  }) async {
    if (preview.target != null) await _assertTarget(preview.target);
    final fresh = await previewDelete(
      preview.appId,
      selection: preview.selection,
      context: context,
    );
    if (!_samePreview(preview, fresh)) {
      throw StateError('Save files changed; request a new delete preview');
    }
    final backup = await _backupPreview(
      preview,
      context,
      reason: 'beforeDelete',
    );
    final manifest = jsonDecode(
      await File(p.join(backup.path, 'manifest.json')).readAsString(),
    ) as Map<String, dynamic>;
    // Verify every source against its backup before removing any source.
    for (final value in manifest['targets'] as List) {
      final target = value as Map<String, dynamic>;
      for (final value in target['files'] as List) {
        context?.checkCancelled();
        final file = value as Map<String, dynamic>;
        final bytes = target['kind'] == 'remote'
            ? await (await remoteFor(
                preview.target!.storageId,
                context: context,
              )).read(
                p.posix.join(target['path'] as String, file['path'] as String),
              )
            : await File(
                p.join(
                  target['path'] as String,
                  p.fromUri(Uri(path: file['path'] as String)),
                ),
              ).readAsBytes();
        if (sha256.convert(bytes).toString() != file['sha256']) {
          throw StateError('A save changed during backup; nothing deleted');
        }
      }
    }
    try {
      for (final target in preview.targets) {
        context?.checkCancelled();
        if (target.isRemote) {
          await _deleteRemoteTree(
            await remoteFor(preview.target!.storageId, context: context),
            target.path,
            context,
          );
        } else {
          await Directory(target.path).delete(recursive: true);
        }
      }
    } catch (_) {
      await _applyBackup(manifest, backup, null, rollback: backup);
      rethrow;
    }
    return backup;
  }

  static bool _samePreview(CloudDeletePreview a, CloudDeletePreview b) {
    if (a.targets.length != b.targets.length) return false;
    final other = {for (final t in b.targets) '${t.kind}:${t.path}': t};
    return a.targets.every(
      (t) =>
          other['${t.kind}:${t.path}']?.fileCount == t.fileCount &&
          other['${t.kind}:${t.path}']?.size == t.size,
    );
  }

  Future<List<CloudBackup>> backups({int? appId}) async {
    final root = paths.directory('backups/cloud');
    if (!await root.exists()) return [];
    final values = <CloudBackup>[];
    await for (final item in root.list(followLinks: false)) {
      if (item is! Directory) continue;
      final file = File(p.join(item.path, 'manifest.json'));
      if (!await file.exists()) continue;
      final value =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      if (appId != null && value['app_id'] != appId) continue;
      final files = (value['targets'] as List)
          .expand((t) => (t as Map)['files'] as List)
          .cast<Map<String, dynamic>>();
      final rawTarget = value['target'];
      values.add(
        CloudBackup(
          path: p.normalize(item.path),
          appId: value['app_id'] as int,
          createdAt: DateTime.parse(value['created_at'] as String),
          fileCount: files.length,
          size: files.fold(0, (sum, f) => sum + (f['size'] as int)),
          provider: value['provider'] as String,
          target: rawTarget is Map
              ? CloudTarget.fromJson(Map<String, dynamic>.from(rawTarget))
              : null,
          note: value['note'] as String? ?? '',
          pinned: value['pinned'] == true,
          reason: value['reason'] as String? ?? 'manual',
          verifiedAt: DateTime.tryParse(value['verified_at'] as String? ?? ''),
          locations: [
            for (final target in value['targets'] as List)
              CloudBackupLocation(
                kind: target['kind'] as String,
                accountId: target['account_id'] as String,
                sourcePath: target['path'] as String,
              ),
          ],
        ),
      );
    }
    values.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return values;
  }

  List<({CloudBackupLocation location, String path})> restoreLocations(
    CloudBackup backup,
  ) => [
    for (final location in backup.locations)
      (
        location: location,
        path:
            _localRestorePath(
              location.kind,
              location.accountId,
              backup.appId,
              sourcePath: location.sourcePath,
            ) ??
            p.posix.join(location.accountId, '${backup.appId}'),
      ),
  ];

  String? _localRestorePath(
    String kind,
    String account,
    int appId, {
    String? sourcePath,
  }) {
    return switch (kind) {
      'sync' => sourcePath ?? p.join(syncPath, account, '$appId'),
      'cache' => p.join(
        _kernelRoot(),
        'cloud_redirect',
        'storage',
        account,
        '$appId',
      ),
      'legacy-cache' => p.join(
        _kernelRoot(),
        'cloud_redirect',
        'blobs',
        account,
        '$appId',
      ),
      'userdata' => p.join(settings.steamPath, 'userdata', account, '$appId'),
      'remote' => null,
      _ => throw const FormatException('Unknown backup target'),
    };
  }

  Future<void> restore(CloudBackup backup, {TaskContext? context}) async {
    if (backup.target != null && usesNativeProvider(backup.target!.provider)) {
      await targetFor(backup.target!.storageId, context: context);
    }
    await _coordinate(
      _restoreResources(backup),
      () => _restore(backup, context: context),
    );
    await _refreshAfterMutation(appId: backup.appId);
  }

  Future<void> _restore(CloudBackup backup, {TaskContext? context}) async {
    final value = await _backupDocument(backup);
    await verifyBackup(backup);
    if (backup.locations.isEmpty) throw StateError(_l10n.cloudNoRestoreTargets);
    if (backup.locations.any((v) => v.kind == 'remote' || v.kind == 'sync')) {
      await _assertTarget(backup.target);
    }
    for (final raw in value['targets'] as List) {
      if (raw['kind'] == 'sync') {
        final profile = storage(backup.target!.storageId);
        final root = profile.provider == 'folder' ? profile.folder : syncPath;
        if (!p.equals(
          raw['path'] as String,
          p.join(root, raw['account_id'] as String, '${backup.appId}'),
        )) {
          throw StateError(_l10n.cloudBackupTargetChanged);
        }
      }
    }
    final before = await _snapshotTargets(
      backup.appId,
      backup.locations,
      backup.target,
      'beforeRestore',
      context,
    );
    await _applyBackup(value, backup, context, rollback: before);
  }

  Future<void> _applyBackup(
    Map<String, dynamic> value,
    CloudBackup backup,
    TaskContext? context, {
    CloudBackup? rollback,
  }) async {
    final staged = <(Directory, Directory, Directory?)>[];
    final promoted = <(Directory, Directory?)>[];
    final remoteChanges = <String>{};
    try {
      for (final raw in value['targets'] as List) {
        final target = raw as Map;
        final account = target['account_id'] as String;
        final kind = target['kind'] as String;
        final local = _localRestorePath(
          kind,
          account,
          backup.appId,
          sourcePath: target['path'] as String,
        );
        if (local != null && kind != 'sync' && settings.steamPath.isEmpty) {
          throw StateError(_l10n.cloudFolderAbsolute);
        }
        final stage = local == null
            ? null
            : Directory(
                '$local.restore-${DateTime.now().microsecondsSinceEpoch}',
              );
        final destination = local == null ? null : Directory(local);
        if (stage != null) {
          await stage.create(recursive: true);
          final previous = await destination!.exists()
              ? Directory(
                  '$local.before-restore-${DateTime.now().microsecondsSinceEpoch}',
                )
              : null;
          staged.add((stage, destination, previous));
        }
        for (final rawFile in target['files'] as List) {
          context?.checkCancelled();
          final file = rawFile as Map;
          final relative = file['path'] as String;
          final bytes = await File(
            p.join(
              backup.path,
              '${target['index']}',
              p.fromUri(Uri(path: relative)),
            ),
          ).readAsBytes();
          if (stage != null) {
            await writeBytesAtomic(
              File(p.join(stage.path, p.fromUri(Uri(path: relative)))),
              bytes,
            );
          } else {
            final path = '$account/${backup.appId}/$relative';
            remoteChanges.add(path);
            await (await remoteFor(
              backup.target!.storageId,
              context: context,
            )).write(path, bytes);
          }
        }
        if (stage == null) {
          final remote = await remoteFor(
            backup.target!.storageId,
            context: context,
          );
          final expected = {
            for (final f in target['files'] as List)
              '$account/${backup.appId}/${f['path']}',
          };
          for (final extra in await _remoteFiles(
            remote,
            '$account/${backup.appId}',
            context,
          )) {
            if (!expected.contains(extra.path)) {
              remoteChanges.add(extra.path);
              await remote.delete(extra.path);
            }
          }
        }
      }
      for (final (stage, destination, previous) in staged) {
        context?.checkCancelled();
        if (previous != null) {
          await renameDirectoryWithRetry(destination, previous.path);
        }
        try {
          await renameDirectoryWithRetry(stage, destination.path);
        } catch (_) {
          if (previous != null) {
            await renameDirectoryWithRetry(previous, destination.path);
          }
          rethrow;
        }
        promoted.add((destination, previous));
      }
    } catch (_) {
      for (final (destination, previous) in promoted.reversed) {
        await destination.delete(recursive: true);
        if (previous != null) {
          await renameDirectoryWithRetry(previous, destination.path);
        }
      }
      if (remoteChanges.isNotEmpty) {
        await _rollbackRemoteChanges(backup.target!, rollback, remoteChanges);
      }
      rethrow;
    } finally {
      for (final (stage, _, _) in staged) {
        if (await stage.exists()) await stage.delete(recursive: true);
      }
    }
    for (final (_, previous) in promoted) {
      if (previous != null && await previous.exists()) {
        await previous.delete(recursive: true);
      }
    }
  }

  Future<void> _rollbackRemoteChanges(
    CloudTarget target,
    CloudBackup? before,
    Set<String> changed,
  ) async {
    if (changed.isEmpty) return;
    final originals = <String, File>{};
    if (before != null) {
      final data = await _backupDocument(before);
      for (final location in data['targets'] as List) {
        if (location['kind'] != 'remote') continue;
        for (final file in location['files'] as List) {
          originals['${location['account_id']}/${before.appId}/${file['path']}'] =
              File(
                p.join(
                  before.path,
                  '${location['index']}',
                  p.fromUri(Uri(path: file['path'] as String)),
                ),
              );
        }
      }
    }
    final remote = await _remoteFor(
      target.storageId,
      requests: _rollbackHttpRequests,
    );
    final existing = <String>{};
    for (final root
        in changed.map((path) => path.split('/').take(2).join('/')).toSet()) {
      existing.addAll(
        (await _remoteFiles(remote, root, null)).map((file) => file.path),
      );
    }
    (Object, StackTrace)? failure;
    // Failed requests can have reached the server. Compare only attempted
    // objects with the snapshot, leaving untouched saves in place.
    for (final path in changed.toList().reversed) {
      try {
        final original = originals[path];
        if (original == null) {
          if (existing.contains(path)) await remote.delete(path);
        } else {
          final bytes = await original.readAsBytes();
          if (existing.contains(path) &&
              listEquals(await remote.read(path), bytes)) {
            continue;
          }
          await remote.write(path, bytes);
        }
      } catch (error, stack) {
        failure ??= (error, stack);
      }
    }
    if (failure != null) Error.throwWithStackTrace(failure.$1, failure.$2);
  }

  Future<void> download(
    CloudSave save,
    String destination, {
    TaskContext? context,
  }) => _withSave(
    save,
    () => _download(save, destination, context: context),
    extra: [ResourceAccess.write(ResourceScope.file(destination))],
  );

  Future<void> _download(
    CloudSave save,
    String destination, {
    TaskContext? context,
  }) async {
    final target = Directory(destination);
    if (await target.exists() && !await target.list().isEmpty) {
      throw StateError(_l10n.cloudExportNotEmpty);
    }
    final stage = Directory(
      '$destination.export-${DateTime.now().microsecondsSinceEpoch}',
    );
    await stage.create(recursive: true);
    try {
      if (save.isRemote) {
        final remote = await remoteFor(save.storageId, context: context);
        final files = await _remoteFiles(remote, save.path, context);
        for (var index = 0; index < files.length; index++) {
          context?.checkCancelled();
          final file = files[index];
          context?.reportProgress(
            'Copying save files',
            files.isEmpty ? 1 : (index + 1) / files.length,
          );
          final relative = p.posix.relative(file.path, from: save.path);
          _validateRelative(relative);
          await writeBytesAtomic(
            File(p.join(stage.path, p.fromUri(Uri(path: relative)))),
            await remote.read(file.path),
          );
        }
      } else {
        final files = await _localFiles(save.path);
        for (var index = 0; index < files.length; index++) {
          context?.checkCancelled();
          final file = files[index];
          context?.reportProgress(
            'Copying save files',
            files.isEmpty ? 1 : (index + 1) / files.length,
          );
          await writeBytesAtomic(
            File(p.join(stage.path, p.relative(file.path, from: save.path))),
            await file.readAsBytes(),
          );
        }
      }
      if (await target.exists()) {
        if (!await target.list().isEmpty) {
          throw StateError(_l10n.cloudExportNotEmpty);
        }
        await target.delete();
      }
      await stage.rename(destination);
      context?.setOutputPath(destination);
    } finally {
      if (await stage.exists()) await stage.delete(recursive: true);
    }
  }

  Future<void> upload(CloudSave save, {TaskContext? context}) =>
      runMutation(() => _uploadCoordinated(save, context: context));

  Future<void> _uploadCoordinated(
    CloudSave save, {
    TaskContext? context,
  }) async {
    final target = await targetFor(activeStorageId);
    await _withSave(
      save,
      () async {
        if (activeStorageId != target.storageId) {
          throw StateError(_l10n.cloudBackupTargetChanged);
        }
        await _assertTarget(target);
        await _upload(save, target, context: context);
      },
      extra: [
        ResourceAccess.read(_activeStorageScope),
        ResourceAccess.read(_profileScope(target.storageId)),
        if (usesNativeProvider(target.provider))
          ResourceAccess.read(_providerInitScope),
        ResourceAccess.write(
          _saveScope(target.storageId, save.accountId, save.appId),
        ),
        ResourceAccess.write(_remoteScope(target, save.accountId, save.appId)),
      ],
    );
    await _refreshAfterMutation(appId: save.appId);
  }

  Future<void> _upload(
    CloudSave save,
    CloudTarget target, {
    TaskContext? context,
  }) async {
    if (save.location != CloudSaveLocation.folder) {
      throw ArgumentError('Only a folder repository can be copied directly');
    }
    if (!repositoryStorage(activeStorageId)) {
      throw StateError(_l10n.cloudSyncMetadataMissing);
    }
    if (target.provider == 'folder') {
      throw ArgumentError('Select a remote sync target');
    }
    final path = '${save.accountId}/${save.appId}';
    final before = await _snapshotTargets(
      save.appId,
      [
        CloudBackupLocation(
          kind: 'remote',
          accountId: save.accountId,
          sourcePath: path,
        ),
      ],
      target,
      'beforeUpload',
      context,
    );
    final remote = await remoteFor(target.storageId, context: context);
    final changed = <String>{};
    try {
      for (final file in await _localFiles(save.path)) {
        context?.checkCancelled();
        final relative = p.posix.joinAll(
          p.split(p.relative(file.path, from: save.path)),
        );
        final bytes = await file.readAsBytes();
        final destination = '$path/$relative';
        changed.add(destination);
        await remote.write(destination, bytes);
      }
    } catch (_) {
      await _rollbackRemoteChanges(target, before, changed);
      rethrow;
    }
  }

  Future<void> openSave(CloudSave save) async {
    if (save.isRemote) {
      throw StateError('Download the remote save to inspect its files');
    }
    if (Platform.isWindows) {
      await Process.start('explorer.exe', [
        save.path,
      ], mode: ProcessStartMode.detached);
      return;
    }
    if (!await launchUrl(Uri.directory(save.path))) {
      throw StateError('Could not open save folder');
    }
  }

  Future<String> runNativeCloudCommand(
    List<String> arguments, {
    TaskContext? context,
  }) async {
    final target = await targetFor(activeStorageId);
    return _coordinate(
      [
        ResourceAccess.read(_pluginScope),
        ResourceAccess.read(_activeStorageScope),
        ResourceAccess.read(_profileScope(target.storageId)),
        if (usesNativeProvider(target.provider))
          ResourceAccess.read(_providerInitScope),
        ResourceAccess.write(
          ResourceScope.file(p.join(_kernelRoot(), 'cloud_redirect')),
        ),
        ResourceAccess.write(ResourceScope.file(syncPath)),
        ResourceAccess.write(
          ResourceScope.named('cloud-remote', [target.fingerprint]),
        ),
      ],
      () async {
        await _assertTarget(target);
        return _runNativeCloudCommand(arguments, context: context);
      },
    );
  }

  Future<String> _runNativeCloudCommand(
    List<String> arguments, {
    TaskContext? context,
  }) async {
    final kind = arguments.length > 1 ? arguments[1] : null;
    var requiresSession = false;
    final plugin = await inspectPlugin();
    if (!plugin.installed) throw StateError(_l10n.cloudCoreMissing);
    if (kind != null && usesNativeProvider(kind)) {
      await _require760();
      final capabilities = await _worker.providerInfo(plugin.path, kind);
      _providerCapabilities[kind] = capabilities;
      requiresSession = capabilities.requiresSteamSession;
      if (requiresSession) await _requireSteam760Running();
    }
    return _worker.cli(
      plugin.path,
      arguments,
      context: context,
      requiresSteamSession: requiresSession,
    );
  }

  Future<void> flush() async {
    while (_acceptedWork.isNotEmpty) {
      await Future.wait(_acceptedWork.toList());
    }
    await coordinator.idle;
    await _statusTail;
    await _inventoryTail;
  }

  Future<void> shutdown() => _shutdown ??= _shutdownCloud();

  Future<void> _shutdownCloud() async {
    if (_cloudClosed) return;
    _cloudClosed = true;
    _httpRequests.close();
    ++_capabilityGeneration;
    _probeDebounce?.cancel();
    await _pluginWatcher?.cancel();
    await flush();
    await _worker.close();
  }

  Future<void> pauseForStorageMove() async {
    _resumeStorageWatcher = _capabilityIdentity != null;
    _storagePaused = true;
    _capabilityGeneration++;
    _probeDebounce?.cancel();
    await _pluginWatcher?.cancel();
    _pluginWatcher = null;
    _watchedPluginPath = null;
  }

  Future<void> resumeAfterStorageMove() async {
    _storagePaused = false;
    _inventoryIdentity = null;
    if (_resumeStorageWatcher) await refreshPluginCapabilities(force: true);
  }

  @override
  void dispose() {
    _disposed = true;
    coordinator.removeListener(_resourcesChanged);
    syncAchievements.dispose();
    syncPlaytime.dispose();
    parentalIgnorePlaytime.dispose();
    parentalBypassPlaytime.dispose();
    achievementSyncMode.dispose();
    redirectEnabled.dispose();
    unawaited(
      shutdown().whenComplete(() {
        _rollbackHttpRequests.close();
        if (_ownsClient) client.close();
        _pluginRevision.dispose();
        _pluginReleaseChecked.dispose();
      }),
    );
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) coordinator.publish(super.notifyListeners);
  }
}

Future<String> _resolveSavePath(String path) async {
  var existing = p.normalize(path);
  final suffix = <String>[];
  while (await FileSystemEntity.type(existing, followLinks: false) ==
      FileSystemEntityType.notFound) {
    suffix.insert(0, p.basename(existing));
    final parent = p.dirname(existing);
    if (parent == existing) {
      throw FileSystemException('Save folder has no accessible parent', path);
    }
    existing = parent;
  }
  if (!await Directory(existing).exists()) {
    throw FileSystemException('Save path is not a directory', existing);
  }
  final resolved = await Directory(existing).resolveSymbolicLinks();
  return p.normalize(p.joinAll([resolved, ...suffix]));
}

Future<String> _stageSavePath(String source, String destination) async {
  final target = Directory(destination);
  if (p.dirname(destination) == destination) {
    throw ArgumentError('Choose a dedicated save folder, not a drive root');
  }
  if (await target.exists() && !await target.list().isEmpty) {
    throw FileSystemException(
      'Choose an empty destination; existing files will not be overwritten',
      destination,
    );
  }
  await target.parent.create(recursive: true);
  final stage = await target.parent.createTemp(
    '${p.basename(destination)}.flsteam-migrate-',
  );
  try {
    final original = Directory(source);
    if (await original.exists()) {
      final snapshot = <String, String>{};
      await for (final entry in original.list(
        recursive: true,
        followLinks: false,
      )) {
        final relative = p.relative(entry.path, from: source);
        final copyPath = p.join(stage.path, relative);
        if (entry is Link) {
          throw FileSystemException(
            'Linked save entries are not supported',
            entry.path,
          );
        }
        if (entry is Directory) {
          await Directory(copyPath).create(recursive: true);
          snapshot[relative] = 'directory';
        } else if (entry is File) {
          await Directory(p.dirname(copyPath)).create(recursive: true);
          final copy = await entry.copy(copyPath);
          await copy.setLastModified(await entry.lastModified());
          snapshot[relative] = (await sha256.bind(copy.openRead()).first)
              .toString();
        }
      }
      // Steam must be closed during migration. Detect writes that occurred
      // while copying before the native config starts using the new directory.
      final current = <String, String>{};
      await for (final entry in original.list(
        recursive: true,
        followLinks: false,
      )) {
        final relative = p.relative(entry.path, from: source);
        current[relative] = entry is Directory
            ? 'directory'
            : entry is File
            ? (await sha256.bind(entry.openRead()).first).toString()
            : 'unsupported';
      }
      if (!mapEquals(snapshot, current)) {
        throw StateError('Save files changed; close Steam and try again');
      }
    }
    if (await target.exists() && !await target.list().isEmpty) {
      throw FileSystemException(
        'Destination changed during copying; nothing was overwritten',
        destination,
      );
    }
    return stage.path;
  } catch (_) {
    await stage.delete(recursive: true);
    rethrow;
  }
}

void _validateRelative(String path) {
  if (path.isEmpty ||
      p.posix.isAbsolute(path) ||
      path.contains('\\') ||
      path.split('/').any((part) => part == '..' || part.contains(':'))) {
    throw FormatException('Invalid save relative path: $path');
  }
}

Future<List<File>> _localFiles(String root) async {
  final result = <File>[];
  if (!await Directory(root).exists()) return result;
  await for (final entity in Directory(
    root,
  ).list(recursive: true, followLinks: false)) {
    if (entity is Link) {
      throw FileSystemException(
        'Linked save entries are not supported',
        entity.path,
      );
    }
    if (entity is File) result.add(entity);
  }
  return result;
}

Future<List<RemoteEntry>> _remoteFiles(
  RemoteStore store,
  String root,
  TaskContext? context,
) async {
  final result = <RemoteEntry>[];
  final queue = [root];
  final seen = <String>{};
  while (queue.isNotEmpty) {
    context?.checkCancelled();
    final path = queue.removeLast();
    if (!seen.add(path)) continue;
    for (final entry in await store.list(path)) {
      _validateRelative(entry.path);
      if (!entry.path.startsWith('$root/')) {
        throw const FormatException(
          'Remote listing escaped the selected save folder',
        );
      }
      if (entry.isDirectory) {
        queue.add(entry.path);
      } else {
        result.add(entry);
      }
    }
  }
  return result;
}

Future<DateTime?> _remoteSaveModifiedAt(
  RemoteStore store,
  String root,
  TaskContext? context,
) async {
  context?.checkCancelled();
  final metadata = await store.list(root);
  context?.checkCancelled();
  for (final name in const [
    'state.cloudredirect',
    'manifest.cloudredirect',
    'manifest.dat',
  ]) {
    final entry = metadata
        .where(
          (entry) => !entry.isDirectory && p.posix.basename(entry.path) == name,
        )
        .firstOrNull;
    if (entry != null) {
      return cloudRepositoryModifiedAt(await store.read(entry.path), name);
    }
  }
  return null;
}

DateTime? _latestModifiedAt(Iterable<DateTime?> timestamps) {
  DateTime? latest;
  for (final timestamp in timestamps) {
    if (timestamp != null && (latest == null || timestamp.isAfter(latest))) {
      latest = timestamp;
    }
  }
  return latest;
}

(int, int) _countDirectory(String root) {
  var count = 0, size = 0;
  for (final file in Directory(
    root,
  ).listSync(recursive: true, followLinks: false)) {
    if (file is Link) {
      throw FileSystemException(
        'Linked save entries are not supported',
        file.path,
      );
    }
    if (file is File) {
      count++;
      size += file.lengthSync();
    }
  }
  return (count, size);
}

List<CloudSave> _scanLocalSaves(
  String root,
  CloudSaveLocation location, {
  int? appId,
  String storageId = 'current',
}) {
  final directory = Directory(root);
  if (!directory.existsSync()) return [];
  final result = <CloudSave>[];
  for (final account
      in directory.listSync(followLinks: false).whereType<Directory>()) {
    if (int.tryParse(p.basename(account.path)) == null) continue;
    for (final app
        in account.listSync(followLinks: false).whereType<Directory>()) {
      final id = int.tryParse(p.basename(app.path));
      if (id == null || id <= 0 || appId != null && id != appId) continue;
      final modifiedAt = _localSaveModifiedAt(app.path, location);
      result.add(
        CloudSave(
          appId: id,
          location: location,
          format: location == CloudSaveLocation.cache
              ? CloudSaveFormat.files
              : CloudSaveFormat.repository,
          accountId: p.basename(account.path),
          path: app.path,
          storageId: storageId,
          detailsLoaded: false,
          checkedAt: DateTime.now(),
          modifiedAt: modifiedAt,
        ),
      );
    }
  }
  return result;
}

DateTime? _latestLocalFileModifiedAt(String root) {
  DateTime? latest;
  for (final entity in Directory(
    root,
  ).listSync(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final relative = p.posix.joinAll(
      p.split(p.relative(entity.path, from: root)),
    );
    if (_isReservedCloudRedirectPath(relative)) continue;
    final modified = entity.lastModifiedSync();
    if (latest == null || modified.isAfter(latest)) latest = modified;
  }
  return latest;
}

DateTime? _localSaveModifiedAt(String root, CloudSaveLocation location) {
  if (location == CloudSaveLocation.cache) {
    return _latestLocalFileModifiedAt(root);
  }
  for (final name in const [
    'state.cloudredirect',
    'manifest.cloudredirect',
    'manifest.dat',
  ]) {
    final metadata = File(p.join(root, name));
    if (metadata.existsSync()) {
      return cloudRepositoryModifiedAt(metadata.readAsBytesSync(), name);
    }
  }
  if (File(p.join(root, 'cn.cloudredirect')).existsSync() ||
      File(p.join(root, 'cn.dat')).existsSync()) {
    return null;
  }
  return _latestLocalFileModifiedAt(root);
}

Future<void> _deleteRemoteTree(
  RemoteStore store,
  String path,
  TaskContext? context,
) async {
  // S3 DELETE removes one key, not a prefix. Enumerate every object first.
  for (final file in await _remoteFiles(store, path, context)) {
    context?.checkCancelled();
    await store.delete(file.path);
  }
  await store.delete(path);
}
