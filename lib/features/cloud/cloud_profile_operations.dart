part of 'cloud_service.dart';

extension CloudProfileOperations on CloudService {
  Future<void> loadProfiles() async {
    final revision = _profileRevision;
    final writing = _profileWrites != 0;
    if (await _profilesFile.exists()) {
      final data = jsonDecode(await _profilesFile.readAsString());
      if (data is! Map || data['profiles'] is! List) {
        throw const FormatException('Invalid storage profiles');
      }
      final profiles = (data['profiles'] as List)
          .map(
            (v) => CloudStorageProfile.fromJson(
              Map<String, dynamic>.from(v as Map),
            ),
          )
          .toList();
      if (!writing && _profileWrites == 0 && revision == _profileRevision) {
        _profiles = profiles;
      }
    }
    final config = await _readConfig();
    _activeStorageId = config['flsteamlua_storage_id'] as String? ?? 'current';
    if (_profiles.every((v) => v.id != _activeStorageId)) {
      _activeStorageId = 'current';
    }
    if (_browsingStorageId != null &&
        !storageProfiles.any((v) => v.id == _browsingStorageId)) {
      _browsingStorageId = null;
    }
  }

  List<CloudStorageProfile> get storageProfiles => [
    if (_activeStorageId == 'current' &&
        !_profiles.any((v) => v.id == 'current'))
      CloudStorageProfile(
        id: 'current',
        name: _l10n.cloudCurrentStorage,
        provider: provider,
        summary: provider == 'folder' ? syncPath : provider,
        folder: syncPath,
      ),
    ..._profiles,
  ];
  List<CloudStorageProfile> get savedStorageProfiles =>
      List.unmodifiable(_profiles);
  bool _nativeCurrent(String id) =>
      id == 'current' && !_profiles.any((v) => v.id == 'current');
  String get activeStorageId => _activeStorageId;
  String get browsingStorageId => _browsingStorageId ?? _activeStorageId;
  CloudStorageProfile storage(String id) =>
      storageProfiles.firstWhere((v) => v.id == id);
  CloudStorageProfile get browsingStorage => storage(browsingStorageId);
  File get _profilesFile => File(paths.file('data/cloud-storages.json'));
  String _profileToken(String id) =>
      p.join(configDirectory, 'profiles', '$id.json');

  Future<String> _nativeTokenPath(
    String provider,
    Map<String, dynamic> config,
  ) async {
    final registered =
        (config['token_paths'] as Map?)?[provider] as String? ??
        config['token_path'] as String?;
    if (registered != null && await File(registered).exists()) {
      return registered;
    }
    return credentials.path(provider);
  }

  Future<void> _saveProfiles() async {
    _profileWrites++;
    _profileRevision++;
    try {
      await coordinator.run(
        [ResourceAccess.write(ResourceScope.file(_profilesFile.path))],
        () => atomicWrite(
          _profilesFile,
          utf8.encode(
            jsonEncode({'profiles': _profiles.map((v) => v.toJson()).toList()}),
          ),
        ),
      );
    } finally {
      _profileWrites--;
      _profileRevision++;
    }
  }

  Future<Map<String, dynamic>> storageValues(String id) async {
    final profile = storage(id);
    if (!providerAvailable(profile.provider)) return {};
    if (profile.provider == 'folder') return {'folder': profile.folder};
    if (usesNativeProvider(profile.provider)) return {};
    if (_nativeCurrent(id)) {
      final cfg = await _readConfig();
      final token = await _nativeTokenPath(profile.provider, cfg);
      final values =
          await CloudCredentialStore(
            configDirectory,
            credentials.codec,
            overrides: {profile.provider: token},
          ).read(profile.provider) ??
          {};
      return {
        ...values,
        if (profile.provider == 'gdrive')
          'upload_inflight_mb': _googleDriveUploadBuffer(cfg),
      };
    }
    final values =
        await CloudCredentialStore(
          configDirectory,
          credentials.codec,
          overrides: {profile.provider: _profileToken(id)},
        ).read(profile.provider) ??
        {};
    if (profile.provider == 'gdrive') {
      values['upload_inflight_mb'] = _googleDriveUploadBuffer(values);
    }
    return values;
  }

