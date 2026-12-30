part of 'cloud_service.dart';

const cloudPluginUpstreamRepository = 'huanyuejue/CloudRedirect';
const cloudPluginCommunityRepository =
    'https://gitee.com/LoyDgIk/CloudRedirect';
const cloudPluginDefaultRepository = cloudPluginCommunityRepository;

class CloudPluginRelease {
  const CloudPluginRelease({
    required this.repository,
    required this.tag,
    required this.dllUrl,
    required this.checksumUrl,
    this.notes = '',
    this.publishedAt,
  });

  final ReleaseRepository repository;
  final String tag, notes;
  final Uri dllUrl, checksumUrl;
  final DateTime? publishedAt;

  String get id => '${repository.webUrl}@$tag';
  Uri get pageUrl => repository.releasePage(tag);

  String cacheKey(String digest) =>
      sha256.convert(utf8.encode('$id\n$digest')).toString();
}

class CloudPluginInstallation {
  const CloudPluginInstallation({
    required this.repository,
    required this.tag,
    required this.sha256Digest,
    required this.path,
    required this.installedAt,
  });

  final String repository, tag, sha256Digest, path;
  final DateTime installedAt;
}

class CloudPluginPurificationSnapshot {
  CloudPluginPurificationSnapshot._({
    required this.steamPath,
    required this.kernelRoot,
    required this.path,
    required this.appRoot,
    required List<int> bytes,
  }) : _bytes = List.unmodifiable(bytes);

  final String steamPath, kernelRoot, path, appRoot;
  final List<int> _bytes;

  int get sizeBytes => _bytes.length;
}

extension CloudPluginUpdates on CloudService {
  Future<List<String>> purificationProtectedPaths() async {
    final config = await _readConfig();
    await loadProfiles();
    return List.unmodifiable({
      config['sync_path'] as String? ?? syncPath,
      configDirectory,
      if (_kernelRoot().isNotEmpty) p.join(_kernelRoot(), 'cloud_redirect'),
      for (final profile in storageProfiles)
        if (profile.provider == 'folder' && profile.folder.isNotEmpty)
          profile.folder,
    });
  }

  Future<CloudPluginPurificationSnapshot?> preparePluginPurification({
    TaskContext? context,
  }) => _withPlugin(() async {
    context?.checkCancelled();
    final config = await _readKernelConfig();
    final target = File(_pluginTarget(config.$2));
    await _validatePluginPurificationFile(target, allowMissing: true);
    if (!await target.exists()) return null;
    if (await target.length() > 64 * 1024 * 1024) {
      throw FileSystemException('CloudRedirect DLL exceeds 64 MB', target.path);
    }
    final plugin = await inspectPlugin();
    return CloudPluginPurificationSnapshot._(
      steamPath: settings.steamPath,
      kernelRoot: _kernelRoot(),
      path: plugin.path,
      appRoot: paths.root,
      bytes: await target.readAsBytes(),
    );
  });

  Future<void> restorePluginPurification(
    CloudPluginPurificationSnapshot snapshot, {
    TaskContext? context,
  }) => _withPlugin(() async {
    context?.checkCancelled();
    final config = await _readKernelConfig();
    if (!p.equals(snapshot.steamPath, settings.steamPath) ||
        !p.equals(snapshot.kernelRoot, _kernelRoot()) ||
        !p.equals(snapshot.path, _pluginTarget(config.$2)) ||
        !p.equals(snapshot.appRoot, paths.root)) {
      throw StateError(_l10n.cloudBackupTargetChanged);
    }
    final target = File(snapshot.path);
    await _validatePluginPurificationFile(target, allowMissing: true);
    if (!await target.exists() ||
        !listEquals(await target.readAsBytes(), snapshot._bytes)) {
      await writeBytesAtomic(target, snapshot._bytes);
    }
    _pluginRevision.value++;
    pluginStatus = await inspectPlugin();
    pluginInstallation = await installedPluginMetadata();
  });

