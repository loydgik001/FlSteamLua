// Network preferences adapted from Fluent-Steam-Lua (zlib license).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

import '../../core/settings_store.dart';
import '../store/store_service.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'github_download_environment.dart';
import 'network_proxy.dart';
import 'heybox_request.dart';

class NetworkCoverSource {
  const NetworkCoverSource(this.id, [this.template]);
  final String id;
  final String? template;

  bool get providesName => id == 'store' || id == 'heybox' || id == 'auto';

  String selectionLabel(AppLocalizations l10n) => l10n.scrapeSourceCapabilities(
    label(l10n),
    providesName ? l10n.scrapeNamesAndImages : l10n.scrapeImagesOnly,
  );

  String label(AppLocalizations l10n) => switch (id) {
    'auto' => l10n.auto,
    'direct' => l10n.originalCoverUrl,
    'store' => l10n.steamStoreApi,
    'heybox' => l10n.heyboxApi,
    'akamai-main' => l10n.akamaiMain,
    'akamai-backup' => l10n.akamaiBackup,
    'cloudflare' => l10n.cloudflareCdn,
    'akamai-large' => l10n.akamaiPortrait,
    _ => id,
  };
}

class NetworkProbeResult {
  const NetworkProbeResult({
    required this.sourceId,
    required this.label,
    this.elapsed,
    this.error,
  });
  final String sourceId;
  final String label;
  final Duration? elapsed;
  final String? error;
  bool get succeeded => error == null && elapsed != null;
}

