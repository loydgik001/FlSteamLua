import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_paths.dart';
import '../../core/game_entry.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import '../library/library_service.dart';
import 'port_plan.dart';

part 'multiplayer_models.dart';
part 'engine_call.dart';
part 'multiplayer_tasks.dart';

class MultiplayerService extends ChangeNotifier {
  MultiplayerService(
    this.paths, {
    String? enginePath,
    required this.settings,
    required this.tasks,
    this.library,
    this._loadPoster,
  }) : engine =
           enginePath ??
           p.join(
             p.dirname(Platform.resolvedExecutable),
             'multiplayer_engine.exe',
           ) {
    library?.addListener(_libraryChanged);
  }
  final AppPaths paths;
  final SettingsStore settings;
  final TaskCenter tasks;
  AppLocalizations get _text => localizationsFor(settings.language);
  final LibraryService? library;
  final Future<String> Function(int appId)? _loadPoster;
  ({int id, String language, Future<String> url})? _poster;
  String? _trackedGame;
  bool _autoTrack = false;
  JsonObject _profiles = {};
  JsonObject _presets = {};
  bool browsing = false;
  _EngineCall? _browser, _relayQuery;
  bool measuring = false;
  List<RelaySite> relays = [];
  List<OfferedPort> offers = [];
  final avatars = <String, Uint8List>{};
  final links =
      <String, ({int? ping, int? localQuality, int? remoteQuality})>{};
  Completer<String?>? _configuration;
  MultiplayerPreferences? core;
  List<PluginField> adapterFields = [];
  Map<String, String> adapter = {};
  List<JsonObject> rooms = [];
  List<JsonObject> members = [];
  List<JsonObject> banned = [];
  final messages = <({String name, String text, DateTime time})>[];
  String? roomName;
  int? limit;
  DateTime? started;
  GameEntry? game;
  Future<String>? gamePoster(int appId) {
    final load = _loadPoster;
    if (load == null) return null;
    final previous = _poster;
    final language = settings.language;
    if (previous != null &&
        previous.id == appId &&
        previous.language == language) {
      return previous.url;
    }
    final url = load(appId);
    _poster = (id: appId, language: language, url: url);
    return url;
  }

  List<JsonObject> _history = [];
  List<JsonObject> get history => _history;
  bool get remember => core?.history ?? true;
  bool get showStatus => core?.showStatus ?? true;
  bool get anonymous => config[plugin?.account?.anonymous] == 'true';
  bool get sharingPorts => plugin?.sharesPorts(config) ?? false;
  bool get canBrowse => plugin?.browse == true && !anonymous;
  bool _canInvite = false;
  bool get canInvite => phase == RoomPhase.active && _canInvite;
  bool get canModerate =>
      phase == RoomPhase.active && host && plugin?.moderation == true;
  JsonObject get presets => (_presets[plugin?.id] as JsonObject?) ?? {};

  Future<bool> savePreferences(MultiplayerPreferences value) async {
    if (_closed || saving) return false;
    saving = true;
    error = null;
    _publish();
    try {
      final saved = await _query(['preferences', _root], value.toJson());
      core = MultiplayerPreferences.fromJson(saved as JsonObject);
      final data = await _catalog();
      _profiles = (data['settings'] as JsonObject)['plugins'] as JsonObject;
      if (phase == RoomPhase.idle) _load(plugin);
      return true;
    } catch (e) {
      error = _reason(e);
      return false;
    } finally {
      saving = false;
      _publish();
    }
  }

  Future<bool> saveAdapter(Map<String, String> values) async {
    if (_closed || saving) return false;
    saving = true;
    error = null;
    _publish();
    try {
      final result = await _query(['adapter', _root], values) as JsonObject;
      adapter = result.cast<String, String>();
      return true;
    } catch (e) {
      error = _reason(e);
      return false;
    } finally {
      saving = false;
      _publish();
    }
  }

