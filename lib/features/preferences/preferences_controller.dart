import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/app_release.dart';
import '../../core/app_paths.dart';
import '../../core/async_setting.dart';
import '../../core/release_repository.dart';
import '../../core/resource_coordinator.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';
import '../../platform/desktop/startup_registration.dart';
import '../../platform/desktop/update_service.dart';
import '../cloud/cloud_service.dart';
import '../library/library_service.dart';
import '../library/lua_directories.dart';
import '../kernel/kernel_install_paths.dart';
import '../network/network_preferences.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'settings_controller.dart';

typedef PreferencesTimerFactory = Timer Function(
  Duration interval,
  void Function(Timer timer) callback,
);
typedef PreferencesUpdateFactory = UpdateService Function(String repository);

/// App-owned preferences keep background work alive when a settings page closes.
class PreferencesController extends ChangeNotifier {
  PreferencesController({
    required this.paths,
    required this.settings,
    required this.library,
    required this.tasks,
    this.currentVersion = appVersion,
    StartupRegistration? startup,
    PreferencesTimerFactory? periodicTimer,
    PreferencesUpdateFactory? updateFactory,
    Future<void> Function()? libraryRefresh,
    this.kernelUpdateCheck,
    this.steamSignatureUpdateCheck,
    this.cloudPluginUpdateCheck,
    this.cloud,
    this.keyCacheUpdateDue,
    this.watchFiles = true,
    bool? supportsStartup,
  }) : _startup = startup ?? StartupRegistration(),
       _periodic = periodicTimer ?? Timer.periodic,
       _updateFactory =
           updateFactory ??
           ((repo) => UpdateService(
             repository: repo,
             client: NetworkHttpClient(settings: settings),
             closeClient: true,
           )),
       _libraryRefresh = libraryRefresh ?? (() => library.refresh()),
       supportsStartup = supportsStartup ?? Platform.isWindows {
    values.addListener(_emit);
    library.offlineChanges.addListener(_emit);
  }

  final AppPaths paths;
  final SettingsStore settings;
  final LibraryService library;
  final TaskCenter tasks;
  final String currentVersion;
  final bool supportsStartup;
  final bool watchFiles;
  final Future<void> Function()? kernelUpdateCheck;
  final Future<void> Function()? steamSignatureUpdateCheck;
  final Future<CloudPluginRelease?> Function()? cloudPluginUpdateCheck;
  final CloudService? cloud;
  final Future<void> Function()? keyCacheUpdateDue;
  final StartupRegistration _startup;
  final PreferencesTimerFactory _periodic;
  final PreferencesUpdateFactory _updateFactory;
  final Future<void> Function() _libraryRefresh;
  final Set<Future<void>> _background = {};
  final List<StreamSubscription<FileSystemEvent>> _watchers = [];
  final _missingWatchRoots = <String, bool>{};
  Timer? _refreshTimer;
  Timer? _updateTimer;
  Timer? _kernelUpdateTimer;
  Timer? _cloudPluginUpdateTimer;
  Timer? _keyCacheTimer;
  Timer? _fileDebounce;
  Future<void>? _refreshWork;
  Future<void>? _keyCacheWork;
  Future<ApplicationRelease?>? _updateWork;
  Future<void>? _kernelUpdateWork;
  Future<void>? _steamSignatureUpdateWork;
  Future<void>? _cloudPluginUpdateWork;
  String? _refreshSignature;
  String? _updateSignature;
  String? _updateRepository;
  String? _kernelUpdateSignature;
  String? _steamSignatureUpdateConfiguration;
  String? _cloudPluginUpdateSignature;
  String? _cloudPluginUpdateRepository;
  bool? _keyCacheEnabled;
  String? _watchSignature;
  int _watchGeneration = 0;
  bool _initialized = false;
  bool _foreground = true;
  bool _refreshPending = false;
  bool _stopping = false;
  bool _disposed = false;

