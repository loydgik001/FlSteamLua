import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../core/app_paths.dart';
import '../core/settings_store.dart';
import '../core/resource_coordinator.dart';
import '../core/steam_client_status.dart';
import '../core/task_center.dart';
import '../core/steam_process_actions.dart';
import '../features/achievements/achievement_service.dart';
import '../features/cloud/cloud_service.dart';
import '../features/content_sources/content_import_service.dart';
import '../features/content_sources/content_resolver.dart';
import '../features/content_sources/content_source_registry.dart';
import '../features/kernel/kernel_service.dart';
import '../features/kernel/kernel_setup_service.dart';
import '../features/key_cache/key_cache_service.dart';
import '../features/lan_transfer/lan_transfer_service.dart';
import '../features/lan_transfer/lan_transfer_engine_client.dart';
import '../features/library/library_service.dart';
import '../features/library/process_observer.dart';
import '../features/logs/app_log_service.dart';
import '../features/logs/log_entry.dart';
import '../features/logs/log_service.dart';
import '../features/manifests/manifest_source_service.dart';
import '../features/multiplayer/multiplayer_service.dart';
import '../features/network/network_preferences.dart';
import '../features/network/network_proxy.dart';
import '../features/patching/offline_patch_service.dart';
import '../features/patching/goldberg_game_info_service.dart';
import '../features/patching/patch_library.dart';
import '../features/patching/patching_service.dart';
import '../features/preferences/preferences_controller.dart';
import '../features/preferences/settings_controller.dart';
import '../features/steam_protocol/steam_protocol_service.dart';
import '../features/steam/steam_purification_service.dart';
import '../features/store/store_service.dart';
import '../features/tools/tools_page.dart';
import '../features/tools/denuvo_extraction_service.dart';
import '../platform/windows/dedicated_steam_launcher.dart';
import '../platform/windows/dedicated_steam_shortcut.dart';
import '../platform/desktop/store_extension_installer.dart';
import 'trainer_lifecycle.dart';
import 'data_management_service.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

final appServicesProvider = Provider<AppServices>((ref) {
  throw StateError('AppServices must be installed at the application root');
});