  Future<void> savePreset(String name) async {
    if (locked) return;
    saving = true;
    error = null;
    _publish();
    try {
      final result = await _query(_args('preset'), {
        ..._request(),
        'name': name,
      }) as JsonObject;
      _presets[plugin!.id] = {...presets, name: result['saved']};
    } catch (e) {
      error = _reason(e);
    } finally {
      saving = false;
      _publish();
    }
  }

  Future<void> removePreset(String name) async {
    if (locked) return;
    saving = true;
    error = null;
    _publish();
    try {
      await _query(_args('forget'), {'name': name});
      presets.remove(name);
    } catch (e) {
      error = _reason(e);
    } finally {
      saving = false;
      _publish();
    }
  }

  void applyPreset(String name) {
    final saved = presets[name] as JsonObject;
    _load(plugin, profile: saved);
    _syncGameTrack();
    _publish();
  }

  void selectGame(GameEntry? selected, {bool fromLibrary = false}) {
    final key = plugin?.roomNameKey;
    if (key != null &&
        (fromLibrary || config[key]!.isEmpty || config[key] == game?.name)) {
      config[key] = selected?.name ?? '';
    }
    if (fromLibrary) plan = PortPlan().toJson();
    game = selected;
    _autoTrack =
        selected != null &&
        host &&
        plugin!.supportsPorts &&
        core?.trackGame == true;
    _syncGameTrack();
    _publish();
  }

  bool get waitingForExecutable =>
      _autoTrack && _trackedGame == null && _gameExecutable == null;

  String? get _gameExecutable {
    final selected = game;
    if (selected == null) return null;
    final catalog = library?.games.where((g) => g.appId == selected.appId);
    final path =
        library?.runningExecutables[selected.appId] ??
        catalog?.map((g) => g.executablePath).whereType<String>().firstOrNull ??
        selected.executablePath;
    if (path == null ||
        !p.windows.isAbsolute(path) ||
        !path.toLowerCase().endsWith('.exe')) {
      return null;
    }
    return p.windows.normalize(path);
  }

  void _libraryChanged() {
    if (_closed || !_autoTrack || saving || !sharingPorts) return;
    if (phase != RoomPhase.active && phase != RoomPhase.idle) return;
    final path = _gameExecutable;
    if (path == null || path.toLowerCase() == _trackedGame) return;
    final next = PortPlan.fromJson(plan);
    if (next.tracked.containsKey(path.toLowerCase())) return;
    next.tracked.remove(_trackedGame);
    if (next.tracked.length >= PortPlan.maxPrograms) return;
    next.tracked[path.toLowerCase()] = path;
    if (phase == RoomPhase.idle) {
      _syncGameTrack();
      _publish();
    } else {
      final selection = next.toJson();
      unawaited(
        _configure(
          {
            'command': 'plan',
            'plan': _enginePlan(selection, path.toLowerCase()),
          },
          () {
            _trackedGame = path.toLowerCase();
            plan = selection;
          },
        ),
      );
    }
  }

  void _syncGameTrack() {
    final fresh = PortPlan.fromJson(plan);
    fresh.tracked.remove(_trackedGame);
    _trackedGame = null;
    final path = _autoTrack ? _gameExecutable : null;
    if (path != null && !fresh.tracked.containsKey(path.toLowerCase())) {
      if (fresh.tracked.length == PortPlan.maxPrograms) {
        error = 'trackLimit';
      } else {
        _trackedGame = path.toLowerCase();
        fresh.tracked[_trackedGame!] = path;
      }
    }
    plan = fresh.toJson();
  }

  JsonObject _enginePlan(JsonObject value, [String? key]) {
    key ??= _trackedGame;
    if (key == null) return value;
    final manual = PortPlan.fromJson(value);
    final target = manual.tracked.remove(key);
    return {...manual.toJson(), 'gameTrack': ?target};
  }

  void discardSetup() {
    if (_closed || _session != null) return;
    _load(plugin);
    _publish();
  }

