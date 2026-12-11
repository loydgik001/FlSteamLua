part of 'cloud_service.dart';

extension CloudResources on CloudService {
  String _resourcePath(String path) {
    final value = p.normalize(p.absolute(path));
    return Platform.isWindows ? value.toLowerCase() : value;
  }

  ResourceScope get _profileRoot =>
      ResourceScope.named('cloud-profile', [_resourcePath(_profilesFile.path)]);
  ResourceScope _profileScope(String id) => ResourceScope.named(
    'cloud-profile',
    [_resourcePath(_profilesFile.path), id],
  );
  ResourceScope get _activeStorageScope =>
      ResourceScope.named('cloud-active', [_resourcePath(_configFile.path)]);
  ResourceScope get _providerInitScope =>
      ResourceScope.file(p.join(configDirectory, 'host-provider.json'));
  ResourceScope get _pluginScope =>
      ResourceScope.named('cloud-plugin', [_resourcePath(_kernelRoot())]);
  ResourceScope get _inventoryScope => ResourceScope.named('cloud-inventory', [
    _resourcePath(_profilesFile.path),
  ]);
  List<ResourceAccess> get _redirectConfigResources => [
    ResourceAccess.write(ResourceScope.file(_configFile.path)),
    ResourceAccess.write(
      ResourceScope.file(KernelConfig(_kernelRoot()).file.path),
    ),
    ResourceAccess.write(
      ResourceScope.file(
        p.join(_kernelRoot(), 'cloud_redirect', 'config.json'),
      ),
    ),
  ];
  ResourceScope _saveScope(String storageId, String accountId, int appId) =>
      ResourceScope.named('cloud-save', [
        _resourcePath(_profilesFile.path),
        storageId,
        accountId,
        '$appId',
      ]);
  ResourceScope _remoteScope(CloudTarget target, String accountId, int appId) =>
      ResourceScope.named('cloud-remote', [
        target.fingerprint,
        accountId,
        '$appId',
      ]);

  Iterable<ResourceAccess> storageResources(
    CloudTarget target,
    Iterable<CloudRemoteGame> games,
    bool write,
  ) sync* {
    yield ResourceAccess.read(_profileScope(target.storageId));
    if (usesNativeProvider(target.provider)) {
      yield ResourceAccess.read(_providerInitScope);
    }
    final profile = storage(target.storageId);
    for (final game in games) {
      final logical = _saveScope(target.storageId, game.accountId, game.appId);
      yield write
          ? ResourceAccess.write(logical)
          : ResourceAccess.read(logical);
      if (profile.provider == 'folder') {
        final directory = ResourceScope.file(
          p.join(profile.folder, game.accountId, '${game.appId}'),
        );
        yield write
            ? ResourceAccess.write(directory)
            : ResourceAccess.read(directory);
      }
    }
  }

  bool get pluginBusy => coordinator.isBusy(_pluginScope);
  bool get storageBusy =>
      coordinator.isBusy(ResourceScope.file(_profilesFile.path));
  bool isStorageBusy(String id) => coordinator.isBusy(_profileScope(id));
  bool isSaveBusy(CloudSave save) =>
      coordinator.isBusy(
        _saveScope(save.storageId, save.accountId, save.appId),
      ) ||
      (!save.isRemote && coordinator.isBusy(ResourceScope.file(save.path)));

  void _resourcesChanged() {
    final signature = jsonEncode([
      pluginBusy,
      storageBusy,
      for (final profile in storageProfiles)
        [profile.id, isStorageBusy(profile.id)],
      for (final save in _saves) [save.id, isSaveBusy(save)],
    ]);
    if (_operationSignature != signature) {
      _operationSignature = signature;
      if (!_cloudClosed) notifyListeners();
    }
  }

  void _settingChanged() {
    if (!_cloudClosed) notifyListeners();
  }

  Future<T> _coordinate<T>(
    Iterable<ResourceAccess> resources,
    Future<T> Function() action,
  ) => _trackWork(coordinator.run(resources, () => runMutation(action)));

  Future<T> _withSave<T>(
    CloudSave save,
    Future<T> Function() action, {
    bool write = false,
    Iterable<ResourceAccess> extra = const [],
  }) =>
      _trackWork(_withSaveResources(save, action, write: write, extra: extra));

  Future<T> _withSaveResources<T>(
    CloudSave save,
    Future<T> Function() action, {
    bool write = false,
    Iterable<ResourceAccess> extra = const [],
  }) async {
    final profilePath = _profilesFile.path;
    final target = save.isRemote ? await targetFor(save.storageId) : null;
    final scope = save.isRemote
        ? _remoteScope(target!, save.accountId, save.appId)
        : ResourceScope.file(save.path);
    return _coordinate(
      [
        ResourceAccess.read(_profileScope(save.storageId)),
        if (save.isRemote && usesNativeProvider(target!.provider))
          ResourceAccess.read(_providerInitScope),
        write
            ? ResourceAccess.write(
                _saveScope(save.storageId, save.accountId, save.appId),
              )
            : ResourceAccess.read(
                _saveScope(save.storageId, save.accountId, save.appId),
              ),
        write ? ResourceAccess.write(scope) : ResourceAccess.read(scope),
        ...extra,
      ],
      () async {
        if (!p.equals(profilePath, _profilesFile.path)) {
          throw StateError(_l10n.cloudBackupTargetChanged);
        }
        if (target != null) await _assertTarget(target);
        return action();
      },
    );
  }