class NetworkPreferences {
  NetworkPreferences(this.settings, {http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  final SettingsStore settings;
  final http.Client _client;
  final bool _ownsClient;
  static const coverSources = <NetworkCoverSource>[
    NetworkCoverSource('auto'),
    NetworkCoverSource('direct'),
    NetworkCoverSource('store'),
    NetworkCoverSource('heybox'),
    NetworkCoverSource(
      'akamai-main',
      'https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/{id}/header.jpg',
    ),
    NetworkCoverSource(
      'akamai-backup',
      'https://cdn.akamai.steamstatic.com/steam/apps/{id}/header.jpg',
    ),
    NetworkCoverSource(
      'cloudflare',
      'https://cdn.cloudflare.steamstatic.com/steam/apps/{id}/header.jpg',
    ),
    NetworkCoverSource(
      'akamai-large',
      'https://cdn.akamai.steamstatic.com/steam/apps/{id}/library_600x900.jpg',
    ),
  ];
  static const mirrorHosts = [
    'direct',
    'gh-proxy.com',
    'ghfast.top',
    'gh-proxy.org',
    'github.moeyy.xyz',
    'ghps.cc',
    'gh.api.99988866.xyz',
    'fastly.jsdelivr.net',
  ];
  static const jsdelivrMirrorHost = 'fastly.jsdelivr.net';
  static const customMirrorId = 'custom';
  static const smartMirrorId = 'auto';
  static const mirrorOptions = [smartMirrorId, ...mirrorHosts, customMirrorId];
  static const _steamCoverHosts = {
    'shared.fastly.steamstatic.com',
    'shared.akamai.steamstatic.com',
    'shared.steamstatic.com',
    'cdn.akamai.steamstatic.com',
    'cdn.cloudflare.steamstatic.com',
    'steamcdn-a.akamaihd.net',
  };
  static const _mirrorProbeSource =
      'https://raw.githubusercontent.com/chen08209/FlClash/7fd417fb9a9a277c6a9339a8ac87f907df7c25f7/LICENSE';

  String get coverSourceId {
    final id = settings.get<String>('coverCdn', 'heybox');
    return coverSources.any((source) => source.id == id) ? id : 'heybox';
  }

  String get mirrorSelection => mirrorSelectionFor(settings);

  static String mirrorSelectionFor(SettingsStore settings) {
    final value = settings.get<String>('githubMirror', smartMirrorId);
    if (value == customMirrorId &&
        normalizeMirror(settings.get<String>('githubMirrorCustom', '')) ==
            null) {
      return 'direct';
    }
    return mirrorOptions.contains(value) ? value : 'direct';
  }

  String get customMirror =>
      settings.get<String>('githubMirrorCustom', '').trim();

  String get mirrorHost {
    final selection = mirrorSelection;
    if (selection == customMirrorId) {
      return normalizeMirror(customMirror) ?? 'direct';
    }
    return selection;
  }

  DartProxyMode get proxyMode => DartProxySettings.modeFor(settings);

  String get manualProxy => DartProxySettings.manualProxyFor(settings);

  Future<void> setProxyMode(DartProxyMode mode) =>
      DartProxySettings.setMode(settings, mode);

  Future<void> setManualProxy(String value) =>
      DartProxySettings.setManualProxy(settings, value);

  List<String> get mirrorTargets => [
    ...mirrorHosts,
    if (normalizeMirror(customMirror) != null) customMirrorId,
  ];

  static String? normalizeMirror(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }
    final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    return uri.replace(path: path).toString();
  }

  Uri? downloadUriFor(String host, Uri original) {
    if (host == 'direct') return original;
    if (host == jsdelivrMirrorHost) return _jsdelivrUri(original);
    final base = _mirrorBase(host);
    return base == null ? null : Uri.parse('$base/$original');
  }

  static Uri? _jsdelivrUri(Uri original) {
    if (original.host != 'raw.githubusercontent.com') return null;
    final parts = original.pathSegments;
    if (parts.length < 4) return null;
    return Uri(
      scheme: 'https',
      host: jsdelivrMirrorHost,
      pathSegments: [
        'gh',
        parts[0],
        '${parts[1]}@${parts[2]}',
        ...parts.skip(3),
      ],
    );
  }

  Future<void> setCoverSource(String id) {
    if (!coverSources.any((source) => source.id == id)) {
      throw const FormatException('Unknown cover source');
    }
    return settings.set('coverCdn', id);
  }

  Future<void> setMirror(String host, {String? custom}) async {
    if (!mirrorOptions.contains(host)) {
      throw const FormatException('Unknown GitHub mirror');
    }
    if (host == customMirrorId && normalizeMirror(custom ?? '') == null) {
      throw const FormatException('Invalid custom GitHub mirror');
    }
    await settings.set('githubMirror', host);
    if (host == customMirrorId) {
      await settings.set('githubMirrorCustom', normalizeMirror(custom!)!);
    }
  }

  static String defaultCover(int appId) =>
      'https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/$appId/header.jpg';

  Future<({String name, String coverUrl})> scrapeGame(
    int appId, {
    required StoreService store,
    Future<void>? cancelled,
  }) async {
    final sourceId = coverSourceId == 'auto'
        ? await (_autoCoverSource ??= _probeAutoCoverSource())
        : coverSourceId;
    if (sourceId == 'heybox') {
      final data = await _coverMetadata(sourceId, appId, cancelled: cancelled);
      final name = _gameName(data, sourceId);
      if (name == null) {
        final l10n = localizationsFor(settings.language);
        throw FormatException(l10n.scrapeNameUnavailable(l10n.heyboxApi));
      }
      return (
        name: name,
        coverUrl: _metadataImage(data, sourceId) ?? defaultCover(appId),
      );
    }
    final detail = await store.details(appId, cancelled: cancelled);
    final source = coverSources.firstWhere((source) => source.id == sourceId);
    return (
      name: detail.name,
      coverUrl:
          source.template?.replaceAll('{id}', '$appId') ?? detail.headerImage,
    );
  }

  Future<List<String>> coverUrls(int appId, {String? fallback}) async {
    final original = fallback ?? defaultCover(appId);
    try {
      return await _coverUrls(coverSourceId, appId, fallback: fallback);
    } on Exception {
      return _steamFallbacks(appId, original);
    }
  }

  Future<List<String>> _coverUrls(
    String sourceId,
    int appId, {
    String? fallback,
    bool verifyName = false,
  }) async {
    if (appId <= 0) throw const FormatException('Invalid AppID');
    final original = fallback ?? defaultCover(appId);
    if (sourceId == 'auto') {
      final selected = await (_autoCoverSource ??= _probeAutoCoverSource());
      if (selected != 'auto') {
        try {
          return await _coverUrls(
            selected,
            appId,
            fallback: fallback,
            verifyName: verifyName,
          );
        } on Exception {
          // The automatically chosen provider can go offline after probing.
        }
      }
      return _steamFallbacks(appId, original);
    }
    final source = coverSources.firstWhere((source) => source.id == sourceId);
    if (source.template != null) {
      return {
        source.template!.replaceAll('{id}', '$appId'),
        ..._steamFallbacks(appId, original),
      }.toList();
    }
    if (sourceId == 'direct') return _steamFallbacks(appId, original);
    final data = await _coverMetadata(sourceId, appId);
    if (verifyName && _gameName(data, sourceId) == null) {
      final l10n = localizationsFor(settings.language);
      throw FormatException(l10n.scrapeNameUnavailable(source.label(l10n)));
    }
    final image = _metadataImage(data, sourceId);
    if (image == null) {
      throw const FormatException('Cover provider returned no HTTPS image');
    }
    return {image, ..._steamFallbacks(appId, original)}.toList();
  }

  Future<Map<String, dynamic>> _coverMetadata(
    String sourceId,
    int appId, {
    Future<void>? cancelled,
  }) async {
    final Uri endpoint;
    if (sourceId == 'store') {
      endpoint = Uri.https('store.steampowered.com', '/api/appdetails', {
        'appids': '$appId',
        'l': steamLanguageFor(settings.language),
        'filters': 'basic',
      });
    } else {
      endpoint = heyboxGameDetailsUri(appId);
    }
    final abort = Completer<void>();
    cancelled?.then((_) {
      if (!abort.isCompleted) abort.complete();
    });
    late http.Response response;
    try {
      response = await _client
          .send(
            http.AbortableRequest('GET', endpoint, abortTrigger: abort.future),
          )
          .then(http.Response.fromStream)
          .timeout(
            const Duration(seconds: 8),
            onTimeout: () {
              if (!abort.isCompleted) abort.complete();
              throw TimeoutException('$sourceId metadata request timed out');
            },
          );
    } on http.RequestAbortedException {
      throw const StoreRequestCancelled();
    }
    final texts = localizationsFor(settings.language);
    final provider = sourceId == 'heybox'
        ? texts.heyboxApi
        : texts.steamStoreApi;
    if (response.statusCode != 200) {
      throw http.ClientException(
        texts.scrapeProviderFailed(provider, 'HTTP ${response.statusCode}'),
      );
    }
    final root = jsonDecode(utf8.decode(response.bodyBytes));
    if (root is! Map) {
      throw FormatException(texts.scrapeInvalidResponse(provider));
    }
    if (sourceId == 'heybox' && root['status'] != 'ok') {
      final message = root['msg'];
      throw FormatException(
        message is String && message.trim().isNotEmpty
            ? texts.scrapeProviderFailed(provider, message.trim())
            : texts.scrapeInvalidResponse(provider),
      );
    }
    final dynamic value = sourceId == 'store'
        ? (root['$appId'] is Map ? root['$appId']['data'] : null)
        : root['result'];
    if (value is! Map<String, dynamic>) {
      throw FormatException(texts.scrapeInvalidResponse(provider));
    }
    return value;
  }

  String? _gameName(Map<String, dynamic> data, String sourceId) {
    final keys =
        sourceId == 'heybox' && steamLanguageFor(settings.language) == 'english'
        ? const ['name_en', 'name']
        : const ['name', 'name_en'];
    for (final key in keys) {
      final name = data[key];
      if (name is String && name.trim().isNotEmpty) return name.trim();
    }
    return null;
  }

  static String? _metadataImage(Map<String, dynamic> data, String sourceId) {
    final candidate = data[sourceId == 'store' ? 'header_image' : 'image'];
    final uri = candidate is String ? Uri.tryParse(candidate) : null;
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return null;
    }
    return uri.toString();
  }