  Future<void> forgetHistory([int? time]) async {
    if (locked || _closed) return;
    saving = true;
    _publish();
    try {
      final result = await _query([
        'history',
        _root,
      ], time == null ? {'all': true} : {'time': time}) as JsonObject;
      _history = (result['items'] as List<dynamic>).cast<JsonObject>();
    } finally {
      saving = false;
      _publish();
    }
  }

  Future<void> browse() async {
    if (locked || _closed || !canBrowse) return;
    final operation = _browser = _EngineCall(engine, _args('browse'));
    browsing = true;
    error = null;
    _publish();
    try {
      final result = await _runTask(
        _text.mpBrowse,
        operation,
        (call, _) => call.query(),
      ) as JsonObject;
      if (operation != _browser) return;
      rooms = (result['items'] as List<dynamic>).cast<JsonObject>();
    } catch (e) {
      if (operation == _browser && e is! TaskCancelled) error = _reason(e);
    } finally {
      if (operation == _browser) {
        _browser = null;
        browsing = false;
        _publish();
      }
    }
  }

  void cancelBrowse() {
    if (!browsing) return;
    _browser?.cancel();
    _browser = null;
    browsing = false;
    scheduleMicrotask(_publish);
  }

  void sendMessage(String value) {
    final text = value.trim();
    if (phase != RoomPhase.active || plugin?.chat != true || text.isEmpty) {
      return;
    }
    _send({'command': 'chat', 'text': text});
  }

  Future<void> measureRelays({required bool asGuest}) async {
    if (measuring || _closed) return;
    final operation = _relayQuery = _EngineCall(engine, [
      ..._args('relays'),
      asGuest ? 'anonymous' : 'client',
    ]);
    measuring = true;
    error = null;
    _publish();
    try {
      final result = await _runTask(
        _text.mpMeasure,
        operation,
        (call, _) => call.query(),
      ) as JsonObject;
      if (operation != _relayQuery) return;
      relays = [
        for (final item
            in (result['items'] as List<dynamic>).cast<JsonObject>())
          (
            id: item['id'] as String,
            name: item['name'] as String,
            ping: item['ping'] as int?,
          ),
      ];
    } catch (e) {
      if (operation == _relayQuery && e is! TaskCancelled) error = _reason(e);
    } finally {
      if (operation == _relayQuery) {
        _relayQuery = null;
        measuring = false;
        _publish();
      }
    }
  }

  void cancelMeasurement() {
    if (!measuring) return;
    _relayQuery?.cancel();
    _relayQuery = null;
    measuring = false;
    scheduleMicrotask(_publish);
  }

  final String engine;
  String get pluginFolder => paths.file('data/multiplayer');
  String get _root => p.join(paths.defaultRoot, 'multiplayer');
  List<MultiplayerPlugin> plugins = [];
  Set<String> disabledIds = {};
  List<MultiplayerPlugin> get enabledPlugins {
    final disabled = disabledIds;
    return plugins.where((plugin) => !disabled.contains(plugin.id)).toList();
  }

  Future<void> setEnabled(MultiplayerPlugin item, bool enabled) async {
    if (locked || _closed) return;
    saving = true;
    _publish();
    try {
      final result = await _runTask(
        enabled ? _text.enable : _text.disable,
        _EngineCall(engine, ['enable', item.path, _root]),
        (operation, _) => operation.query({'enabled': enabled}),
        method: item,
      ) as JsonObject;
      disabledIds = (result['disabled'] as List<dynamic>)
          .cast<String>()
          .toSet();
      if (!enabled && item == plugin || plugin == null) {
        _load(enabledPlugins.firstOrNull);
      }
    } finally {
      saving = false;
      _publish();
    }
  }

