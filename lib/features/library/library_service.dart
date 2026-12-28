import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';
import 'package:win32/win32.dart'
    show
        FILE_ATTRIBUTE_READONLY,
        GetFileAttributes,
        GetLastError,
        SetFileAttributes,
        WindowsException;
import 'package:win32_registry/win32_registry.dart';

import '../../core/app_paths.dart';
import '../../core/async_setting.dart';
import '../../core/game_entry.dart';
import '../../core/game_launch_mode.dart';
import '../../core/resource_coordinator.dart';
import '../../core/settings_store.dart';
import '../../core/steam_process_actions.dart';
import '../../core/task_center.dart';
import '../../platform/desktop/folder_launcher.dart';
import '../../platform/windows/dedicated_steam_launcher.dart';
import '../../platform/windows/registry_editor.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../kernel/kernel_install_paths.dart';
import '../kernel/kernel_models.dart';
import '../patching/offline_patch_backup.dart';
import '../patching/offline_patch_service.dart';
import '../patching/patching_service.dart' show TemporaryGoldbergPatch;
import 'kv1.dart';
import 'file_recovery.dart';
import 'game_launch_command.dart';
import 'game_versions.dart';
import 'local_steam_data.dart';
import 'lua_directories.dart';
import 'lua_resources.dart';
import 'manifest_pins.dart';
import 'process_observer.dart';
import 'steam_update_config.dart';
import 'steam_update_controller.dart';

export 'steam_update_config.dart' show SteamUpdateControlSettings;
export 'steam_update_controller.dart' show SteamUpdateControlController;
export 'manifest_pins.dart';

typedef LibraryProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments,
);
typedef LibraryProcessStarter = Future<void> Function(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
});
typedef LibraryUriOpener = Future<bool> Function(Uri uri);
typedef LibraryAutoLoginWriter = Future<void> Function(String accountName);
typedef SteamRegistryReadyReader = bool Function();
typedef LibraryGameStarter = Future<Process> Function(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
  Map<String, String>? environment,
  bool runInShell,
});

typedef _LuaState = ({String path, bool enabled, bool versionPinned});
typedef _LuaLocation = ({
  String root,
  List<String> directories,
  String storageRoot,
});

class SteamLocalAccount {
  const SteamLocalAccount({
    required this.steamId,
    required this.accountName,
    required this.personaName,
    this.mostRecent = false,
    this.avatarPath,
  });
  final String steamId;
  final String accountName;
  final String personaName;
  final bool mostRecent;
  final String? avatarPath;

  String get accountId =>
      (BigInt.parse(steamId) - BigInt.from(76561197960265728)).toString();
}

class ImportResult {
  ImportResult({
    required this.written,
    required this.skipped,
    required this.errors,
  });
  final List<String> written;
  final List<String> skipped;
  final Map<String, String> errors;
  bool get succeeded => errors.isEmpty;
}

class _GameSession {
  _GameSession(this.process, this.executablePath, this.lanPatch);
  final Process process;
  final String executablePath;
  final TemporaryGoldbergPatch? lanPatch;
  late final Future<void> finished;
}

class _PendingLuaValidation {
  _PendingLuaValidation(this.before, this.after);
  final LuaManifestPins before;
  LuaManifestPins after;
  final result = Completer<LuaValidationResult>();
  var revision = 0;
  TaskContext? task;
}

/// Local Steam installation and Lua files share one AppID-indexed catalogue.
class LibraryService extends ChangeNotifier {
  LibraryService({
    required this.paths,
    required this.settings,
    this.offlinePatch,
    LibraryProcessRunner? processRunner,
    LibraryProcessStarter? processStarter,
    LibraryGameStarter? gameStarter,
    LibraryUriOpener? uriOpener,
    LibraryAutoLoginWriter? autoLoginWriter,
    ProcessSnapshotReader? processSnapshotReader,
    ObservedProcessStopper? observedProcessStopper,
    DedicatedSteamLauncher? dedicatedLauncher,
    String? dedicatedRoot,
    SteamRegistryReadyReader? steamRegistryReadyReader,
    Future<void> Function(Duration)? steamReadyDelay,
    Duration? steamReadyTimeout,
    Future<void> Function(Duration)? validationDelay,
    Future<bool> Function()? canApplyManifestOverrides,
  }) : _run = processRunner ?? _runProcess,
       _startSteamProcess = processStarter ?? _startDetached,
       _startGameProcess = gameStarter ?? _startGameProcessDefault,
       _open = uriOpener ?? _openUri,
       _writeAutoLogin = autoLoginWriter ?? _writeAutoLoginUser,
       _readProcesses = processSnapshotReader ?? readRunningProcesses,
       _stopObserved = observedProcessStopper ?? stopObservedProcess,
       _steamRegistryReady =
           steamRegistryReadyReader ?? _steamRegistryReadyFromWindows,
       _steamReadyDelay = steamReadyDelay ?? Future<void>.delayed,
       _steamReadyTimeout = steamReadyTimeout ?? const Duration(seconds: 60),
       _validationDelay = validationDelay ?? Future<void>.delayed,
       _canApplyManifestOverrides =
           canApplyManifestOverrides ?? (() async => true),
       _dedicatedRoot = dedicatedRoot == null
           ? null
           : p.normalize(p.absolute(dedicatedRoot)),
       _dedicatedLauncher =
           dedicatedLauncher ??
           DedicatedSteamLauncher(executable: Platform.resolvedExecutable);

  final AppPaths paths;
  late final FileRecoveryStore fileRecovery = FileRecoveryStore(paths: paths);
  final LocalSteamDataReader localSteamData = LocalSteamDataReader();
  final SettingsStore settings;
  final OfflinePatchService? offlinePatch;
  final LibraryProcessRunner _run;
  final LibraryProcessStarter _startSteamProcess;
  final LibraryGameStarter _startGameProcess;
  final LibraryUriOpener _open;
  final LibraryAutoLoginWriter _writeAutoLogin;
  final ProcessSnapshotReader _readProcesses;
  final ObservedProcessStopper _stopObserved;
  final SteamRegistryReadyReader _steamRegistryReady;
  final Future<void> Function(Duration) _steamReadyDelay;
  final Duration _steamReadyTimeout;
  final Future<void> Function(Duration) _validationDelay;
  final Future<bool> Function() _canApplyManifestOverrides;
  final Map<int, _PendingLuaValidation> _pendingLuaValidations = {};
  final Map<int, Future<void>> _validationRequests = {};
  final String? _dedicatedRoot;
  final DedicatedSteamLauncher _dedicatedLauncher;
  List<GameEntry> _games = [];
  List<SteamLocalAccount> _accounts = [];
  List<String> _warnings = [];
  String? _steamPath;
  final Map<int, _GameSession> _sessions = {};
  final _launching = <int>{};
  final _pendingLan = <int, TemporaryGoldbergPatch>{};
  final _lanWarnings = <int, String>{};
  Map<int, List<RunningProcess>> _observedProcesses = {};
  Map<int, String> _monitoredExecutables = {};
  Timer? _processTimer;
  bool _processMonitoring = false;
  bool _foreground = true;
  Duration _processInterval = const Duration(seconds: 2);
  Duration? _scheduledProcessInterval;
  Future<void>? _processRefresh;
  String? _processWarning;
  Object? _processError;
  Future<void> _recordWrite = Future.value();
  bool _disposed = false;
  Future<void>? _scanWork;
  Future<void> _catalogueWork = Future.value();
  final ResourceCoordinator operations = ResourceCoordinator.shared;
  final _luaStateChanges = ChangeNotifier();
  late final Listenable luaChanges = Listenable.merge([
    operations,
    _luaStateChanges,
  ]);
  final _luaEnabled = <(String, int), AsyncSetting<bool>>{};
  final _luaLocationKey = Object();
  final _luaDirty = <int>{};
  Future<void>? _luaReconciliation;
  Timer? _luaEventTimer;
  bool _luaEventsActive = true;
  Object? luaReconciliationError;

  String get _configuredLuaRoot => LuaResources.rootOf(
    settings,
    dedicatedRoot: _dedicatedRoot,
    detectedSteam: _steamPath,
  );

  String get _luaRoot =>
      (Zone.current[_luaLocationKey] as _LuaLocation?)?.root ??
      _configuredLuaRoot;

  _LuaLocation _luaLocation([String? root]) {
    final selected = root ?? _luaRoot;
    final held = Zone.current[_luaLocationKey] as _LuaLocation?;
    if (held?.root == selected) return held!;
    return (
      root: selected,
      storageRoot: paths.root,
      directories:
          (selected == _configuredLuaRoot
                  ? _luaDirectories(_steamPath ?? settings.steamPath)
                  : LuaDirectories(
                      _steamPath ?? settings.steamPath,
                      configRoot: selected,
                    ))
              .loadOrder,
    );
  }

  ResourceScope luaResource(int appId) => LuaResources.app(_luaRoot, appId);

  bool luaBusy(int appId) => operations.hasPending(luaResource(appId));

  Iterable<ResourceAccess> luaResources(
    Iterable<int> appIds, {
    bool readOnly = false,
  }) => _luaClaims(_luaLocation(), appIds, readOnly: readOnly);

  Iterable<ResourceAccess> _luaClaims(
    _LuaLocation location,
    Iterable<int> appIds, {
    bool readOnly = false,
  }) {
    final root = location.root;
    final roots = location.directories;
    return [
      for (final appId in appIds.toSet()) ...[
        if (readOnly)
          ResourceAccess.read(LuaResources.app(root, appId))
        else
          ResourceAccess.write(LuaResources.app(root, appId)),
        for (final path in {
          for (final directory in roots) ...[
            p.join(directory, '$appId.lua'),
            p.join(directory, 'Disable', '$appId.lua'),
          ],
          for (final game
              in root == _configuredLuaRoot ? games : const <GameEntry>[])
            if (game.appId == appId && game.luaPath != null) ...[
              game.luaPath!,
              game.luaEnabled
                  ? p.join(
                      p.dirname(game.luaPath!),
                      'Disable',
                      p.basename(game.luaPath!),
                    )
                  : p.join(
                      p.dirname(p.dirname(game.luaPath!)),
                      p.basename(game.luaPath!),
                    ),
            ],
        })
          if (readOnly)
            ResourceAccess.read(ResourceScope.file(path))
          else
            ResourceAccess.write(ResourceScope.file(path)),
      ],
    ];
  }

  AsyncSetting<bool> luaEnabledState(int appId) => _luaEnabled.putIfAbsent(
    (_luaRoot, appId),
    () {
      final root = _luaRoot;
      final confirmed =
          games.where((game) => game.appId == appId).firstOrNull?.luaEnabled ??
          true;
      final state = AsyncSetting<bool>.prepared(
        confirmed,
        coordinator: operations,
        prepare: (enabled) {
          final location = _luaLocation(root);
          return (
            resources: _luaClaims(location, [appId]),
            commit: () async {
              _checkLuaLocation(location);
              await runZoned(
                () => persistLuaEnabled(appId, enabled),
                zoneValues: {_luaLocationKey: location},
              );
              if (root == _configuredLuaRoot) {
                return games
                        .where((game) => game.appId == appId)
                        .firstOrNull
                        ?.luaEnabled ??
                    enabled;
              }
              return _readLuaStates(
                    location.directories,
                    appIds: {appId},
                  ).$1[appId]?.enabled ??
                  enabled;
            },
          );
        },
      );
      state.addListener(_emitLuaState);
      return state;
    },
  );

  Future<T> withLuaResources<T>(
    Iterable<int> appIds,
    Future<T> Function() action, {
    bool readOnly = false,
    Iterable<ResourceAccess> resources = const [],
  }) {
    final location =
        Zone.current[_luaLocationKey] as _LuaLocation? ?? _luaLocation();
    return operations.run(
      [..._luaClaims(location, appIds, readOnly: readOnly), ...resources],
      () => runZoned(() {
        _checkLuaLocation(location);
        return action();
      }, zoneValues: {_luaLocationKey: location}),
    );
  }