  static List<String> _steamFallbacks(int appId, String original) {
    final host = Uri.tryParse(original)?.host;
    final urls = <String>{original};
    if (host != null && _steamCoverHosts.contains(host)) {
      urls.addAll([
        'https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/$appId/header.jpg',
        'https://cdn.akamai.steamstatic.com/steam/apps/$appId/header.jpg',
        'https://cdn.cloudflare.steamstatic.com/steam/apps/$appId/header.jpg',
        'https://steamcdn-a.akamaihd.net/steam/apps/$appId/header.jpg',
      ]);
    }
    return urls.toList();
  }

  static Future<String>? _autoCoverSource;

  @visibleForTesting
  static void resetAutoCoverSourceForTest() => _autoCoverSource = null;

  static Future<String> _probeAutoCoverSource() async {
    final client = http.Client();
    try {
      for (final sourceId in [
        'heybox',
        'akamai-main',
        'cloudflare',
        'akamai-backup',
      ]) {
        try {
          final source = coverSources.firstWhere(
            (source) => source.id == sourceId,
          );
          final Uri uri;
          if (source.template != null) {
            uri = Uri.parse(source.template!.replaceAll('{id}', '440'));
          } else {
            final endpoint = heyboxGameDetailsUri(440);
            final response = await client
                .get(endpoint)
                .timeout(const Duration(seconds: 4));
            if (response.statusCode != 200) continue;
            final root = jsonDecode(response.body);
            final image =
                root is Map && root['status'] == 'ok' && root['result'] is Map
                ? root['result']['image']
                : null;
            final parsed = image is String ? Uri.tryParse(image) : null;
            if (parsed == null || parsed.scheme != 'https') continue;
            uri = parsed;
          }
          final imageResponse = await client
              .get(uri, headers: {'Range': 'bytes=0-127'})
              .timeout(const Duration(seconds: 4));
          if ((imageResponse.statusCode == 200 ||
                  imageResponse.statusCode == 206) &&
              isImage(imageResponse.bodyBytes)) {
            return sourceId;
          }
        } catch (_) {
          continue;
        }
      }
      return 'direct';
    } finally {
      client.close();
    }
  }