  Future<MultiplayerPlugin> inspectPlugin(
    String root, {
    String? manifestPath,
  }) async {
    final data = await _query(['catalog', _root, root]) as JsonObject;
    final entries = (data['plugins'] as List<dynamic>).cast<JsonObject>();
    if (manifestPath != null) {
      for (final entry in entries) {
        if (p.equals(entry['path'] as String, manifestPath)) {
          return _readPlugin(entry);
        }
      }
      throw const MultiplayerFailure('manifest');
    }
    if (entries.length != 1 || (data['invalid'] as List<dynamic>).isNotEmpty) {
      throw const MultiplayerFailure('manifest');
    }
    return _readPlugin(entries.single);
  }

  static Future<MultiplayerPlugin> _readPlugin(JsonObject entry) async {
    final path = entry['path'] as String;
    final manifest = entry['manifest'] as JsonObject;
    Uint8List? icon;
    if (manifest['icon'] case final String file) {
      // Windows must be able to rename the package while its icon is on screen.
      try {
        icon = await File(p.join(p.dirname(path), file)).readAsBytes();
      } on FileSystemException {
        // The package may have moved since the engine read the catalog.
      }
    }
    return MultiplayerPlugin(path, manifest, icon: icon);
  }

  List<String> invalid = [];
  MultiplayerPlugin? plugin;
  RoomPhase _phase = RoomPhase.idle;
  RoomPhase get phase {
    final operation = _session;
    if (operation == null) return RoomPhase.idle;
    if (operation.cancelled || _phase == RoomPhase.idle) {
      return RoomPhase.stopping;
    }
    return _phase;
  }

  bool loading = false, saving = false, accountBusy = false, host = true;
  bool get locked =>
      _session != null ||
      phase != RoomPhase.idle ||
      saving ||
      accountBusy ||
      loading ||
      browsing ||
      measuring;
  String? error, code, address;
  int? peerCount;
  ({String local, List<String> peers})? lan;
  List<JsonObject> shared = [], bindings = [];
  List<MultiplayerFriend>? friends;
  List<MultiplayerFriend> _friendBatch = [];
  bool loadingFriends = false;
  final invitations = <String, bool>{};
  final _identities = <String, ({bool online, String name})>{};
  ({bool online, String name})? get identity =>
      _identities[plugin?.account?.id];
  Uri? authorization;
  _EngineCall? _session, _account;
  Future<void>? _running, _checking;
  bool _closed = false;
  Map<String, String> config = {};
  Map<String, String> _nextSettings = {};
  Map<String, String> get settingsDraft => {...config, ..._nextSettings};
  JsonObject plan = PortPlan().toJson();

  void _publish() {
    if (!_closed) notifyListeners();
  }

  Future<Object?> _query(List<String> args, [JsonObject? body]) =>
      _EngineCall(engine, args).query(body);

  Future<List<JsonObject>> scan() async =>
      ((await _query(['listeners'])) as List<dynamic>).cast<JsonObject>();

  Future<JsonObject> _catalog() async => await _query([
    'catalog',
    _root,
    p.join(p.dirname(engine), 'data', 'multiplayer'),
    pluginFolder,
  ]) as JsonObject;

  Future<void> refresh() async {
    if (locked || _closed) return;
    loading = true;
    error = null;
    _publish();
    try {
      final data = await _catalog();
      final catalog = await Future.wait(
        (data['plugins'] as List<dynamic>).cast<JsonObject>().map(_readPlugin),
      );
      if (_closed) return;
      final preferences = data['settings'] as JsonObject;
      core = MultiplayerPreferences.fromJson(preferences['core'] as JsonObject);
      adapterFields = (data['adapterFields'] as List<dynamic>)
          .cast<JsonObject>()
          .map(PluginField.new)
          .toList();
      adapter = (preferences['adapter'] as JsonObject).cast<String, String>();
      disabledIds = (preferences['disabled'] as List<dynamic>)
          .cast<String>()
          .toSet();
      _profiles = preferences['plugins'] as JsonObject;
      _history = (preferences['history'] as List<dynamic>).cast<JsonObject>();
      _presets = preferences['presets'] as JsonObject;
      final selected = plugin?.id ?? preferences['selected'] as String;
      plugins = catalog;
      invalid = (data['invalid'] as List<dynamic>).cast<String>();
      final target =
          enabledPlugins.where((p) => p.id == selected).firstOrNull ??
          enabledPlugins.firstOrNull;
      _load(target);
      if (invalid.isNotEmpty) _reportIssue(_text.mpRefresh, 'manifest');
    } catch (e) {
      error = _reason(e);
      _reportIssue(_text.mpRefresh, error!);
    } finally {
      loading = false;
      _publish();
    }
  }