  Map<String, dynamic> validateStorage(
    String kind,
    Map<String, dynamic> input,
  ) {
    final values = {...input};
    if (usesNativeProvider(kind)) {
      if (!supportsSteam760) throw StateError(_l10n.cloud760Unsupported);
      return {};
    }
    for (final key in [
      'url',
      'endpoint',
      'region',
      'bucket',
      'account_id',
      'key_prefix',
      'folder',
      'username',
    ]) {
      if (values[key] is String) values[key] = (values[key] as String).trim();
    }
    if (kind == 'folder') {
      if (!p.isAbsolute(values['folder'] as String? ?? '')) {
        throw FormatException(_l10n.cloudFolderAbsolute);
      }
      return values;
    }
    if (kind == 'webdav') {
      final config = WebDavConfig.fromJson(values);
      WebDavRemoteStore(client, config);
      if ([
                'auto',
                'basic',
                'digest',
                'ntlm',
                'negotiate',
              ].contains(config.auth) &&
              config.username.isEmpty ||
          config.auth == 'bearer' && config.bearerToken.isEmpty) {
        throw FormatException(_l10n.cloudCredentialsRequired);
      }
      return config.toJson();
    }
    if (kind == 's3' || kind == 'r2') {
      final normalized = kind == 'r2' ? _r2Config(values) : values;
      S3RemoteStore(client, S3Config.fromJson(normalized));
      return {...normalized};
    }
    if (!{'gdrive', 'onedrive'}.contains(kind)) {
      throw FormatException(_l10n.cloudUnknownStorage);
    }
    if ((values['refresh_token'] as String? ?? '').isEmpty) {
      throw StateError(_l10n.cloudAuthorizeFirst);
    }
    if (kind == 'gdrive') {
      values['upload_inflight_mb'] = _googleDriveUploadBuffer(values);
    }
    return values;
  }

  Future<RemoteStore> _storeFor(
    String kind,
    Map<String, dynamic> values, {
    Future<void> Function(Map<String, dynamic>)? persist,
    TaskContext? context,
    CloudHttpRequests? requests,
  }) async {
    if (_remoteOverride != null && kind != 'folder') return _remoteOverride;
    if (usesNativeProvider(kind)) {
      await _require760();
      final plugin = await inspectPlugin();
      final capabilities = await _worker.providerInfo(plugin.path, kind);
      _providerCapabilities[kind] = capabilities;
      if (capabilities.requiresSteamSession) await _requireSteam760Running();
      final init = File(p.join(configDirectory, 'host-provider.json'));
      final initBytes = utf8.encode(
        jsonEncode({'steam_path': settings.steamPath}),
      );
      if (!await init.exists() ||
          !listEquals(await init.readAsBytes(), initBytes)) {
        await coordinator.run([
          ResourceAccess.write(_providerInitScope),
        ], () => atomicWrite(init, initBytes));
      }
      return NativeProviderRemoteStore(
        provider: kind,
        initPath: init.path,
        capabilities: capabilities,
        context: context,
        execute:
            ({
              required provider,
              required initPath,
              required request,
              required requiresSteamSession,
              context,
            }) => _worker.providerFiles(
              library: plugin.path,
              provider: provider,
              initPath: initPath,
              request: request,
              requiresSteamSession: requiresSteamSession,
              context: context,
            ),
      );
    }
    final httpRequests = requests ?? _httpRequests;
    Future<String> token() => oauth.tokenFor(
      kind,
      values,
      persist ??
          (next) async {
            values.addAll(next);
          },
      context: context,
      requests: httpRequests,
    );
    return switch (kind) {
      'folder' => FolderRemoteStore(values['folder'] as String),
      'webdav' => WebDavRemoteStore(
        client,
        WebDavConfig.fromJson(values),
        requests: httpRequests,
        context: context,
      ),
      's3' => S3RemoteStore(
        client,
        S3Config.fromJson(values),
        requests: httpRequests,
        context: context,
      ),
      'r2' => S3RemoteStore(
        client,
        S3Config.fromJson(_r2Config(values)),
        requests: httpRequests,
        context: context,
      ),
      'gdrive' => GoogleDriveRemoteStore(
        client,
        token,
        requests: httpRequests,
        context: context,
      ),
      'onedrive' => OneDriveRemoteStore(
        client,
        token,
        requests: httpRequests,
        context: context,
      ),
      _ => throw StateError(_l10n.cloudUnknownStorage),
    };
  }