  Future<List<NetworkProbeResult>> testCovers({TaskContext? task}) async {
    final results = <NetworkProbeResult>[];
    for (final source in coverSources) {
      task?.checkCancelled();
      final watch = Stopwatch()..start();
      final label = source.label(localizationsFor(settings.language));
      try {
        final urls = await _coverUrls(source.id, 440, verifyName: true);
        await _probe(Uri.parse(urls.first), image: true);
        results.add(
          NetworkProbeResult(
            sourceId: source.id,
            label: label,
            elapsed: watch.elapsed,
          ),
        );
      } catch (error) {
        results.add(
          NetworkProbeResult(
            sourceId: source.id,
            label: label,
            error: '$error',
          ),
        );
      }
      task?.report(label, results.length / coverSources.length);
    }
    return results;
  }

  Future<NetworkProbeResult> testCoverSource(
    String sourceId, {
    TaskContext? task,
  }) async {
    final source = coverSources.firstWhere((source) => source.id == sourceId);
    final label = source.label(localizationsFor(settings.language));
    final watch = Stopwatch()..start();
    task?.checkCancelled();
    try {
      final urls = await _coverUrls(sourceId, 440, verifyName: true);
      await _probe(Uri.parse(urls.first), image: true);
      return NetworkProbeResult(
        sourceId: sourceId,
        label: label,
        elapsed: watch.elapsed,
      );
    } catch (error) {
      return NetworkProbeResult(
        sourceId: sourceId,
        label: label,
        error: '$error',
      );
    }
  }