class AppServices extends ChangeNotifier {
  AppServices(
    this.paths, {
    StoreExtensionInstaller? storeExtensions,
    DedicatedSteamLauncher? dedicatedLauncher,
    DedicatedSteamShortcut? dedicatedShortcut,
    LibraryProcessRunner? libraryProcessRunner,
    ProcessSnapshotReader? libraryProcessSnapshotReader,
    LanTransferEngineTransport Function()? lanEngineFactory,
  }) {
    settings = SettingsStore(paths);
    settingsController = SettingsController.forStore(settings);
    _httpOverrides = AppHttpOverrides(
      settings,
      previous: HttpOverrides.current,
    );
    HttpOverrides.global = _httpOverrides;
    store = StoreService(settings: settings);
    network = NetworkPreferences(settings);
    dedicatedSteamLauncher = dedicatedLauncher ?? DedicatedSteamLauncher();
    dedicatedSteamShortcut = dedicatedShortcut ?? DedicatedSteamShortcut();
    this.storeExtensions =
        storeExtensions ?? StoreExtensionInstaller(paths: paths);
    offlinePatch = OfflinePatchService(paths: paths, settings: settings);
    library = LibraryService(
      paths: paths,
      settings: settings,
      offlinePatch: offlinePatch,
      dedicatedLauncher: dedicatedSteamLauncher,
      processRunner: libraryProcessRunner,
      processSnapshotReader: libraryProcessSnapshotReader,
      canApplyManifestOverrides: () async {
        await kernel.refreshInstallation();
        return kernel.installed.installed && kernel.installed.enabled;
      },
    );
    steamStatus = SteamClientStatus(
      actions: library.processActions,
      settings: settings,
    );
    achievements = AchievementService(accountReader: library.listAccounts);
    denuvoExtractions = DenuvoExtractionService(
      paths: paths,
      settings: settings,
      tasks: tasks,
      library: library,
      extractTickets: achievements.extractTickets,
    );
    manifests = ManifestSourceService(paths: paths, settings: settings);
    steam = SteamProtocolService(paths: paths, settings: settings);
    keyCache = KeyCacheService(
      paths: paths,
      settings: settings,
      picsLoader: (appId, accessToken, task) =>
          steam.getAppInfo(appId, accessToken: accessToken),
    );
    contentSources = ContentSourceRegistry(
      manifests: manifests,
      keyCache: keyCache,
      settings: settings,
    );
    kernel = KernelService(
      paths: paths,
      settings: settings,
      createDedicatedShortcut: () async {
        await dedicatedSteamLauncher.prepare(
          steamRoot: kernel.steamRoot,
          kernelRoot: kernel.installRoot,
        );
        return dedicatedSteamShortcut.create(
          appExecutable: Platform.resolvedExecutable,
          kernelRoot: kernel.installRoot,
        );
      },
      removeDedicatedShortcut: dedicatedSteamShortcut.remove,
      manifestCodeSources: () => contentSources.sources
          .where(
            (source) =>
                source.enabled &&
                source.capabilities.contains(
                  ContentCapability.manifestRequestCodes,
                ),
          )
          .toList(),
      resolveManifestRequestCode:
          ({
            required sourceId,
            required appId,
            required depotId,
            required gid,
          }) async {
            final payload = await contentSources.fetch(
              sourceId,
              appId,
              requestedCapabilities: {ContentCapability.manifestRequestCodes},
              manifestRequest: (depotId: depotId, manifestId: gid),
            );
            return payload.requestCodes
                .where(
                  (value) =>
                      value.depotId == depotId && value.manifestId == gid,
                )
                .firstOrNull
                ?.requestCode;
          },
    );
    contentResolver = ContentResolver(contentSources);
    contentImporter = ContentImportService(library: library);
    cloud = CloudService(
      paths: paths,
      settings: settings,
      kernelRoot: () => kernel.installRoot,
    );
    kernelSetup = KernelSetupService(
      kernel: kernel,
      cloud: cloud,
      steam: library.processActions,
    );
    steamPurification = SteamPurificationService(
      kernel: kernel,
      cloud: cloud,
      library: library,
      stoolPath: Platform.isWindows && Platform.environment['APPDATA'] != null
          ? p.join(Platform.environment['APPDATA']!, 'Stool')
          : null,
    );
    lanTransfer = LanTransferService(
      paths: paths,
      settings: settings,
      library: library,
      tasks: tasks,
      engineFactory: lanEngineFactory,
    );
    applicationLog = AppLogService(paths: paths)..attachTasks(tasks);
    tools = ToolsController(
      applicationLog: applicationLog,
      library: library,
      contentSources: contentSources,
      steam: steam,
      appPaths: paths,
      settings: settings,
      tasks: tasks,
      kernel: kernel,
    );
    patching = PatchingService(paths: paths, settings: settings);
    patches = PatchLibrary(paths: paths, onlineFix: tools.onlineFix);
    goldbergGameInfo = GoldbergGameInfoService(
      settings: settings,
      steam: steam,
    );
    preferences = PreferencesController(
      paths: paths,
      settings: settings,
      library: library,
      tasks: tasks,
      cloud: cloud,
      keyCacheUpdateDue: () => tasks.run(
        localizationsFor(settings.language).updateKeySubscriptions,
        (task) => keyCache.updateDue(task: task),
      ),
      kernelUpdateCheck: () async {
        await kernel.loadLocal();
        if (!kernel.installed.installed ||
            kernel.sourceMode == KernelSourceMode.local) {
          return;
        }
        await tasks.run(
          localizationsFor(settings.language).checkKernelUpdate,
          (task) => kernel.checkForUpdate(context: task),
        );
      },
      steamSignatureUpdateCheck: () => tasks.run(
        localizationsFor(settings.language).checkSteamSignatureUpdates,
        (task) => kernel.signatureUpdates.checkForUpdate(context: task),
      ),
      cloudPluginUpdateCheck: () async {
        final installed = await cloud.inspectPlugin();
        if (!installed.installed) return null;
        return tasks.run(
          localizationsFor(settings.language).checkCloudPluginUpdate,
          (task) => cloud.refreshPluginRelease(context: task, background: true),
        );
      },
    );
    settings.addListener(_settingsChanged);
    logs = LogService(
      application: applicationLog,
      kernelRoot: () => kernel.installRoot,
      steamRoot: () => settings.steamPath,
    );
    _trainerLifecycle = TrainerLifecycle(
      library: library,
      trainers: tools.trainers,
      tasks: tasks,
      settings: settings,
    );
  }