  void _load(MultiplayerPlugin? selection, {JsonObject? profile}) {
    rooms = [];
    relays = [];
    _nextSettings = {};
    // Presets describe room rules and ports, independent of the chosen game.
    if (profile == null) {
      game = null;
      _autoTrack = false;
      _poster = null;
    }
    _trackedGame = null;
    plugin = selection;
    config = {};
    plan = PortPlan().toJson();
    if (selection == null) return;
    final values = profile ?? _profiles[selection.id] as JsonObject? ?? {};
    final saved = values['config'];
    for (final field in selection.fields) {
      config[field.key] =
          (saved as JsonObject?)?[field.key] as String? ?? field.initial;
    }
    if (values['plan'] case final JsonObject data) {
      try {
        plan = PortPlan.fromJson(data).toJson();
      } on FormatException {
        error = 'invalidPlan';
      }
    }
    host = values['role'] != 'join';
  }

  void choose(MultiplayerPlugin selection) {
    if (locked || plugin == selection || disabledIds.contains(selection.id)) {
      return;
    }
    error = null;
    authorization = null;
    _load(selection);
    _publish();
  }

  void setHost(bool value) {
    if (locked) return;
    host = value;
    for (final field in plugin!.fields) {
      if (field.room && field.kind == FieldKind.secret) {
        config[field.key] = '';
      }
    }
    error = null;
    _publish();
  }

  void update(String key, String value) {
    config[key] = value;
    error = null;
    _publish();
  }

  List<PluginField> get visibleFields => fieldsFor(config);

  List<PluginField> fieldsFor(
    Map<String, String> values, {
    bool settings = false,
    List<PluginField>? fields,
  }) {
    final visible = <String, String>{};
    final result = <PluginField>[];
    for (final field in fields ?? plugin!.fields) {
      if (!settings &&
          field.role != null &&
          field.role != (host ? 'host' : 'join')) {
        continue;
      }
      if (!field.when.entries.every((e) => visible[e.key] == e.value)) continue;
      result.add(field);
      visible[field.key] = values[field.key]!;
    }
    return result;
  }

  List<String> _args(String action) => [action, plugin!.path, _root];
  JsonObject _request() => {
    'protocol': 1,
    'plugin': plugin!.id,
    'role': host ? 'host' : 'join',
    'config': settingsDraft,
    if (host && sharingPorts) 'plan': _enginePlan(plan),
  };
  String _reason(Object e) => switch (e) {
    MultiplayerFailure(:final code) => code,
    TaskExclusiveException() => 'exclusive',
    TimeoutException() => 'timeout',
    FormatException() || TypeError() => 'protocol',
    _ => 'runtime',
  };

  String errorMessage(String code, AppLocalizations text) =>
      plugin?.errors[code]?.get(text.localeName) ??
      switch (code) {
        'runtime' => text.mpRuntimeError,
        'protocol' => text.mpProtocolError,
        'auth' => text.mpLoginError,
        'invite' => text.mpInviteError,
        'launch' || 'exited' => text.mpLaunchError,
        'disconnected' => text.mpDisconnected,
        'ports' => text.mpPortError,
        'processes' => text.mpPickerScanFailed,
        'timeout' => text.mpTimeout,
        'bind' => text.mpBindError,
        'config' => text.mpConfigError,
        'manifest' => text.mpPackageInvalid,
        'save' => text.mpSaveError,
        'invalidPlan' => text.mpPickerInvalid,
        'trackLimit' => text.mpPickerLimit,
        'exclusive' => text.storageChangeBlockedByTasks,
        'kicked' => text.mpKicked,
        'banned' => text.mpBanned,
        _ => text.mpError(code),
      };