  void _checkLuaLocation(_LuaLocation location) {
    if (!LuaDirectories.samePath(location.storageRoot, paths.root)) {
      throw StateError(
        localizationsFor(settings.language).kernelInstallationChanged,
      );
    }
  }

  void _emitLuaState() {
    if (!_disposed) {
      operations.publish(
        () => runZoned(
          _luaStateChanges.notifyListeners,
          zoneValues: {_luaLocationKey: null},
        ),
      );
    }
  }

  @override
  void notifyListeners() => operations.publish(
    () => runZoned(super.notifyListeners, zoneValues: {_luaLocationKey: null}),
  );
  static final _manifestPin = RegExp(
    r'^\s*setManifestid\s*\(',
    caseSensitive: false,
    multiLine: true,
  );

  late final SteamProcessActions processActions = SteamProcessActions(
    isRunning: isSteamRunning,
    start: startSteam,
    stop: stopSteam,
    restart: restartSteam,
  );

  List<GameEntry> get games => List.unmodifiable(_games);
  List<SteamLocalAccount> get accounts => List.unmodifiable(_accounts);
  List<String> get warnings => List.unmodifiable([
    ..._lanWarnings.values,
    ..._warnings,
    ?_processWarning,
    ?luaReconciliationError?.toString(),
  ]);
  String? get steamPath => _steamPath;
  bool get isScanning => _scanning;
  bool _scanning = false;

  Map<int, String> get runningExecutables => {
    for (final entry in _observedProcesses.entries)
      if (entry.value.isNotEmpty) entry.key: entry.value.first.executablePath,
    for (final entry in _sessions.entries)
      entry.key: entry.value.executablePath,
  };

  bool isExecutableRunning(int appId, String path) {
    final key = _executableKey(path);
    return _sessions[appId] != null &&
            _executableKey(_sessions[appId]!.executablePath) == key ||
        (_observedProcesses[appId] ?? const <RunningProcess>[]).any(
          (process) => _executableKey(process.executablePath) == key,
        );
  }

  void setMonitoredExecutables(Map<int, String> executables) {
    _monitoredExecutables = Map.of(executables);
    _scheduleProcessMonitoring();
  }

  Future<void> startProcessMonitoring({
    Duration interval = const Duration(seconds: 2),
  }) async {
    if (_disposed) return;
    _processMonitoring = true;
    _processInterval = interval;
    _processTimer?.cancel();
    await refreshRunningProcesses();
    if (_disposed || !_processMonitoring) return;
    _scheduleProcessMonitoring();
  }

  bool get processMonitoring => _processMonitoring;

  void setForeground(bool value) {
    if (_disposed || _foreground == value) return;
    _foreground = value;
    if (!_processMonitoring) return;
    _scheduleProcessMonitoring();
    if (value) unawaited(refreshRunningProcesses());
  }

  Duration get _monitorInterval =>
      !_foreground &&
          _sessions.isEmpty &&
          _observedProcesses.isEmpty &&
          _monitoredExecutables.isEmpty
      ? const Duration(seconds: 10)
      : _processInterval;

  void _scheduleProcessMonitoring() {
    if (_disposed || !_processMonitoring) return;
    final interval = _monitorInterval;
    if (_processTimer?.isActive == true &&
        _scheduledProcessInterval == interval) {
      return;
    }
    _processTimer?.cancel();
    _scheduledProcessInterval = interval;
    _processTimer = Timer.periodic(interval, (_) {
      unawaited(refreshRunningProcesses());
    });
  }

  Future<void> stopProcessMonitoring() async {
    _processMonitoring = false;
    _processTimer?.cancel();
    _processTimer = null;
    await _processRefresh;
  }

  Future<void> refreshRunningProcesses() {
    if (_disposed) return Future.value();
    return _processRefresh ??= _refreshRunningProcesses().whenComplete(() {
      _processRefresh = null;
    });
  }

  Future<void> _refreshRunningProcesses() async {
    final previousWarning = _processWarning;
    final pending = _pendingLan.values.toList();
    var changed = false;
    try {
      final processes = await _readProcesses();
      if (_disposed) return;
      final targets = <String, Set<int>>{};
      void target(int appId, String path) {
        targets.putIfAbsent(_executableKey(path), () => {}).add(appId);
      }

      for (final game in _games) {
        if (game.isInstalled && game.executablePath != null) {
          target(game.appId, game.executablePath!);
        }
      }
      for (final entry in _monitoredExecutables.entries) {
        target(entry.key, entry.value);
      }
      for (final patch in pending) {
        // A launcher may have handed the game to another executable.
        final running = processes.where(
          (process) => p.isWithin(patch.directory, process.executablePath),
        );
        if (running.isNotEmpty) {
          for (final process in running) {
            target(patch.appId, process.executablePath);
          }
          continue;
        }
        try {
          await patch.restore();
          _lanWarnings.remove(patch.appId);
        } on OfflinePatchBackupException catch (error) {
          _lanWarnings[patch.appId] =
              '${localizationsFor(settings.language).gameLaunchLanRestoreFailed} (${patch.appId}) ${error.details}';
        }
        _pendingLan.remove(patch.appId);
        changed = true;
      }
      final observed = <int, List<RunningProcess>>{};
      for (final process in processes) {
        final ids = targets[_executableKey(process.executablePath)];
        if (ids == null) continue;
        for (final id in ids) {
          observed.putIfAbsent(id, () => []).add(process);
        }
      }
      if (!_sameObservedProcesses(observed)) {
        _observedProcesses = observed;
        changed = true;
      }
      _processWarning = null;
      _processError = null;
      changed = _syncRunningState() || changed;
    } catch (error) {
      // A failed snapshot must not make live games appear to have exited.
      if (!_disposed) {
        _processWarning = 'Game process detection: $error';
        _processError = error;
      }
    }
    if (_disposed) return;
    _scheduleProcessMonitoring();
    if (changed || previousWarning != _processWarning) _emit();
  }

  bool _sameObservedProcesses(Map<int, List<RunningProcess>> observed) {
    if (observed.length != _observedProcesses.length) return false;
    for (final entry in observed.entries) {
      final previous = _observedProcesses[entry.key];
      if (previous == null || previous.length != entry.value.length) {
        return false;
      }
      for (final process in entry.value) {
        if (!previous.any(
          (value) =>
              value.pid == process.pid &&
              _executableKey(value.executablePath) ==
                  _executableKey(process.executablePath),
        )) {
          return false;
        }
      }
    }
    return true;
  }

  static String _executableKey(String path) =>
      p.normalize(p.absolute(path)).toLowerCase();

  bool _syncRunningState() {
    final running = {...runningExecutables.keys, ..._pendingLan.keys};
    List<GameEntry>? updated;
    for (var index = 0; index < _games.length; index++) {
      final game = _games[index];
      final isRunning = running.contains(game.appId);
      if (game.isRunning == isRunning) continue;
      updated ??= List.of(_games);
      updated[index] = game.copyWith(isRunning: isRunning);
    }
    if (updated == null) return false;
    _games = updated;
    return true;
  }