  final AppPaths paths;
  late final AppLogService applicationLog;
  late final LogService logs;
  late final SettingsStore settings;
  late final SettingsController settingsController;
  late final LibraryService library;
  late final ManifestSourceService manifests;
  late final KernelService kernel;
  late final KernelSetupService kernelSetup;
  late final SteamPurificationService steamPurification;
  late final KeyCacheService keyCache;
  late final ContentSourceRegistry contentSources;
  late final ContentResolver contentResolver;
  late final ContentImportService contentImporter;
  late final CloudService cloud;
  late final SteamProtocolService steam;
  late final LanTransferService lanTransfer;
  late final ToolsController tools;
  late final DenuvoExtractionService denuvoExtractions;
  late final PatchingService patching;
  late final PatchLibrary patches;
  late final OfflinePatchService offlinePatch;
  late final GoldbergGameInfoService goldbergGameInfo;
  late final TrainerLifecycle _trainerLifecycle;
  late final PreferencesController preferences;
  late final DataManagementService dataManagement = DataManagementService(
    paths: paths,
    setStorageBasePath: setStorageBasePath,
    beforeMove: _pauseStorage,
    afterMove: _resumeStorage,
    lanCacheStats: () => lanTransfer.chunkCacheStats(),
    clearLanCache: () => lanTransfer.clearChunkCache(),
    clearMemoryCache: () => keyCache.clearMemoryCache(),
    clearImageCache: () {
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
    },
  );
  final TaskCenter tasks = TaskCenter();
  late final StoreService store;
  late final NetworkPreferences network;
  late final DedicatedSteamLauncher dedicatedSteamLauncher;
  late final DedicatedSteamShortcut dedicatedSteamShortcut;
  late final StoreExtensionInstaller storeExtensions;
  late final AppHttpOverrides _httpOverrides;
  late final AchievementService achievements;
  late final SteamClientStatus steamStatus;
  final foreground = ValueNotifier<bool>(true);
  final backgroundIdle = ValueNotifier<bool>(false);
  static const backgroundIdleDelay = Duration(seconds: 15);
  Timer? _backgroundIdleTimer;
  bool _desktopVisibilityManaged = false;
  bool initialized = false;
  bool _storageMoving = false;
  bool _resumePreferences = false;
  bool _resumeMonitoring = false;
  bool _resumeLan = false;
  final installedComponentStatus =
      ValueNotifier<
        ({bool kernelLoaded, String? kernelError, bool cloudLoaded})
      >((kernelLoaded: false, kernelError: null, cloudLoaded: false));
  bool get kernelStatusLoaded => installedComponentStatus.value.kernelLoaded;
  String? get kernelStatusError => installedComponentStatus.value.kernelError;
  bool get cloudStatusLoaded => installedComponentStatus.value.cloudLoaded;
  final List<String> startupErrors = [];

  void reportStartupError(String error) {
    startupErrors.add(error);
    notifyListeners();
  }

  void setDesktopForeground(bool value) {
    _desktopVisibilityManaged = true;
    setForeground(value);
  }

  void setLifecycleForeground(bool value) {
    // A minimized Windows view may still report inactive rather than hidden.
    if (!_desktopVisibilityManaged) setForeground(value);
  }

  void setForeground(bool value) {
    if (foreground.value == value) return;
    foreground.value = value;
    _backgroundIdleTimer?.cancel();
    _backgroundIdleTimer = null;
    if (value) {
      _setBackgroundIdle(false);
    } else {
      _backgroundIdleTimer = Timer(backgroundIdleDelay, () {
        _backgroundIdleTimer = null;
        _setBackgroundIdle(true);
      });
    }
  }

  void _setBackgroundIdle(bool value) {
    if (backgroundIdle.value == value) return;
    backgroundIdle.value = value;
    library.setForeground(!value);
    steamStatus.setForeground(!value);
    preferences.setForeground(!value);
    logs.setForeground(!value);
    if (value) PaintingBinding.instance.imageCache.clear();
  }

  void _settingsChanged() {
    paths.configureBasePath(settings.storageBasePath);
    applicationLog.setCaptureEnabled(settings.appLogCaptureEnabled);
    store.language = steamLanguageFor(settings.language);
    final region = settings
        .get<String>('storeCountryCode', 'CN')
        .trim()
        .toUpperCase();
    if (RegExp(r'^[A-Z]{2}$').hasMatch(region)) {
      store.countryCode = region;
    }
    if (!_storageMoving) unawaited(_syncDedicatedLaunchConfig());
  }