  SettingsController get values => SettingsController.forStore(settings);
  final _startupResource = ResourceScope.named('startup-registration', const [
    'FlSteamLua',
  ]);
  late final startupSetting = AsyncSetting<bool?>(
    null,
    resources: [ResourceAccess.write(_startupResource)],
    save: (enabled) => tasks.run(
      localizationsFor(settings.language).setStartupRegistration,
      (_) async {
        await _startup.setEnabled(enabled!);
        return _startup.isEnabled();
      },
    ),
  )..addListener(_emit);
  AsyncSetting<bool?> get offlineSetting => library.offlineSetting;
  bool? get startupEnabled => startupSetting.confirmed;
  bool? get offlineEnabled => offlineSetting.confirmed;
  Future<void>? _platformRefresh;
  bool get isRefreshingPlatform => _platformRefresh != null;

  AsyncSetting<bool> get autoRefreshSetting =>
      values.setting('autoLibraryRefresh', true);
  AsyncSetting<int> get refreshSecondsSetting =>
      values.setting('libraryRefreshSeconds', 300);
  AsyncSetting<bool> get autoUpdateSetting =>
      values.setting('autoCheckUpdates', true);
  AsyncSetting<bool> get autoKernelUpdateSetting =>
      values.setting('autoCheckKernelUpdate', true);
  AsyncSetting<bool> get autoSteamSignatureUpdateSetting =>
      values.setting('autoCheckSteamSignatureUpdate', true);
  AsyncSetting<bool> get autoCloudPluginUpdateSetting =>
      values.setting('autoCheckCloudPluginUpdate', true);
  AsyncSetting<bool> get autoKeyCacheSetting =>
      values.setting('autoUpdateKeyCache', false);
  AsyncSetting<int> get appUpdateIntervalSetting =>
      values.setting('appUpdateIntervalSeconds', 86400);
  AsyncSetting<int> get kernelUpdateIntervalSetting =>
      values.setting('kernelUpdateIntervalSeconds', 86400);
  AsyncSetting<int> get cloudPluginUpdateIntervalSetting =>
      values.setting('cloudPluginUpdateIntervalSeconds', 86400);
  AsyncSetting<bool> get rememberLastTabSetting =>
      values.setting('rememberLastTab', false);
  ApplicationRelease? updateRelease;
  CloudPluginRelease? cloudPluginUpdateRelease;
  Object? updateError;
  DateTime? updateCheckedAt;
  Object? platformError;
  Object? backgroundError;

  bool get isCheckingUpdate => _updateWork != null;
  bool get initialized => _initialized;
  bool get autoRefresh => settings.get<bool>('autoLibraryRefresh', true);
  bool get autoUpdateCheck => settings.get<bool>('autoCheckUpdates', true);
  bool get autoKernelUpdateCheck =>
      settings.get<bool>('autoCheckKernelUpdate', true);
  bool get autoSteamSignatureUpdateCheck =>
      settings.get<bool>('autoCheckSteamSignatureUpdate', true);
  bool get autoCloudPluginUpdateCheck =>
      settings.get<bool>('autoCheckCloudPluginUpdate', true);
  bool get autoKeyCacheUpdate =>
      settings.get<bool>('autoUpdateKeyCache', false);
  int get refreshSeconds => settings.get<int>('libraryRefreshSeconds', 300);
  int get appUpdateIntervalSeconds =>
      settings.get<int>('appUpdateIntervalSeconds', 86400);
  int get kernelUpdateIntervalSeconds =>
      settings.get<int>('kernelUpdateIntervalSeconds', 86400);
  int get cloudPluginUpdateIntervalSeconds =>
      settings.get<int>('cloudPluginUpdateIntervalSeconds', 86400);
  String get _cloudPluginRepository => settings.get<String>(
    'cloudPluginRepository',
    cloudPluginDefaultRepository,
  );

  Future<void> initialize({bool runDueChecks = true}) async {
    if (_initialized) return;
    _initialized = true;
    settings.addListener(_settingsChanged);
    library.addListener(_libraryChanged);
    cloud?.pluginRevision.addListener(_cloudPluginChanged);
    cloud?.pluginReleaseChecked.addListener(_cloudPluginReleaseChecked);
    _settingsChanged(runDueChecks: runDueChecks);
    await refreshPlatformState();
  }

