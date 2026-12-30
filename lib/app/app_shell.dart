import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;

import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';

import '../core/game_entry.dart';
import '../core/task_center.dart';
import '../features/tasks/progress_task_activity.dart';
import '../features/achievements/achievements_page.dart';
import '../features/cloud/cloud_page.dart';
import '../features/cloud/cloud_redirect_plugin_page.dart';
import '../features/cloud/cloud_service.dart';
import '../features/cloud/cloud_workflows.dart';
import '../features/dlc_management/lua_dlc_page.dart';
import '../features/family_sharing/family_sharing_page.dart';
import '../features/kernel/kernel_settings_page.dart';
import '../features/lan_transfer/lan_transfer_models.dart';
import '../features/lan_transfer/lan_transfer_page.dart';
import '../features/library/game_file_validation.dart';
import '../features/library/library_preferences.dart';
import '../features/multiplayer/multiplayer_page.dart';
import '../features/multiplayer/multiplayer_service.dart';
import '../features/patching/patching_page.dart';
import '../features/patching/offline_patch_page.dart';
import '../features/patching/game_patch_navigation_page.dart';
import '../features/steam_protocol/steam_account_page.dart';
import '../features/steam_protocol/steam_avatar.dart';
import '../features/steam/steam_close_action.dart';
import '../features/store/store_page.dart';
import '../features/store/store_service.dart';
import '../features/tools/tools_page.dart';
import '../features/tools/steam_extraction_pages.dart';
import '../features/tools/lua_extraction_page.dart';
import '../features/tools/online/online_pages.dart';
import '../features/content_sources/content_import_dialog.dart';
import '../features/content_sources/direct_content_entry_dialog.dart';
import '../features/content_sources/content_sources_page.dart';
import '../platform/desktop/update_service.dart';
import 'app_services.dart';
import 'app_window_header.dart';
import 'dashboard_page.dart';
import 'game_detail_page.dart';
import 'library_game_detail_page.dart';
import 'library_page.dart';
import 'settings_page.dart';
import 'task_panel.dart';
import 'widgets.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

