part of 'cloud_service.dart';

class Cloud760File {
  const Cloud760File({
    required this.name,
    required this.size,
    required this.timestamp,
    required this.persisted,
  });
  final String name;
  final int size, timestamp;
  final bool persisted;
  int? get gameAppId => int.tryParse(
    RegExp(r'^st/([1-9][0-9]*)/').firstMatch(name)?.group(1) ?? '',
  );

  factory Cloud760File.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final size = json['size'];
    final timestamp = json['timestamp'];
    final persisted = json['persisted'];
    if (name is! String ||
        size is! int ||
        timestamp is! int ||
        persisted is! bool) {
      throw const FormatException('Invalid Steam 760 file');
    }
    return Cloud760File(
      name: name,
      size: size,
      timestamp: timestamp,
      persisted: persisted,
    );
  }
}

class Cloud760Inventory {
  const Cloud760Inventory({required this.accountId, required this.files});
  final String accountId;
  final List<Cloud760File> files;

  factory Cloud760Inventory.fromJson(Map<String, dynamic> json) {
    final account = json['account_id'];
    if (json['inventory'] != 'steam_known_files' ||
        account is! String ||
        !RegExp(r'^[1-9][0-9]*$').hasMatch(account) ||
        (int.tryParse(account) ?? 0x100000000) > 0xffffffff ||
        json['files'] is! List) {
      throw const FormatException('Invalid Steam 760 inventory');
    }
    return Cloud760Inventory(
      accountId: account,
      files: (json['files'] as List)
          .map(
            (v) => Cloud760File.fromJson(Map<String, dynamic>.from(v as Map)),
          )
          .toList(),
    );
  }
}

extension CloudSteam760 on CloudService {
  bool get supportsSteam760 => _capabilities.steam760;
  CloudPluginCapabilities get pluginCapabilities => _capabilities;
  List<String> get availableProviders => [
    ...CloudService.providers,
    if (supportsSteam760) 'steam760',
  ];

  Future<void> refreshPluginCapabilities({bool force = false}) async {
    if (_cloudClosed || _storagePaused) return;
    final config = _kernelRoot().isEmpty ? '' : (await _readKernelConfig()).$2;
    final path = _kernelRoot().isEmpty ? '' : _pluginTarget(config);
    final file = File(path);
    final exists = path.isNotEmpty && await file.exists();
    final stat = exists ? await file.stat() : null;
    if (_cloudClosed || _storagePaused) return;
    final identity =
        '$path|${stat?.size}|${stat?.modified.microsecondsSinceEpoch}|${stat?.changed.microsecondsSinceEpoch}';
    if (!force && identity == _capabilityIdentity) return;
    final generation = ++_capabilityGeneration;
    CloudPluginCapabilities capabilities = const CloudPluginCapabilities();
    if (exists) {
      try {
        capabilities = await _capabilityProbe(path);
      } catch (_) {
        // A failed external probe provides no capability proof.
      }
    }
    if (generation != _capabilityGeneration) return;
    if (_cloudClosed || _storagePaused) return;
    final changed =
        _capabilityIdentity != identity ||
        _capabilities.steam760 != capabilities.steam760;
    if (_capabilityIdentity != identity) _providerCapabilities.clear();
    _capabilityIdentity = identity;
    final lost = supportsSteam760 && !capabilities.steam760;
    _capabilities = capabilities;
    if (lost) {
      _worker.cancelPluginSession();
      _providerCapabilities.clear();
      _saves.removeWhere(
        (save) =>
            save.isRemote &&
            usesNativeProvider(storage(save.storageId).provider),
      );
    }
    _watchPlugin(file);
    if (changed) _notify();
  }

  void _watchPlugin(File plugin) {
    if (_watchedPluginPath == plugin.path && _pluginWatcher != null) return;
    _pluginWatcher?.cancel();
    _pluginWatcher = null;
    _watchedPluginPath = null;
    final directory = plugin.parent;
    if (!directory.existsSync()) return;
    _pluginWatcher = directory.watch().listen((event) {
      final destination = event is FileSystemMoveEvent
          ? event.destination
          : null;
      if (!p.equals(event.path, plugin.path) &&
          (destination == null || !p.equals(destination, plugin.path))) {
        return;
      }
      _probeDebounce?.cancel();
      _probeDebounce = Timer(const Duration(milliseconds: 250), () {
        unawaited(
          refreshStatus().catchError((Object error) {
            lastError = error.toString();
            _notify();
          }),
        );
      });
    }, onError: (Object _) {});
    _watchedPluginPath = plugin.path;
  }

  Future<void> _require760() async {
    await refreshPluginCapabilities();
    if (_cloudClosed) throw const TaskCancelled();
    if (!supportsSteam760) throw StateError(_l10n.cloud760Unsupported);
  }

  Future<void> _requireSteam760Running() async {
    final running = await _processReader();
    if (!running.any(
      (v) => p.basename(v.executablePath).toLowerCase() == 'steam.exe',
    )) {
      throw StateError(_l10n.cloud760SteamRequired);
    }
  }

  Future<String> _ensureSteam760ProviderInit() async {
    final init = File(p.join(configDirectory, 'host-provider.json'));
    final initBytes = utf8.encode(
      jsonEncode({'steam_path': settings.steamPath}),
    );
    if (!await init.exists() ||
        !listEquals(await init.readAsBytes(), initBytes)) {
      await coordinator.run([
        ResourceAccess.write(_providerInitScope),
      ], () => writeBytesAtomic(init, initBytes));
    }
    return init.path;
  }