  Future<void> setAutoRefresh(bool enabled) =>
      autoRefreshSetting.set(enabled).then<void>((_) {});

  void setForeground(bool value) {
    if (_disposed || _foreground == value) return;
    _foreground = value;
    if (!value) {
      _fileDebounce?.cancel();
      // Reconcile when shown even if a new directory had no active watcher.
      _refreshPending = autoRefresh;
    }
    if (!_initialized || _stopping) return;
    _configureLibraryRefresh();
    _flushPendingLibraryRefresh();
  }

  Future<void> setRefreshSeconds(int seconds) {
    if (seconds < 5 || seconds > 3600) {
      throw ArgumentError.value(seconds, 'seconds', 'Use 5 to 3600 seconds');
    }
    return refreshSecondsSetting.set(seconds).then<void>((_) {});
  }

  Future<void> setAutoUpdateCheck(bool enabled) =>
      autoUpdateSetting.set(enabled).then<void>((_) {});

  Future<void> setAutoKernelUpdateCheck(bool enabled) =>
      autoKernelUpdateSetting.set(enabled).then<void>((_) {});

  Future<void> setAutoSteamSignatureUpdateCheck(bool enabled) =>
      autoSteamSignatureUpdateSetting.set(enabled).then<void>((_) {});

  Future<void> setAutoCloudPluginUpdateCheck(bool enabled) =>
      autoCloudPluginUpdateSetting.set(enabled).then<void>((_) {});

  Future<void> setAppUpdateIntervalSeconds(int seconds) {
    if (seconds < 3600 || seconds > 30 * 86400) {
      throw ArgumentError.value(seconds, 'seconds', 'Use 1 hour to 30 days');
    }
    return appUpdateIntervalSetting.set(seconds).then<void>((_) {});
  }

  Future<void> setKernelUpdateIntervalSeconds(int seconds) {
    if (seconds < 3600 || seconds > 30 * 86400) {
      throw ArgumentError.value(seconds, 'seconds', 'Use 1 hour to 30 days');
    }
    return kernelUpdateIntervalSetting.set(seconds).then<void>((_) {});
  }

  Future<void> setCloudPluginUpdateIntervalSeconds(int seconds) {
    if (seconds < 3600 || seconds > 30 * 86400) {
      throw ArgumentError.value(seconds, 'seconds', 'Use 1 hour to 30 days');
    }
    return cloudPluginUpdateIntervalSetting.set(seconds).then<void>((_) {});
  }

  Future<void> setAutoKeyCacheUpdate(bool enabled) =>
      autoKeyCacheSetting.set(enabled).then<void>((_) {});

  Future<void> setRememberLastTab(bool enabled) =>
      rememberLastTabSetting.set(enabled).then<void>((_) {});

  void _configureLibraryRefresh() {
    library.setLuaEventsActive(autoRefresh && _foreground && !_stopping);
    final refresh = '$autoRefresh:$refreshSeconds:$_foreground';
    if (_refreshSignature != refresh) {
      _refreshSignature = refresh;
      _refreshTimer?.cancel();
      _refreshTimer = autoRefresh && _foreground
          ? _periodic(
              Duration(seconds: refreshSeconds.clamp(5, 3600).toInt()),
              (_) {
                _launch(_refreshLibrary);
              },
            )
          : null;
    }
    if (!autoRefresh) {
      _refreshPending = false;
      _fileDebounce?.cancel();
    } else if (!_foreground) {
      _refreshPending = true;
    }
  }