  Future<void> _syncDedicatedLaunchConfig() async {
    if (kernel.installMode != KernelInstallMode.dedicatedDirectory) return;
    try {
      await dedicatedSteamLauncher.prepare(
        steamRoot: kernel.steamRoot,
        kernelRoot: kernel.installRoot,
      );
    } catch (_) {}
  }

  Future<void> initialize() async {
    await initializeCore();
    await initializeRemaining();
  }

  Future<void> initializeCore() async {
    await Directory(paths.defaultRoot).create(recursive: true);
    try {
      await settings.load();
    } catch (error) {
      startupErrors.add('Settings: $error');
    }
    paths.configureBasePath(settings.storageBasePath);
    await paths.initialize();
    applicationLog.setCaptureEnabled(settings.appLogCaptureEnabled);
    await applicationLog.initialize();
  }

  Future<void> initializeRemaining() async {
    try {
      await kernel.syncManifestConfiguration();
      if (kernel.installMode == KernelInstallMode.dedicatedDirectory &&
          await File(p.join(kernel.installRoot, 'OpenSteamTool.dll'))
              .exists()) {
        await dedicatedSteamLauncher.prepare(
          steamRoot: kernel.steamRoot,
          kernelRoot: kernel.installRoot,
        );
        await dedicatedSteamShortcut.refreshIfExists(
          appExecutable: Platform.resolvedExecutable,
          kernelRoot: kernel.installRoot,
        );
      }
    } catch (error) {
      startupErrors.add('Kernel manifest proxy: $error');
    }
    try {
      await library.scan();
      if (settings.steamPath.isEmpty && library.steamPath != null) {
        await settings.set('steamPath', library.steamPath!);
      }
    } catch (error) {
      startupErrors.add('Steam: $error');
    }
    await initializeInstalledComponents();
    try {
      await manifests.initialize();
    } catch (error) {
      startupErrors.add('Manifest sources: $error');
    }
    try {
      await tools.initialize();
    } catch (error) {
      startupErrors.add('Tools: $error');
    }
    try {
      await keyCache.load();
    } on KeyCacheConfigurationException catch (error, stack) {
      applicationLog.record(
        LogLevel.error,
        'startup',
        'Key subscriptions: $error',
        stack: stack,
      );
    } catch (error) {
      startupErrors.add('Key subscriptions: $error');
    }
    try {
      await lanTransfer.initializeIfReceiving();
    } catch (error) {
      startupErrors.add('LAN transfer: $error');
    }
    await library.startProcessMonitoring();
    steamStatus.start();
    try {
      await preferences.initialize();
    } catch (error) {
      startupErrors.add('Preferences: $error');
    }
    initialized = true;
    for (final error in startupErrors) {
      applicationLog.record(LogLevel.error, 'startup', error);
    }
    notifyListeners();
  }

  Future<void> initializeInstalledComponents() async {
    String? kernelError;
    try {
      await kernel.loadLocal();
    } catch (error) {
      kernelError = '$error';
      startupErrors.add('Kernel: $error');
    }
    installedComponentStatus.value = (
      kernelLoaded: kernelError == null,
      kernelError: kernelError,
      cloudLoaded: false,
    );
    var cloudLoaded = false;
    try {
      await cloud.refreshStatus();
      cloudLoaded = true;
    } catch (error) {
      startupErrors.add('Cloud: $error');
    }
    installedComponentStatus.value = (
      kernelLoaded: kernelError == null,
      kernelError: kernelError,
      cloudLoaded: cloudLoaded,
    );
  }

  Future<void> setStorageBasePath(String path) async {
    final previous = paths.root;
    var shortcutUpdated = false;
    paths.configureBasePath(path);
    try {
      await paths.initialize();
      if (kernel.installMode == KernelInstallMode.dedicatedDirectory) {
        await dedicatedSteamLauncher.prepare(
          steamRoot: kernel.steamRoot,
          kernelRoot: kernel.installRoot,
        );
      }
      await tools.trainers.relocateStoragePaths(previous, paths.root);
      await storeExtensions.relocateRegistration(
        p.join(previous, 'store-extension'),
      );
      if (kernel.installMode == KernelInstallMode.dedicatedDirectory) {
        await dedicatedSteamShortcut.refreshIfExists(
          appExecutable: Platform.resolvedExecutable,
          kernelRoot: kernel.installRoot,
        );
        shortcutUpdated = true;
      }
      await settings.setStorageBasePath(path);
      tasks.relocateOutputPaths(previous, paths.root);
    } catch (_) {
      final rejected = paths.root;
      paths.configureBasePath(previous);
      await tools.trainers.loadBindings();
      await storeExtensions.relocateRegistration(
        p.join(rejected, 'store-extension'),
      );
      if (shortcutUpdated) {
        await dedicatedSteamShortcut.refreshIfExists(
          appExecutable: Platform.resolvedExecutable,
          kernelRoot: kernel.installRoot,
        );
      }
      rethrow;
    }
  }

