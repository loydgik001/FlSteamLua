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
      await atomicWrite(target, snapshot._bytes);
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
    final release = repository.host == RepositoryHost.gitee
        ? await _giteePluginRelease(repository, context: context)
        : await _githubPluginRelease(repository);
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

  Future<CloudPluginRelease> _githubPluginRelease(
    ReleaseRepository repository,
  ) async {
    final response = await client
        .get(repository.api('/releases/latest'), headers: repository.headers)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw HttpException(
        'CloudRedirect release lookup HTTP ${response.statusCode}',
        uri: repository.api('/releases/latest'),
      );
    }
    final value = jsonDecode(utf8.decode(response.bodyBytes));
    return _pluginReleaseFromJson(repository, value);
  }

  // Match OpenSteamTool's Gitee release-page query. Gitee's public pages can
  // serve release attachments even when anonymous API access is restricted.
  Future<CloudPluginRelease> _giteePluginRelease(
    ReleaseRepository repository, {
    TaskContext? context,
  }) async {
    final response = await client
        .get(
          repository.releasesPage,
          headers: const {'User-Agent': 'FlSteamLua', 'Accept': 'text/html'},
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode == 200) {
      final document = html.parse(utf8.decode(response.bodyBytes));
      final releases = document.querySelectorAll('.release-tag-item');
      for (final element in releases) {
        context?.checkCancelled();
        final tag = element.attributes['data-tag'];
        if (tag == null || tag.isEmpty) continue;
        Uri? dll;
        Uri? checksum;
        for (final link in element.querySelectorAll(
          '.releases-download-list .item a[href]',
        )) {
          final url = repository.webUrl.resolve(link.attributes['href']!);
          if (!repository.ownsReleaseAsset(url)) continue;
          switch (url.pathSegments.last.toLowerCase()) {
            case 'cloud_redirect.dll':
              dll = url;
            case 'cloud_redirect.dll.sha256':
              checksum = url;
          }
        }
        if (dll != null && checksum != null) {
          return CloudPluginRelease(
            repository: repository,
            tag: tag,
            dllUrl: dll,
            checksumUrl: checksum,
            notes: element.querySelector('textarea')?.text.trim() ?? '',
          );
        }
      }
      if (releases.isNotEmpty ||
          document.querySelector('.releases-layout') != null) {
        throw const FormatException('No CloudRedirect DLL release found');
      }
    }
    final apiResponse = await client
        .get(repository.releases(), headers: repository.headers)
        .timeout(const Duration(seconds: 30));
    if (apiResponse.statusCode != 200) {
      throw HttpException(
        'CloudRedirect release lookup HTTP ${apiResponse.statusCode}',
        uri: repository.releases(),
      );
    }
    final values = jsonDecode(utf8.decode(apiResponse.bodyBytes));
    if (values is! List) {
      throw const FormatException('Invalid CloudRedirect release list');
    }
    for (final value in values) {
      if (value is Map<String, dynamic> && value['draft'] != true) {
        final assets = value['assets'];
        if (assets is! List ||
            !assets.any(
              (asset) => asset is Map && asset['name'] == 'cloud_redirect.dll',
            )) {
          continue;
        }
        return _pluginReleaseFromJson(repository, value);
      }
    }
    throw const FormatException('No CloudRedirect DLL release found');
  }

  CloudPluginRelease _pluginReleaseFromJson(
    ReleaseRepository repository,
    dynamic value,
  ) {
    if (value is! Map<String, dynamic> ||
        value['tag_name'] is! String ||
        (value['tag_name'] as String).trim().isEmpty ||
        value['draft'] == true) {
      throw const FormatException('Invalid CloudRedirect release response');
    }
    final tag = (value['tag_name'] as String).trim();
    final assets = value['assets'];
    Uri? assetUrl(String name) {
      if (assets is! List) return null;
      for (final asset in assets) {
        if (asset is! Map || asset['name'] != name) continue;
        final raw = asset['browser_download_url'];
        final url = raw is String ? Uri.tryParse(raw) : null;
        if (url != null && repository.ownsReleaseAsset(url)) return url;
      }
      return null;
    }

    final dll = assetUrl('cloud_redirect.dll');
    final checksum = assetUrl('cloud_redirect.dll.sha256');
    if (dll == null || checksum == null) {
      throw const FormatException(
        'CloudRedirect release requires DLL and SHA256',
      );
    }
    return CloudPluginRelease(
      repository: repository,
      tag: tag,
      dllUrl: dll,
      checksumUrl: checksum,
      notes: value['body'] as String? ?? '',
      publishedAt: DateTime.tryParse(
        (value['published_at'] ?? value['created_at']) as String? ?? '',
      ),
    );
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
    await atomicWrite(staged, bytes);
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
        await atomicWrite(target, bytes);
        dllChanged = true;
        await _writeConfig({
          'provider': provider,
          'sync_path': syncPath,
          'auto_update_dll': false,
        });
        configChanged = true;
        await atomicWrite(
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
      await atomicWrite(file, previous);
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