  void _settingsChanged({bool runDueChecks = true}) {
    if (_stopping || _disposed) return;
    _configureLibraryRefresh();
    final repo = settings.releaseRepository;
    final repositoryChanged =
        _updateRepository != null && _updateRepository != repo;
    _updateRepository = repo;
    final update = '$autoUpdateCheck:$appUpdateIntervalSeconds:$repo';
    if (_updateSignature != update) {
      _updateSignature = update;
      _updateTimer?.cancel();
      _updateTimer = null;
      if (!autoUpdateCheck || repositoryChanged) {
        updateRelease = null;
        updateError = null;
        updateCheckedAt = null;
      }
      if (autoUpdateCheck && _configuredRepository(repo)) {
        final interval = Duration(seconds: appUpdateIntervalSeconds);
        if (runDueChecks) {
          _launch(
            repositoryChanged
                ? () async {
                    await checkUpdates();
                  }
                : _checkAppUpdateIfDue,
          );
        }
        _updateTimer = _periodic(interval, (_) {
          _launch(_checkAppUpdateIfDue);
        });
      }
    }
    final kernelUpdate = '$autoKernelUpdateCheck:$kernelUpdateIntervalSeconds';
    if (_kernelUpdateSignature != kernelUpdate) {
      _kernelUpdateSignature = kernelUpdate;
      _kernelUpdateTimer?.cancel();
      _kernelUpdateTimer = null;
      if (autoKernelUpdateCheck && kernelUpdateCheck != null) {
        final interval = Duration(seconds: kernelUpdateIntervalSeconds);
        if (runDueChecks) _launch(_checkKernelUpdateIfDue);
        _kernelUpdateTimer = _periodic(interval, (_) {
          _launch(_checkKernelUpdateIfDue);
        });
      }
    }
    final signatures = _steamSignatureConfiguration;
    if (_steamSignatureUpdateConfiguration != signatures) {
      _steamSignatureUpdateConfiguration = signatures;
      if (runDueChecks) _launch(_checkSteamSignatureUpdate);
    }
    final cloudRepository = _cloudPluginRepository;
    final cloudRepositoryChanged =
        _cloudPluginUpdateRepository != null &&
        _cloudPluginUpdateRepository != cloudRepository;
    _cloudPluginUpdateRepository = cloudRepository;
    final cloudPluginUpdate =
        '$autoCloudPluginUpdateCheck:$cloudPluginUpdateIntervalSeconds:$cloudRepository';
    if (_cloudPluginUpdateSignature != cloudPluginUpdate) {
      _cloudPluginUpdateSignature = cloudPluginUpdate;
      _cloudPluginUpdateTimer?.cancel();
      _cloudPluginUpdateTimer = null;
      if (cloudRepositoryChanged) {
        cloudPluginUpdateRelease = null;
      }
      if (autoCloudPluginUpdateCheck && cloudPluginUpdateCheck != null) {
        final interval = Duration(seconds: cloudPluginUpdateIntervalSeconds);
        if (runDueChecks) {
          _launch(
            () => _checkCloudPluginUpdateIfDue(force: cloudRepositoryChanged),
          );
        }
        _cloudPluginUpdateTimer = _periodic(interval, (_) {
          _launch(_checkCloudPluginUpdateIfDue);
        });
      }
    }
    if (_keyCacheEnabled != autoKeyCacheUpdate) {
      _keyCacheEnabled = autoKeyCacheUpdate;
      _keyCacheTimer?.cancel();
      _keyCacheTimer = null;
      if (autoKeyCacheUpdate && keyCacheUpdateDue != null) {
        if (runDueChecks) _launch(_updateKeyCache);
        _keyCacheTimer = _periodic(const Duration(hours: 1), (_) {
          _launch(_updateKeyCache);
        });
      }
    }
    _configureWatchers();
    _flushPendingLibraryRefresh();
    _emit();
  }

  static bool _configuredRepository(String repository) =>
      ReleaseRepository.tryParse(repository) != null;

  void _libraryChanged() {
    if (_stopping || _disposed) return;
    _configureWatchers();
    _flushPendingLibraryRefresh();
  }

  void _flushPendingLibraryRefresh() {
    if (_foreground &&
        _refreshPending &&
        !library.isScanning &&
        _refreshWork == null &&
        !(_fileDebounce?.isActive ?? false)) {
      _launch(() => _refreshLibrary(full: false));
    }
  }