  Future<bool> savePlugin(Map<String, String> values) async {
    if (_closed || saving || accountBusy || measuring) return false;
    saving = true;
    error = null;
    _publish();
    try {
      final settings = {
        for (final field in plugin!.fields.where((f) => !f.room))
          field.key: values[field.key]!,
      };
      final result = await _query(_args('options'), settings) as JsonObject;
      if (_closed) return false;
      _profiles[plugin!.id] = result['saved'];
      if (phase == RoomPhase.idle) {
        config.addAll(settings);
      } else {
        _nextSettings = settings;
      }
      return true;
    } catch (e) {
      error = _reason(e);
      return false;
    } finally {
      saving = false;
      _publish();
    }
  }

  Future<bool> configureRoom(Map<String, String> changes) => changes.isEmpty
      ? Future.value(true)
      : _configure({
          'command': 'configure',
          'config': changes,
        }, () => config.addAll(changes));

  Future<bool> _configure(JsonObject command, VoidCallback apply) async {
    if (phase != RoomPhase.active || !host || saving) return false;
    final response = _configuration = Completer<String?>();
    saving = true;
    error = null;
    _publish();
    try {
      _send(command);
      final failure = await response.future;
      if (phase != RoomPhase.active) return false;
      if (failure != null) {
        error = failure;
        return false;
      }
      apply();
      return true;
    } finally {
      _configuration = null;
      saving = false;
      _publish();
    }
  }

  void bind(OfferedPort offer, int? local) {
    if (phase != RoomPhase.active || !offers.contains(offer)) return;
    error = null;
    _send({
      'command': 'bind',
      'endpoint': {'protocol': offer.protocol, 'port': offer.port},
      'local': local,
    });
    _publish();
  }

  Future<void> changePlan(JsonObject value) async {
    void apply() {
      plan = value;
      if (_trackedGame != null &&
          !PortPlan.fromJson(value).tracked.containsKey(_trackedGame)) {
        _trackedGame = null;
        _autoTrack = false;
      }
    }

    if (phase == RoomPhase.idle) {
      apply();
      error = null;
      _publish();
      return;
    }
    await _configure({'command': 'plan', 'plan': _enginePlan(value)}, apply);
  }

  void start() {
    if (locked || _closed || plugin == null) return;
    _phase = RoomPhase.starting;
    error = null;
    authorization = null;
    if (_autoTrack) _syncGameTrack();
    final operation = _session = _EngineCall(engine, _args('start'));
    _running = _connect(operation);
    _publish();
  }

  Future<void> _runRoom(_EngineCall operation, TaskContext task) async {
    final request = {
      ..._request(),
      if (game case final selected?)
        'game': {'id': selected.appId, 'name': selected.name},
    };
    task.report(_text.mpOpening);
    if (host && sharingPorts) {
      final ports = PortPlan.fromJson(plan);
      task.log(_text.mpPortCount(ports.manual.length, ports.tracked.length));
    }
    String? terminal;
    await for (final event in operation.events(request)) {
      if (operation.cancelled) continue;
      final previousCount = peerCount;
      _event(event);
      switch (event['event']) {
        case 'ready':
          task.report(host ? _text.mpHosting : _text.mpJoined);
        case 'members' || 'peers' when peerCount != previousCount:
          task.log(_text.mpPeers(peerCount!));
        case 'sharing':
          task.log(_text.mpPortChanges(shared.length));
        case 'notice' || 'error':
          if (event['event'] == 'error') terminal = error;
          task.log(_diagnostic(error!));
        case 'configured':
          final problem = event['error'] as String?;
          task.log(problem == null ? _text.mpSaved : _diagnostic(problem));
        case 'offers' when error == 'bind':
          task.log(_diagnostic('bind'));
        case 'invited' when event['sent'] == false:
          task.log(_text.mpSendFailed);
      }
      _publish();
    }
    if (terminal != null) throw MultiplayerFailure(terminal);
    if (!operation.cancelled && _phase != RoomPhase.idle) {
      throw const MultiplayerFailure('exited');
    }
    if (!task.isCancelled && started != null) task.report(_text.mpSessionEnded);
  }