  Future<void> _validatePluginPurificationFile(
    File file, {
    bool allowMissing = false,
  }) async {
    if (!p.isAbsolute(file.path) || await pathContainsLink(file.path)) {
      throw FileSystemException(
        'CloudRedirect target is not an absolute regular path',
        file.path,
      );
    }
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.file &&
        !(allowMissing && type == FileSystemEntityType.notFound)) {
      throw FileSystemException(
        'CloudRedirect target is not a regular file',
        file.path,
      );
    }
  }

  String get pluginRepository => ReleaseRepository.parse(
    settings.get<String>('cloudPluginRepository', cloudPluginDefaultRepository),
  ).value;

  CloudPluginRelease? get latestPluginRelease {
    final value = _latestPluginRelease;
    return value?.repository.value == pluginRepository ? value : null;
  }

  Future<CloudPluginRelease> setPluginRepository(String value) async {
    final repository = ReleaseRepository.parse(value);
    await settings.set('cloudPluginRepository', repository.value);
    _latestPluginRelease = null;
    _notify();
    return refreshPluginRelease();
  }

  Future<CloudPluginRelease> refreshPluginRelease({
    TaskContext? context,
    bool background = false,
  }) async {
    final release = await _requestPluginRelease(context: context);
    if (!background && !_cloudClosed) {
      coordinator.publish(() => _pluginReleaseChecked.value = release);
    }
    return release;
  }

  Future<CloudPluginRelease> _requestPluginRelease({
    TaskContext? context,
  }) async {
    final repository = ReleaseRepository.parse(pluginRepository);
    final pending = _pluginReleaseRequests[repository.value];
    if (pending != null) return pending;
    final result = _lookupPluginRelease(repository, context: context);
    _pluginReleaseRequests[repository.value] = result;
    _pluginReleaseResults[repository.value] = result;
    try {
      return await result;
    } on TaskCancelled {
      if (identical(_pluginReleaseResults[repository.value], result)) {
        _pluginReleaseResults.remove(repository.value);
      }
      rethrow;
    } finally {
      if (identical(_pluginReleaseRequests[repository.value], result)) {
        _pluginReleaseRequests.remove(repository.value);
      }
    }
  }

  Future<CloudPluginRelease> cachedPluginRelease() =>
      _pluginReleaseResults[pluginRepository] ?? _requestPluginRelease();

  Future<CloudPluginRelease> _lookupPluginRelease(
    ReleaseRepository repository, {
    TaskContext? context,
  }) async {
    context?.checkCancelled();
    final source = await RepositoryReleaseClient(client)
        .latest(repository, task: context);
    if (source == null) {
      throw const FormatException('No CloudRedirect DLL release found');
    }
    Uri? assetUrl(String name) => source.assets
        .where((asset) => asset.name.toLowerCase() == name)
        .map((asset) => asset.url)
        .firstOrNull;
    final dll = assetUrl('cloud_redirect.dll');
    final checksum = assetUrl('cloud_redirect.dll.sha256');
    if (dll == null || checksum == null) {
      throw const FormatException(
        'CloudRedirect release requires DLL and SHA256',
      );
    }
    final release = CloudPluginRelease(
      repository: repository,
      tag: source.tag,
      dllUrl: dll,
      checksumUrl: checksum,
      notes: source.notes,
      publishedAt: source.publishedAt,
    );
    context?.checkCancelled();
    if (pluginRepository != repository.value) {
      throw StateError(
        'CloudRedirect repository changed during release lookup',
      );
    }
    _latestPluginRelease = release;
    _notify();
    return release;
  }

  Future<String> latestPluginVersion() async =>
      (await refreshPluginRelease()).tag;

  /// Compares a known release with the current local installation, offline.
  Future<bool> pluginUpdateAvailable(CloudPluginRelease release) async {
    final installed = await inspectPlugin();
    if (!installed.installed) return false;
    final installation = await installedPluginMetadata();
    final currentVersion = installed.managedVersion ?? installed.version;
    final sourceChanged =
        installation != null &&
        installation.repository != release.repository.value;
    return currentVersion == null ||
        sourceChanged ||
        compareVersions(release.tag, currentVersion) > 0;
  }

  Future<void> installPlugin({
    TaskContext? context,
    CloudPluginRelease? release,
    Future<void> Function(String candidateDllPath)? validateCandidate,
  }) => runMutation(
    () => _installPlugin(
      context: context,
      release: release,
      validateCandidate: validateCandidate,
    ),
  );

  Future<void> _installPlugin({
    TaskContext? context,
    CloudPluginRelease? release,
    Future<void> Function(String candidateDllPath)? validateCandidate,
  }) async {
    final steam = settings.steamPath;
    if (steam.isEmpty || !await File(p.join(steam, 'steam.exe')).exists()) {
      throw StateError('Select a valid Steam directory first');
    }
    final selected = ReleaseRepository.parse(pluginRepository);
    final candidate = release ?? await _requestPluginRelease(context: context);
    if (candidate.repository.value != selected.value ||
        !selected.ownsReleaseAsset(candidate.dllUrl) ||
        !selected.ownsReleaseAsset(candidate.checksumUrl)) {
      throw const FormatException(
        'CloudRedirect release belongs to another repository',
      );
    }
    final checksumBytes = await _downloads.bytes(
      candidate.checksumUrl,
      task: context,
      headers: selected.headers,
      maxBytes: 1024,
      label: 'Downloading CloudRedirect SHA256',
    );
    final checksum = utf8.decode(checksumBytes).trim();
    final match = RegExp(
      r'^([0-9a-fA-F]{64})(?:[ \t]+\*?cloud_redirect\.dll)?$',
    ).firstMatch(checksum);
    if (match == null) {
      throw const FormatException('Invalid CloudRedirect checksum');
    }
    final expected = match.group(1)!.toLowerCase();
    final bytes = await _downloads.bytes(
      candidate.dllUrl,
      task: context,
      headers: selected.headers,
      requestTimeout: const Duration(minutes: 2),
      maxBytes: 64 * 1024 * 1024,
      label: 'Downloading CloudRedirect',
    );
    if (sha256.convert(bytes).toString() != expected) {
      throw const FormatException('CloudRedirect DLL SHA256 mismatch');
    }
    context?.checkCancelled();
    final staged = File(
      paths.file(
        'cache/cloud-plugin/${candidate.cacheKey(expected)}/cloud_redirect.dll',
      ),
    );
    await writeBytesAtomic(staged, bytes);
    await validateCandidate?.call(staged.path);
    context?.checkCancelled();
    if (pluginRepository != selected.value) {
      throw StateError('CloudRedirect repository changed during download');
    }
    await _withPlugin(() async {
      if (pluginRepository != selected.value) {
        throw StateError('CloudRedirect repository changed during download');
      }
      final toml = await _readKernelConfig();
      final target = File(_pluginTarget(toml.$2));
      final metadata = File(paths.file(CloudService._pluginMetadataFile));
      final previousDll = await target.exists()
          ? await target.readAsBytes()
          : null;
      final previousMetadata = await metadata.exists()
          ? await metadata.readAsBytes()
          : null;
      final previousConfig = await _configFile.exists()
          ? await _configFile.readAsBytes()
          : null;
      if (previousDll != null &&
          sha256.convert(previousDll).toString() != expected) {
        await _savePluginRecovery(target, reason: 'replace');
      }
      var dllChanged = false;
      var configChanged = false;
      var metadataChanged = false;
      try {
        await Directory(syncPath).create(recursive: true);
        await writeBytesAtomic(target, bytes);
        dllChanged = true;
        await _writeConfig({
          'provider': provider,
          'sync_path': syncPath,
          'auto_update_dll': false,
        });
        configChanged = true;
        await writeBytesAtomic(
          metadata,
          utf8.encode(
            jsonEncode({
              'repository': selected.value,
              'tag': candidate.tag,
              'sha256': expected,
              'path': target.path,
              'installedAt': DateTime.now().toUtc().toIso8601String(),
            }),
          ),
        );
        metadataChanged = true;
        await refresh(includeRemote: false);
        context?.setOutputPath(target.path);
      } catch (_) {
        // Failed replacement or metadata/config writes retain the previous
        // installed file and its provenance. Downloads remain isolated in cache.
        if (metadataChanged) {
          await _restorePluginFile(metadata, previousMetadata);
        }
        if (configChanged) {
          await _restorePluginFile(_configFile, previousConfig);
        }
        if (dllChanged) await _restorePluginFile(target, previousDll);
        rethrow;
      }
      _pluginRevision.value++;
    });
  }

  Future<void> _restorePluginFile(File file, List<int>? previous) async {
    if (previous != null) {
      await writeBytesAtomic(file, previous);
    } else if (await file.exists()) {
      await file.delete();
    }
  }

  Future<Map<String, dynamic>?> _readPluginMetadata() async {
    final file = File(paths.file(CloudService._pluginMetadataFile));
    if (!await file.exists()) return null;
    final value = jsonDecode(await file.readAsString());
    if (value is! Map<String, dynamic> || value['tag'] is! String) return null;
    return value;
  }

  Future<CloudPluginInstallation?> installedPluginMetadata() async {
    final value = await _readPluginMetadata();
    if (value == null ||
        value['repository'] is! String ||
        value['sha256'] is! String ||
        value['path'] is! String ||
        value['installedAt'] is! String) {
      return null;
    }
    final repository = ReleaseRepository.tryParse(
      value['repository'] as String,
    );
    final installedAt = DateTime.tryParse(value['installedAt'] as String);
    final digest = value['sha256'] as String;
    if (repository == null ||
        installedAt == null ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
      throw const FormatException(
        'Invalid CloudRedirect installation metadata',
      );
    }
    final toml = await _readKernelConfig();
    if (!p.equals(_pluginTarget(toml.$2), value['path'] as String)) return null;
    final file = File(value['path'] as String);
    if (!await file.exists() ||
        (await sha256.bind(file.openRead()).first).toString() != digest) {
      return null;
    }
    return CloudPluginInstallation(
      repository: repository.value,
      tag: value['tag'] as String,
      sha256Digest: digest,
      path: file.path,
      installedAt: installedAt,
    );
  }
}