  void _configureWatchers() {
    if (!watchFiles) return;
    final targets = <String, bool>{};
    if (autoRefresh) {
      final root = settings.steamPath.isNotEmpty
          ? settings.steamPath
          : library.steamPath;
      if (root != null && root.isNotEmpty) {
        targets[p.join(root, 'config')] = false;
        targets[p.join(root, 'steamapps')] = false;
        for (final path in LuaDirectories(
          root,
          configRoot: kernelInstallRootOf(settings),
        ).loadOrder) {
          targets[path] = true;
        }
        targets[root] = false;
      }
      for (final game in library.games) {
        if (game.libraryPath != null) {
          targets[p.join(game.libraryPath!, 'steamapps')] = false;
        }
      }
    }
    final signature = targets.entries
        .map((e) => '${e.key}:${e.value}')
        .join('|');
    final appeared = _missingWatchRoots.entries
        .where(
          (entry) =>
              targets.containsKey(entry.key) &&
              Directory(entry.key).existsSync(),
        )
        .toList();
    if (signature == _watchSignature && appeared.isEmpty) return;
    for (final entry in appeared) {
      _missingWatchRoots.remove(entry.key);
    }
    _watchSignature = signature;
    final generation = ++_watchGeneration;
    _launch(() async {
      await _replaceWatchers(targets, generation);
      if (_stopping || _disposed || generation != _watchGeneration) return;
      for (final entry in appeared.where((entry) => entry.value)) {
        await library.reconcileLuaDirectory(entry.key);
      }
    });
  }

  Future<void> _replaceWatchers(
    Map<String, bool> targets,
    int generation,
  ) async {
    final old = List.of(_watchers);
    _watchers.clear();
    for (final watcher in old) {
      await watcher.cancel();
    }
    final missing = <String, bool>{};
    for (final target in targets.entries) {
      if (_stopping || _disposed || generation != _watchGeneration) return;
      final directory = Directory(target.key);
      if (!await directory.exists()) {
        missing[target.key] = target.value;
        continue;
      }
      if (_stopping || _disposed || generation != _watchGeneration) return;
      _watchers.add(
        directory
            .watch(recursive: target.value)
            .listen(
              _fileChanged,
              onError: (Object error) {
                backgroundError = error;
                _watchSignature = null;
                _scheduleLibraryRefresh();
                _emit();
              },
            ),
      );
    }
    if (generation == _watchGeneration) {
      _missingWatchRoots
        ..clear()
        ..addAll(missing);
    }
  }

  void _fileChanged(FileSystemEvent event) {
    if (_stopping || !autoRefresh) return;
    if (event.isDirectory) {
      if (event is FileSystemCreateEvent &&
          _missingWatchRoots.keys.any(
            (root) => LuaDirectories.samePath(root, event.path),
          )) {
        _configureWatchers();
      }
      return;
    }
    final paths = [
      event.path,
      if (event is FileSystemMoveEvent && event.destination != null)
        event.destination!,
    ];
    library.handleLuaFileEvent(event);
    var full = false;
    for (final path in paths) {
      final name = p.basename(path).toLowerCase();
      if (RegExp(r'^appmanifest_\d+\.acf$').hasMatch(name) ||
          name == 'libraryfolders.vdf' ||
          name.endsWith('.toml')) {
        full = true;
      }
    }
    if (full) _scheduleLibraryRefresh();
  }

  void _scheduleLibraryRefresh() {
    if (_stopping || _disposed || !autoRefresh) return;
    _refreshPending = true;
    _fileDebounce?.cancel();
    if (!_foreground) return;
    _fileDebounce = Timer(const Duration(milliseconds: 500), () {
      _fileDebounce = null;
      _launch(() => _refreshLibrary(full: false));
    });
  }

  Future<void> _refreshLibrary({bool full = true}) {
    if (_stopping || _disposed || !autoRefresh) return Future.value();
    if (_refreshWork case final work?) return work;
    if (!_foreground || library.isScanning) {
      if (full) _refreshPending = true;
      return Future.value();
    }
    final fullRefresh = full || _refreshPending;
    if (!fullRefresh) return Future.value();
    _refreshPending = false;
    _fileDebounce?.cancel();
    _fileDebounce = null;
    return _refreshWork = _libraryRefresh().whenComplete(() {
      _refreshWork = null;
      // Retry missing directories when a library or Lua folder is created later.
      if (fullRefresh) _watchSignature = null;
      if (!_stopping && !_disposed) {
        _configureWatchers();
        _flushPendingLibraryRefresh();
      }
    });
  }