  Future<T> _withProfile<T>(
    Iterable<String> ids,
    Future<T> Function() action, {
    bool active = false,
    Iterable<ResourceAccess> extra = const [],
  }) {
    final profilePath = _profilesFile.path;
    return _coordinate(
      [
        for (final id in ids) ResourceAccess.write(_profileScope(id)),
        ResourceAccess.write(ResourceScope.file(_profilesFile.path)),
        ..._redirectConfigResources,
        if (active) ResourceAccess.write(_activeStorageScope),
        ...extra,
      ],
      () async {
        if (!p.equals(profilePath, _profilesFile.path)) {
          throw StateError(_l10n.cloudBackupTargetChanged);
        }
        return action();
      },
    );
  }

  ({String root, String target, String appRoot, List<ResourceAccess> resources})
  _pluginOperation() {
    final root = _kernelRoot();
    if (root.isEmpty) throw StateError('Steam directory is not configured');
    final config = KernelConfig(root).file;
    final target =
        pluginStatus?.path ??
        _pluginTarget(
          config.existsSync() ? config.readAsStringSync(encoding: utf8) : '',
        );
    return (
      root: root,
      target: target,
      appRoot: paths.root,
      resources: [
        ResourceAccess.write(_pluginScope),
        ResourceAccess.write(ResourceScope.file(target)),
        ResourceAccess.write(ResourceScope.file(config.path)),
        ResourceAccess.write(ResourceScope.file(_configFile.path)),
        ResourceAccess.write(
          ResourceScope.file(paths.file(CloudService._pluginMetadataFile)),
        ),
        ResourceAccess.write(
          ResourceScope.file(p.join(root, 'cloud_redirect', 'config.json')),
        ),
        ResourceAccess.read(_profileScope(activeStorageId)),
      ],
    );
  }

  Future<void> _checkPluginOperation(
    String root,
    String target,
    String appRoot,
  ) async {
    if (!p.equals(appRoot, paths.root) ||
        !p.equals(root, _kernelRoot()) ||
        !p.equals(target, _pluginTarget((await _readKernelConfig()).$2))) {
      throw StateError(_l10n.cloudBackupTargetChanged);
    }
  }

  Future<T> _withPlugin<T>(
    Future<T> Function() action, {
    Iterable<ResourceAccess> extra = const [],
  }) {
    final operation = _pluginOperation();
    return _coordinate([...operation.resources, ...extra], () async {
      await _checkPluginOperation(
        operation.root,
        operation.target,
        operation.appRoot,
      );
      return action();
    });
  }

  List<ResourceAccess> _previewResources(
    CloudDeletePreview preview, {
    required bool write,
  }) => [
    if (preview.target != null)
      ResourceAccess.read(_profileScope(preview.target!.storageId)),
    if (preview.target != null && usesNativeProvider(preview.target!.provider))
      ResourceAccess.read(_providerInitScope),
    for (final target in preview.targets) ...[
      if (preview.target != null)
        write
            ? ResourceAccess.write(
                _saveScope(
                  preview.target!.storageId,
                  target.accountId,
                  preview.appId,
                ),
              )
            : ResourceAccess.read(
                _saveScope(
                  preview.target!.storageId,
                  target.accountId,
                  preview.appId,
                ),
              ),
      if (target.isRemote)
        write
            ? ResourceAccess.write(
                _remoteScope(preview.target!, target.accountId, preview.appId),
              )
            : ResourceAccess.read(
                _remoteScope(preview.target!, target.accountId, preview.appId),
              )
      else
        write
            ? ResourceAccess.write(ResourceScope.file(target.path))
            : ResourceAccess.read(ResourceScope.file(target.path)),
    ],
    ResourceAccess.write(ResourceScope.file(preview.backupDirectory)),
  ];

  List<ResourceAccess> _restoreResources(CloudBackup backup) => [
    ResourceAccess.write(ResourceScope.file(backup.path)),
    if (backup.target != null)
      ResourceAccess.read(_profileScope(backup.target!.storageId)),
    if (backup.target != null && usesNativeProvider(backup.target!.provider))
      ResourceAccess.read(_providerInitScope),
    for (final location in restoreLocations(backup)) ...[
      if (backup.target != null)
        ResourceAccess.write(
          _saveScope(
            backup.target!.storageId,
            location.location.accountId,
            backup.appId,
          ),
        ),
      if (location.location.kind == 'remote')
        ResourceAccess.write(
          _remoteScope(
            backup.target!,
            location.location.accountId,
            backup.appId,
          ),
        )
      else
        ResourceAccess.write(ResourceScope.file(location.path)),
    ],
  ];

  bool _sameSaves(List<CloudSave> left, List<CloudSave> right) {
    if (left.length != right.length) return false;
    final old = {for (final save in left) save.id: save};
    return right.every((save) {
      final previous = old[save.id];
      return previous != null &&
          previous.path == save.path &&
          previous.format == save.format &&
          previous.fileCount == save.fileCount &&
          previous.size == save.size &&
          previous.modifiedAt == save.modifiedAt &&
          previous.detailsLoaded == save.detailsLoaded;
    });
  }
}