  Future<RemoteStore> remoteFor(String id, {TaskContext? context}) =>
      _remoteFor(id, context: context);

  Future<RemoteStore> _remoteFor(
    String id, {
    TaskContext? context,
    CloudHttpRequests? requests,
  }) async {
    final profile = storage(id);
    return _storeFor(
      profile.provider,
      await storageValues(id),
      context: context,
      requests: requests,
      persist: (values) async {
        final cfg = await _readConfig();
        final token = _nativeCurrent(id)
            ? await _nativeTokenPath(profile.provider, cfg)
            : _profileToken(id);
        await CloudCredentialStore(
          configDirectory,
          credentials.codec,
          overrides: {profile.provider: token},
        ).write(profile.provider, values);
      },
    );
  }

  Future<CloudTarget> _target(
    String id,
    String kind,
    Map<String, dynamic> values, {
    TaskContext? context,
  }) async {
    if (usesNativeProvider(kind)) {
      final remote = await _storeFor(
        kind,
        values,
        context: context,
      ) as NativeProviderRemoteStore;
      final identity = await remote.identity();
      if (identity.isEmpty) throw StateError(_l10n.cloudAuthorizeFirst);
      return _nativeTarget(id, kind, identity);
    }
    final identity = switch (kind) {
      'folder' => p.normalize(values['folder'] as String),
      'webdav' =>
        '${Uri.parse(values['url'] as String).normalizePath()}|${values['username'] ?? ''}|${values['key_prefix'] ?? ''}|${values['bearer_token'] ?? ''}|${values['extra_headers'] ?? ''}',
      's3' || 'r2' =>
        '${_r2IfNeeded(kind, values)['endpoint']}|${values['bucket']}|${values['key_prefix'] ?? ''}',
      _ => values['remote_account_id'] as String? ?? '',
    };
    if (identity.isEmpty) throw StateError(_l10n.cloudAuthorizeFirst);
    return CloudTarget(
      storageId: id,
      provider: kind,
      fingerprint: sha256.convert(utf8.encode('$kind|$identity')).toString(),
      summary: _storageSummary(kind, values),
    );
  }

  CloudTarget _nativeTarget(String id, String kind, String identity) =>
      CloudTarget(
        storageId: id,
        provider: kind,
        fingerprint: sha256.convert(utf8.encode('$kind|$identity')).toString(),
        summary: '$kind · $identity',
      );

  String _storageSummary(
    String kind,
    Map<String, dynamic> values,
  ) => switch (kind) {
    'folder' => p.normalize(values['folder'] as String),
    'webdav' => '${values['url']} / ${values['key_prefix'] ?? ''}',
    's3' || 'r2' =>
      '${_r2IfNeeded(kind, values)['endpoint']} / ${values['bucket']} / ${values['key_prefix'] ?? ''}',
    _ =>
      values['account_label'] as String? ??
          values['remote_account_id'] as String? ??
          kind,
  };