  Future<void> _updateKeyCache() {
    if (_stopping || !autoKeyCacheUpdate || keyCacheUpdateDue == null) {
      return Future.value();
    }
    return _keyCacheWork ??= keyCacheUpdateDue!().whenComplete(() {
      _keyCacheWork = null;
    });
  }

  Future<File> downloadApplicationUpdate(ApplicationRelease release) async {
    final service = _updateFactory(settings.releaseRepository);
    try {
      return await tasks.run(
        localizationsFor(settings.language).downloadApplicationUpdate,
        (task) => service.downloadRelease(
          release,
          paths.directory('downloads/updates'),
          task: task,
        ),
        activity: ProgressTaskActivity.update,
      );
    } finally {
      service.dispose();
    }
  }

  Future<ApplicationRelease?> checkUpdates() {
    if (_stopping) return Future.value();
    if (_updateWork != null) return _updateWork!;
    final repository = settings.releaseRepository;
    if (!_configuredRepository(repository)) {
      return Future.error(
        StateError(
          localizationsFor(settings.language)
              .configureTheReleaseRepositoryForThisFlutterApplicationFirst,
        ),
      );
    }
    updateError = null;
    _updateWork = _checkUpdates(repository).whenComplete(() {
      _updateWork = null;
      _emit();
      final currentRepository = settings.releaseRepository;
      if (!_stopping &&
          autoUpdateCheck &&
          currentRepository != repository &&
          _configuredRepository(currentRepository)) {
        _launch(() async {
          await checkUpdates();
        });
      }
    });
    _emit();
    return _updateWork!;
  }

  Future<void> _checkAppUpdateIfDue() async {
    if (_stopping ||
        !autoUpdateCheck ||
        !_configuredRepository(settings.releaseRepository) ||
        !_checkDue(
          'appUpdateLastCheckAt',
          Duration(seconds: appUpdateIntervalSeconds),
        )) {
      return;
    }
    await checkUpdates();
  }

  Future<void> _checkKernelUpdateIfDue() {
    if (_stopping ||
        !autoKernelUpdateCheck ||
        kernelUpdateCheck == null ||
        !_checkDue(
          'kernelUpdateLastCheckAt',
          Duration(seconds: kernelUpdateIntervalSeconds),
        )) {
      return Future.value();
    }
    return _kernelUpdateWork ??= _runKernelUpdateCheck().whenComplete(() {
      _kernelUpdateWork = null;
    });
  }

  Future<void> _runKernelUpdateCheck() async {
    try {
      await kernelUpdateCheck!();
    } finally {
      await settings.set(
        'kernelUpdateLastCheckAt',
        DateTime.now().toUtc().toIso8601String(),
      );
    }
  }

  String get _steamSignatureConfiguration => [
    autoSteamSignatureUpdateCheck,
    settings.steamPath,
    paths.root,
    settings.get<String>('kernelInstallMode', 'steamDirectory'),
    settings.get<String>('kernelTomlRepository', ''),
    settings.get<String>('kernelTomlChannel', 'main'),
    settings.get<String>('kernelTomlChannelMode', 'directory'),
  ].join('\u0000');

  Future<void> _checkSteamSignatureUpdate() {
    if (_stopping ||
        !autoSteamSignatureUpdateCheck ||
        steamSignatureUpdateCheck == null) {
      return Future.value();
    }
    final configuration = _steamSignatureConfiguration;
    return _steamSignatureUpdateWork ??= steamSignatureUpdateCheck!()
        .whenComplete(() {
          _steamSignatureUpdateWork = null;
          if (!_stopping && configuration != _steamSignatureConfiguration) {
            _launch(_checkSteamSignatureUpdate);
          }
        });
  }