enum _ShellTab {
  dashboard,
  library,
  store,
  achievements,
  cloud,
  familySharing,
  tools,
  settings,
  contentSources,
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.services});
  final AppServices services;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _storeActivation = OptionalMethodChannel(
    'flsteamlua/store_activation',
  );
  Future<void> _storeRequests = Future.value();
  final _navigators = List.generate(
    _ShellTab.values.length,
    (_) => GlobalKey<NavigatorState>(),
  );
  late final PageController _pages;
  late final ValueNotifier<int> _activePage;
  final _libraryRequests = ValueNotifier<int>(0);
  final _multiplayer = MultiplayerNavigation();
  late int _multiplayerTab;
  late final _pageNavigators = List.generate(
    _navigators.length,
    (index) => Navigator(
      key: _navigators[index],
      onGenerateRoute: (_) => ui.HomeRoute<void>(
        builder: (context) => ListenableBuilder(
          listenable: Listenable.merge([
            services.settings,
            services.library,
            if (index == _ShellTab.library.index) ...[
              _libraryRequests,
              services.settingsController.libraryTab,
            ],
          ]),
          builder: (_, _) => _page(index),
        ),
      ),
    ),
  );
  late int _index;
  late bool _rememberLastTab;
  int _navigationDirection = 1;
  List<int>? _pageOrder;
  int _pageSwitch = 0;
  late bool _sidebarExpanded;
  late bool _sidebarPersisted;
  final Set<String> _promptedLanOffers = {};
  final Set<String> _promptedUpdates = {};
  bool _promptedKeyCacheConfiguration = false;
  bool _steamSignatureUpdateFlow = false;
  AppServices get services => widget.services;

  @override
  void initState() {
    super.initState();
    _rememberLastTab = services.settings.rememberLastTab;
    final initial = _rememberLastTab
        ? _ShellTab.values.asNameMap()[services.settings.lastTab]
        : null;
    _index = (initial ?? _ShellTab.dashboard).index;
    _pages = PageController(initialPage: _index);
    _activePage = ValueNotifier(_index)..addListener(_saveActiveTab);
    _sidebarExpanded = services.settings.sidebarExpanded;
    _sidebarPersisted = _sidebarExpanded;
    services.addListener(_servicesChanged);
    services.keyCache.addListener(_keyCacheConfigurationChanged);
    services.settings.addListener(_settingsChanged);
    services.lanTransfer.addListener(_lanTransferChanged);
    services.preferences.addListener(_updateStateChanged);
    services.kernel.addListener(_updateStateChanged);
    services.kernel.signatureUpdates.addListener(_updateStateChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showStartupErrors();
      _keyCacheConfigurationChanged();
      _updateStateChanged();
      if (Platform.isWindows) {
        _storeActivation.setMethodCallHandler((call) async {
          if (call.method == 'pending') _handleStoreRequests();
        });
        _handleStoreRequests();
      }
    });
  }

  void _handleStoreRequests() {
    // Keep later clicks queued while the user is working through a preview.
    _storeRequests = _storeRequests
        .then((_) async {
          while (mounted) {
            final id = await _storeActivation.invokeMethod<int>('takePending');
            if (id == null || !mounted) return;
            final game = GameEntry(
              appId: id,
              name: context.l10n.appIdFallback('$id'),
            );
            await _addStoreGame(
              game,
              resolveStoreDetails: false,
              useRootNavigator: true,
            );
          }
        })
        .catchError((Object error) {
          if (mounted) appui.showAppError(context, error);
        });
  }

  void _showStartupErrors() {
    final errors = List<String>.of(services.startupErrors);
    if (errors.isEmpty) return;
    services.startupErrors.clear();
    appui.showAppFeedback(
      context,
      context.l10n.startupConfigurationIncomplete(errors.length.toString()),
      level: flapp.MessageLevel.error,
      actionState: flapp.MessageActionState(
        actionText: context.l10n.details,
        action: () => appui.AppDialogs.alert(
          context,
          title: context.l10n.startupConfiguration,
          message: errors.join('\n'),
        ),
      ),
    );
  }

  void _servicesChanged() {
    if (!mounted) return;
    _showStartupErrors();
    _keyCacheConfigurationChanged();
  }

  void _keyCacheConfigurationChanged() {
    if (!mounted ||
        _promptedKeyCacheConfiguration ||
        services.keyCache.configurationError == null) {
      return;
    }
    _promptedKeyCacheConfiguration = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || services.keyCache.configurationError == null) return;
      unawaited(_confirmKeyCacheConfigurationRemoval());
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _confirmKeyCacheConfigurationRemoval() async {
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: context.l10n.databaseSourceConfigurationIncompatible,
      message: context.l10n.databaseSourceConfigurationIncompatibleDescription,
      confirmText: context.l10n.databaseSourceConfigurationRemove,
      cancelText: context.l10n.databaseSourceConfigurationKeep,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    try {
      await services.keyCache.removeIncompatibleConfiguration();
      if (mounted) {
        appui.showAppSuccess(
          context,
          context.l10n.databaseSourceConfigurationRemoved,
        );
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  void _settingsChanged() {
    final remember = services.settings.rememberLastTab;
    if (remember != _rememberLastTab) {
      _rememberLastTab = remember;
      if (remember) _saveActiveTab();
    }
    final persisted = services.settings.sidebarExpanded;
    if (persisted == _sidebarPersisted) return;
    _sidebarPersisted = persisted;
    if (mounted) setState(() => _sidebarExpanded = persisted);
  }

  void _saveActiveTab() {
    if (_rememberLastTab) {
      final tab = _ShellTab.values[_activePage.value];
      unawaited(
        showAction(context, () => services.settings.saveLastTab(tab.name)),
      );
    }
  }

  void _lanTransferChanged() {
    if (!mounted) return;
    final offers = services.lanTransfer.offers;
    _promptedLanOffers.retainAll(offers.map((offer) => offer.bundleId));
    final pending = offers
        .where((offer) => !_promptedLanOffers.contains(offer.bundleId))
        .firstOrNull;
    if (pending == null) return;
    _promptedLanOffers.add(pending.bundleId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_openIncomingLanTransfer(pending));
    });
  }

  void _updateStateChanged() {
    if (!mounted) return;
    final appRelease = services.preferences.updateRelease;
    if (appRelease != null) {
      _notifyUpdateOnce(
        'app:${appRelease.url}',
        context.l10n.applicationUpdateAvailable(appRelease.version),
        () => unawaited(_showApplicationUpdate(appRelease)),
        context.l10n.applicationUpdates,
      );
    }
    final kernelInfo = services.kernel.updateInfo;
    if (kernelInfo?.hasUpdate == true) {
      _notifyUpdateOnce(
        'kernel:${kernelInfo!.package.repository}:${kernelInfo.package.version}',
        context.l10n.kernelUpdateNotification(kernelInfo.package.version),
        () => unawaited(_showKernelUpdate()),
        context.l10n.kernel,
      );
    }
    final cloudRelease = services.preferences.cloudPluginUpdateRelease;
    if (cloudRelease != null) {
      _notifyUpdateOnce(
        'cloud:${cloudRelease.id}',
        context.l10n.cloudPluginUpdateNotification(cloudRelease.tag),
        () => unawaited(_showCloudPluginUpdate(cloudRelease)),
        context.l10n.cloudRedirectPlugin,
      );
    }
    final signatures = services.kernel.signatureUpdates.updateInfo;
    if (signatures != null) {
      _notifyUpdateOnce(
        'signatures:${signatures.repository}:${signatures.steam.clientSha}:${signatures.steam.uiSha}',
        context.l10n.steamSignatureUpdateAvailable(
          signatures.steam.buildId ?? context.l10n.unknownVersion,
        ),
        () => unawaited(_showSteamSignatureUpdate()),
        context.l10n.updateSteamSignatures,
      );
    }
  }

  void _notifyUpdateOnce(
    String key,
    String message,
    VoidCallback action,
    String actionText,
  ) {
    if (!_promptedUpdates.add(key)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      appui.showAppFeedback(
        context,
        message,
        level: flapp.MessageLevel.warning,
        actionState: flapp.MessageActionState(
          actionText: actionText,
          action: action,
        ),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _openIncomingLanTransfer(LanTransferOffer offer) async {
    final session = await showLanTransferReceiveSheet(
      context,
      service: services.lanTransfer,
      offer: offer,
    );
    if (session == null || !mounted) return;
    _push(
      LanTransferSessionPage(
        service: services.lanTransfer,
        settings: services.settings,
        session: session,
      ),
    );
  }

  void _toggleSidebar() {
    final next = !_sidebarExpanded;
    setState(() => _sidebarExpanded = next);
    _sidebarPersisted = next;
    unawaited(services.settings.set('sidebarExpanded', next));
  }

  @override
  void dispose() {
    if (Platform.isWindows) _storeActivation.setMethodCallHandler(null);
    services.removeListener(_servicesChanged);
    services.keyCache.removeListener(_keyCacheConfigurationChanged);
    services.settings.removeListener(_settingsChanged);
    services.lanTransfer.removeListener(_lanTransferChanged);
    services.preferences.removeListener(_updateStateChanged);
    services.kernel.removeListener(_updateStateChanged);
    services.kernel.signatureUpdates.removeListener(_updateStateChanged);
    _pages.dispose();
    _activePage.dispose();
    _libraryRequests.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (_index == index) return;
    setState(() {
      _navigationDirection = index > _index ? 1 : -1;
      _index = index;
    });
    _activePage.value = index;
    unawaited(_switchPage(index));
  }

  Future<void> _switchPage(int index) async {
    final request = ++_pageSwitch;
    final page = _pages.page!.round();
    final current = _pageOrder?[page] ?? page;
    if (_pageOrder != null) {
      setState(() => _pageOrder = null);
      _pages.jumpToPage(current);
    }
    final motion = appui.AppPageMotionScope.of(context);
    if (MediaQuery.disableAnimationsOf(context) ||
        motion == appui.AppPageMotion.none ||
        motion == appui.AppPageMotion.slide) {
      _pages.jumpToPage(index);
      return;
    }
    // FlClash keeps a distant destination next to the page it replaces, so
    // pages between them are neither built nor painted during the switch.
    if ((index - current).abs() > 1) {
      final adjacent = index > current ? index - 1 : index + 1;
      setState(() {
        _pageOrder = List.generate(_navigators.length, (item) => item)
          ..[adjacent] = current
          ..[current] = adjacent;
      });
      _pages.jumpToPage(adjacent);
    }
    await _pages.animateToPage(
      index,
      duration: ui.fadeTabDuration,
      curve: ui.fadeTabCurve,
    );
    if (mounted && request == _pageSwitch && _pageOrder != null) {
      setState(() => _pageOrder = null);
    }
  }

  void _openLibrary(int tab) {
    final selected = services.settingsController.libraryTab;
    if (selected.value != tab) {
      unawaited(showAction(context, () => selected.set(tab)));
    }
    _libraryRequests.value++;
    _select(1);
  }

  Future<void> _push(Widget page, {bool useRootNavigator = false}) async =>
      (useRootNavigator
              ? Navigator.of(context, rootNavigator: true)
              : _navigators[_index].currentState!)
          .push(
            appui.buildAppPageRoute<void>(
              context: context,
              builder: (_) => page,
              reduceMotion: MediaQuery.disableAnimationsOf(context),
            ),
          );

  Widget _storeDetail(GameEntry game) => GameDetailPage(
    store: services.store,
    game: game,
    onAddGame: (selected) =>
        _addStoreGame(selected, resolveStoreDetails: false),
    onOpenGame: (context, selected) => Navigator.of(context).push(
      appui.buildAppPageRoute<void>(
        context: context,
        builder: (_) => _storeDetail(selected),
        reduceMotion: MediaQuery.disableAnimationsOf(context),
      ),
    ),
  );

  Widget _libraryDetail(GameEntry game) => LibraryGameDetailPage(
    services: services,
    game: game,
    onDestination: _destination,
  );

  void _destination(String destination, GameEntry game) {
    final target = switch (destination) {
      'achievements' => 3,
      'cloud' => 4,
      _ => -1,
    };
    if (target >= 0) {
      _push(
        target == 3
            ? AchievementsPage(
                service: services.achievements,
                library: services.library,
                steamRunningReader: services.library.isSteamRunning,
                games: services.library.games,
                steamPath: services.settings.steamPath,
                settings: services.settings,
                selectedGame: game,
                language: services.settings.language,
              )
            : CloudPage(
                service: services.cloud,
                library: services.library,
                game: game,
                games: services.library.games,
                tasks: services.tasks,
                steamProcess: services.library.processActions,
              ),
      );
    } else if (destination == 'lua_dlc_management') {
      _openLuaDlcManagement(game);
    } else if (destination == 'key_cache') {
      _openKeyCache(game);
    } else if (destination == 'patch_settings') {
      _openPatches(game);
    } else if (destination == 'lua_extraction') {
      _push(LuaExtractionPage(service: services.tools.extractions, game: game));
    } else if (destination == 'denuvo_extraction') {
      _push(
        DenuvoExtractionPage(
          service: services.denuvoExtractions,
          game: game,
          games: services.library.games,
        ),
      );
    } else if (destination == 'trainers') {
      _openTrainers(game);
    } else if (destination == 'onlinefix') {
      _openOnlineFix(game);
    } else if (destination == 'multiplayer') {
      _openMultiplayer(game);
    } else if (destination == 'manifest_sources') {
      _openManifestSources();
    }
  }

  void _settings() => _select(_ShellTab.settings.index);

  Future<void> _showApplicationUpdate(ApplicationRelease release) =>
      showApplicationUpdateFlow(
        context: context,
        services: services,
        release: release,
      );

  Future<void> _showKernelUpdate() async {
    final info = services.kernel.updateInfo;
    if (info?.hasUpdate != true || !mounted) return;
    final package = info!.package;
    if (await showKernelUpdateSheet(context, info) != true ||
        !mounted ||
        !await confirmAndStopSteam(context, services.library.processActions) ||
        !mounted) {
      return;
    }
    try {
      final result = await services.tasks.run(
        context.l10n.switchKernel,
        (task) => services.kernel.switchTo(package, context: task),
        activity: ProgressTaskActivity.update,
      );
      if (!mounted) return;
      if (!result.success) {
        appui.showAppError(context, result.message);
        return;
      }
      appui.showAppSuccess(context, result.message);
      try {
        await services.kernel.checkForUpdate();
      } catch (_) {}
    } on TaskCancelled {
      if (mounted) {
        appui.showAppFeedback(context, context.l10n.operationCancelled);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _showCloudPluginUpdate(CloudPluginRelease release) =>
      showAction(context, () async {
        final status = await services.cloud.inspectPlugin();
        final installation = await services.cloud.installedPluginMetadata();
        if (!mounted) return;
        final download = await showCloudPluginUpdateSheet(
          context,
          release: release,
          status: status,
          installation: installation,
        );
        if (download != true || !mounted) return;
        if (!await confirmCloudOperation(
              context,
              title: context.l10n.installOrUpdatePlugin,
              details: [(context.l10n.path, status.path)],
              steam: services.library.processActions,
              stopSteam: true,
              backup: status.installed,
            ) ||
            !mounted) {
          return;
        }
        await runCloudOperation(
          context,
          services.cloud,
          title: context.l10n.installOrUpdatePlugin,
          tasks: services.tasks,
          activity: ProgressTaskActivity.update,
          action: (task) =>
              services.cloud.installPlugin(context: task, release: release),
          success: context.l10n.cloudConfigurationSavedRestart,
        );
      });

  Future<void> _showSteamSignatureUpdate() async {
    final updates = services.kernel.signatureUpdates;
    if (_steamSignatureUpdateFlow ||
        updates.isUpdating ||
        updates.updateInfo == null) {
      return;
    }
    _steamSignatureUpdateFlow = true;
    try {
      if (!await confirmAndStopSteam(
            context,
            services.library.processActions,
          ) ||
          !mounted) {
        return;
      }
      final count = await services.tasks.run(
        context.l10n.updateSteamSignatures,
        (task) => updates.applyUpdate(context: task),
        activity: ProgressTaskActivity.update,
      );
      if (mounted) {
        appui.showAppSuccess(
          context,
          context.l10n.steamSignaturesUpdated(count),
        );
      }
    } on TaskCancelled {
      if (mounted) {
        appui.showAppFeedback(context, context.l10n.operationCancelled);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      _steamSignatureUpdateFlow = false;
    }
  }

  Future<void> _steamFiles() => _push(SteamFilesPage(services: services));

  void _showTasks() => showTaskPanel(
    context: context,
    sidebar: services.settings.taskPanelStyle == 'sidebar',
    tasks: services.tasks,
    onTaskPressed: (task) {
      final outputPath = task.outputPath;
      if (task.status == TaskStatus.succeeded && outputPath != null) {
        final path = outputPath;
        unawaited(_openTaskOutput(path));
        return;
      }
      final actionId = task.actionId;
      if (actionId == null) return;
      final session = services.lanTransfer.sessionForTask(actionId);
      if (session == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _push(
          LanTransferSessionPage(
            service: services.lanTransfer,
            settings: services.settings,
            session: session,
          ),
        );
      });
    },
    onCancelTask: _cancelTask,
  );

  void _cancelTask(TaskProgress task) {
    final actionId = task.actionId;
    if (actionId != null) {
      unawaited(
        showAction(context, () => services.lanTransfer.cancelTask(actionId)),
      );
    }
  }

  Future<void> _openTaskOutput(String path) async {
    try {
      final type = await FileSystemEntity.type(path);
      if (type == FileSystemEntityType.notFound) {
        if (mounted) {
          appui.showAppError(context, context.l10n.outputDirectoryDoesNotExist);
        }
        return;
      }
      if (type == FileSystemEntityType.directory) {
        await Process.start('explorer.exe', [
          Directory(path).absolute.path,
        ], mode: ProcessStartMode.detached);
      } else {
        await Process.start('explorer.exe', [
          '/select,${File(path).absolute.path}',
        ], mode: ProcessStartMode.detached);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  void _openLuaDlcManagement(GameEntry game) => _push(
    LuaDlcPage(
      game: game,
      library: services.library,
      store: services.store,
      sources: services.contentSources,
      resolver: services.contentResolver,
      tasks: services.tasks,
    ),
  );

  void _openKeyCache([GameEntry? game]) {
    if (game == null) {
      _openManifestSources();
    } else {
      _addStoreGame(game);
    }
  }

  void _openManifestSources() => _select(_ShellTab.contentSources.index);

  void _openTrainers([GameEntry? game]) => _push(
    TrainerToolsPage(
      appPaths: services.paths,
      settings: services.settings,
      tasks: services.tasks,
      game: game,
      service: services.tools.trainers,
    ),
  );

  void _openOnlineFix([GameEntry? game]) => _push(
    GamePatchDownloadPage(
      tasks: services.tasks,
      tools: services.tools.service,
      library: services.patches,
      patching: services.patching,
      initialSource: PatchAcquisitionSource.onlineFix,
      game: game,
      games: services.library.games,
    ),
  );

  void _openPatches([GameEntry? game]) => _push(
    GamePatchNavigationPage(
      game: game,
      onOpenDownloads: (game) => _push(
        GamePatchDownloadPage(
          tasks: services.tasks,
          tools: services.tools.service,
          library: services.patches,
          patching: services.patching,
          game: game,
          games: services.library.games,
        ),
      ),
      onOpenLocalPatches: (game) => _push(
        PatchManagerPage(
          paths: services.paths,
          settings: services.settings,
          tasks: services.tasks,
          tools: services.tools.service,
          library: services.patches,
          patching: services.patching,
          game: game,
          games: services.library.games,
          onVerifyFiles: _validateGameFiles,
          currentAccountReader: () async =>
              (await services.library.listAccounts())
                  .where((account) => account.mostRecent)
                  .firstOrNull,
        ),
      ),
      onOpenOfflinePatch: _openOfflinePatch,
    ),
  );

  void _openOfflinePatch(GameEntry? game) => _push(
    OfflinePatchPage(
      service: services.offlinePatch,
      infoGenerator: services.goldbergGameInfo,
      tasks: services.tasks,
      game: game,
      games: services.library.games,
      loadSteamAccounts: services.library.listAccounts,
      loadGameSteamLanguage: services.library.readGameSteamLanguage,
    ),
  );

  Future<void> _validateGameFiles(GameEntry game) => requestGameFileValidation(
    context,
    game: game,
    library: services.library,
    tasks: services.tasks,
  );

  void _openFeature(String feature) {
    switch (feature) {
      case 'content_sources':
      case 'manifests':
      case 'subscriptions':
        _openManifestSources();
      case 'key_cache':
        _openKeyCache();
      case 'trainers':
        _openTrainers();
      case 'onlinefix':
        _openOnlineFix();
      case 'kernel':
        _push(
          KernelSettingsPage(
            service: services.kernel,
            tasks: services.tasks,
            settings: services.settings,
            steamProcess: services.library.processActions,
          ),
        );
      case 'cloud':
        _select(_ShellTab.cloud.index);
      case 'family_sharing':
        _select(_ShellTab.familySharing.index);
      case 'achievements':
        _select(_ShellTab.achievements.index);
      case 'settings':
        _settings();
      default:
        _openTools();
    }
  }

  void _openTools() => _select(_ShellTab.tools.index);

  void _openMultiplayer([GameEntry? game]) {
    final multiplayer = services.tools.multiplayer;
    final hostGame = multiplayer.phase == RoomPhase.idle ? game : null;
    final existing = _multiplayer.route;
    if (existing != null && existing.isActive) {
      if (multiplayer.phase != RoomPhase.idle) {
        _select(_multiplayerTab);
        if (existing.isCurrent) {
          _multiplayer.revealRoom();
          return;
        }
      } else if (hostGame == null ||
          _multiplayerTab == _index ||
          !existing.isCurrent) {
        _select(_multiplayerTab);
        return;
      }
      existing.navigator!.removeRoute(existing);
    }
    _multiplayerTab = _index;
    _navigators[_index].currentState!.push(
      _multiplayer.buildRoute(context, multiplayer, hostGame: hostGame),
    );
  }

  Future<void> _addStoreGame(
    GameEntry game, {
    String? initialLuaSourceId,
    bool resolveStoreDetails = true,
    bool useRootNavigator = false,
  }) async {
    if (resolveStoreDetails) {
      late final StoreGameDetails resolvedDetails;
      try {
        resolvedDetails = await services.store.details(game.appId);
      } catch (error) {
        if (mounted) appui.showAppError(context, error);
        return;
      }
      if (!mounted) return;
      if (resolvedDetails.isDlc) {
        final parent = resolvedDetails.parentGame;
        if (parent == null) {
          appui.showAppError(context, context.l10n.baseGameUnavailable);
          return;
        }
        appui.showAppFeedback(context, context.l10n.dlcAddRedirectedToBaseGame);
        await _push(
          _storeDetail(parent.toGameEntry()),
          useRootNavigator: useRootNavigator,
        );
        return;
      }
      game = resolvedDetails.toGameEntry();
    }
    if (services.settings.steamPath.isEmpty) {
      await _push(
        SteamFilesPage(services: services),
        useRootNavigator: useRootNavigator,
      );
      if (!mounted || services.settings.steamPath.isEmpty) return;
    }
    if (!mounted) return;
    final result = await showContentImportDialog(
      context,
      registry: services.contentSources,
      resolver: services.contentResolver,
      importer: services.contentImporter,
      tasks: services.tasks,
      appId: game.appId,
      gameName: game.name,
      initialLuaSourceId: initialLuaSourceId,
    );
    if (result != null &&
        result.written.isNotEmpty &&
        (game.coverUrl ?? '').isNotEmpty) {
      await services.library.updateGameMetadata(
        game.appId,
        name: game.name,
        coverUrl: game.coverUrl,
      );
    }
  }

  Future<void> _directContentEntry() async {
    final selection = await showDirectContentEntryDialog(context);
    if (selection == null || !mounted) return;
    await _addStoreGame(selection.game, resolveStoreDetails: false);
  }

  Widget _page(int index) => switch (_ShellTab.values[index]) {
    _ShellTab.dashboard => DashboardPage(
      services: services,
      onNavigate: _select,
      detailBuilder: _libraryDetail,
      onSettings: _steamFiles,
      onOpenFeature: _openFeature,
      onLibraryTab: _openLibrary,
      onShowTasks: _showTasks,
    ),
    _ShellTab.library => LibraryPage(
      services: services,
      detailBuilder: _libraryDetail,
      onSettings: _steamFiles,
      onDestination: _destination,
      initialTab: services.settingsController.libraryTab.value,
      tabRequest: _libraryRequests.value,
    ),
    _ShellTab.store => StorePage(
      service: services.store,
      language: services.settings.language,
      onOpenGame: (game) => _navigators[2].currentState?.push(
        appui.buildAppPageRoute<void>(
          context: context,
          builder: (_) => _storeDetail(game),
        ),
      ),
      onAddGame: _addStoreGame,
      onDirectEntry: _directContentEntry,
    ),
    _ShellTab.achievements => AchievementsPage(
      service: services.achievements,
      library: services.library,
      steamRunningReader: services.library.isSteamRunning,
      games: services.library.games,
      steamPath: services.settings.steamPath,
      settings: services.settings,
      language: services.settings.language,
    ),
    _ShellTab.cloud => CloudPage(
      service: services.cloud,
      library: services.library,
      games: services.library.games,
      tasks: services.tasks,
      steamProcess: services.library.processActions,
    ),
    _ShellTab.familySharing => FamilySharingPage(
      kernel: services.kernel,
      games: services.library.games,
      onOpenKernel: () => _openFeature('kernel'),
    ),
    _ShellTab.tools => ToolsPage(
      appPaths: services.paths,
      settings: services.settings,
      tasks: services.tasks,
      games: services.library.games,
      controller: services.tools,
      onOpenMultiplayer: _openMultiplayer,
      onOpenPatches: _openPatches,
      lanTransfer: services.lanTransfer,
      steam: services.steam,
      denuvoExtractions: services.denuvoExtractions,
    ),
    _ShellTab.settings => SettingsPage(services: services, onOpenPage: _push),
    _ShellTab.contentSources => ContentSourcesPage(
      registry: services.contentSources,
      tasks: services.tasks,
    ),
  };

  Widget _taskFooter(double progress) {
    final count = services.tasks.runningCount;
    return _FooterButton(
      glyph: flapp.AppGlyphs.logs,
      label: context.l10n.tasks,
      progress: progress,
      compactBadgeCount: count == 0 ? null : count,
      trailing: count == 0
          ? null
          : ui.TonalChip(
              label: '$count',
              color: context.colorScheme.errorContainer,
              foregroundColor: context.colorScheme.onErrorContainer,
            ),
      onTap: _showTasks,
    );
  }

  Widget _updateFooter(double progress) => ListenableBuilder(
    listenable: Listenable.merge([
      services.preferences,
      services.kernel,
      services.kernel.signatureUpdates,
    ]),
    builder: (context, _) {
      final release = services.preferences.updateRelease;
      final kernel = services.kernel.updateInfo;
      final cloud = services.preferences.cloudPluginUpdateRelease;
      final signatures = services.kernel.signatureUpdates.updateInfo;
      final hasKernelUpdate = kernel?.hasUpdate == true;
      final count =
          (release == null ? 0 : 1) +
          (hasKernelUpdate ? 1 : 0) +
          (cloud == null ? 0 : 1) +
          (signatures == null ? 0 : 1);
      if (count == 0) return const SizedBox.shrink();
      return ui.PopupAnchor(
        popupBuilder: (_) => ui.PopupMenu(
          items: [
            if (release != null)
              ui.PopupMenuItem(
                label: context.l10n.applicationUpdateAvailable(release.version),
                glyph: flapp.AppGlyphs.export,
                onPressed: () => unawaited(_showApplicationUpdate(release)),
              ),
            if (hasKernelUpdate)
              ui.PopupMenuItem(
                label: context.l10n.kernelUpdateNotification(
                  kernel!.package.version,
                ),
                glyph: flapp.AppGlyphs.memory,
                onPressed: () => unawaited(_showKernelUpdate()),
              ),
            if (cloud != null)
              ui.PopupMenuItem(
                label: context.l10n.cloudPluginUpdateNotification(cloud.tag),
                glyph: flapp.AppGlyphs.cloudSync,
                onPressed: () => unawaited(_showCloudPluginUpdate(cloud)),
              ),
            if (signatures != null)
              ui.PopupMenuItem(
                label: context.l10n.steamSignatureUpdateAvailable(
                  signatures.steam.buildId ?? context.l10n.unknownVersion,
                ),
                subtitle: context.l10n.steamSignatureUpdateFiles(
                  signatures.files.length,
                ),
                glyph: flapp.AppGlyphs.code,
                onPressed: services.kernel.signatureUpdates.isUpdating
                    ? null
                    : () => unawaited(_showSteamSignatureUpdate()),
              ),
          ],
        ),
        targetBuilder: (open) => flapp.SidebarFooterButton(
          icon: const ui.GlyphIcon(flapp.AppGlyphs.cloudDownload, size: 20),
          label: context.l10n.availableUpdates,
          progress: progress,
          compactBadgeCount: count,
          trailing: ui.TonalChip(
            label: '$count',
            color: context.colorScheme.primaryContainer,
            foregroundColor: context.colorScheme.onPrimaryContainer,
          ),
          onTap: open,
        ),
      );
    },
  );

  Widget Function(double) _accountFooterBuilder() {
    final current = services.library.accounts
        .where((account) => account.mostRecent)
        .firstOrNull;
    final label = current == null
        ? context.l10n.steamAccount
        : current.personaName.isEmpty
        ? current.accountName
        : current.personaName;
    final avatar = SteamAvatar(
      path: current == null ? null : services.library.avatarPath(current),
      size: 20,
    );
    return (progress) => ui.PopupAnchor(
      popupBuilder: (_) => ui.PopupMenu(
        items: [
          for (final account in services.library.accounts)
            ui.PopupMenuItem(
              label: account.personaName.isEmpty
                  ? account.accountName
                  : account.personaName,
              subtitle: account.accountName,
              leading: SteamAvatar(
                path: services.library.avatarPath(account),
                size: 20,
              ),
              checked: account.mostRecent,
              subItemsOnSecondaryTap: true,
              subItems: [
                ui.PopupMenuItem(
                  label: context.l10n.launchSteamOnline,
                  glyph: flapp.AppGlyphs.wifi,
                  onPressed: () => showAction(
                    context,
                    () => services.library.switchAccount(account.accountName),
                  ),
                ),
                ui.PopupMenuItem(
                  label: context.l10n.launchSteamOffline,
                  glyph: flapp.AppGlyphs.wifiOff,
                  onPressed: () => showAction(
                    context,
                    () => services.library.switchAccount(
                      account.accountName,
                      offline: true,
                    ),
                  ),
                ),
              ],
              onPressed: () => showAction(
                context,
                () => services.library.switchAccount(account.accountName),
              ),
            ),
        ],
        footerItems: [
          ui.PopupMenuItem(
            label: context.l10n.accountManagement,
            onPressed: () =>
                _push(SteamAccountManagerPage(library: services.library)),
          ),
          ui.PopupMenuItem(
            label: context.l10n.addSteamAccount,
            onPressed: () =>
                showAction(context, () => services.library.openSteamLogin()),
          ),
        ],
      ),
      targetBuilder: (open) => flapp.SidebarFooterButton(
        icon: avatar,
        label: label,
        progress: progress,
        onTap: open,
        trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      services.settings,
      services.settingsController,
      services.library,
      services.tasks,
    ]),
    builder: (context, _) {
      final scheme = context.colorScheme;
      final expanded =
          _sidebarExpanded && MediaQuery.sizeOf(context).width >= 900;
      final destinations = [
        ui.SidebarDestination(
          glyph: flapp.AppGlyphs.dashboard,
          label: context.l10n.dashboard,
        ),
        ui.SidebarDestination(
          glyph: flapp.AppGlyphs.profiles,
          label: context.l10n.library,
        ),
        ui.SidebarDestination(
          glyph: flapp.AppGlyphs.resources,
          label: context.l10n.store,
        ),
        ui.SidebarDestination(
          glyph: flapp.AppGlyphs.star,
          label: context.l10n.achievements,
        ),
        ui.SidebarDestination(
          glyph: flapp.AppGlyphs.cloudSync,
          label: context.l10n.cloudSaves,
        ),
        ui.SidebarDestination(
          glyph: flapp.AppGlyphs.account,
          label: context.l10n.familySharing,
        ),
      ];
      return Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.digit1, control: true):
              _NavigateIntent(0),
          SingleActivator(LogicalKeyboardKey.digit2, control: true):
              _NavigateIntent(1),
          SingleActivator(LogicalKeyboardKey.digit3, control: true):
              _NavigateIntent(2),
          SingleActivator(LogicalKeyboardKey.digit4, control: true):
              _NavigateIntent(3),
          SingleActivator(LogicalKeyboardKey.digit5, control: true):
              _NavigateIntent(4),
          SingleActivator(LogicalKeyboardKey.digit6, control: true):
              _NavigateIntent(5),
        },
        child: Actions(
          actions: {
            _NavigateIntent: CallbackAction<_NavigateIntent>(
              onInvoke: (intent) {
                _select(intent.index);
                return null;
              },
            ),
          },
          child: ui.Surface(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Column(
              children: [
                AppWindowHeader(
                  services: services,
                  onOpenPage: _push,
                  onOpenMultiplayer: _openMultiplayer,
                  onCancelTask: _cancelTask,
                ),
                Expanded(
                  child: Stack(
                    children: [
                      if (services.settingsController.sidebarBlur.value)
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: const Alignment(-.8, -.85),
                                radius: 1.35,
                                colors: [
                                  scheme.primary.withValues(alpha: .12),
                                  scheme.surface,
                                ],
                              ),
                            ),
                          ),
                        ),
                      Row(
                        children: [
                          _buildSidebar(context, expanded, destinations),
                          Expanded(child: _buildPageArea(context)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _buildSidebar(
    BuildContext context,
    bool expanded,
    List<ui.SidebarDestination> destinations,
  ) {
    final scheme = context.colorScheme;
    final floating = services.settingsController.sidebarFloating.value;
    final blur = services.settingsController.sidebarBlur.value;
    final sidebarExpanded = floating ? false : expanded;
    final pageColor = ui.SurfaceLevel.page.colorOf(scheme);
    final radius = floating ? ui.AppRadius.lg : ui.AppRadius.none;
    final accountFooter = _accountFooterBuilder();
    final shape = floating
        ? ui.AppShape.lg
        : BorderDirectional(end: BorderSide(color: scheme.outlineVariant));
    Widget pane = ui.Surface(
      color: floating
          ? (blur ? pageColor.withValues(alpha: .72) : pageColor)
          : blur
          ? scheme.chromeSurface.withValues(alpha: .78)
          : scheme.chromeSurface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: ui.NavigationSidebar(
        destinations: destinations,
        selectedIndex: _index < destinations.length ? _index : -1,
        expanded: sidebarExpanded,
        onSelected: _select,
        onToggle: _toggleSidebar,
        footerBuilder: (progress) => _sidebarFooter(progress, accountFooter),
        showToggle: !floating,
        reduceMotion:
            MediaQuery.disableAnimationsOf(context) ||
            services.settingsController.tabAnimation.value == 'none',
      ),
    );
    if (blur) {
      pane = ClipRSuperellipse(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: pane,
        ),
      );
    }
    return Padding(
      key: const ValueKey('sidebar-shell'),
      padding: floating
          ? const EdgeInsetsDirectional.fromSTEB(8, 8, 8, 8)
          : EdgeInsets.zero,
      child: pane,
    );
  }

  Widget _sidebarFooter(
    double progress,
    Widget Function(double) accountFooter,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _FooterButton(
        glyph: flapp.AppGlyphs.link,
        label: context.l10n.contentSources,
        progress: progress,
        selected: _index == _ShellTab.contentSources.index,
        onTap: _openManifestSources,
      ),
      _FooterButton(
        glyph: flapp.AppGlyphs.tools,
        label: context.l10n.tools2,
        progress: progress,
        selected: _index == _ShellTab.tools.index,
        onTap: _openTools,
      ),
      _taskFooter(progress),
      _updateFooter(progress),
      _FooterButton(
        glyph: flapp.AppGlyphs.settings,
        label: context.l10n.settings,
        progress: progress,
        selected: _index == _ShellTab.settings.index,
        onTap: _settings,
      ),
      accountFooter(progress),
      const SizedBox(height: 10),
    ],
  );

  Widget _buildPageArea(BuildContext context) {
    final floating = services.settingsController.sidebarFloating.value;
    return ClipRSuperellipse(
      borderRadius: floating
          ? const BorderRadiusDirectional.only(
              topStart: Radius.circular(ui.AppCorner.xl),
              bottomStart: Radius.circular(ui.AppCorner.xl),
            ).resolve(Directionality.of(context))
          : ui.AppRadius.none,
      clipBehavior: floating ? Clip.antiAlias : Clip.none,
      child: _buildAnimatedPages(context),
    );
  }

  Widget _buildAnimatedPages(BuildContext context) {
    final motion = appui.AppPageMotionScope.of(context);
    final reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        motion == appui.AppPageMotion.none;
    return PageView.builder(
      controller: _pages,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _navigators.length,
      findChildIndexCallback: (key) {
        final index = (key as ValueKey<int>).value;
        return _pageOrder?.indexOf(index) ?? index;
      },
      itemBuilder: (context, position) {
        final index = _pageOrder?[position] ?? position;
        return ui.KeepScope(
          key: ValueKey(index),
          child: ColoredBox(
            key: ValueKey('shell-page-surface-$index'),
            color: ui.SurfaceLevel.page.colorOf(Theme.of(context).colorScheme),
            child: ClipRect(
              child: _HomeTabPage(
                controller: _pages,
                activePage: _activePage,
                index: index,
                position: position,
                slide: motion == appui.AppPageMotion.slide,
                direction: _navigationDirection,
                reduceMotion: reduceMotion,
                child: _pageNavigators[index],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HomeTabPage extends StatefulWidget {
  const _HomeTabPage({
    required this.controller,
    required this.activePage,
    required this.index,
    required this.position,
    required this.slide,
    required this.direction,
    required this.reduceMotion,
    required this.child,
  });

  final PageController controller;
  final ValueListenable<int> activePage;
  final int index;
  final int position;
  final bool slide;
  final int direction;
  final bool reduceMotion;
  final Widget child;

  @override
  State<_HomeTabPage> createState() => _HomeTabPageState();
}

class _HomeTabPageState extends State<_HomeTabPage>
    with SingleTickerProviderStateMixin {
  final _snapshot = SnapshotController();
  late final AnimationController _entrance;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      value: 1,
    );
    widget.activePage.addListener(_activePageChanged);
    _activePageChanged();
  }

  void _activePageChanged() {
    if (widget.activePage.value == widget.index &&
        widget.slide &&
        !widget.reduceMotion) {
      _entrance.forward(from: 0);
    } else {
      _entrance.value = 1;
    }
  }

  @override
  void didUpdateWidget(_HomeTabPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reduceMotion || !widget.slide) _entrance.value = 1;
  }

  @override
  void dispose() {
    widget.activePage.removeListener(_activePageChanged);
    _entrance.dispose();
    _snapshot.dispose();
    super.dispose();
  }

  double get _delta {
    final controller = widget.controller;
    if (!controller.hasClients) return 0;
    final metrics = controller.position;
    if (!metrics.hasContentDimensions || metrics.viewportDimension == 0) {
      return 0;
    }
    return (widget.position - metrics.pixels / metrics.viewportDimension).clamp(
      -1.0,
      1.0,
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: widget.activePage,
    builder: (context, selected, _) => AnimatedBuilder(
      animation: Listenable.merge([widget.controller, _entrance]),
      builder: (context, child) {
        final delta = _delta;
        _snapshot.allowSnapshotting = !widget.slide && delta.abs() > .001;
        if (widget.slide) {
          final progress = Curves.easeOutCubic.transform(_entrance.value);
          return Opacity(
            opacity: .82 + .18 * progress,
            child: Transform.translate(
              offset: Offset(18 * widget.direction * (1 - progress), 0),
              child: child,
            ),
          );
        }
        return FractionalTranslation(
          translation: Offset(-delta, 0),
          child: Opacity(opacity: 1 - delta.abs(), child: child),
        );
      },
      child: TickerMode(
        enabled: selected == widget.index,
        child: ExcludeFocus(
          excluding: selected != widget.index,
          child: _PageSizeHold(
            active: selected == widget.index,
            child: ui.PageActivityScope(
              isActive: selected == widget.index,
              child: SnapshotWidget(
                controller: _snapshot,
                mode: SnapshotMode.permissive,
                autoresize: true,
                child: ui.LiquidGlassHost(
                  enabled: ui.LiquidGlassScope.of(context),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// Adapted from FlClash KeyboardInsetHold: a retained desktop tab does not need
// window-size notifications until it becomes visible again.
class _PageSizeHold extends StatefulWidget {
  const _PageSizeHold({required this.active, required this.child});
  final bool active;
  final Widget child;
  @override
  State<_PageSizeHold> createState() => _PageSizeHoldState();
}

class _PageSizeHoldState extends State<_PageSizeHold> {
  Size? _visibleSize;
  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (widget.active || _visibleSize == null) _visibleSize = media.size;
    return MediaQuery(
      data: media.copyWith(size: _visibleSize),
      child: widget.child,
    );
  }
}

class _NavigateIntent extends Intent {
  const _NavigateIntent(this.index);
  final int index;
}

class _FooterButton extends StatelessWidget {
  const _FooterButton({
    required this.label,
    required this.glyph,
    required this.progress,
    required this.onTap,
    this.trailing,
    this.compactBadgeCount,
    this.selected = false,
  });

  final String label;
  final ui.Glyph glyph;
  final double progress;
  final VoidCallback onTap;
  final Widget? trailing;
  final int? compactBadgeCount;
  final bool selected;

  @override
  Widget build(BuildContext context) => flapp.SidebarFooterButton(
    icon: ui.GlyphIcon(glyph, size: 20),
    label: label,
    progress: progress,
    onTap: onTap,
    trailing: trailing,
    compactBadgeCount: compactBadgeCount,
    selected: selected,
    reduceMotion:
        MediaQuery.disableAnimationsOf(context) ||
        appui.AppPageMotionScope.of(context) == appui.AppPageMotion.none,
  );
}