  Future<void> _pauseStorage() async {
    if (tools.multiplayer.phase != RoomPhase.idle) {
      throw StateError(
        localizationsFor(settings.language).mpEndBeforeMaintenance,
      );
    }
    if (lanTransfer.activeSessions.isNotEmpty) {
      throw StateError(
        localizationsFor(settings.language).storageChangeBlockedByTasks,
      );
    }
    _storageMoving = true;
    _resumePreferences = false;
    _resumeMonitoring = false;
    _resumeLan = false;
    lanTransfer.holdStorageEvents();
    if (kernel.installMode == KernelInstallMode.dedicatedDirectory &&
        await library.isSteamRunning()) {
      throw const SteamRunningException();
    }
    await kernel.flushFamilySharing();
    if (preferences.initialized) {
      _resumePreferences = true;
      await preferences.pauseForStorageMove();
    }
    _resumeMonitoring = library.processMonitoring;
    await library.stopProcessMonitoring();
    await _trainerLifecycle.idle;
    await cloud.pauseForStorageMove();
    if (lanTransfer.initialized) {
      _resumeLan = true;
      await lanTransfer.pauseForStorageMove();
    }
    await applicationLog.pauseForStorageMove();
    await settingsController.flush();
    await settings.flush();
  }

  Future<void> _resumeStorage() async {
    if (!_storageMoving) return;
    Object? failure;
    StackTrace? failureStack;
    Future<void> restore(Future<void> Function() action) async {
      try {
        await action();
      } catch (error, stack) {
        failure ??= error;
        failureStack ??= stack;
      }
    }

    try {
      await restore(applicationLog.reopen);
      if (initialized) await restore(kernel.loadLocal);
      await restore(cloud.resumeAfterStorageMove);
      if (_resumeLan) await restore(lanTransfer.resumeAfterStorageMove);
      if (_resumeMonitoring) await restore(library.startProcessMonitoring);
      if (_resumePreferences) await restore(preferences.resumeAfterStorageMove);
    } finally {
      lanTransfer.releaseStorageEvents();
      _storageMoving = false;
      notifyListeners();
    }
    if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
  }

  Future<void> shutdown() async {
    _backgroundIdleTimer?.cancel();
    _backgroundIdleTimer = null;
    steamStatus.stop();
    tasks.requestCancellation();
    await cloud.shutdown();
    await preferences.shutdown();
    await library.stopProcessMonitoring();
    await _trainerLifecycle.stop();
    await tools.shutdown();
    await lanTransfer.shutdown();
    await keyCache.shutdown();
    await tasks.cancelAndWait();
    await steam.stopCustomStatus();
    await achievements.close();
    logs.stop();
    await ResourceCoordinator.shared.idle;
    await settingsController.flush();
    await kernel.flushFamilySharing();
    await settings.flush();
    await applicationLog.flush();
  }

  @override
  void dispose() {
    _backgroundIdleTimer?.cancel();
    installedComponentStatus.dispose();
    backgroundIdle.dispose();
    foreground.dispose();
    logs.dispose();
    applicationLog.dispose();
    steamStatus.dispose();
    preferences.dispose();
    _trainerLifecycle.detach();
    settings.removeListener(_settingsChanged);
    patches.dispose();
    patching.dispose();
    offlinePatch.close();
    goldbergGameInfo.close();
    tools.dispose();
    lanTransfer.dispose();
    library.dispose();
    achievements.dispose();
    denuvoExtractions.dispose();
    contentSources.dispose();
    manifests.dispose();
    kernelSetup.dispose();
    steamPurification.dispose();
    kernel.dispose();
    keyCache.dispose();
    cloud.dispose();
    steam.dispose();
    store.dispose();
    network.dispose();
    tasks.dispose();
    if (HttpOverrides.current == _httpOverrides) {
      HttpOverrides.global = _httpOverrides.previous;
    }
    SettingsController.disposeForStore(settings);
    settings.dispose();
    super.dispose();
  }
}