  Future<void> _checkCloudPluginUpdateIfDue({bool force = false}) {
    if (_stopping ||
        !autoCloudPluginUpdateCheck ||
        cloudPluginUpdateCheck == null ||
        (!force &&
            !_checkDue(
              'cloudPluginUpdateLastCheckAt',
              Duration(seconds: cloudPluginUpdateIntervalSeconds),
            ))) {
      return Future.value();
    }
    final repository = _cloudPluginRepository;
    return _cloudPluginUpdateWork ??= _runCloudPluginUpdateCheck(repository)
        .whenComplete(() {
          _cloudPluginUpdateWork = null;
          if (!_stopping &&
              autoCloudPluginUpdateCheck &&
              _cloudPluginRepository != repository) {
            _launch(() => _checkCloudPluginUpdateIfDue(force: true));
          }
        });
  }

  Future<void> _runCloudPluginUpdateCheck(String repository) async {
    final checked = cloud?.pluginReleaseChecked.value;
    try {
      final release = await cloudPluginUpdateCheck!();
      if (identical(checked, cloud?.pluginReleaseChecked.value)) {
        await _updateCloudPluginCandidate(release, repository, automatic: true);
      }
    } finally {
      if (_cloudPluginRepository == repository) {
        await settings.set(
          'cloudPluginUpdateLastCheckAt',
          DateTime.now().toUtc().toIso8601String(),
        );
      }
    }
  }

  Future<void> _updateCloudPluginCandidate(
    CloudPluginRelease? release,
    String repository, {
    bool onlyIfUnchanged = false,
    bool automatic = false,
  }) async {
    final previous = cloudPluginUpdateRelease;
    final service = cloud;
    final checked = service?.pluginReleaseChecked.value;
    while (!_stopping &&
        (!automatic || autoCloudPluginUpdateCheck) &&
        _cloudPluginRepository == repository) {
      final revision = service?.pluginRevision.value;
      final available =
          release != null &&
          (service == null || await service.pluginUpdateAvailable(release));
      if (_stopping ||
          automatic && !autoCloudPluginUpdateCheck ||
          _cloudPluginRepository != repository ||
          !identical(checked, service?.pluginReleaseChecked.value)) {
        return;
      }
      // Installation may finish while the local version is being inspected.
      if (revision != service?.pluginRevision.value) continue;
      if (onlyIfUnchanged && !identical(cloudPluginUpdateRelease, previous)) {
        return;
      }
      final candidate = available ? release : null;
      if (!identical(candidate, cloudPluginUpdateRelease)) {
        cloudPluginUpdateRelease = candidate;
        _emit();
      }
      return;
    }
  }

  void _cloudPluginReleaseChecked() {
    final release = cloud?.pluginReleaseChecked.value;
    if (release == null) return;
    _launch(
      () => _updateCloudPluginCandidate(release, release.repository.value),
    );
  }

  void _cloudPluginChanged() {
    var release = cloudPluginUpdateRelease;
    final latest = cloud?.latestPluginRelease;
    if (latest != null &&
        (release == null || compareVersions(latest.tag, release.tag) > 0)) {
      release = latest;
    }
    if (release == null) return;
    final candidate = release;
    _launch(
      () => _updateCloudPluginCandidate(
        candidate,
        candidate.repository.value,
        onlyIfUnchanged: true,
      ),
    );
  }

  Future<ApplicationRelease?> _checkUpdates(String repository) async {
    final service = _updateFactory(repository);
    try {
      final release = await tasks.run(
        localizationsFor(settings.language).checkApplicationUpdates,
        (_) => service.checkLatest(currentVersion),
      );
      if (settings.releaseRepository == repository) {
        updateRelease = release;
        updateCheckedAt = DateTime.now();
        updateError = null;
      }
      return release;
    } catch (error) {
      if (settings.releaseRepository == repository) {
        updateError = error;
      }
      rethrow;
    } finally {
      try {
        if (settings.releaseRepository == repository) {
          await settings.set(
            'appUpdateLastCheckAt',
            DateTime.now().toUtc().toIso8601String(),
          );
        }
      } finally {
        service.dispose();
      }
    }
  }

  bool _checkDue(String key, Duration interval) {
    final value = settings.get<String>(key, '');
    final checkedAt = DateTime.tryParse(value)?.toUtc();
    if (checkedAt == null) return true;
    final elapsed = DateTime.now().toUtc().difference(checkedAt);
    return elapsed.isNegative || elapsed >= interval;
  }