  Future<List<NetworkProbeResult>> testMirrors({TaskContext? task}) async {
    final results = <NetworkProbeResult>[];
    final targets = mirrorTargets;
    for (final host in targets) {
      task?.checkCancelled();
      final watch = Stopwatch()..start();
      final label = _mirrorLabel(host);
      try {
        await _probe(
          _mirrorProbeUri(host)!,
          timeout: const Duration(seconds: 3),
        );
        results.add(
          NetworkProbeResult(
            sourceId: host,
            label: label,
            elapsed: watch.elapsed,
          ),
        );
      } catch (error) {
        results.add(
          NetworkProbeResult(sourceId: host, label: label, error: '$error'),
        );
      }
      task?.report(label, results.length / targets.length);
    }
    return results;
  }

  Future<NetworkProbeResult> testMirror(
    String host, {
    TaskContext? task,
  }) async {
    final label = _mirrorLabel(host);
    final watch = Stopwatch()..start();
    task?.checkCancelled();
    try {
      final uri = _mirrorProbeUri(host);
      if (uri == null) {
        throw const FormatException('Configure the custom GitHub mirror first');
      }
      await _probe(uri);
      return NetworkProbeResult(
        sourceId: host,
        label: label,
        elapsed: watch.elapsed,
      );
    } catch (error) {
      return NetworkProbeResult(sourceId: host, label: label, error: '$error');
    }
  }

  String _mirrorLabel(String host) => switch (host) {
    'direct' => localizationsFor(settings.language).directGithub,
    customMirrorId => customMirror,
    _ => host,
  };

  Uri? _mirrorProbeUri(String host) {
    return downloadUriFor(host, Uri.parse(_mirrorProbeSource));
  }

  String? _mirrorBase(String host) {
    if (host == 'direct') return null;
    if (host == customMirrorId) return normalizeMirror(customMirror);
    return mirrorHosts.contains(host) ? 'https://$host' : null;
  }

  Future<({String host, Duration elapsed})?> _probeMirrorCandidates(
    Iterable<String> hosts, {
    Future<void>? cancelled,
  }) async {
    final candidates = hosts.toList();
    if (candidates.isEmpty) return null;
    final winner = Completer<({String host, Duration elapsed})?>();
    var remaining = candidates.length;
    for (final host in candidates) {
      _probeMirrorCandidate(host, cancelled: cancelled).then(
        (result) {
          if (result != null) {
            if (!winner.isCompleted) winner.complete(result);
          } else if (--remaining == 0 && !winner.isCompleted) {
            winner.complete(null);
          }
        },
        onError: (Object error, StackTrace stack) {
          if (!winner.isCompleted) winner.completeError(error, stack);
        },
      );
    }
    return winner.future;
  }