  Future<void> _connect(_EngineCall operation) async {
    try {
      await _runTask(
        host ? _text.mpHost : _text.mpJoin,
        operation,
        _runRoom,
        room: true,
      );
    } on TaskCancelled {
      error = null;
    } catch (e) {
      error = _reason(e);
    } finally {
      _session = null;
      _canInvite = false;
      if (_configuration case final pending? when !pending.isCompleted) {
        pending.complete('disconnected');
      }
      address = code = null;
      _clearFriends();
      invitations.clear();
      shared = [];
      bindings = [];
      offers = [];
      avatars.clear();
      links.clear();
      peerCount = null;
      lan = null;
      members = [];
      banned = [];
      messages.clear();
      roomName = null;
      limit = null;
      started = null;
      final next = _nextSettings;
      _load(plugin);
      config.addAll(next);
      _publish();
    }
  }

  void _event(JsonObject e) {
    switch (e['event']) {
      case 'phase':
        _phase = RoomPhase.values.byName(e['phase'] as String);
      case 'profile':
        _profiles[plugin!.id] = e['saved'];
      case 'history':
        _history = (e['items'] as List<dynamic>).cast<JsonObject>();
      case 'ready':
        _phase = RoomPhase.values.byName(e['phase'] as String);
        address = e['address'] as String;
        code = e['code'] as String?;
        started = DateTime.fromMillisecondsSinceEpoch(e['started'] as int);
        _canInvite = e['canInvite'] as bool;
      case 'bans':
        banned = (e['items'] as List<dynamic>).cast<JsonObject>();
      case 'members':
        members = (e['items'] as List<dynamic>).cast<JsonObject>();
        final present = members.map((member) => member['id'] as String).toSet();
        avatars.removeWhere((id, _) => !present.contains(id));
        links.removeWhere((id, _) => !present.contains(id));
        peerCount = e['count'] as int;
      case 'link':
        links[e['id'] as String] = (
          ping: e['ping'] as int?,
          localQuality: e['localQuality'] as int?,
          remoteQuality: e['remoteQuality'] as int?,
        );
      case 'room':
        roomName = e['name'] as String;
        limit = e['limit'] as int;
      case 'avatar':
        final hex = e['rgba'] as String;
        avatars[e['id'] as String] = Uint8List.fromList([
          for (int i = 0; i < hex.length; i += 2)
            int.parse(hex.substring(i, i + 2), radix: 16),
        ]);
      case 'configured':
        _configuration!.complete(e['error'] as String?);
      case 'offers':
        final previous = offers;
        offers = [
          for (final item in (e['items'] as List<dynamic>).cast<JsonObject>())
            (
              protocol: item['endpoint']['protocol'] as String,
              port: item['endpoint']['port'] as int,
              local: item['local'] as int?,
              failed: item['failed'] as bool,
              declined: item['declined'] as bool,
            ),
        ];
        if (offers.any((o) => o.failed && !previous.contains(o)) ||
            listEquals(previous, offers) && offers.any((o) => o.failed)) {
          error = 'bind';
        }
      case 'chat':
        if (messages.length >= 200) messages.removeAt(0);
        messages.add((
          name: e['name'] as String,
          text: e['text'] as String,
          time: DateTime.now(),
        ));
      case 'lan':
        lan = (
          local: e['local'] as String,
          peers: (e['peers'] as List<dynamic>).cast<String>(),
        );
      case 'peers':
        peerCount = e['count'] as int;
      case 'sharing':
        shared = (e['ports'] as List<dynamic>).cast<JsonObject>();
      case 'bindings':
        bindings = (e['ports'] as List<dynamic>).cast<JsonObject>();
      case 'availability':
        _canInvite = e['friends'] as bool;
        if (!canInvite) _clearFriends();
      case 'friends':
        for (final item in (e['items'] as List<dynamic>).cast<JsonObject>()) {
          _friendBatch.add((
            id: item['id'] as String,
            name: item['name'] as String,
            online: item['online'] as bool?,
          ));
        }
        if (e['more'] != true) {
          friends = _friendBatch;
          _friendBatch = [];
          loadingFriends = false;
        }
      case 'invited':
        invitations[e['id'] as String] = e['sent'] as bool;
      case 'notice':
      case 'error':
        error = e['code'] as String;
      default:
        throw const MultiplayerFailure('protocol');
    }
  }