  Map<String, dynamic> _r2IfNeeded(String kind, Map<String, dynamic> values) =>
      kind == 'r2' ? _r2Config(values) : values;
  Future<CloudTarget> targetFor(String id, {TaskContext? context}) async {
    final profile = storage(id);
    return _target(
      id,
      profile.provider,
      await storageValues(id),
      context: context,
    );
  }

  Future<Map<String, dynamic>> authorizeStorage(
    String kind, {
    TaskContext? context,
    Future<void>? cancelled,
  }) async {
    final cancellation = CloudAuthorizationCancellation(
      cancelled: cancelled,
      context: context,
    );
    try {
      final values = await oauth.authorizeDraft(
        kind,
        context: context,
        cancelled: cancellation.future,
      );
      cancellation.checkCancelled();
      final token = values['access_token'] as String;
      final uri = kind == 'gdrive'
          ? Uri.https('www.googleapis.com', '/drive/v3/about', {
              'fields': 'user(displayName,emailAddress,permissionId)',
            })
          : Uri.https('graph.microsoft.com', '/v1.0/me/drive', {
              r'$select': 'id,owner',
            });
      final request = http.AbortableRequest(
        'GET',
        uri,
        abortTrigger: cancellation.future,
      )..headers['Authorization'] = 'Bearer $token';
      final response = await cancellation.wait(
        client
            .send(request)
            .then(http.Response.fromStream)
            .timeout(const Duration(seconds: 30)),
      );
      cancellation.checkCancelled();
      if (response.statusCode != 200) {
        throw HttpException(_l10n.cloudAccountLookupFailed);
      }
      final data = jsonDecode(response.body) as Map;
      final user = kind == 'gdrive'
          ? data['user'] as Map
          : (data['owner'] as Map?)?['user'] as Map? ?? {};
      final identity = kind == 'gdrive' ? user['permissionId'] : data['id'];
      if (identity is! String || identity.isEmpty) {
        throw FormatException(_l10n.cloudAccountLookupFailed);
      }
      return {
        ...values,
        'remote_account_id': identity,
        'account_label':
            user['emailAddress'] ?? user['displayName'] ?? identity,
      };
    } finally {
      cancellation.dispose();
    }
  }

  Future<CloudConnectionResult> testStorage(
    String id, {
    bool write = false,
    TaskContext? context,
  }) async {
    await _recordStorageCheck(storage(id));
    final target = await targetFor(id, context: context);
    final result = await _coordinate(
      [
        ResourceAccess.read(_profileScope(id)),
        if (usesNativeProvider(target.provider))
          ResourceAccess.read(_providerInitScope),
        ResourceAccess.read(
          ResourceScope.named('cloud-remote', [target.fingerprint]),
        ),
      ],
      () async {
        await _assertTarget(target);
        return _testStorage(id, write: write, context: context);
      },
    );
    await _recordStorageCheck(storage(id), result: result);
    return result;
  }

  Future<CloudConnectionResult> _testStorage(
    String id, {
    required bool write,
    TaskContext? context,
  }) async {
    final profile = storage(id);
    final values = validateStorage(profile.provider, await storageValues(id));
    final remote = await _remoteFor(id, context: context);
    final String? identity;
    final CloudTarget target;
    if (remote is NativeProviderRemoteStore) {
      identity = await remote.identity();
      target = _nativeTarget(id, profile.provider, identity);
    } else {
      identity = null;
      await remote.testConnection();
      await remote.list('');
      target = await _target(id, profile.provider, values, context: context);
    }
    context?.checkCancelled();
    if (write) {
      final name = '.flsteamlua-probe-${DateTime.now().microsecondsSinceEpoch}';
      // The native file view requires account/app/file paths. AppID 7 is the
      // Steam client namespace; the account prefix also prevents cross-account writes.
      final path = identity == null ? name : '$identity/7/$name';
      final data = utf8.encode(path);
      try {
        await remote.write(path, data);
        if (!listEquals(await remote.read(path), data)) {
          throw StateError(_l10n.cloudWriteProbeFailed);
        }
      } finally {
        final cleanup = await _remoteFor(id, requests: _rollbackHttpRequests);
        await cleanup.delete(path);
      }
    }
    if (remote is NativeProviderRemoteStore &&
        await remote.identity() != identity) {
      throw StateError(_l10n.cloud760AccountChanged);
    }
    context?.checkCancelled();
    final result = CloudConnectionResult(
      checkedAt: DateTime.now(),
      writeVerified: write,
      target: target,
    );
    return result;
  }