  Future<Map<String, dynamic>> runSteam760(
    Map<String, dynamic> request, {
    TaskContext? context,
  }) {
    final scope = ResourceScope.named('steam-cloud-760', [
      _resourcePath(settings.steamPath),
    ]);
    final reads =
        request['operation'] == 'list' || request['operation'] == 'quota';
    return _coordinate([
      ResourceAccess.read(_pluginScope),
      reads ? ResourceAccess.read(scope) : ResourceAccess.write(scope),
    ], () => _runSteam760(request, context: context));
  }

  Future<Map<String, dynamic>> _runSteam760(
    Map<String, dynamic> request, {
    TaskContext? context,
  }) async {
    if (_cloudClosed) throw const TaskCancelled();
    await _requireSteam760Running();
    context?.report(_l10n.cloud760Connecting);
    final result = await _steam760Runner(
      steamPath: settings.steamPath,
      request: request,
      context: context,
    );
    if (result['app_id'] != 760 || result['ok'] is! bool) {
      throw const FormatException('Invalid Steam 760 result');
    }
    if (result['ok'] != true && result['results'] is! List) {
      throw StateError(_l10n.cloud760OperationFailed('${result['error']}'));
    }
    return result;
  }

  Future<Cloud760Inventory> readSteam760Inventory({
    TaskContext? context,
  }) async {
    final result = await runSteam760({'operation': 'list'}, context: context);
    return Cloud760Inventory.fromJson(result);
  }

  Future<List<Cloud760File>> listSteam760({TaskContext? context}) async =>
      (await readSteam760Inventory(context: context)).files;

  Map<String, dynamic> _parseProviderSteam760Quota(Map<String, dynamic> value) {
    final capabilities = CloudProviderCapabilities.fromJson(value);
    if (capabilities.provider != 'steam760' ||
        !capabilities.fileLayout ||
        !capabilities.requiresSteamSession) {
      throw const FormatException('Invalid Steam 760 provider quota');
    }
    final identity = value['identity'];
    final account = identity is String ? int.tryParse(identity) : null;
    if (identity is! String ||
        !RegExp(r'^[1-9][0-9]*$').hasMatch(identity) ||
        account == null ||
        account > 0xffffffff) {
      throw const FormatException('Invalid Steam 760 quota identity');
    }
    int number(String key, {bool positive = false}) {
      final current = value[key];
      if (current is! int || current < 0 || (positive && current == 0)) {
        throw const FormatException('Invalid Steam 760 quota value');
      }
      return current;
    }

    final usedBytes = number('used_bytes');
    final usedFiles = number('used_files');
    final maxBytes = number('max_bytes', positive: true);
    final maxFiles = number('max_files');
    final accountEnabled = value['account_enabled'];
    final appEnabled = value['app_enabled'];
    if ((accountEnabled != null && accountEnabled is! bool) ||
        (appEnabled != null && appEnabled is! bool) ||
        ((accountEnabled == null) != (appEnabled == null))) {
      throw const FormatException('Invalid Steam 760 quota state');
    }
    return {
      'account_id': identity,
      'total_bytes': maxBytes,
      'available_bytes': usedBytes >= maxBytes ? 0 : maxBytes - usedBytes,
      'used_bytes': usedBytes,
      'used_files': usedFiles,
      'max_bytes': maxBytes,
      'max_files': maxFiles,
      if (accountEnabled is bool && appEnabled is bool) ...{
        'account_enabled': accountEnabled,
        'app_enabled': appEnabled,
      },
    };
  }

  Future<Map<String, dynamic>?> _providerSteam760Quota({
    TaskContext? context,
  }) async {
    try {
      await refreshPluginCapabilities();
      if (_cloudClosed) throw const TaskCancelled();
      if (!supportsSteam760) return null;
      final plugin = await inspectPlugin();
      if (!plugin.installed) return null;
      final initPath = await _ensureSteam760ProviderInit();
      context?.checkCancelled();
      final result = await _coordinate(
        [
          ResourceAccess.read(_pluginScope),
          ResourceAccess.read(_providerInitScope),
          ResourceAccess.read(ResourceScope.file(plugin.path)),
        ],
        () async {
          if (_cloudClosed) throw const TaskCancelled();
          return _worker.providerQuota(
            library: plugin.path,
            provider: 'steam760',
            initPath: initPath,
            requiresSteamSession: true,
            context: context,
          );
        },
      );
      context?.checkCancelled();
      return _parseProviderSteam760Quota(result);
    } on TaskCancelled {
      rethrow;
    } catch (_) {
      if (_cloudClosed) throw const TaskCancelled();
      return null;
    }
  }

  Future<Map<String, dynamic>> quotaSteam760({TaskContext? context}) async {
    if (_cloudClosed) throw const TaskCancelled();
    await _requireSteam760Running();
    context?.report(_l10n.cloud760Connecting);
    final providerQuota = await _providerSteam760Quota(context: context);
    if (providerQuota != null) return providerQuota;
    if (_cloudClosed) throw const TaskCancelled();
    context?.checkCancelled();
    final result = await runSteam760({'operation': 'quota'}, context: context);
    final value = result['quota'];
    if (value is! Map ||
        value['total_bytes'] is! int ||
        value['available_bytes'] is! int) {
      throw const FormatException('Invalid Steam 760 quota');
    }
    return Map<String, dynamic>.from(value);
  }
}