  void _send(JsonObject command) => _session?.send(command);

  void removeMember(String id, {required bool ban}) =>
      _send({'command': ban ? 'ban' : 'kick', 'id': id});

  void unban(String id) => _send({'command': 'unban', 'id': id});

  void _clearFriends() {
    friends = null;
    _friendBatch = [];
    loadingFriends = false;
  }

  void listFriends() {
    if (!canInvite || loadingFriends) return;
    loadingFriends = true;
    _send({'command': 'friends'});
    _publish();
  }

  void invite(String id) {
    if (canInvite) {
      _send({'command': 'invite', 'id': id});
    }
  }

  Future<void> stop() async {
    final operation = _session;
    if (operation == null) return;
    if (!operation.cancelled) {
      operation.cancel(graceful: true);
      _publish();
    }
    await _running;
  }

  void accountAction(String action) {
    if (locked || _closed) return;
    accountBusy = true;
    error = null;
    authorization = null;
    final operation = _account = _EngineCall(engine, _args(action));
    _checking = _accountAction(action, operation);
    _publish();
  }

  Future<void> _accountAction(String action, _EngineCall operation) async {
    final provider = plugin!.account!;
    final label = switch (action) {
      'login' => _text.signIn,
      'logout' => _text.signOut,
      _ => _text.mpRefreshAccount,
    };
    try {
      await _runTask(label, operation, (operation, task) async {
        await for (final event in operation.events()) {
          if (operation.cancelled) return;
          switch (event['event']) {
            case 'account':
              _identities[provider.id] = (
                online: event['online'] as bool,
                name: event['name'] as String,
              );
              return;
            case 'authorize':
              final url = Uri.parse(event['url'] as String);
              if (!(url.scheme == 'https' &&
                      url.host.isNotEmpty &&
                      url.userInfo.isEmpty) &&
                  url.toString() != 'steam://open/main') {
                throw const MultiplayerFailure('protocol');
              }
              task.report(_text.mpLoginWait);
              authorization = url;
              _publish();
              await openAuthorization();
            case 'error':
              throw MultiplayerFailure(event['code'] as String);
            default:
              throw const MultiplayerFailure('protocol');
          }
        }
        if (!operation.cancelled) throw const MultiplayerFailure('exited');
      });
    } on TaskCancelled {
      error = null;
    } catch (e) {
      error = _reason(e);
    } finally {
      _account = null;
      accountBusy = false;
      authorization = null;
      _publish();
    }
  }

  Future<void> openAuthorization() async {
    try {
      if (!await launchUrl(
        authorization!,
        mode: LaunchMode.externalApplication,
      )) {
        throw const MultiplayerFailure('auth');
      }
    } catch (_) {
      error = 'auth';
      _publish();
    }
  }

  void cancelAccount() {
    _account?.cancel();
  }

  Future<void> shutdown() async {
    _closed = true;
    _browser?.cancel();
    _relayQuery?.cancel();
    cancelAccount();
    await stop();
    await _checking;
  }

  @override
  void dispose() {
    library?.removeListener(_libraryChanged);
    _closed = true;
    _browser?.cancel();
    _relayQuery?.cancel();
    cancelAccount();
    _session?.cancel();
    super.dispose();
  }
}