  Future<void> _recordStorageCheck(
    CloudStorageProfile profile, {
    CloudConnectionResult? result,
  }) => _withProfile([profile.id], () async {
    final index = _profiles.indexWhere((value) => value.id == profile.id);
    if (index < 0) return;
    final current = _profiles[index];
    _profiles[index] = CloudStorageProfile(
      id: current.id,
      name: current.name,
      provider: current.provider,
      summary: result?.target.summary ?? current.summary,
      folder: current.folder,
      account: current.account,
      checkedAt: result?.checkedAt,
      writeTested: result?.writeVerified ?? false,
    );
    await _saveProfiles();
    _notify();
  });

  Future<CloudStorageProfile> saveStorage({
    String? id,
    required String name,
    required String kind,
    required Map<String, dynamic> values,
  }) => _withProfile(
    [id ?? 'new'],
    () => _saveStorage(id: id, name: name, kind: kind, values: values),
    active: id == activeStorageId,
  );

  Future<CloudStorageProfile> _saveStorage({
    String? id,
    required String name,
    required String kind,
    required Map<String, dynamic> values,
  }) async {
    if (name.trim().isEmpty) {
      throw FormatException(_l10n.cloudStorageNameRequired);
    }
    final normalized = validateStorage(kind, values);
    final key = id == null || _nativeCurrent(id)
        ? 's${DateTime.now().microsecondsSinceEpoch}'
        : id;
    final oldProfiles = [..._profiles];
    final tokenFile = File(_profileToken(key));
    final oldToken = await tokenFile.exists()
        ? await tokenFile.readAsBytes()
        : null;
    try {
      if (hasProviderCredentials(kind)) {
        await CloudCredentialStore(
          configDirectory,
          credentials.codec,
          overrides: {kind: _profileToken(key)},
        ).write(kind, normalized);
      }
      final profile = CloudStorageProfile(
        id: key,
        name: name.trim(),
        provider: kind,
        summary: _storageSummary(kind, normalized),
        folder: kind == 'folder' ? normalized['folder'] as String : '',
        account: normalized['account_label'] as String? ?? '',
      );
      final index = _profiles.indexWhere((v) => v.id == key);
      if (index < 0) {
        _profiles.add(profile);
      } else {
        _profiles[index] = profile;
      }
      await _saveProfiles();
      // Editing the selected profile updates the same target, not another profile.
      if (id == activeStorageId && key == id) await _activateStorage(key);
      _notify();
      return profile;
    } catch (_) {
      _profiles = oldProfiles;
      if (oldToken != null) {
        await atomicWrite(tokenFile, oldToken);
      } else if (await tokenFile.exists()) {
        await tokenFile.delete();
      }
      await _saveProfiles();
      rethrow;
    }
  }