  static Future<ProcessResult> _runProcess(String command, List<String> args) =>
      Process.run(command, args, stdoutEncoding: null, stderrEncoding: utf8);
  static Future<void> _startDetached(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) async {
    await Process.start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      mode: ProcessStartMode.detached,
    );
  }

  static Future<Process> _startGameProcessDefault(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    Map<String, String>? environment,
    bool runInShell = false,
  }) => Process.start(
    executable,
    arguments,
    workingDirectory: workingDirectory,
    environment: environment,
    runInShell: runInShell,
  );

  static Future<bool> _openUri(Uri uri) => uri.scheme == 'file'
      ? openFolder(uri.toFilePath(windows: Platform.isWindows))
      : launchUrl(uri, mode: LaunchMode.externalApplication);

  static bool _steamRegistryReadyFromWindows() {
    if (!Platform.isWindows) return false;
    RegistryKey? key;
    try {
      key = Registry.openPath(
        RegistryHive.currentUser,
        path: r'Software\Valve\Steam\ActiveProcess',
        desiredAccessRights: AccessRights.readOnly,
      );
      final pid = key.getIntValue('pid');
      final activeUser = key.getIntValue('ActiveUser');
      return pid != null && pid > 0 && activeUser != null && activeUser != 0;
    } on WindowsException {
      return false;
    } finally {
      key?.close();
    }
  }

  static Future<void> _writeAutoLoginUser(String accountName) async {
    final key = Registry.openPath(
      RegistryHive.currentUser,
      path: r'Software\Valve\Steam',
      desiredAccessRights: AccessRights.writeOnly,
    );
    try {
      key.createValue(RegistryValue.string('AutoLoginUser', accountName));
    } finally {
      key.close();
    }
  }

  Future<String?> detectSteamPath() async {
    final custom = settings.steamPath.trim();
    if (custom.isNotEmpty) {
      if (!await Directory(custom).exists()) {
        throw FileSystemException(
          'Configured Steam directory does not exist',
          custom,
        );
      }
      return _steamPath = p.normalize(p.absolute(custom));
    }
    if (Platform.isWindows) {
      for (final query in [
        (RegistryHive.currentUser, r'Software\Valve\Steam', 'SteamPath'),
        (
          RegistryHive.localMachine,
          r'SOFTWARE\WOW6432Node\Valve\Steam',
          'InstallPath',
        ),
        (RegistryHive.localMachine, r'SOFTWARE\Valve\Steam', 'InstallPath'),
      ]) {
        try {
          final key = Registry.openPath(query.$1, path: query.$2);
          final String? path;
          try {
            path = key.getStringValue(query.$3);
          } finally {
            key.close();
          }
          if (path != null && await File(p.join(path, 'steam.exe')).exists()) {
            return _steamPath = p.normalize(path);
          }
        } on WindowsException {
          // An installation may only be registered in one of these hives.
        }
      }
    }
    for (final candidate in [
      p.join(
        Platform.environment['ProgramFiles(x86)'] ?? r'C:\Program Files (x86)',
        'Steam',
      ),
      p.join(
        Platform.environment['ProgramFiles'] ?? r'C:\Program Files',
        'Steam',
      ),
      r'D:\Steam',
      r'E:\Steam',
    ]) {
      if (await File(p.join(candidate, 'steam.exe')).exists()) {
        return _steamPath = candidate;
      }
    }
    return _steamPath = null;
  }

  Future<void> refresh({TaskContext? context}) => scan(context: context);

  Future<void> scan({TaskContext? context}) {
    if (_scanWork case final work?) return work;
    return _scanWork = _queueCatalogue(() => _scan(context));
  }

  Future<void> _queueCatalogue(Future<void> Function() action) {
    final work = _catalogueWork.then((_) => action());
    _catalogueWork = work.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return work;
  }

  Future<void> _scan(TaskContext? context) async {
    _scanning = true;
    _emit();
    try {
      context?.checkCancelled();
      final root = await detectSteamPath();
      if (root == null) {
        _games = [];
        _accounts = [];
        _warnings = [];
        return;
      }
      context?.report('Reading Steam libraries');
      final luaRoot = _configuredLuaRoot;
      final luaRoots = _luaDirectories(root).loadOrder;
      final appRoot = paths.root;
      final result = await _scanInIsolate(root, luaRoots, appRoot);
      context?.checkCancelled();
      if (luaRoot != _configuredLuaRoot) return;
      _warnings = result.$2;
      _games = result.$1
          .map(
            (game) => game.copyWith(
              isRunning: runningExecutables.containsKey(game.appId),
            ),
          )
          .toList();
      _confirmLuaStates();
      _accounts = await listAccounts();
      await _resumeLanPatches();
      if (_processTimer != null || _pendingLan.isNotEmpty) {
        await refreshRunningProcesses();
      }
      context?.report('Found ${_games.length} games', 1);
    } finally {
      _scanWork = null;
      _scanning = false;
      _emit();
    }
  }

  static Future<(List<GameEntry>, List<String>)> _scanInIsolate(
    String root,
    List<String> luaRoots,
    String appRoot,
  ) => Isolate.run(() => _scanLocal(root, luaRoots, appRoot));

  static (List<GameEntry>, List<String>) _scanLocal(
    String root,
    List<String> luaRoots,
    String appRoot,
  ) {
    final warnings = <String>[];
    final records = _readRecordsSync(p.join(appRoot, 'data', 'library.json'));
    final steamPlaytime = _readSteamPlaytimeSync(root, warnings);
    final libraries = <String>[root];
    final folders = File(p.join(root, 'steamapps', 'libraryfolders.vdf'));
    if (folders.existsSync()) {
      try {
        final parsed = Kv1.parse(folders.readAsStringSync());
        final listing = _mapValue(parsed, 'libraryfolders') ?? parsed;
        for (final entry in listing.entries) {
          if (int.tryParse(entry.key) == null) continue;
          final value = entry.value;
          final library = value is Map
              ? _stringValue(value, 'path')
              : value.toString();
          if (library.isNotEmpty &&
              !libraries.any(
                (existing) =>
                    p.equals(existing.toLowerCase(), library.toLowerCase()),
              )) {
            libraries.add(library);
          }
        }
      } on FormatException catch (error) {
        warnings.add('${folders.path}: $error');
      }
    }
    final games = <int, GameEntry>{};
    for (final library in libraries) {
      final steamapps = Directory(p.join(library, 'steamapps'));
      if (!steamapps.existsSync()) continue;
      try {
        for (final file
            in steamapps.listSync(followLinks: false).whereType<File>()) {
          if (!RegExp(
            r'^appmanifest_\d+\.acf$',
            caseSensitive: false,
          ).hasMatch(p.basename(file.path))) {
            continue;
          }
          try {
            final parsed = Kv1.parse(file.readAsStringSync());
            final state = _mapValue(parsed, 'AppState');
            if (state == null) throw const FormatException('Missing AppState');
            final id =
                int.tryParse(_stringValue(state, 'appid')) ??
                int.tryParse(
                  RegExp(r'\d+').firstMatch(p.basename(file.path))?.group(0) ??
                      '',
                );
            if (id == null || id <= 0) {
              throw const FormatException('Invalid AppID');
            }
            final name = _stringValue(state, 'name');
            if (name.toLowerCase().contains(
              'steamworks common redistributables',
            )) {
              continue;
            }
            final installName = _stringValue(state, 'installdir');
            final common = p.join(library, 'steamapps', 'common');
            final install = installName.isEmpty
                ? null
                : _safeChild(common, installName);
            final exists = install != null && Directory(install).existsSync();
            final flags = int.tryParse(_stringValue(state, 'StateFlags')) ?? 0;
            final local = records['$id'] is Map
                ? records['$id'] as Map
                : const <String, Object?>{};
            final steam = steamPlaytime[id];
            final game = GameEntry(
              appId: id,
              name:
                  local['name']?.toString() ??
                  (name.isEmpty ? 'App $id' : name),
              coverUrl: local['coverUrl']?.toString(),
              installPath: install,
              libraryPath: library,
              executablePath: exists ? _findExecutable(install) : null,
              isInstalled: exists && (flags == 0 || flags & 4 != 0),
              ownership: GameOwnership.unknown,
              isFavorite: local['favorite'] == true,
              playtimeMinutes: steam?.minutes,
              sizeOnDisk: int.tryParse(_stringValue(state, 'SizeOnDisk')) ?? 0,
              lastPlayed: steam?.lastPlayed,
            );
            final existing = games[id];
            if (existing == null || !existing.isInstalled && game.isInstalled) {
              games[id] = game;
            }
          } on FormatException catch (error) {
            warnings.add('${file.path}: $error');
          } on FileSystemException catch (error) {
            warnings.add('${file.path}: ${error.message}');
          }
        }
      } on FileSystemException catch (error) {
        warnings.add('${steamapps.path}: ${error.message}');
      }
    }
    final lua = _readLuaStates(luaRoots);
    warnings.addAll(lua.$2);
    for (final entry in lua.$1.entries) {
      final appId = entry.key;
      final state = entry.value;
      final local = records['$appId'] is Map
          ? records['$appId'] as Map
          : const <String, Object?>{};
      games[appId] =
          games[appId]?.copyWith(
            luaPath: state.path,
            luaEnabled: state.enabled,
            versionPinned: state.versionPinned,
          ) ??
          GameEntry(
            appId: appId,
            name: local['name']?.toString() ?? 'App $appId',
            coverUrl: local['coverUrl']?.toString(),
            luaPath: state.path,
            luaEnabled: state.enabled,
            versionPinned: state.versionPinned,
            isFavorite: local['favorite'] == true,
            playtimeMinutes: steamPlaytime[appId]?.minutes,
            lastPlayed: steamPlaytime[appId]?.lastPlayed,
          );
    }
    final sorted = games.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return (sorted, warnings);
  }

  Future<void> setFavorite(int appId, bool favorite) async {
    final game = _game(appId);
    await _updateRecord(appId, {'name': game.name, 'favorite': favorite});
    _replace(game.copyWith(isFavorite: favorite));
  }

  Future<void> updateGameMetadata(
    int appId, {
    required String name,
    String? coverUrl,
  }) async {
    final game = _game(appId);
    await _updateRecord(appId, {'name': name, 'coverUrl': ?coverUrl});
    _replace(game.copyWith(name: name, coverUrl: coverUrl));
  }

  Future<String> readLua(int appId) => withLuaResources(
    [appId],
    () => _luaFile(appId).readAsString(),
    readOnly: true,
  );

  Future<String> readLuaDownloadCommands(int appId) async {
    final pins = LuaManifestPins.parse(await readLua(appId));
    return pins.values.entries
        .map((entry) => 'download_depot $appId ${entry.key} ${entry.value}')
        .join('\n');
  }

  Future<LuaValidationResult> saveLua(int appId, String content) =>
      transformLua(appId, (_) => content, recoveryOperation: 'luaEdit');

  Future<LuaValidationResult> transformLua(
    int appId,
    String Function(String content) transform, {
    String? recoveryOperation,
  }) async {
    final (before, after) = await withLuaResources([appId], () async {
      final file = _luaFile(appId);
      final before = await file.readAsString();
      final after = transform(before);
      if (recoveryOperation != null) {
        await fileRecovery.capture(
          file,
          operation: recoveryOperation,
          appId: appId,
        );
      }
      await _atomicWrite(file, utf8.encode(after));
      await refreshLuaApps([appId]);
      return (before, after);
    });
    return requestValidationAfterLuaChange(appId, before, after);
  }

  Future<LuaValidationResult> requestValidationAfterLuaChange(
    int appId,
    String? before,
    String after, {
    TaskContext? task,
  }) async {
    const notNeeded = LuaValidationResult(LuaValidationStatus.notNeeded);
    if (_disposed || task?.isCancelled == true) return notNeeded;
    final previous = LuaManifestPins.parse(before ?? '');
    final current = LuaManifestPins.parse(after);
    final game = games.where((game) => game.appId == appId).firstOrNull;
    if (game == null || !game.isInstalled || !game.hasLua || !game.luaEnabled) {
      return notNeeded;
    }
    final pending = _pendingLuaValidations[appId];
    if (pending != null) {
      pending.revision++;
      pending.task = task;
      pending.after = current;
      return pending.result.future;
    }
    if (!current.addsOrChanges(previous)) return notNeeded;
    final request = _PendingLuaValidation(previous, current)..task = task;
    _pendingLuaValidations[appId] = request;
    unawaited(_requestLuaValidation(appId, request));
    return request.result.future;
  }

  Future<void> _requestLuaValidation(
    int appId,
    _PendingLuaValidation pending,
  ) async {
    var outcome = const LuaValidationResult(LuaValidationStatus.notNeeded);
    var lastTarget = pending.before;
    try {
      while (true) {
        final revision = pending.revision;
        // The kernel waits 500 ms after its last file event before Lua reload.
        await _validationDelay(const Duration(seconds: 1));
        if (_disposed || pending.task?.isCancelled == true) break;
        if (revision != pending.revision) continue;
        if (!pending.after.addsOrChanges(lastTarget)) break;
        final game = games.where((game) => game.appId == appId).firstOrNull;
        if (game == null ||
            !game.isInstalled ||
            !game.hasLua ||
            !game.luaEnabled) {
          break;
        }
        if (!await _canApplyManifestOverrides()) {
          outcome = const LuaValidationResult(
            LuaValidationStatus.skippedKernelUnavailable,
          );
          break;
        }
        if (_disposed || pending.task?.isCancelled == true) break;
        if (revision != pending.revision) continue;
        final requestedTarget = pending.after;
        await validateGameFiles(appId);
        outcome = const LuaValidationResult(LuaValidationStatus.requested);
        lastTarget = requestedTarget;
        if (revision == pending.revision) break;
      }
    } on GameValidationUnavailable catch (error) {
      outcome = LuaValidationResult(
        error == GameValidationUnavailable.running
            ? LuaValidationStatus.skippedRunning
            : LuaValidationStatus.notNeeded,
      );
    } catch (error) {
      outcome = LuaValidationResult(LuaValidationStatus.failed, error: error);
    } finally {
      _pendingLuaValidations.remove(appId);
      pending.result.complete(outcome);
    }
  }

  File _luaFile(int appId) {
    final path = _game(appId).luaPath;
    if (path == null) throw StateError('No Lua file for App $appId');
    return File(path);
  }

  Future<void> openLuaDirectory({int? appId}) async {
    final directory = appId == null
        ? _luaDirectories(await _requireSteam()).read().first
        : p.dirname(_luaFile(appId).path);
    await Directory(directory).create(recursive: true);
    if (!await _open(Uri.directory(directory, windows: Platform.isWindows))) {
      throw StateError('Cannot open Lua directory');
    }
  }

  Future<ImportResult> exportLua(
    Iterable<int> appIds,
    String directory, {
    bool overwrite = false,
    TaskContext? context,
  }) async {
    final target = Directory(directory);
    await target.create(recursive: true);
    final written = <String>[];
    final skipped = <String>[];
    final errors = <String, String>{};
    for (final id in appIds.toSet()) {
      context?.checkCancelled();
      try {
        final destination = File(p.join(target.path, '$id.lua'));
        final bytes = await withLuaResources([id], () async {
          final source = _luaFile(id);
          if (p.equals(p.absolute(source.path), p.absolute(destination.path))) {
            return null;
          }
          return source.readAsBytes();
        }, readOnly: true);
        if (bytes == null || !overwrite && await destination.exists()) {
          skipped.add(destination.path);
          continue;
        }
        await operations.run(
          [ResourceAccess.write(ResourceScope.file(destination.path))],
          () async {
            if (!overwrite && await destination.exists()) {
              skipped.add(destination.path);
              return;
            }
            await _atomicWrite(destination, bytes);
            written.add(destination.path);
          },
        );
        context?.report('Exported $id.lua');
      } catch (error) {
        errors['$id'] = '$error';
      }
    }
    return ImportResult(written: written, skipped: skipped, errors: errors);
  }

  Future<void> toggleLua(int appId, bool enabled) async {
    await luaEnabledState(appId).set(enabled);
  }

  @protected
  Future<void> persistLuaEnabled(int appId, bool enabled) async {
    final game = _game(appId);
    if (game.luaEnabled == enabled) return;
    await _moveLua(game, enabled);
    await refreshLuaApps([appId]);
  }

  Future<void> refreshLuaApps(Iterable<int> appIds) {
    final location = Zone.current[_luaLocationKey] as _LuaLocation?;
    if (location != null && location.root != _configuredLuaRoot) {
      return Future.value();
    }
    _luaDirty.addAll(appIds);
    if (_luaDirty.isEmpty) return Future.value();
    return _luaReconciliation ??= _drainLuaReconciliation();
  }

  Future<void> _drainLuaReconciliation() async {
    try {
      while (_luaDirty.isNotEmpty) {
        final ids = Set.of(_luaDirty);
        _luaDirty.clear();
        try {
          await _queueCatalogue(() => _refreshLuaApps(ids));
        } catch (_) {
          _luaDirty.addAll(ids);
          rethrow;
        }
      }
      if (luaReconciliationError != null) {
        luaReconciliationError = null;
        _emitLuaState();
      }
    } finally {
      _luaReconciliation = null;
    }
  }

  bool handleLuaFileEvent(FileSystemEvent event) {
    if (event.isDirectory) return false;
    final paths = [
      event.path,
      if (event is FileSystemMoveEvent && event.destination != null)
        event.destination!,
    ];
    final ids = <int>{};
    for (final path in paths) {
      if (p.extension(path).toLowerCase() != '.lua') continue;
      final id = int.tryParse(p.basenameWithoutExtension(path));
      if (id != null && id > 0) ids.add(id);
    }
    if (ids.isEmpty) return false;
    _luaDirty.addAll(ids);
    _scheduleLuaReconciliation();
    return true;
  }

  void setLuaEventsActive(bool active) {
    _luaEventsActive = active;
    if (active) {
      if (_luaDirty.isNotEmpty) _scheduleLuaReconciliation();
    } else {
      _luaEventTimer?.cancel();
      _luaEventTimer = null;
    }
  }

  void _scheduleLuaReconciliation() {
    _luaEventTimer?.cancel();
    if (!_luaEventsActive || _disposed) return;
    _luaEventTimer = Timer(const Duration(milliseconds: 500), () {
      _luaEventTimer = null;
      unawaited(
        flushLuaEvents().catchError((Object error) {
          luaReconciliationError = error;
          _emitLuaState();
        }),
      );
    });
  }

  Future<void> flushLuaEvents() {
    _luaEventTimer?.cancel();
    _luaEventTimer = null;
    return refreshLuaApps(Set.of(_luaDirty));
  }

  Future<void> reconcileLuaDirectory(String path) async {
    final ids = <int>{};
    for (final directory in [
      Directory(path),
      Directory(p.join(path, 'Disable')),
    ]) {
      if (!await directory.exists()) continue;
      await for (final file in directory.list(followLinks: false)) {
        if (file is! File || p.extension(file.path).toLowerCase() != '.lua') {
          continue;
        }
        final id = int.tryParse(p.basenameWithoutExtension(file.path));
        if (id != null && id > 0) ids.add(id);
      }
    }
    _luaDirty.addAll(ids);
    _scheduleLuaReconciliation();
  }

  Future<void> _refreshLuaApps(Set<int> appIds) async {
    final luaRoot = _configuredLuaRoot;
    final location = Zone.current[_luaLocationKey] as _LuaLocation?;
    final roots = location?.root == luaRoot
        ? location!.directories
        : _luaDirectories(await _requireSteam()).loadOrder;
    final appRoot = paths.root;
    final (states, records, warnings) = await Isolate.run(() {
      final result = _readLuaStates(roots, appIds: appIds);
      return (
        result.$1,
        _readRecordsSync(p.join(appRoot, 'data', 'library.json')),
        result.$2,
      );
    });
    if (luaRoot != _configuredLuaRoot) return;
    var changed = false;
    for (final warning in warnings) {
      if (_warnings.contains(warning)) continue;
      _warnings.add(warning);
      changed = true;
    }
    final next = List.of(_games);
    var added = false;
    for (final appId in appIds) {
      final index = next.indexWhere((game) => game.appId == appId);
      final existing = index < 0 ? null : next[index];
      final state = states[appId];
      if (state == null) {
        if (existing == null || !existing.hasLua) continue;
        if (existing.libraryPath == null) {
          next.removeAt(index);
        } else {
          next[index] = existing.clearLua();
        }
      } else if (existing == null) {
        final local = records['$appId'] is Map
            ? records['$appId'] as Map
            : const <String, Object?>{};
        next.add(
          GameEntry(
            appId: appId,
            name: local['name']?.toString() ?? 'App $appId',
            coverUrl: local['coverUrl']?.toString(),
            isFavorite: local['favorite'] == true,
            luaPath: state.path,
            luaEnabled: state.enabled,
            versionPinned: state.versionPinned,
            isRunning: runningExecutables.containsKey(appId),
          ),
        );
        added = true;
      } else {
        if (existing.luaPath == state.path &&
            existing.luaEnabled == state.enabled &&
            existing.versionPinned == state.versionPinned) {
          continue;
        }
        next[index] = existing.copyWith(
          luaPath: state.path,
          luaEnabled: state.enabled,
          versionPinned: state.versionPinned,
        );
      }
      changed = true;
    }
    if (!changed) return;
    if (added) {
      next.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    _games = next;
    _confirmLuaStates();
    _emit();
  }

  void _confirmLuaStates() {
    for (final entry in _luaEnabled.entries) {
      if (entry.key.$1 != _luaRoot) continue;
      final game = _games
          .where((game) => game.appId == entry.key.$2)
          .firstOrNull;
      if (game != null) entry.value.acceptConfirmed(game.luaEnabled);
    }
  }

  static (Map<int, _LuaState>, List<String>) _readLuaStates(
    List<String> roots, {
    Set<int>? appIds,
  }) {
    final selected = <int, _LuaState>{};
    final warnings = <String>[];
    for (final root in roots.reversed) {
      final directory = Directory(root);
      if (!directory.existsSync()) continue;
      try {
        for (final file in [
          ...directory.listSync(followLinks: false).whereType<File>(),
          if (Directory(p.join(root, 'Disable')).existsSync())
            ...Directory(p.join(root, 'Disable'))
                .listSync(followLinks: false)
                .whereType<File>(),
        ]) {
          if (p.extension(file.path).toLowerCase() != '.lua') continue;
          final appId = int.tryParse(p.basenameWithoutExtension(file.path));
          if (appId == null ||
              appId <= 0 ||
              appIds != null && !appIds.contains(appId)) {
            continue;
          }
          final enabled = !p
              .split(p.relative(file.path, from: root))
              .any((part) => part.toLowerCase() == 'disable');
          var versionPinned = false;
          try {
            versionPinned = _manifestPin.hasMatch(file.readAsStringSync());
          } on FileSystemException catch (error) {
            warnings.add('${file.path}: ${error.message}');
          } on FormatException catch (error) {
            warnings.add('${file.path}: $error');
          }
          final previous = selected[appId];
          if (previous != null && previous.enabled) {
            if (enabled && versionPinned && !previous.versionPinned) {
              selected[appId] = (
                path: previous.path,
                enabled: true,
                versionPinned: true,
              );
            }
            continue;
          }
          selected[appId] = (
            path: file.path,
            enabled: enabled,
            versionPinned: versionPinned,
          );
        }
      } on FileSystemException catch (error) {
        warnings.add('${directory.path}: ${error.message}');
      }
    }
    return (selected, warnings);
  }

  Future<void> _moveLua(GameEntry game, bool enabled) async {
    final source = game.luaPath;
    if (source == null) throw StateError('No Lua file for App ${game.appId}');
    if (game.luaEnabled == enabled) return;
    // Scanned files are directly under their root or its Disable directory.
    final parent = p.dirname(source);
    final root = game.luaEnabled ? parent : p.dirname(parent);
    final target = enabled
        ? p.join(root, p.basename(source))
        : p.join(root, 'Disable', p.basename(source));
    if (await File(target).exists()) {
      throw FileSystemException(
        'Destination already contains a Lua file',
        target,
      );
    }
    await Directory(p.dirname(target)).create(recursive: true);
    await File(source).rename(target);
  }

  Future<ImportResult> setLuaEnabled(
    Iterable<int> appIds,
    bool enabled, {
    TaskContext? context,
  }) async {
    final written = <String>[];
    final errors = <String, String>{};
    await Future.wait([
      for (final id in appIds.toSet())
        () async {
          context?.checkCancelled();
          final path = games
              .where((game) => game.appId == id)
              .firstOrNull
              ?.luaPath;
          try {
            await toggleLua(id, enabled);
            if (path != null) written.add(path);
            context?.report('Updated $id.lua');
          } catch (error) {
            errors['$id'] = '$error';
          }
        }(),
    ]);
    return ImportResult(written: written, skipped: const [], errors: errors);
  }

  Future<ImportResult> deleteLuaFiles(
    Iterable<int> appIds, {
    TaskContext? context,
  }) => _batchLua(appIds, (game) async {
    final source = _luaFile(game.appId);
    await source.delete();
  }, context: context);

  Future<ImportResult> _batchLua(
    Iterable<int> appIds,
    Future<void> Function(GameEntry game) action, {
    TaskContext? context,
  }) async {
    final written = <String>[];
    final errors = <String, String>{};
    final ids = appIds.toSet();
    await Future.wait([
      for (final id in ids)
        () async {
          context?.checkCancelled();
          try {
            await withLuaResources([id], () async {
              final game = _game(id);
              await action(game);
              await refreshLuaApps([id]);
              written.add(game.luaPath!);
            });
            context?.report('Updated $id.lua');
          } catch (error) {
            errors['$id'] = '$error';
          }
        }(),
    ]);
    return ImportResult(written: written, skipped: const [], errors: errors);
  }

  Future<void> deleteLua(int appId) async {
    await withLuaResources([appId], () async {
      await _luaFile(appId).delete();
      await refreshLuaApps([appId]);
    });
  }

  Future<ImportResult> importFiles(
    List<String> sources, {
    bool overwrite = false,
    TaskContext? context,
  }) async {
    final root = await _requireSteam();
    final location = _luaLocation();
    return runZoned(
      () => _importFiles(sources, root, overwrite: overwrite, context: context),
      zoneValues: {_luaLocationKey: location},
    );
  }

  Future<ImportResult> _importFiles(
    List<String> sources,
    String root, {
    required bool overwrite,
    TaskContext? context,
  }) async {
    final luaRoot = _luaDirectories(root).read().first;
    final written = <String>[];
    final skipped = <String>[];
    final errors = <String, String>{};
    for (final source in sources) {
      context?.checkCancelled();
      try {
        final type = await FileSystemEntity.type(source, followLinks: false);
        if (type == FileSystemEntityType.link) {
          throw const FormatException('Symbolic links cannot be imported');
        }
        if (type == FileSystemEntityType.directory) {
          final files = await Directory(source)
              .list(recursive: true, followLinks: false)
              .where((e) => e is File)
              .cast<File>()
              .toList();
          for (final file in files) {
            context?.checkCancelled();
            if (!_contentExtensions.contains(
              p.extension(file.path).toLowerCase(),
            )) {
              continue;
            }
            await _writeImport(
              file.readAsBytes,
              p.relative(file.path, from: source),
              root,
              luaRoot,
              overwrite,
              written,
              skipped,
            );
          }
        } else if (type == FileSystemEntityType.file) {
          final extension = p.extension(source).toLowerCase();
          if (_contentExtensions.contains(extension)) {
            await _writeImport(
              File(source).readAsBytes,
              p.basename(source),
              root,
              luaRoot,
              overwrite,
              written,
              skipped,
            );
          } else if (['.zip', '.tar', '.tgz', '.gz'].contains(extension)) {
            final sourceBytes = await File(source).readAsBytes();
            final entries = await _decodeInIsolate(sourceBytes, extension);
            var total = 0;
            for (final entry in entries) {
              context?.checkCancelled();
              if (!entry.isFile) continue;
              if (entry.isSymbolicLink) {
                throw FormatException('Archive contains a link: ${entry.name}');
              }
              _archiveRelative(entry.name);
              total += entry.size;
              if (total > 1024 * 1024 * 1024 || entries.length > 10000) {
                throw const FormatException('Archive exceeds import limit');
              }
              if (!_contentExtensions.contains(
                p.extension(entry.name).toLowerCase(),
              )) {
                continue;
              }
              await _writeImport(
                () async => entry.readBytes() ?? <int>[],
                entry.name,
                root,
                luaRoot,
                overwrite,
                written,
                skipped,
              );
            }
          } else if (['.7z', '.rar'].contains(extension)) {
            await _importNativeArchive(
              source,
              root,
              luaRoot,
              overwrite,
              written,
              skipped,
              context,
            );
          } else {
            throw FormatException('Unsupported import file: $extension');
          }
        } else {
          throw FileSystemException('Import source does not exist', source);
        }
        context?.report('Imported ${p.basename(source)}');
      } on TaskCancelled {
        rethrow;
      } catch (error) {
        errors[source] = error.toString();
      }
    }
    return ImportResult(written: written, skipped: skipped, errors: errors);
  }

  Future<void> _importNativeArchive(
    String archive,
    String root,
    String luaRoot,
    bool overwrite,
    List<String> written,
    List<String> skipped,
    TaskContext? context,
  ) async {
    // Windows bsdtar reads 7z/RAR; each selected file is streamed, never extracted by a shell.
    final listing = await _run('tar.exe', ['-tf', archive]);
    if (listing.exitCode != 0) {
      throw ProcessException(
        'tar.exe',
        ['-tf', archive],
        _output(listing.stderr),
        listing.exitCode,
      );
    }
    final names = const LineSplitter().convert(_output(listing.stdout));
    if (names.length > 10000) {
      throw const FormatException('Archive exceeds entry limit');
    }
    var total = 0;
    for (final name in names) {
      context?.checkCancelled();
      _archiveRelative(name);
      if (!_contentExtensions.contains(p.extension(name).toLowerCase())) {
        continue;
      }
      final data = await _run('tar.exe', ['-xOf', archive, '--', name]);
      if (data.exitCode != 0) {
        throw ProcessException(
          'tar.exe',
          ['-xOf', archive, '--', name],
          _output(data.stderr),
          data.exitCode,
        );
      }
      final bytes = data.stdout is List<int>
          ? data.stdout as List<int>
          : utf8.encode(data.stdout.toString());
      total += bytes.length;
      if (total > 1024 * 1024 * 1024) {
        throw const FormatException('Archive exceeds size limit');
      }
      await _writeImport(
        () async => bytes,
        name,
        root,
        luaRoot,
        overwrite,
        written,
        skipped,
      );
    }
  }

  static const _contentExtensions = {'.lua', '.bin', '.manifest'};

  static Future<Archive> _decodeInIsolate(List<int> bytes, String extension) =>
      Isolate.run(() => _decodeArchive(bytes, extension));

  static Archive _decodeArchive(List<int> bytes, String extension) {
    if (extension == '.zip') {
      return ZipDecoder().decodeBytes(bytes, verify: true);
    }
    if (extension == '.gz' || extension == '.tgz') {
      return TarDecoder().decodeBytes(GZipDecoder().decodeBytes(bytes));
    }
    return TarDecoder().decodeBytes(bytes);
  }

  Future<void> _writeImport(
    Future<List<int>> Function() read,
    String relative,
    String root,
    String luaRoot,
    bool overwrite,
    List<String> written,
    List<String> skipped,
  ) async {
    final normalized = _archiveRelative(relative);
    final extension = p.extension(normalized).toLowerCase();
    final targetRoot = switch (extension) {
      '.lua' => luaRoot,
      '.bin' => p.join(root, 'appcache', 'stats'),
      '.manifest' => p.join(root, 'depotcache'),
      _ => throw FormatException('Unsupported content: $relative'),
    };
    final parts = p.split(normalized);
    final markerIndex = switch (extension) {
      '.lua' => parts.lastIndexWhere(
        (part) =>
            part.toLowerCase() == 'lua' || part.toLowerCase() == 'stplug-in',
      ),
      '.bin' => parts.indexWhere((part) => part.toLowerCase() == 'stats'),
      _ => parts.indexWhere((part) => part.toLowerCase() == 'depotcache'),
    };
    final destinationRelative = extension == '.lua'
        ? p.joinAll([
            if (parts.any((part) => part.toLowerCase() == 'disable')) 'Disable',
            p.basename(normalized),
          ])
        : markerIndex >= 0
        ? p.joinAll(parts.skip(markerIndex + 1))
        : normalized;
    final target = File(_safeChild(targetRoot, destinationRelative));
    await _rejectLinkedParents(targetRoot, target.path);
    final bytes = await read();
    if (extension == '.lua') {
      final appId = int.tryParse(p.basenameWithoutExtension(target.path));
      if (appId == null || appId <= 0) {
        throw FormatException('Lua filename must be an AppID: $relative');
      }
      utf8.decode(bytes);
    }
    Future<void> commit() async {
      _checkLuaLocation(Zone.current[_luaLocationKey] as _LuaLocation);
      // Recheck after waiting for another entry point using this Lua resource.
      if (await target.exists()) {
        if (!overwrite) {
          skipped.add(target.path);
          return;
        }
        await fileRecovery.capture(target, operation: 'contentImport');
      }
      await target.parent.create(recursive: true);
      await _atomicWrite(target, bytes);
      written.add(target.path);
      if (extension == '.lua') {
        await refreshLuaApps([
          int.parse(p.basenameWithoutExtension(target.path)),
        ]);
      }
    }

    if (extension == '.lua') {
      await withLuaResources([
        int.parse(p.basenameWithoutExtension(target.path)),
      ], commit);
    } else {
      await operations.run([
        ResourceAccess.write(ResourceScope.file(target.path)),
      ], commit);
    }
  }

  Future<void> _resumeLanPatches() async {
    final storage = TemporaryGoldbergPatch.storage(paths);
    if (!await storage.exists()) return;
    await for (final item in storage.list(followLinks: false)) {
      if (item is! Directory) continue;
      final appId = int.tryParse(p.basename(item.path));
      if (appId == null ||
          _sessions.containsKey(appId) ||
          _pendingLan.containsKey(appId) ||
          _launching.contains(appId)) {
        continue;
      }
      final directory = _games
          .where((game) => game.appId == appId && game.isInstalled)
          .firstOrNull
          ?.installPath;
      if (directory == null) continue;
      final patch = TemporaryGoldbergPatch(paths, appId, directory);
      if (await patch.pending &&
          !_disposed &&
          !_launching.contains(appId) &&
          !PatchDirectoryLock.held(directory)) {
        _pendingLan[appId] = patch..acquire();
      }
    }
  }

  Future<void> _withLaunch(
    int appId,
    TaskContext? task,
    Future<void> Function(GameEntry game) start,
  ) async {
    final game = _game(appId);
    if (game.isRunning ||
        _pendingLan.containsKey(appId) ||
        !_launching.add(appId)) {
      throw StateError('Game is already running');
    }
    try {
      task?.checkCancelled();
      if (game.installPath case final directory?) {
        final previous = TemporaryGoldbergPatch(paths, appId, directory);
        if (await previous.pending) {
          await _checkGameStopped(directory);
          previous.acquire();
          await previous.restore();
          _lanWarnings.remove(appId);
          _emit();
        }
      }
      task?.checkCancelled();
      await start(game);
    } finally {
      _launching.remove(appId);
    }
  }

  Future<void> _checkGameStopped(String directory) async {
    final processes = await _readProcesses();
    if (processes.any(
      (process) => p.isWithin(directory, process.executablePath),
    )) {
      throw StateError('Game is already running');
    }
  }

  Future<void> launchGoldbergLan(int appId, {TaskContext? task}) =>
      _withLaunch(appId, task, (game) async {
        final directory = game.installPath;
        final executable = game.executablePath;
        if (!game.isInstalled ||
            directory == null ||
            executable == null ||
            !await File(executable).exists()) {
          throw const GameLaunchException(GameLaunchFailure.executableMissing);
        }
        await _checkGameStopped(directory);
        final local = await LocalGameVersion.read(game);
        final account = _accounts.firstOrNull;
        final service = offlinePatch;
        if (service == null) throw const OfflinePatchException('notInstalled');
        final patch = await service.prepareGoldbergLan(
          directory,
          appId: appId,
          executable: executable,
          steamId: account?.steamId,
          playerName: account?.personaName,
          language: local?.language,
          task: task,
        );
        try {
          task?.checkCancelled();
          await _launchExecutable(
            appId,
            game,
            executable,
            const [],
            lanPatch: patch,
          );
        } catch (_) {
          await patch.restore();
          rethrow;
        }
      });

  Future<void> launch(
    int appId, {
    List<String> launchArguments = const [],
    GameLaunchMode? mode,
    int? steamLaunchOption,
    GameLaunch? gameLaunchOption,
    TaskContext? task,
  }) => _withLaunch(appId, task, (game) async {
    if (steamLaunchOption != null) {
      await _launchSteamUri('steam://launch/$appId/option$steamLaunchOption');
      return;
    }
    if (gameLaunchOption != null) {
      final command = resolveGameLaunchCommand(game, gameLaunchOption);
      await _launchExecutable(
        appId,
        game,
        command.executable,
        command.arguments,
        workingDirectory: command.workingDirectory,
        runInShell: command.runInShell,
      );
      return;
    }
    final selectedMode = launchArguments.contains('-onlinefix')
        ? GameLaunchMode.steam
        : mode ?? settings.gameLaunchMode;
    final uri = launchArguments.isEmpty
        ? 'steam://rungameid/$appId'
        : 'steam://run/$appId//${Uri.encodeComponent(launchArguments.join(' '))}/';
    if (selectedMode == GameLaunchMode.steam) {
      await _launchSteamUri(uri);
      return;
    }
    final executable = game.executablePath;
    final executableExists =
        executable != null && await File(executable).exists();
    if (!executableExists) {
      if (selectedMode == GameLaunchMode.steamReadyExecutable) {
        await _launchSteamUri(uri);
        return;
      }
      throw const GameLaunchException(GameLaunchFailure.executableMissing);
    }
    if (selectedMode == GameLaunchMode.steamReadyExecutable) {
      if (Platform.isWindows) {
        await startSteam();
        await _waitForSteamReady(task);
      }
    }
    await _launchExecutable(appId, game, executable, launchArguments);
  });

  Future<void> _waitForSteamReady(TaskContext? task) async {
    final watch = Stopwatch()..start();
    while (!_steamRegistryReady()) {
      task?.checkCancelled();
      if (watch.elapsed >= _steamReadyTimeout) {
        throw const GameLaunchException(GameLaunchFailure.steamNotReady);
      }
      await _steamReadyDelay(const Duration(milliseconds: 250));
    }
    task?.checkCancelled();
  }

  Future<void> _launchExecutable(
    int appId,
    GameEntry game,
    String executable,
    List<String> arguments, {
    String? workingDirectory,
    bool runInShell = false,
    TemporaryGoldbergPatch? lanPatch,
  }) async {
    final process = await _startGameProcess(
      executable,
      arguments,
      workingDirectory: workingDirectory ?? p.dirname(executable),
      environment: {'SteamAppId': '$appId', 'SteamGameId': '$appId'},
      runInShell: runInShell,
    );
    // Drain redirected streams so a verbose game cannot block on a full pipe.
    unawaited(process.stdout.drain<void>());
    unawaited(process.stderr.drain<void>());
    final session = _GameSession(process, executable, lanPatch);
    _sessions[appId] = session;
    session.finished = process.exitCode.then(
      (_) => _finishSession(appId, session),
    );
    _replace(game.copyWith(isRunning: true));
  }

  Future<void> stop(int appId) async {
    final session = _sessions[appId];
    if (session == null) {
      final observed = List<RunningProcess>.of(
        _observedProcesses[appId] ?? const [],
      );
      if (observed.isEmpty) throw StateError('Game is no longer running');
      for (final process in observed) {
        await _stopObserved(process);
      }
      await refreshRunningProcesses();
      return;
    }
    if (Platform.isWindows) {
      final result = await _run('taskkill.exe', [
        '/PID',
        '${session.process.pid}',
        '/T',
        '/F',
      ]);
      if (result.exitCode != 0) {
        throw ProcessException(
          'taskkill.exe',
          const [],
          _output(result.stderr),
          result.exitCode,
        );
      }
    } else if (!session.process.kill()) {
      throw StateError('Unable to stop game process');
    }
    await session.finished;
  }

  Future<void> _finishSession(int appId, _GameSession session) async {
    if (!identical(_sessions[appId], session)) return;
    _sessions.remove(appId);
    _observedProcesses[appId]?.removeWhere(
      (process) => process.pid == session.process.pid,
    );
    if (_observedProcesses[appId]?.isEmpty ?? false) {
      _observedProcesses.remove(appId);
    }
    if (session.lanPatch case final patch?) {
      _pendingLan[appId] = patch;
      // The snapshot must be newer than the exit of the starting process.
      await _processRefresh;
      await refreshRunningProcesses();
      return;
    }
    _syncRunningState();
    _emit();
  }

  Future<void> openDirectory(int appId) async {
    final game = _game(appId);
    final directory =
        game.installPath ??
        (game.luaPath != null ? p.dirname(game.luaPath!) : null);
    if (directory == null || !await Directory(directory).exists()) {
      throw StateError('Game directory is unavailable');
    }
    if (!await _open(Uri.directory(directory, windows: Platform.isWindows))) {
      throw StateError('Cannot open game directory');
    }
  }

  Future<void> install(int appId) => _launchSteamUri('steam://install/$appId');

  Future<void> openSteamDb(int appId) =>
      _openGameWebsite(Uri.https('steamdb.info', '/app/$appId/'));

  Future<void> openStore(int appId) =>
      _openGameWebsite(Uri.https('store.steampowered.com', '/app/$appId/'));

  Future<void> _openGameWebsite(Uri uri) async {
    if (!await _open(uri)) throw StateError('Cannot open $uri');
  }

  Future<void> openTicketRegistry(int appId) =>
      openSteamTicketRegistry(appId, runProcess: _run);

  Future<void> openSteamConsole() => _launchSteamUri('steam://open/console');

  /// Requests Steam's own validation. Completion means the request was sent,
  /// not that Steam finished checking or downloading the game's files.
  Future<void> validateGameFiles(int appId) {
    final existing = _validationRequests[appId];
    if (existing != null) return existing;
    final request = _validateGameFiles(appId).whenComplete(() {
      _validationRequests.remove(appId);
    });
    _validationRequests[appId] = request;
    return request;
  }

  Future<void> _validateGameFiles(int appId) async {
    final game = games.where((game) => game.appId == appId).firstOrNull;
    if (game == null || !game.isInstalled) {
      throw GameValidationUnavailable.notInstalled;
    }
    await refreshRunningProcesses();
    if (_processError != null) throw _processError!;
    if (runningExecutables.containsKey(appId) ||
        games.any((game) => game.appId == appId && game.isRunning)) {
      throw GameValidationUnavailable.running;
    }
    await _launchSteamUri('steam://validate/$appId');
  }

  Future<void> _launchSteamUri(String uri) async {
    if (Platform.isWindows &&
        kernelInstallModeOf(settings) == KernelInstallMode.dedicatedDirectory &&
        !await isSteamRunning()) {
      await startSteam();
    }
    if (!await _open(Uri.parse(uri))) {
      throw StateError('Steam could not handle $uri');
    }
  }

  Future<List<SteamLocalAccount>> listAccounts() async {
    final root = _steamPath ?? await detectSteamPath();
    if (root == null) return [];
    final file = File(p.join(root, 'config', 'loginusers.vdf'));
    if (!await file.exists()) return [];
    final parsed = Kv1.parse(await file.readAsString());
    final users = _mapValue(parsed, 'users') ?? parsed;
    final recentSteamId = _recentSteamId(users);
    final accounts = <SteamLocalAccount>[];
    for (final item in users.entries) {
      if (item.value is! Map) continue;
      final steamId = BigInt.tryParse(item.key);
      final accountId = steamId == null
          ? null
          : steamId - BigInt.from(76561197960265728);
      if (!RegExp(r'^[0-9]{17}$').hasMatch(item.key) ||
          accountId == null ||
          accountId <= BigInt.zero ||
          accountId > BigInt.from(0xffffffff)) {
        continue;
      }
      final data = item.value as Map;
      final account = _stringValue(data, 'AccountName');
      if (account.isEmpty) continue;
      final persona = _stringValue(data, 'PersonaName');
      accounts.add(
        SteamLocalAccount(
          steamId: item.key,
          accountName: account,
          personaName: persona.isEmpty ? account : persona,
          mostRecent: item.key == recentSteamId,
          avatarPath: _accountAvatarPath(root, item.key),
        ),
      );
    }
    accounts.sort(
      (a, b) => a.mostRecent == b.mostRecent
          ? a.personaName.compareTo(b.personaName)
          : (a.mostRecent ? -1 : 1),
    );
    return accounts;
  }

  Future<void> refreshAccounts() async {
    _accounts = await listAccounts();
    _emit();
  }

  Future<void> removeAccount(SteamLocalAccount account) async {
    final root = await _requireSteam();
    final file = File(p.join(root, 'config', 'loginusers.vdf'));
    await operations.run(
      [ResourceAccess.write(ResourceScope.file(file.path))],
      () async {
        final parsed = Kv1.parse(await file.readAsString(encoding: utf8));
        final users = _mapValue(parsed, 'users') ?? parsed;
        final saved = users[account.steamId];
        if (saved is! Map ||
            _stringValue(saved, 'AccountName') != account.accountName) {
          throw StateError('The saved Steam account no longer exists');
        }
        users.remove(account.steamId);
        await _atomicWrite(file, utf8.encode(Kv1.stringify(parsed)));
        await refreshAccounts();
        await refreshOfflineMode();
      },
    );
  }

  Future<void> openAccountUserdata(SteamLocalAccount account) async {
    final root = await _requireSteam();
    final directory = Directory(p.join(root, 'userdata', account.accountId));
    if (!await directory.exists()) {
      throw FileSystemException(
        'The Steam account userdata directory does not exist',
        directory.path,
      );
    }
    if (!await _open(
      Uri.directory(directory.path, windows: Platform.isWindows),
    )) {
      throw StateError('Cannot open Steam account userdata directory');
    }
  }

  Future<String?> readSpacewarLanguage() async {
    final file = _spacewarManifestFile();
    if (file == null || !await file.exists()) return null;
    final state = _spacewarManifestState(Kv1.parse(await file.readAsString()));
    for (final section in ['UserConfig', 'MountedConfig']) {
      final config = _mapValue(state, section);
      final language = config == null ? '' : _stringValue(config, 'language');
      if (language.isNotEmpty) return language;
    }
    return '';
  }

  /// Reads the language selected for an installed game from its Steam
  /// appmanifest. UserConfig is authoritative when both manifest sections
  /// contain a language; MountedConfig is used when there is no user value.
  Future<String?> readGameSteamLanguage(GameEntry game) async {
    final libraryPath = game.libraryPath;
    if (libraryPath == null || libraryPath.isEmpty) return null;
    final file = File(
      p.join(libraryPath, 'steamapps', 'appmanifest_${game.appId}.acf'),
    );
    if (!await file.exists()) return null;
    final manifest = Kv1.parse(await file.readAsString(encoding: utf8));
    final state = _mapValue(manifest, 'AppState');
    if (state == null) return null;
    for (final section in ['UserConfig', 'MountedConfig']) {
      final config = _mapValue(state, section);
      final language = config == null
          ? ''
          : _stringValue(config, 'language').trim();
      if (language.isNotEmpty) return language;
    }
    return null;
  }

  Future<void> setSpacewarLanguage(String language) async {
    if (!RegExp(r'^[a-z]+$').hasMatch(language)) {
      throw const FormatException('Invalid Steam language code');
    }
    if (await isSteamRunning()) throw const SteamRunningException();
    final file = _spacewarManifestFile();
    if (file == null || !await file.exists()) {
      throw StateError('Spacewar is not installed');
    }
    final manifest = Kv1.parse(await file.readAsString());
    final state = _spacewarManifestState(manifest);
    for (final section in ['UserConfig', 'MountedConfig']) {
      final config =
          _mapValue(state, section) ?? (state[section] = <String, dynamic>{});
      final key = config.keys.firstWhere(
        (key) => key.toLowerCase() == 'language',
        orElse: () => 'language',
      );
      config[key] = language;
    }
    await _atomicWrite(file, utf8.encode(Kv1.stringify(manifest)));
  }

  File? _spacewarManifestFile() {
    final game = _games.where((game) => game.appId == 480).firstOrNull;
    if (game == null || !game.isInstalled || game.libraryPath == null) {
      return null;
    }
    return File(p.join(game.libraryPath!, 'steamapps', 'appmanifest_480.acf'));
  }

  static Map<String, dynamic> _spacewarManifestState(
    Map<String, dynamic> manifest,
  ) {
    final state = _mapValue(manifest, 'AppState');
    if (state == null || _stringValue(state, 'appid') != '480') {
      throw const FormatException('Invalid Spacewar manifest');
    }
    for (final entry in state.entries) {
      if (['userconfig', 'mountedconfig'].contains(entry.key.toLowerCase()) &&
          entry.value is! Map) {
        throw const FormatException('Invalid Spacewar language configuration');
      }
    }
    return state;
  }

  final steamUpdateChanges = ChangeNotifier();
  final _steamUpdateControls =
      <(String, String), SteamUpdateControlController>{};

  String get _steamUpdateRoot {
    final root = settings.steamPath.isNotEmpty
        ? settings.steamPath
        : _steamPath ?? '';
    if (root.isEmpty) return '';
    final normalized = p.normalize(p.absolute(root));
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }

  SteamUpdateControlController get steamUpdateControl {
    final root = _steamUpdateRoot;
    final storageRoot = paths.root;
    return _steamUpdateControls.putIfAbsent((storageRoot, root), () {
      void checkLocation() {
        if (root != _steamUpdateRoot || storageRoot != paths.root) {
          throw StateError(
            localizationsFor(settings.language).kernelInstallationChanged,
          );
        }
      }

      return SteamUpdateControlController(
        coordinator: operations,
        resource: ResourceScope.file(p.join(root, 'Steam.cfg')),
        read: () async {
          checkLocation();
          return _readSteamUpdateControl(root);
        },
        save: ({disableUpdateCheck, disableForcedUpdate}) async {
          checkLocation();
          return persistSteamUpdateControl(
            root,
            disableUpdateCheck: disableUpdateCheck,
            disableForcedUpdate: disableForcedUpdate,
          );
        },
      )..addListener(_steamUpdateChanged);
    });
  }

  void _steamUpdateChanged() {
    if (!_disposed) operations.publish(steamUpdateChanges.notifyListeners);
  }

  Future<SteamUpdateControlSettings> readSteamUpdateControl() async {
    await _requireSteam();
    return steamUpdateControl.load(refresh: true);
  }

  Future<SteamUpdateControlSettings> _readSteamUpdateControl(
    String root,
  ) async {
    if (root.isEmpty) {
      throw StateError('Select the Steam installation directory first');
    }
    final file = File(p.join(root, 'Steam.cfg'));
    if (!await file.exists()) return const SteamUpdateControlSettings();
    return SteamUpdateConfig.parse(await file.readAsString());
  }

  Future<SteamUpdateControlSettings> setSteamUpdateControl(
    SteamUpdateControlSettings value,
  ) async {
    await _requireSteam();
    return steamUpdateControl.replace(value);
  }

  @protected
  Future<SteamUpdateControlSettings> persistSteamUpdateControl(
    String root, {
    bool? disableUpdateCheck,
    bool? disableForcedUpdate,
  }) async {
    final file = File(p.join(root, 'Steam.cfg'));
    final exists = await file.exists();
    final source = exists ? await file.readAsString() : '';
    final value = SteamUpdateConfig.parse(source).copyWith(
      disableUpdateCheck: disableUpdateCheck,
      disableForcedUpdate: disableForcedUpdate,
    );
    final updated = SteamUpdateConfig.rewrite(source, value);
    final wasReadOnly = exists && await _isFileReadOnly(file);
    try {
      if (exists || updated.trim().isNotEmpty) {
        if (exists) await _setFileReadOnly(file, false);
        await _atomicWrite(file, utf8.encode(updated));
        await _setFileReadOnly(
          file,
          value.disableUpdateCheck || value.disableForcedUpdate,
        );
      }
    } catch (_) {
      if (wasReadOnly && await file.exists()) {
        await _setFileReadOnly(file, true);
      }
      rethrow;
    }
    return _readSteamUpdateControl(root);
  }

  static Future<bool> _isFileReadOnly(File file) async {
    if (!Platform.isWindows || !await file.exists()) return false;
    final path = file.path.toNativeUtf16();
    try {
      final attributes = GetFileAttributes(path);
      if (attributes == -1) throw WindowsException(GetLastError());
      return attributes & FILE_ATTRIBUTE_READONLY != 0;
    } finally {
      calloc.free(path);
    }
  }

  static Future<void> _setFileReadOnly(File file, bool readOnly) async {
    if (!Platform.isWindows || !await file.exists()) return;
    final path = file.path.toNativeUtf16();
    try {
      final current = GetFileAttributes(path);
      if (current == -1) throw WindowsException(GetLastError());
      final next = readOnly
          ? current | FILE_ATTRIBUTE_READONLY
          : current & ~FILE_ATTRIBUTE_READONLY;
      if (next == current) return;
      if (SetFileAttributes(path, next) == 0) {
        throw WindowsException(GetLastError());
      }
    } finally {
      calloc.free(path);
    }
  }

  String? avatarPath(SteamLocalAccount account) {
    final root = _steamPath;
    return root == null
        ? account.avatarPath
        : _accountAvatarPath(root, account.steamId);
  }

  String? _accountAvatarPath(String root, String steamId) {
    for (final extension in ['.png', '.jpg', '.jpeg']) {
      final path = p.join(root, 'config', 'avatarcache', '$steamId$extension');
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  Future<void> openSteamLogin() async {
    final root = await _requireSteam();
    if (!Platform.isWindows) {
      throw UnsupportedError('Steam account login requires Windows');
    }
    await stopSteam();
    final config = File(p.join(root, 'config', 'config.vdf'));
    if (await config.exists()) {
      try {
        final parsed = Kv1.parse(await config.readAsString());
        final install = _mapValue(parsed, 'InstallConfigStore');
        final software = install == null
            ? null
            : _mapValue(install, 'Software');
        final valve = software == null ? null : _mapValue(software, 'Valve');
        final steam = valve == null ? null : _mapValue(valve, 'Steam');
        if (steam != null) {
          steam['AlwaysShowUserChooser'] = '1';
          steam['RememberPassword'] = '0';
          await _atomicWrite(config, utf8.encode(Kv1.stringify(parsed)));
        }
      } on FormatException {
        // Steam will still open its own login flow if config.vdf is unreadable.
      }
    }
    final usersFile = File(p.join(root, 'config', 'loginusers.vdf'));
    if (await usersFile.exists()) {
      final parsed = Kv1.parse(await usersFile.readAsString());
      final users = _mapValue(parsed, 'users') ?? parsed;
      for (final value in users.values) {
        if (value is! Map) continue;
        value['AutoLogin'] = '0';
        value['MostRecent'] = '0';
      }
      await _atomicWrite(usersFile, utf8.encode(Kv1.stringify(parsed)));
    }
    final steamKey = Registry.openPath(
      RegistryHive.currentUser,
      path: r'Software\Valve\Steam',
      desiredAccessRights: AccessRights.writeOnly,
    );
    try {
      if (steamKey.getValue('AutoLoginUser') != null) {
        steamKey.deleteValue('AutoLoginUser');
      }
      steamKey
        ..createValue(RegistryValue.int32('RememberPassword', 0))
        ..createValue(RegistryValue.int32('DontAutoLogin', 1))
        ..createValue(RegistryValue.int32('AlwaysShowUserChooser', 1));
    } finally {
      steamKey.close();
    }
    await startSteam();
  }

  Future<bool> isSteamRunning() async {
    if (!Platform.isWindows) return false;
    final list = await _run('tasklist.exe', [
      '/FI',
      'IMAGENAME eq steam.exe',
      '/FO',
      'CSV',
      '/NH',
    ]);
    if (list.exitCode != 0) {
      throw ProcessException(
        'tasklist.exe',
        const [],
        _output(list.stderr),
        list.exitCode,
      );
    }
    return _output(list.stdout).toLowerCase().contains('steam.exe');
  }

  Future<void> startSteam() async {
    if (!Platform.isWindows) {
      throw UnsupportedError('Starting Steam requires Windows');
    }
    final root = await _requireSteam();
    if (await isSteamRunning()) return;
    if (kernelInstallModeOf(settings) == KernelInstallMode.dedicatedDirectory) {
      final kernelRoot = kernelInstallRootOf(
        settings,
        dedicatedRoot: _dedicatedRoot,
      );
      if (await File(p.join(kernelRoot, 'OpenSteamTool.dll')).exists()) {
        await _dedicatedLauncher.launch(
          steamRoot: root,
          kernelRoot: kernelRoot,
        );
        return;
      }
    }
    await _startSteamProcess(
      p.join(root, 'steam.exe'),
      const [],
      workingDirectory: root,
    );
  }

  Future<void> stopSteam() async {
    if (!Platform.isWindows) return;
    if (!await isSteamRunning()) return;
    if (!await _open(Uri.parse('steam://exit'))) {
      throw StateError(
        localizationsFor(settings.language).steamExitRequestFailed,
      );
    }
    if (await _waitForSteamExit(60, const Duration(milliseconds: 250))) return;
    final killed = await _run('taskkill.exe', ['/IM', 'steam.exe', '/T', '/F']);
    if (killed.exitCode != 0) {
      if (!await isSteamRunning()) return;
      throw ProcessException(
        'taskkill.exe',
        const [],
        _output(killed.stderr),
        killed.exitCode,
      );
    }
    if (!await _waitForSteamExit(50, const Duration(milliseconds: 100))) {
      throw StateError(localizationsFor(settings.language).steamExitTimedOut);
    }
  }

  Future<bool> _waitForSteamExit(int attempts, Duration interval) async {
    for (var attempt = 0; attempt < attempts; attempt++) {
      if (!await isSteamRunning()) return true;
      await Future<void>.delayed(interval);
    }
    return !await isSteamRunning();
  }

  Future<void> restartSteam() async {
    await stopSteam();
    await startSteam();
  }

  Future<void> triggerSteamUpdate() async {
    if (!Platform.isWindows) {
      throw UnsupportedError('Updating Steam requires Windows');
    }
    final root = await _requireSteam();
    final updates = await readSteamUpdateControl();
    if (updates.disableUpdateCheck || updates.disableForcedUpdate) {
      throw StateError(
        localizationsFor(settings.language).steamUpdateCheckBlocked,
      );
    }
    final marker = File(p.join(root, '.crash'));
    await operations.run(
      [ResourceAccess.write(ResourceScope.file(marker.path))],
      () async {
        await stopSteam();
        final type = await FileSystemEntity.type(
          marker.path,
          followLinks: false,
        );
        if (type != FileSystemEntityType.notFound &&
            type != FileSystemEntityType.file) {
          throw FileSystemException(
            'Steam update marker is not a regular file',
            marker.path,
          );
        }
        // Steam removes this marker during a normal exit.
        await marker.writeAsBytes(const [], flush: true);
        await startSteam();
      },
    );
  }

  Future<void> switchAccount(String accountName, {bool offline = false}) async {
    final root = await _requireSteam();
    final loginFile = File(p.join(root, 'config', 'loginusers.vdf'));
    await operations.run(
      [
        ResourceAccess.write(ResourceScope.file(loginFile.path)),
        ResourceAccess.write(
          ResourceScope.file(
            p.join(settings.paths.defaultRoot, 'settings.json'),
          ),
        ),
      ],
      () async {
        final accounts = await listAccounts();
        if (!accounts.any((account) => account.accountName == accountName)) {
          throw ArgumentError.value(
            accountName,
            'accountName',
            'Unknown local Steam account',
          );
        }
        if (!Platform.isWindows) {
          throw UnsupportedError('Steam account switching requires Windows');
        }
        await stopSteam();
        final parsed = Kv1.parse(await loginFile.readAsString(encoding: utf8));
        final users = _mapValue(parsed, 'users') ?? parsed;
        if (!users.values.whereType<Map<dynamic, dynamic>>().any(
          (user) => _stringValue(user, 'AccountName') == accountName,
        )) {
          throw StateError('The saved Steam account no longer exists');
        }
        for (final value in users.values) {
          if (value is! Map) continue;
          final selected = _stringValue(value, 'AccountName') == accountName;
          value['MostRecent'] = selected ? '1' : '0';
          value['AutoLogin'] = selected ? '1' : '0';
          if (selected) {
            value['WantsOfflineMode'] = offline ? '1' : '0';
            value['SkipOfflineModeWarning'] = offline ? '1' : '0';
          }
        }
        await _atomicWrite(loginFile, utf8.encode(Kv1.stringify(parsed)));
        await _writeAutoLogin(accountName);
        _offlineStateFor(_offlineRoot).acceptConfirmed(offline);
        await settings.set('offlineMode', offline);
        await refreshAccounts();
        await startSteam();
      },
    );
  }

  final offlineChanges = ChangeNotifier();
  final _offlineSettings = <String, AsyncSetting<bool?>>{};

  String get _offlineRoot {
    final root = settings.steamPath.isNotEmpty
        ? settings.steamPath
        : _steamPath ?? '';
    if (root.isEmpty) return '';
    final absolute = p.normalize(p.absolute(root));
    return Platform.isWindows ? absolute.toLowerCase() : absolute;
  }

  AsyncSetting<bool?> get offlineSetting => _offlineStateFor(_offlineRoot);

  AsyncSetting<bool?> _offlineStateFor(String root) =>
      _offlineSettings.putIfAbsent(
        root,
        () => AsyncSetting<bool?>(
          null,
          resources: [
            ResourceAccess.write(
              ResourceScope.file(p.join(root, 'config', 'loginusers.vdf')),
            ),
            ResourceAccess.write(
              ResourceScope.file(
                p.join(settings.paths.defaultRoot, 'settings.json'),
              ),
            ),
          ],
          save: (offline) => _saveOfflineMode(root, offline!),
        )..addListener(_offlineChanged),
      );

  void _offlineChanged() {
    if (_disposed) return;
    operations.publish(() {
      offlineChanges.notifyListeners();
      _emit();
    });
  }

  Future<void> refreshOfflineMode() async {
    final root = _offlineRoot;
    final state = _offlineStateFor(root);
    if (root.isEmpty) {
      state.acceptConfirmed(null);
      return;
    }
    await operations.run(
      [
        ResourceAccess.read(
          ResourceScope.file(p.join(root, 'config', 'loginusers.vdf')),
        ),
      ],
      () async {
        final file = File(p.join(root, 'config', 'loginusers.vdf'));
        if (!await file.exists()) {
          state.acceptConfirmed(null);
          return;
        }
        final users = _mapValue(Kv1.parse(await file.readAsString()), 'users');
        final recent = users?.values
            .whereType<Map<Object?, Object?>>()
            .where((user) => _stringValue(user, 'MostRecent') == '1')
            .firstOrNull;
        state.acceptConfirmed(
          recent == null
              ? null
              : _stringValue(recent, 'WantsOfflineMode') == '1',
        );
      },
    );
  }

  Future<void> setOfflineMode(bool offline) {
    final root = _offlineRoot;
    if (root.isEmpty) return _setDetectedOfflineMode(offline);
    return _offlineStateFor(root).set(offline).then<void>((_) {});
  }

  Future<void> _setDetectedOfflineMode(bool offline) async {
    await _requireSteam();
    await offlineSetting.set(offline);
  }

  Future<bool?> _saveOfflineMode(String root, bool offline) async {
    final file = File(p.join(root, 'config', 'loginusers.vdf'));
    final parsed = Kv1.parse(await file.readAsString());
    final users = _mapValue(parsed, 'users');
    if (users == null) {
      throw const FormatException('Steam account list is empty');
    }
    final recent = users.values
        .whereType<Map<Object?, Object?>>()
        .where((user) => _stringValue(user, 'MostRecent') == '1')
        .firstOrNull;
    if (recent == null) throw StateError('No recently signed-in Steam account');
    recent['WantsOfflineMode'] = offline ? '1' : '0';
    recent['SkipOfflineModeWarning'] = offline ? '1' : '0';
    await _atomicWrite(file, utf8.encode(Kv1.stringify(parsed)));
    _offlineStateFor(root).acceptConfirmed(offline);
    await settings.set('offlineMode', offline);
    return offline;
  }

  Future<String> _requireSteam() async {
    final root = _steamPath ?? await detectSteamPath();
    if (root == null) {
      throw StateError('Select the Steam installation directory first');
    }
    return root;
  }

  LuaDirectories _luaDirectories(String steam) => LuaDirectories(
    steam,
    configRoot: kernelInstallRootOf(settings, dedicatedRoot: _dedicatedRoot),
  );

  Future<({String steam, String lua})> contentDirectories() async {
    final steam = await _requireSteam();
    return (steam: steam, lua: _luaDirectories(steam).read().first);
  }

  Future<List<String>> fileRecoveryRoots(String fileName) async {
    final steam = await _requireSteam();
    return switch (p.extension(fileName).toLowerCase()) {
      '.lua' => _luaDirectories(steam).loadOrder,
      '.manifest' => [p.join(steam, 'depotcache')],
      '.bin' => [p.join(steam, 'appcache', 'stats')],
      _ => throw const FormatException('Unsupported recovery file'),
    };
  }

  Future<void> restoreContentBackup(
    FileRecoveryPreview preview, {
    TaskContext? context,
  }) async {
    if (await isSteamRunning()) throw const SteamRunningException();
    final roots = await fileRecoveryRoots(preview.backup.fileName);
    final lua = p.extension(preview.backup.fileName).toLowerCase() == '.lua';
    final appId = lua
        ? int.parse(p.basenameWithoutExtension(preview.backup.fileName))
        : null;
    await withLuaResources(
      appId == null ? const [] : [appId],
      () async {
        await fileRecovery.restore(
          preview,
          allowedRoots: roots,
          context: context,
        );
        if (appId != null) await refreshLuaApps([appId]);
      },
      resources: [
        ResourceAccess.write(ResourceScope.file(preview.targetPath)),
        ResourceAccess.read(ResourceScope.file(preview.backup.path)),
      ],
    );
  }

  GameEntry _game(int appId) {
    final location = Zone.current[_luaLocationKey] as _LuaLocation?;
    if (location != null && location.root != _configuredLuaRoot) {
      final state = _readLuaStates(
        location.directories,
        appIds: {appId},
      ).$1[appId];
      if (state == null) throw StateError('No Lua file for App $appId');
      return GameEntry(
        appId: appId,
        name: 'App $appId',
        luaPath: state.path,
        luaEnabled: state.enabled,
        versionPinned: state.versionPinned,
      );
    }
    return games.firstWhere(
      (game) => game.appId == appId,
      orElse: () => throw StateError('App $appId is not in the library'),
    );
  }

  void _replace(GameEntry game) {
    _games = _games
        .map((item) => item.appId == game.appId ? game : item)
        .toList();
    _emit();
  }

  Future<void> _updateRecord(int appId, Map<String, dynamic> changes) {
    final write = _recordWrite.then((_) async {
      final file = File(paths.file(p.join('data', 'library.json')));
      final records = _readRecordsSync(file.path);
      final current = records['$appId'] is Map
          ? Map<String, dynamic>.from(records['$appId'] as Map)
          : <String, dynamic>{};
      records['$appId'] = {...current, ...changes};
      await file.parent.create(recursive: true);
      await _atomicWrite(
        file,
        utf8.encode(const JsonEncoder.withIndent('  ').convert(records)),
      );
    });
    _recordWrite = write.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return write;
  }

  static Future<void> _atomicWrite(File file, List<int> bytes) async {
    final temporary = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temporary.writeAsBytes(bytes, flush: true);
      await temporary.rename(file.path);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  static Future<void> _rejectLinkedParents(String root, String target) async {
    var current = Directory(p.dirname(target));
    final rootPath = p.normalize(p.absolute(root));
    while (p.isWithin(rootPath, current.path) ||
        p.equals(rootPath, current.path)) {
      if (await FileSystemEntity.type(current.path, followLinks: false) ==
          FileSystemEntityType.link) {
        throw FileSystemException(
          'Import destination contains a symbolic link',
          current.path,
        );
      }
      if (p.equals(rootPath, current.path)) break;
      current = current.parent;
    }
    if (await FileSystemEntity.type(target, followLinks: false) ==
        FileSystemEntityType.link) {
      throw FileSystemException(
        'Import destination is a symbolic link',
        target,
      );
    }
  }

  static Map<String, dynamic> _readRecordsSync(String path) {
    final file = File(path);
    if (!file.existsSync()) return {};
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid library records');
    }
    return decoded;
  }

  static String? _recentSteamId(Map<dynamic, dynamic> users) {
    final accounts = users.entries
        .where((entry) => entry.value is Map)
        .toList();
    for (final flag in ['MostRecent', 'AutoLogin']) {
      final selected = accounts
          .where((entry) => _stringValue(entry.value as Map, flag) == '1')
          .firstOrNull;
      if (selected != null) return selected.key.toString();
    }
    MapEntry<dynamic, dynamic>? latest;
    var latestTimestamp = 0;
    for (final entry in accounts) {
      final timestamp =
          int.tryParse(_stringValue(entry.value as Map, 'Timestamp')) ?? 0;
      if (timestamp > latestTimestamp) {
        latest = entry;
        latestTimestamp = timestamp;
      }
    }
    return latest?.key.toString() ??
        (accounts.length == 1 ? accounts.single.key.toString() : null);
  }

  static Map<int, ({int? minutes, DateTime? lastPlayed})>
  _readSteamPlaytimeSync(String root, List<String> warnings) {
    final loginUsers = File(p.join(root, 'config', 'loginusers.vdf'));
    if (!loginUsers.existsSync()) return {};
    Map<dynamic, dynamic>? users;
    try {
      final parsed = Kv1.parse(loginUsers.readAsStringSync());
      users = _mapValue(parsed, 'users');
    } on FormatException catch (error) {
      warnings.add('${loginUsers.path}: $error');
      return {};
    } on FileSystemException catch (error) {
      warnings.add('${loginUsers.path}: ${error.message}');
      return {};
    }
    if (users == null) return {};
    final selected = _recentSteamId(users);
    if (selected == null) return {};
    final steamId = int.tryParse(selected);
    if (steamId == null) return {};
    final accountId = steamId - 76561197960265728;
    if (accountId <= 0 || accountId > 0xffffffff) {
      return {};
    }
    final localConfig = File(
      p.join(
        root,
        'userdata',
        accountId.toString(),
        'config',
        'localconfig.vdf',
      ),
    );
    if (!localConfig.existsSync()) return {};

    try {
      final parsed = Kv1.parse(localConfig.readAsStringSync());
      final steam = _mapValue(parsed, 'UserLocalConfigStore');
      final software = steam == null ? null : _mapValue(steam, 'Software');
      final valve = software == null ? null : _mapValue(software, 'Valve');
      final client = valve == null ? null : _mapValue(valve, 'Steam');
      final apps = client == null ? null : _mapValue(client, 'Apps');
      if (apps == null) return {};
      final result = <int, ({int? minutes, DateTime? lastPlayed})>{};
      for (final entry in apps.entries) {
        final appId = int.tryParse(entry.key.toString());
        if (appId == null || appId <= 0 || entry.value is! Map) continue;
        final app = entry.value as Map;
        final minutes = int.tryParse(_stringValue(app, 'Playtime'));
        final lastPlayedSeconds = int.tryParse(_stringValue(app, 'LastPlayed'));
        result[appId] = (
          minutes: minutes == null || minutes < 0 ? null : minutes,
          lastPlayed:
              lastPlayedSeconds == null ||
                  lastPlayedSeconds <= 0 ||
                  lastPlayedSeconds > 0xffffffff
              ? null
              : DateTime.fromMillisecondsSinceEpoch(lastPlayedSeconds * 1000),
        );
      }
      return result;
    } on FormatException catch (error) {
      warnings.add('${localConfig.path}: $error');
      return {};
    } on FileSystemException catch (error) {
      warnings.add('${localConfig.path}: ${error.message}');
      return {};
    }
  }

  static String _archiveRelative(String name) {
    final normalized = name.replaceAll('\\', '/');
    if (normalized.startsWith('/') ||
        RegExp(r'^[A-Za-z]:').hasMatch(normalized) ||
        normalized
            .split('/')
            .any(
              (part) =>
                  part == '..' || part.contains(':') || part.contains('\u0000'),
            )) {
      throw FormatException('Archive path escapes import root: $name');
    }
    return p.joinAll(
      normalized.split('/').where((part) => part.isNotEmpty && part != '.'),
    );
  }

  static String _safeChild(String root, String relative) {
    final child = p.normalize(p.join(root, _archiveRelative(relative)));
    if (!p.isWithin(p.normalize(root), child)) {
      throw FormatException('Path escapes root: $relative');
    }
    return child;
  }

  static Map<String, dynamic>? _mapValue(
    Map<dynamic, dynamic> source,
    String key,
  ) {
    for (final entry in source.entries) {
      if (entry.key.toString().toLowerCase() == key.toLowerCase() &&
          entry.value is Map) {
        return (entry.value as Map).cast<String, dynamic>();
      }
    }
    return null;
  }

  static String _stringValue(Map<dynamic, dynamic> source, String key) {
    for (final entry in source.entries) {
      if (entry.key.toString().toLowerCase() == key.toLowerCase()) {
        return entry.value?.toString() ?? '';
      }
    }
    return '';
  }

  static String _output(Object? value) => value is List<int>
      ? utf8.decode(value, allowMalformed: true)
      : value?.toString() ?? '';

  static String? _findExecutable(String root) {
    const excluded = [
      'launcher',
      'setup',
      'install',
      'unins',
      'crash',
      'redist',
      'helper',
      'anticheat',
      'easyanti',
      'benchmark',
      'dotnet',
      'editor',
    ];
    final candidates = <(File, int)>[];
    void collect(Directory directory, int depth) {
      try {
        for (final entity in directory.listSync(followLinks: false)) {
          final name = p.basename(entity.path).toLowerCase();
          if (excluded.any(name.contains)) continue;
          if (entity is File && name.endsWith('.exe')) {
            candidates.add((entity, depth));
          }
          if (entity is Directory && depth < 3) collect(entity, depth + 1);
        }
      } on FileSystemException {
        // An unreadable optional executable directory does not invalidate its manifest.
      }
    }

    collect(Directory(root), 0);
    candidates.sort((a, b) {
      final depth = a.$2.compareTo(b.$2);
      if (depth != 0) return depth;
      return b.$1.lengthSync().compareTo(a.$1.lengthSync());
    });
    return candidates.firstOrNull?.$1.path;
  }

  void _emit() {
    if (_disposed) return;
    _scheduleProcessMonitoring();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final session in _sessions.values) {
      session.lanPatch?.release();
    }
    for (final patch in _pendingLan.values) {
      patch.release();
    }
    _pendingLan.clear();
    _sessions.clear();
    for (final control in _steamUpdateControls.values) {
      control.dispose();
    }
    steamUpdateChanges.dispose();
    for (final state in _offlineSettings.values) {
      state.dispose();
    }
    offlineChanges.dispose();
    _processMonitoring = false;
    _processTimer?.cancel();
    _luaEventTimer?.cancel();
    for (final state in _luaEnabled.values) {
      state.removeListener(_emitLuaState);
      state.dispose();
    }
    _luaStateChanges.dispose();
    super.dispose();
  }
}