  Future<({String host, Duration elapsed})?> _probeMirrorCandidate(
    String host, {
    Future<void>? cancelled,
  }) async {
    final uri = _mirrorProbeUri(host);
    if (uri == null) return null;
    final watch = Stopwatch()..start();
    try {
      await _probe(
        uri,
        cancelled: cancelled,
        timeout: const Duration(seconds: 3),
      );
      return (host: host, elapsed: watch.elapsed);
    } on http.RequestAbortedException {
      rethrow;
    } on http.ClientException {
      return null;
    } on TimeoutException {
      return null;
    } on IOException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> _probe(
    Uri uri, {
    bool image = false,
    Future<void>? cancelled,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    const maxBytes = 64 * 1024;
    const licenseMarker = 'GNU GENERAL PUBLIC LICENSE';
    final abort = Completer<void>();
    cancelled?.then((_) {
      if (!abort.isCompleted) abort.complete();
    });
    final request = http.AbortableRequest(
      'GET',
      uri,
      abortTrigger: abort.future,
    )..headers['Range'] = 'bytes=0-127';
    Future<List<int>> readPrefix() async {
      final response = await _client.send(request);
      if (response.statusCode != 200 && response.statusCode != 206) {
        await response.stream.listen(null).cancel();
        throw http.ClientException('HTTP ${response.statusCode}', uri);
      }
      final bytes = <int>[];
      await for (final chunk in response.stream) {
        final remaining = maxBytes - bytes.length;
        if (remaining <= 0) break;
        bytes.addAll(
          chunk.length <= remaining ? chunk : chunk.sublist(0, remaining),
        );
        if (image
            ? bytes.length >= 12
            : latin1
                  .decode(bytes, allowInvalid: true)
                  .contains(licenseMarker)) {
          break;
        }
      }
      return bytes;
    }

    final bytes = await readPrefix().timeout(
      timeout,
      onTimeout: () {
        if (!abort.isCompleted) abort.complete();
        throw TimeoutException(null, timeout);
      },
    );
    if (image && !isImage(bytes)) {
      throw const FormatException('The endpoint did not return an image');
    }
    if (!image &&
        !latin1.decode(bytes, allowInvalid: true).contains(licenseMarker)) {
      throw const FormatException('The mirror returned unexpected content');
    }
  }

  static bool isImage(List<int> bytes) =>
      bytes.length >= 3 &&
          bytes[0] == 0xff &&
          bytes[1] == 0xd8 &&
          bytes[2] == 0xff ||
      bytes.length >= 8 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4e &&
          bytes[3] == 0x47 ||
      bytes.length >= 12 &&
          ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
          ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP';

  void dispose() {
    if (_ownsClient) _client.close();
  }
}

class _BestGithubDownload {
  const _BestGithubDownload(this.sourceId);

  final String sourceId;
}

class _GithubDownloadSelection {
  const _GithubDownloadSelection({
    required this.sourceId,
    required this.targetUri,
    required this.isMirror,
    this.best,
    this.cacheKey,
    this.trackQuality = false,
  });

  const _GithubDownloadSelection.direct(Uri uri)
    : sourceId = 'direct',
      targetUri = uri,
      isMirror = false,
      best = null,
      cacheKey = null,
      trackQuality = false;

  final String sourceId;
  final Uri targetUri;
  final bool isMirror;
  final _BestGithubDownload? best;
  final String? cacheKey;
  final bool trackQuality;
}

class GithubSmartDownloadRuntime {
  GithubSmartDownloadRuntime({
    GithubDownloadEnvironment? environment,
    this.slowDownloadWindow = const Duration(seconds: 4),
    this.minimumSampleBytes = 256 * 1024,
  }) : environment = environment ?? SystemGithubDownloadEnvironment();

  static final shared = GithubSmartDownloadRuntime();

  final GithubDownloadEnvironment environment;
  final Duration slowDownloadWindow;
  final int minimumSampleBytes;
  final Map<String, _BestGithubDownload> _bestByKey = {};

  Future<_GithubDownloadSelection> _select({
    required NetworkPreferences preferences,
    required Uri original,
    required Future<void>? cancelled,
  }) async {
    if (await environment.shouldForceDirect(
      preferences._client,
      proxyMode: DartProxySettings.modeFor(preferences.settings),
      cancelled: cancelled,
    )) {
      return _GithubDownloadSelection.direct(original);
    }

    final kind = original.host == 'github.com' ? 'release' : 'raw';
    final cacheKey = _selectionKey(preferences, kind);
    final cached = _bestByKey[cacheKey];
    if (cached != null) {
      final target = preferences.downloadUriFor(cached.sourceId, original);
      if (target != null) {
        return _GithubDownloadSelection(
          sourceId: cached.sourceId,
          targetUri: target,
          isMirror: cached.sourceId != 'direct',
          best: cached,
          cacheKey: cacheKey,
          trackQuality: true,
        );
      }
      _bestByKey.remove(cacheKey);
    }

    final candidates = [
      for (final host in preferences.mirrorTargets)
        if (preferences.downloadUriFor(host, original) != null) host,
    ];
    final winner = await preferences._probeMirrorCandidates(
      candidates,
      cancelled: cancelled,
    );
    if (winner == null) return _GithubDownloadSelection.direct(original);

    final best = _BestGithubDownload(winner.host);
    _bestByKey[cacheKey] = best;
    return _GithubDownloadSelection(
      sourceId: winner.host,
      targetUri: preferences.downloadUriFor(winner.host, original)!,
      isMirror: winner.host != 'direct',
      best: best,
      cacheKey: cacheKey,
      trackQuality: true,
    );
  }

  String _selectionKey(NetworkPreferences preferences, String kind) {
    final mode = DartProxySettings.modeFor(preferences.settings);
    return [
      kind,
      mode.name,
      if (mode == DartProxyMode.manual)
        DartProxySettings.manualProxyFor(preferences.settings),
      preferences.mirrorTargets.join(','),
      preferences.customMirror,
    ].join('|');
  }

  void _invalidate(_GithubDownloadSelection selection) {
    final key = selection.cacheKey;
    final best = selection.best;
    if (key == null || best == null) return;
    if (identical(_bestByKey[key], best)) _bestByKey.remove(key);
  }

  http.StreamedResponse _observeResponse(
    _GithubDownloadSelection selection,
    http.StreamedResponse response,
    Stopwatch watch,
  ) {
    if (!selection.trackQuality) return response;
    var reported = false;
    void reportPoor() {
      if (reported) return;
      reported = true;
      _invalidate(selection);
    }

    if (watch.elapsed >= slowDownloadWindow) reportPoor();
    final stream = _monitorDownload(response.stream, watch, reportPoor);
    return http.StreamedResponse(
      stream,
      response.statusCode,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  Stream<List<int>> _monitorDownload(
    Stream<List<int>> source,
    Stopwatch watch,
    void Function() reportPoor,
  ) {
    late StreamController<List<int>> controller;
    StreamSubscription<List<int>>? subscription;
    Timer? timer;
    var bytes = 0;
    final windowMicros = slowDownloadWindow.inMicroseconds;
    final observationFloor = slowDownloadWindow ~/ 4;

    bool belowThreshold(Duration elapsed) =>
        bytes * windowMicros < minimumSampleBytes * elapsed.inMicroseconds;

    controller = StreamController<List<int>>(
      sync: true,
      onListen: () {
        final remaining = slowDownloadWindow - watch.elapsed;
        timer = Timer(remaining.isNegative ? Duration.zero : remaining, () {
          if (belowThreshold(watch.elapsed)) reportPoor();
        });
        subscription = source.listen(
          (chunk) {
            bytes += chunk.length;
            final elapsed = watch.elapsed;
            if (elapsed >= observationFloor && belowThreshold(elapsed)) {
              reportPoor();
            }
            controller.add(chunk);
          },
          onError: (Object error, StackTrace stackTrace) {
            timer?.cancel();
            reportPoor();
            controller.addError(error, stackTrace);
          },
          onDone: () {
            timer?.cancel();
            final elapsed = watch.elapsed;
            if (bytes > 0 &&
                elapsed >= observationFloor &&
                belowThreshold(elapsed)) {
              reportPoor();
            }
            unawaited(controller.close());
          },
        );
      },
      onPause: () => subscription?.pause(),
      onResume: () => subscription?.resume(),
      onCancel: () {
        timer?.cancel();
        return subscription?.cancel();
      },
    );
    return controller.stream;
  }
}

/// Routes anonymous public files through the selected or freshly probed source.
class NetworkHttpClient extends http.BaseClient {
  NetworkHttpClient({
    required this.settings,
    http.Client? inner,
    GithubSmartDownloadRuntime? smartRuntime,
  }) : _inner = inner ?? http.Client(),
       _smartRuntime = smartRuntime ?? GithubSmartDownloadRuntime.shared;
  final SettingsStore settings;
  final http.Client _inner;
  final GithubSmartDownloadRuntime _smartRuntime;

  static bool canMirror(http.BaseRequest request) {
    final uri = request.url;
    if (!{'GET', 'HEAD'}.contains(request.method) ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.hasPort && uri.port != 443) ||
        request.contentLength != 0) {
      return false;
    }
    const publicHeaders = {
      'accept',
      'accept-encoding',
      'user-agent',
      'range',
      'if-modified-since',
      'if-none-match',
    };
    if (request.headers.keys.any(
      (key) => !publicHeaders.contains(key.toLowerCase()),
    )) {
      return false;
    }
    final parts = uri.pathSegments;
    return uri.host == 'raw.githubusercontent.com' && parts.length >= 4 ||
        uri.host == 'github.com' &&
            parts.length >= 6 &&
            parts[2] == 'releases' &&
            (parts[3] == 'download' ||
                parts[3] == 'latest' && parts[4] == 'download');
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!canMirror(request)) {
      return _inner.send(request);
    }
    final preferences = NetworkPreferences(settings, client: _inner);
    final selectionId = NetworkPreferences.mirrorSelectionFor(settings);
    final _GithubDownloadSelection selection;
    if (selectionId == NetworkPreferences.smartMirrorId) {
      selection = await _smartRuntime._select(
        preferences: preferences,
        original: request.url,
        cancelled: request is http.Abortable ? request.abortTrigger : null,
      );
    } else {
      final target = preferences.downloadUriFor(selectionId, request.url);
      if (target == null || target == request.url) {
        return _inner.send(request);
      }
      selection = _GithubDownloadSelection(
        sourceId: selectionId,
        targetUri: target,
        isMirror: true,
      );
    }

    if (!selection.isMirror) {
      final watch = Stopwatch()..start();
      final http.StreamedResponse response;
      try {
        response = await _inner.send(request);
      } on http.RequestAbortedException {
        rethrow;
      } on http.ClientException {
        if (selection.trackQuality) _smartRuntime._invalidate(selection);
        rethrow;
      } on TimeoutException {
        if (selection.trackQuality) _smartRuntime._invalidate(selection);
        rethrow;
      } on IOException {
        if (selection.trackQuality) _smartRuntime._invalidate(selection);
        rethrow;
      }
      if (selection.trackQuality &&
          (response.statusCode < 200 || response.statusCode >= 300)) {
        _smartRuntime._invalidate(selection);
      }
      return selection.trackQuality
          ? _smartRuntime._observeResponse(selection, response, watch)
          : response;
    }

    await request.finalize().drain<void>();
    http.Request copy(Uri uri) {
      final result = request is http.Abortable
          ? http.AbortableRequest(
              request.method,
              uri,
              abortTrigger: request.abortTrigger,
            )
          : http.Request(request.method, uri);
      result.headers.addAll(request.headers);
      result.followRedirects = request.followRedirects;
      result.maxRedirects = request.maxRedirects;
      result.persistentConnection = request.persistentConnection;
      return result;
    }

    final watch = Stopwatch()..start();
    try {
      final response = await _inner.send(copy(selection.targetUri));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return selection.trackQuality
            ? _smartRuntime._observeResponse(selection, response, watch)
            : response;
      }
      if (selection.trackQuality) _smartRuntime._invalidate(selection);
      await response.stream.drain<void>();
    } on http.RequestAbortedException {
      rethrow;
    } on http.ClientException {
      if (selection.trackQuality) _smartRuntime._invalidate(selection);
    } on TimeoutException {
      if (selection.trackQuality) _smartRuntime._invalidate(selection);
    } on IOException {
      if (selection.trackQuality) _smartRuntime._invalidate(selection);
    }
    return _inner.send(copy(request.url));
  }

  @override
  void close() => _inner.close();
}