  Future<void> activateStorage(String id) => _withProfile(
    [id, activeStorageId],
    () => _activateStorage(id),
    active: true,
  );
  Future<void> _activateStorage(String id) async {
    if (id != 'current' &&
        _activeStorageId == 'current' &&
        _nativeCurrent('current')) {
      final current = storage('current');
      final values = await storageValues('current');
      if (hasProviderCredentials(current.provider) && values.isNotEmpty) {
        await CloudCredentialStore(
          configDirectory,
          credentials.codec,
          overrides: {current.provider: _profileToken('current')},
        ).write(current.provider, values);
      }
      _profiles.insert(0, current);
      await _saveProfiles();
    }
    final profile = storage(id);
    final values = validateStorage(profile.provider, await storageValues(id));
    final before = await _configFile.exists()
        ? await _configFile.readAsBytes()
        : null;
    final config = await _readConfig();
    final tokenPath = !hasProviderCredentials(profile.provider)
        ? ''
        : _nativeCurrent(id)
        ? ((config['token_paths'] as Map?)?[profile.provider] as String? ??
              config['token_path'] as String? ??
              credentials.path(profile.provider))
        : _profileToken(id);
    final tokenPaths = Map<String, dynamic>.from(
      config['token_paths'] as Map? ?? {},
    );
    if (hasProviderCredentials(profile.provider)) {
      tokenPaths[profile.provider] = tokenPath;
    }
    try {
      await _writeConfig({
        'provider': profile.provider,
        'flsteamlua_storage_id': id,
        if (profile.provider == 'folder') 'sync_path': values['folder'],
        if (profile.provider == 'gdrive')
          'upload_inflight_mb': values['upload_inflight_mb'],
        if (hasProviderCredentials(profile.provider)) 'token_path': tokenPath,
        if (hasProviderCredentials(profile.provider)) 'token_paths': tokenPaths,
      });
      _activeStorageId = id;
      if (_browsingStorageId == 'current') _browsingStorageId = null;
      await refreshStatus();
    } catch (_) {
      await _restorePluginFile(_configFile, before);
      await refreshStatus();
      rethrow;
    }
  }

  Future<void> moveActiveFolder(
    String destination, {
    TaskContext? context,
  }) async {
    final source = await _resolveSavePath(syncPath);
    final resolved = await _resolveSavePath(destination);
    await _withProfile(
      [activeStorageId],
      () async {
        if (!p.equals(source, await _resolveSavePath(syncPath))) {
          throw StateError(_l10n.cloudBackupTargetChanged);
        }
        final profile = storage(activeStorageId);
        final before = await _readConfig();
        await _setSyncPath(destination, context: context, refresh: false);
        try {
          if (!_nativeCurrent(profile.id)) {
            await _saveStorage(
              id: profile.id,
              name: profile.name,
              kind: 'folder',
              values: {'folder': destination},
            );
          }
        } catch (_) {
          await atomicWrite(_configFile, utf8.encode(jsonEncode(before)));
          await refreshStatus();
          rethrow;
        }
      },
      active: true,
      extra: [
        ResourceAccess.write(ResourceScope.file(source)),
        ResourceAccess.write(ResourceScope.file(resolved)),
      ],
    );
    await _refreshAfterMutation();
  }

  Future<void> reorderStorages(List<String> ids) => _withProfile([], () async {
    _profiles = ids
        .map((id) => _profiles.firstWhere((v) => v.id == id))
        .toList();
    await _saveProfiles();
    _notify();
  });

  Future<void> removeStorage(String id) => _withProfile([id], () async {
    if (id == activeStorageId) throw StateError(_l10n.cloudActiveStorageDelete);
    _profiles.removeWhere((v) => v.id == id);
    final file = File(_profileToken(id));
    if (await file.exists()) await file.delete();
    if (_browsingStorageId == id) _browsingStorageId = null;
    await _saveProfiles();
    _notify();
  });

  Future<void> disconnectStorage(String id) => _withProfile([id], () async {
    if (id == activeStorageId && status.enabled) {
      throw StateError(_l10n.cloudDisableBeforeDisconnect);
    }
    final profile = storage(id);
    final config = await _readConfig();
    final file = File(
      _nativeCurrent(id)
          ? ((config['token_paths'] as Map?)?[profile.provider] as String? ??
                config['token_path'] as String? ??
                credentials.path(profile.provider))
          : _profileToken(id),
    );
    if (await file.exists()) await file.delete();
    await refreshStatus();
  }, active: id == activeStorageId);
}
