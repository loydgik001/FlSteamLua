import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../core/download_manager.dart';
import '../../core/release_repository.dart';
import '../../core/release_repository_client.dart';
import '../../core/task_center.dart';

class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.url,
    required this.size,
    this.sha256,
  });
  final String name;
  final Uri url;
  final int size;
  final String? sha256;
}

class ApplicationRelease {
  const ApplicationRelease({
    required this.version,
    required this.url,
    required this.notes,
    required this.assets,
    this.publishedAt,
  });
  final String version;
  final Uri url;
  final String notes;
  final DateTime? publishedAt;
  final List<ReleaseAsset> assets;

  ReleaseAsset? get windowsAsset {
    for (final asset in assets) {
      final name = asset.name.toLowerCase();
      if (name.endsWith('.exe') &&
          (name.contains('x64') || name.contains('windows')) &&
          name.contains('setup')) {
        return asset;
      }
    }
    for (final asset in assets) {
      final name = asset.name.toLowerCase();
      if (name.endsWith('.zip') &&
          (name.contains('x64') || name.contains('windows')) &&
          !name.contains('source')) {
        return asset;
      }
    }
    return null;
  }

  ReleaseAsset? checksumAssetFor(ReleaseAsset asset) =>
      assets.where((value) => value.name == '${asset.name}.sha256').firstOrNull;
}

class UpdateService {
  UpdateService({
    required this.repository,
    http.Client? client,
    bool closeClient = false,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null || closeClient;

  final String repository;
  final http.Client _client;
  final bool _ownsClient;
  late final DownloadManager _downloads = DownloadManager(_client);

  bool get isConfigured => ReleaseRepository.tryParse(repository) != null;

  /// An empty repository is intentionally unconfigured, never the WPF upstream.
  Future<ApplicationRelease?> checkLatest(String currentVersion) async {
    if (!isConfigured) {
      throw StateError('Configure the FlSteamLua release repository first.');
    }
    final source = ReleaseRepository.parse(repository);
    final release = await RepositoryReleaseClient(
      _client,
      requestTimeout: const Duration(seconds: 20),
    ).latest(source);
    if (release == null || compareVersions(release.tag, currentVersion) <= 0) {
      return null;
    }
    return ApplicationRelease(
      version: release.tag,
      url: release.pageUrl,
      notes: release.notes,
      publishedAt: release.publishedAt,
      assets: List.unmodifiable([
        for (final asset in release.assets)
          if (!source.isSourceArchive(asset.url))
            ReleaseAsset(
              name: asset.name,
              url: asset.url,
              size: asset.sizeBytes ?? 0,
              sha256: asset.sha256Digest,
            ),
      ]),
    );
  }

  Future<File> download(
    ReleaseAsset asset,
    Directory directory, {
    TaskContext? task,
  }) async {
    if (p.basename(asset.name) != asset.name || asset.name.contains('\\')) {
      throw const FormatException('Invalid release asset filename');
    }
    await directory.create(recursive: true);
    final destination = File(p.join(directory.path, asset.name));
    return _downloads.file(
      asset.url,
      destination,
      task: task,
      expectedBytes: asset.size > 0 ? asset.size : null,
      label: asset.name,
    );
  }

  Future<File> downloadRelease(
    ApplicationRelease release,
    Directory directory, {
    TaskContext? task,
  }) async {
    final asset = release.windowsAsset;
    if (asset == null) {
      throw StateError('The release has no Windows x64 installer or ZIP');
    }
    var expected = asset.sha256;
    final checksumAsset = release.checksumAssetFor(asset);
    if (expected == null && checksumAsset != null) {
      final response = await _downloads.bytes(
        checksumAsset.url,
        requestTimeout: const Duration(seconds: 20),
      );
      expected = utf8
          .decode(response)
          .trim()
          .split(RegExp(r'\s+'))
          .firstOrNull
          ?.toLowerCase();
      if (expected == null || !RegExp(r'^[0-9a-f]{64}$').hasMatch(expected)) {
        throw const FormatException('Invalid release checksum');
      }
    }
    if (expected == null) {
      throw const FormatException('Release checksum is unavailable');
    }
    final file = await download(asset, directory, task: task);
    final actual = (await sha256.bind(file.openRead()).first).toString();
    if (actual != expected) {
      await file.delete();
      throw const FormatException('Downloaded update SHA256 mismatch');
    }
    await _pruneOlderReleasePackages(directory, keep: file);
    return file;
  }

  Future<void> _pruneOlderReleasePackages(
    Directory directory, {
    required File keep,
  }) async {
    final keepPath = p.normalize(p.absolute(keep.path)).toLowerCase();
    final packageName = RegExp(
      r'^FlSteamLua-.+-windows-x64(?:-setup)?\.(?:exe|zip)$',
      caseSensitive: false,
    );
    await for (final entity in directory.list(followLinks: false)) {
      if (entity is! File) continue;
      final path = p.normalize(p.absolute(entity.path));
      if (path.toLowerCase() == keepPath ||
          !packageName.hasMatch(p.basename(path))) {
        continue;
      }
      try {
        await entity.delete();
      } on FileSystemException {
        // A running legacy installer can stay locked; the verified new package
        // remains available and cleanup can succeed on the next download.
      }
    }
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}

int compareVersions(String left, String right) {
  ({List<int> core, List<String> pre}) parse(String value) {
    final normalized = value
        .trim()
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split('+')
        .first;
    final split = normalized.split('-');
    final core = split.first.split('.').map(int.tryParse).toList();
    if (core.isEmpty || core.any((part) => part == null)) {
      throw FormatException('Unsupported application version: $value');
    }
    return (
      core: core.cast<int>(),
      pre: split
          .skip(1)
          .join('-')
          .split('.')
          .where((s) => s.isNotEmpty)
          .toList(),
    );
  }

  final a = parse(left);
  final b = parse(right);
  for (var i = 0; i < a.core.length || i < b.core.length; i++) {
    final order = (i < a.core.length ? a.core[i] : 0).compareTo(
      i < b.core.length ? b.core[i] : 0,
    );
    if (order != 0) return order;
  }
  if (a.pre.isEmpty || b.pre.isEmpty) {
    return a.pre.isEmpty == b.pre.isEmpty
        ? 0
        : a.pre.isEmpty
        ? 1
        : -1;
  }
  for (var i = 0; i < a.pre.length && i < b.pre.length; i++) {
    final ai = int.tryParse(a.pre[i]);
    final bi = int.tryParse(b.pre[i]);
    final order = ai != null && bi != null
        ? ai.compareTo(bi)
        : ai != null
        ? -1
        : bi != null
        ? 1
        : a.pre[i].compareTo(b.pre[i]);
    if (order != 0) return order;
  }
  return a.pre.length.compareTo(b.pre.length);
}