  Future<void> refreshPlatformState() {
    if (_platformRefresh case final work?) return work;
    final work = _readPlatformState().whenComplete(() {
      _platformRefresh = null;
      _emit();
    });
    _platformRefresh = work;
    _emit();
    return work;
  }

  Future<void> _readPlatformState() async {
    platformError = null;
    final errors = <String>[];
    if (supportsStartup) {
      try {
        await ResourceCoordinator.shared.run(
          [ResourceAccess.read(_startupResource)],
          () async =>
              startupSetting.acceptConfirmed(await _startup.isEnabled()),
        );
      } catch (error) {
        startupSetting.acceptConfirmed(null);
        errors.add('$error');
      }
    }
    try {
      await library.refreshOfflineMode();
    } catch (error) {
      offlineSetting.acceptConfirmed(null);
      errors.add('$error');
    }
    platformError = errors.isEmpty ? null : errors.join('\n');
    _emit();
  }

  Future<void> setStartupEnabled(bool enabled) async {
    if (!supportsStartup) throw UnsupportedError('Startup requires Windows');
    await startupSetting.set(enabled);
  }

  Future<void> setOfflineMode(bool enabled) async {
    await tasks.run(localizationsFor(settings.language).setSteamOfflineMode, (
      _,
    ) async {
      await library.setOfflineMode(enabled);
    });
  }

  void _launch(Future<void> Function() action) {
    if (_stopping || _disposed) return;
    late final Future<void> work;
    work = Future<void>.sync(action)
        .catchError((Object error) {
          backgroundError = error;
          _emit();
        })
        .whenComplete(() {
          _background.remove(work);
        });
    _background.add(work);
  }

  void _stop() {
    if (_stopping) return;
    _stopping = true;
    if (_initialized) {
      settings.removeListener(_settingsChanged);
      library.removeListener(_libraryChanged);
      cloud?.pluginRevision.removeListener(_cloudPluginChanged);
      cloud?.pluginReleaseChecked.removeListener(_cloudPluginReleaseChecked);
    }
    _refreshTimer?.cancel();
    _updateTimer?.cancel();
    _kernelUpdateTimer?.cancel();
    _cloudPluginUpdateTimer?.cancel();
    _keyCacheTimer?.cancel();
    _fileDebounce?.cancel();
    library.setLuaEventsActive(false);
    _watchGeneration++;
  }

  Future<void> shutdown() async {
    _stop();
    await values.flush();
    final watchers = List.of(_watchers);
    _watchers.clear();
    for (final watcher in watchers) {
      await watcher.cancel();
    }
    await Future.wait(List.of(_background));
    try {
      await _updateWork;
    } catch (_) {
      /* State and task retain errors. */
    }
    try {
      await _kernelUpdateWork;
    } catch (_) {
      /* Kernel service retains the update state and error. */
    }
    try {
      await _steamSignatureUpdateWork;
    } catch (_) {
      /* Background state and task retain errors. */
    }
    try {
      await _cloudPluginUpdateWork;
    } catch (_) {
      /* Background state and task retain errors. */
    }
    try {
      await _refreshWork;
    } catch (_) {
      /* Background state retains errors. */
    }
    try {
      await _keyCacheWork;
    } catch (_) {
      /* Background state retains errors. */
    }
  }

  Future<void> pauseForStorageMove() => shutdown();

  Future<void> resumeAfterStorageMove() async {
    _stopping = false;
    _initialized = false;
    _refreshSignature = null;
    _updateSignature = null;
    _kernelUpdateSignature = null;
    _steamSignatureUpdateConfiguration = null;
    _cloudPluginUpdateSignature = null;
    _keyCacheEnabled = null;
    _watchSignature = null;
    await initialize(runDueChecks: false);
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _stop();
    _disposed = true;
    values.removeListener(_emit);
    library.offlineChanges.removeListener(_emit);
    startupSetting.dispose();
    for (final watcher in _watchers) {
      unawaited(watcher.cancel());
    }
    _watchers.clear();
    super.dispose();
  }
}
