import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

import 'release_repository.dart';
import 'task_center.dart';

enum RepositoryReleaseOrigin { api, web }

class RepositoryInfo {
  const RepositoryInfo({
    required this.repository,
    required this.fork,
    required this.defaultBranch,
    required this.archived,
    this.parent,
    this.pushedAt,
  });

  final ReleaseRepository repository;
  final bool fork;
  final String defaultBranch;
  final bool archived;
  final String? parent;
  final DateTime? pushedAt;
}

class RepositoryAsset {
  const RepositoryAsset({
    required this.name,
    required this.url,
    this.remoteId,
    this.sizeBytes,
    this.sha256Digest,
  });

  final String name;
  final Uri url;
  final int? remoteId;
  final int? sizeBytes;
  final String? sha256Digest;
}

class RepositoryRelease {
  const RepositoryRelease({
    required this.repository,
    required this.tag,
    required this.assets,
    required this.origin,
    this.name = '',
    this.notes = '',
    this.publishedAt,
    this.draft = false,
    this.prerelease = false,
  });

  final ReleaseRepository repository;
  final String tag;
  final String name;
  final String notes;
  final DateTime? publishedAt;
  final bool draft;
  final bool prerelease;
  final List<RepositoryAsset> assets;
  final RepositoryReleaseOrigin origin;

  Uri get pageUrl => repository.releasePage(tag);
}

class RepositoryReleasePage {
  const RepositoryReleasePage({
    required this.releases,
    required this.hasMore,
    required this.origin,
  });

  final List<RepositoryRelease> releases;
  final bool hasMore;
  final RepositoryReleaseOrigin origin;
}

class RepositoryAccessException extends HttpException {
  RepositoryAccessException(
    super.message, {
    required this.repository,
    required super.uri,
    this.statusCode,
    this.cause,
  });

  final ReleaseRepository repository;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() =>
      'RepositoryAccessException: $message'
      '${statusCode == null ? '' : ' (HTTP $statusCode)'} at $uri';
}

class RepositoryRateLimitedException implements Exception {
  const RepositoryRateLimitedException({
    required this.repository,
    required this.apiUri,
    required this.webUri,
    this.apiResetAt,
    this.webResetAt,
  });

  final ReleaseRepository repository;
  final Uri apiUri;
  final Uri webUri;
  final DateTime? apiResetAt;
  final DateTime? webResetAt;

  DateTime? get retryAt {
    final values = <DateTime>[?apiResetAt, ?webResetAt];
    if (values.isEmpty) return null;
    return values.reduce((left, right) => left.isAfter(right) ? left : right);
  }

  @override
  String toString() {
    final reset = retryAt?.toLocal().toIso8601String();
    return 'Repository rate limit exceeded after API and web fallback: '
        '${repository.value}${reset == null ? '' : ', retry after $reset'}';
  }
}

class RepositoryReleaseClient {
  RepositoryReleaseClient(
    this.client, {
    this.requestTimeout = const Duration(seconds: 30),
    this.maxResponseBytes = 8 * 1024 * 1024,
  });

  final http.Client client;
  final Duration requestTimeout;
  final int maxResponseBytes;

  Future<RepositoryInfo?> repositoryInfo(
    ReleaseRepository repository, {
    TaskContext? task,
  }) async {
    final uri = repository.api();
    final response = await _get(
      repository,
      uri,
      headers: repository.headers,
      task: task,
    );
    if (response.statusCode == HttpStatus.notFound) return null;
    _throwIfFailed(repository, uri, response);
    final value = _decodeJson(repository, uri, response);
    if (value is! Map<String, dynamic>) {
      throw _invalid(repository, uri, 'Invalid repository metadata');
    }
    final parent = value['parent'];
    final parentName = parent is Map ? parent['full_name'] : null;
    final defaultBranch = value['default_branch'];
    final pushedAt = value['pushed_at'];
    if ((parentName != null && parentName is! String) ||
        (defaultBranch != null && defaultBranch is! String) ||
        (pushedAt != null && pushedAt is! String)) {
      throw _invalid(repository, uri, 'Invalid repository metadata');
    }
    return RepositoryInfo(
      repository: repository,
      fork: value['fork'] == true,
      defaultBranch: defaultBranch as String? ?? 'main',
      archived: value['archived'] == true,
      parent: parentName as String?,
      pushedAt: DateTime.tryParse(pushedAt as String? ?? ''),
    );
  }

  Future<RepositoryRelease?> latest(
    ReleaseRepository repository, {
    TaskContext? task,
    bool allowWebFallback = true,
  }) async {
    try {
      return await _latestFromApi(repository, task: task);
    } on RepositoryRateLimitedException catch (apiLimit) {
      if (!allowWebFallback) rethrow;
      try {
        return await _latestFromWeb(repository, task: task);
      } on RepositoryRateLimitedException catch (webLimit) {
        throw RepositoryRateLimitedException(
          repository: repository,
          apiUri: apiLimit.apiUri,
          webUri: webLimit.apiUri,
          apiResetAt: apiLimit.apiResetAt,
          webResetAt: webLimit.apiResetAt,
        );
      }
    }
  }

  Future<RepositoryReleasePage> releases(
    ReleaseRepository repository, {
    int page = 1,
    TaskContext? task,
    bool allowWebFallback = true,
  }) async {
    if (page < 1) throw RangeError.value(page, 'page');
    try {
      return await _releasesFromApi(repository, page: page, task: task);
    } on RepositoryRateLimitedException catch (apiLimit) {
      if (!allowWebFallback || page != 1) rethrow;
      try {
        final releases = await _releasesFromWeb(repository, task: task);
        return RepositoryReleasePage(
          releases: List.unmodifiable(releases),
          hasMore: false,
          origin: RepositoryReleaseOrigin.web,
        );
      } on RepositoryRateLimitedException catch (webLimit) {
        throw RepositoryRateLimitedException(
          repository: repository,
          apiUri: apiLimit.apiUri,
          webUri: webLimit.apiUri,
          apiResetAt: apiLimit.apiResetAt,
          webResetAt: webLimit.apiResetAt,
        );
      }
    }
  }

  Future<RepositoryRelease?> _latestFromApi(
    ReleaseRepository repository, {
    TaskContext? task,
  }) async {
    if (repository.host == RepositoryHost.github) {
      final uri = repository.api('/releases/latest');
      final response = await _get(
        repository,
        uri,
        headers: repository.headers,
        task: task,
      );
      _throwIfFailed(repository, uri, response);
      final release = _parseApiRelease(
        repository,
        uri,
        _decodeJson(repository, uri, response),
      );
      if (release.draft || release.prerelease) return null;
      return release;
    }

    var page = 1;
    while (true) {
      final value = await _releasesFromApi(repository, page: page, task: task);
      final stable = value.releases
          .where((release) => !release.draft && !release.prerelease)
          .firstOrNull;
      if (stable != null) return stable;
      if (!value.hasMore) return null;
      page++;
    }
  }

  Future<RepositoryReleasePage> _releasesFromApi(
    ReleaseRepository repository, {
    required int page,
    TaskContext? task,
  }) async {
    final uri = repository.releases(page: page);
    final response = await _get(
      repository,
      uri,
      headers: repository.headers,
      task: task,
    );
    _throwIfFailed(repository, uri, response);
    final decoded = _decodeJson(repository, uri, response);
    if (decoded is! List) {
      throw _invalid(repository, uri, 'Invalid repository release list');
    }
    final releases = <RepositoryRelease>[];
    for (final entry in decoded) {
      final release = _parseApiRelease(repository, uri, entry);
      if (release.draft) continue;
      releases.add(release);
    }
    final hasMore =
        _hasNextLink(response.headers['link']) ||
        repository.host == RepositoryHost.gitee && decoded.length >= 30;
    return RepositoryReleasePage(
      releases: List.unmodifiable(releases),
      hasMore: hasMore,
      origin: RepositoryReleaseOrigin.api,
    );
  }

  Future<RepositoryRelease?> _latestFromWeb(
    ReleaseRepository repository, {
    TaskContext? task,
  }) async {
    final releases = await _releasesFromWeb(repository, task: task);
    return releases.firstOrNull;
  }

  Future<List<RepositoryRelease>> _releasesFromWeb(
    ReleaseRepository repository, {
    TaskContext? task,
  }) async {
    return repository.host == RepositoryHost.github
        ? _latestGithubWeb(repository, task: task)
        : _giteeWebReleases(repository, task: task);
  }

  Future<List<RepositoryRelease>> _latestGithubWeb(
    ReleaseRepository repository, {
    TaskContext? task,
  }) async {
    final latestUri = Uri.https(
      repository.domain,
      '/${repository.slug}/releases/latest',
    );
    final response = await _get(
      repository,
      latestUri,
      headers: const {'User-Agent': 'FlSteamLua', 'Accept': 'text/html'},
      followRedirects: false,
      task: task,
    );
    if (response.statusCode == HttpStatus.notFound) return const [];
    if (response.statusCode < 300 || response.statusCode >= 400) {
      _throwIfFailed(repository, latestUri, response);
      throw _invalid(
        repository,
        latestUri,
        'GitHub latest release did not redirect',
        statusCode: response.statusCode,
      );
    }
    final location = response.headers['location'];
    final releasePage = location == null ? null : latestUri.resolve(location);
    final expectedPrefix = [...repository.slug.split('/'), 'releases', 'tag'];
    final segments = releasePage?.pathSegments ?? const <String>[];
    if (releasePage == null ||
        releasePage.scheme != 'https' ||
        releasePage.host != repository.domain ||
        releasePage.hasQuery ||
        releasePage.hasFragment ||
        segments.length <= expectedPrefix.length ||
        !_pathPrefixEquals(segments, expectedPrefix)) {
      throw _invalid(
        repository,
        releasePage ?? latestUri,
        'Unexpected GitHub latest release redirect',
      );
    }
    final tag = segments.skip(expectedPrefix.length).join('/');
    if (tag.isEmpty) {
      throw _invalid(repository, releasePage, 'GitHub release tag is empty');
    }
    final assetsUri = Uri(
      scheme: 'https',
      host: repository.domain,
      pathSegments: [
        ...repository.slug.split('/'),
        'releases',
        'expanded_assets',
        tag,
      ],
    );
    final assetsResponse = await _get(
      repository,
      assetsUri,
      headers: const {'User-Agent': 'FlSteamLua', 'Accept': 'text/html'},
      task: task,
    );
    if (assetsResponse.statusCode == HttpStatus.notFound) return const [];
    _throwIfFailed(repository, assetsUri, assetsResponse);
    final document = html.parse(utf8.decode(assetsResponse.bodyBytes));
    final assets = <RepositoryAsset>[];
    final rows = document.querySelectorAll('li.Box-row');
    if (rows.isEmpty) {
      for (final link in document.querySelectorAll('a[href]')) {
        final href = link.attributes['href'];
        if (href == null) continue;
        final asset = _githubWebAsset(repository, href);
        if (asset != null) assets.add(asset);
      }
    } else {
      for (final container in rows) {
        final link = container.querySelector('a[href*="/releases/download/"]');
        final href = link?.attributes['href'];
        if (href == null) continue;
        String? digestValue;
        for (final copy in container.querySelectorAll(
          'clipboard-copy[value]',
        )) {
          final value = copy.attributes['value'];
          if (value != null && value.startsWith('sha256:')) {
            digestValue = value;
            break;
          }
        }
        final asset = _githubWebAsset(repository, href, digestValue);
        if (asset != null) assets.add(asset);
      }
    }
    final published = document
        .querySelector('relative-time[datetime]')
        ?.attributes['datetime'];
    return [
      RepositoryRelease(
        repository: repository,
        tag: tag,
        name: tag,
        publishedAt: published == null ? null : DateTime.tryParse(published),
        assets: List.unmodifiable(assets),
        origin: RepositoryReleaseOrigin.web,
      ),
    ];
  }

  RepositoryAsset? _githubWebAsset(
    ReleaseRepository repository,
    String href, [
    String? digestValue,
  ]) {
    if (!href.contains('/releases/download/')) return null;
    final uri = repository.webUrl.resolve(href);
    if (!repository.ownsReleaseAsset(uri)) return null;
    final name = uri.pathSegments.last;
    if (!_validAssetName(name)) {
      throw _invalid(repository, uri, 'Invalid release asset filename');
    }
    return RepositoryAsset(
      name: name,
      url: uri,
      sha256Digest: digestValue == null
          ? null
          : _sha256Digest(repository, uri, digestValue),
    );
  }

  Future<List<RepositoryRelease>> _giteeWebReleases(
    ReleaseRepository repository, {
    TaskContext? task,
  }) async {
    final uri = repository.releasesPage;
    final response = await _get(
      repository,
      uri,
      headers: const {'User-Agent': 'FlSteamLua', 'Accept': 'text/html'},
      task: task,
    );
    if (response.statusCode == HttpStatus.notFound) return const [];
    _throwIfFailed(repository, uri, response);
    final document = html.parse(utf8.decode(response.bodyBytes));
    final elements = document.querySelectorAll('.release-tag-item');
    final releases = <RepositoryRelease>[];
    for (final element in elements) {
      task?.checkCancelled();
      final tag = element.attributes['data-tag']?.trim() ?? '';
      if (tag.isEmpty) {
        throw _invalid(repository, uri, 'Gitee release tag is missing');
      }
      final assets = <RepositoryAsset>[];
      for (final link in element.querySelectorAll(
        '.releases-download-list .item a[href]',
      )) {
        final href = link.attributes['href'];
        if (href == null) continue;
        final assetUri = repository.webUrl.resolve(href);
        if (!repository.ownsReleaseAsset(assetUri)) continue;
        final name = assetUri.pathSegments.last;
        if (!_validAssetName(name)) {
          throw _invalid(
            repository,
            assetUri,
            'Invalid release asset filename',
          );
        }
        assets.add(RepositoryAsset(name: name, url: assetUri));
      }
      releases.add(
        RepositoryRelease(
          repository: repository,
          tag: tag,
          name: tag,
          notes: element.querySelector('textarea')?.text.trim() ?? '',
          assets: List.unmodifiable(assets),
          origin: RepositoryReleaseOrigin.web,
        ),
      );
    }
    if (releases.isEmpty &&
        elements.isEmpty &&
        document.querySelector('.releases-layout') == null) {
      throw _invalid(repository, uri, 'Invalid Gitee release page');
    }
    return releases;
  }

  RepositoryRelease _parseApiRelease(
    ReleaseRepository repository,
    Uri uri,
    dynamic value,
  ) {
    if (value is! Map<String, dynamic> ||
        value['tag_name'] is! String ||
        (value['tag_name'] as String).trim().isEmpty ||
        value['assets'] is! List) {
      throw _invalid(repository, uri, 'Invalid repository release');
    }
    final tag = (value['tag_name'] as String).trim();
    final assetsValue = value['assets'] as List;
    final assets = <RepositoryAsset>[];
    for (final entry in assetsValue) {
      if (entry is! Map<String, dynamic> ||
          entry['name'] is! String ||
          entry['browser_download_url'] is! String) {
        throw _invalid(repository, uri, 'Invalid release asset');
      }
      final name = entry['name'] as String;
      if (!_validAssetName(name)) {
        throw _invalid(repository, uri, 'Invalid release asset filename');
      }
      final assetUri = Uri.tryParse(entry['browser_download_url'] as String);
      if (assetUri != null && repository.isSourceArchive(assetUri)) {
        continue;
      }
      if (assetUri == null || !repository.ownsReleaseAsset(assetUri)) {
        throw _invalid(repository, uri, 'Unexpected release asset origin');
      }
      final id = entry['id'];
      if (id != null && (id is! int || id <= 0)) {
        throw _invalid(repository, uri, 'Invalid release asset ID');
      }
      final size = entry['size'];
      if (size != null && (size is! int || size < 0)) {
        throw _invalid(repository, uri, 'Invalid release asset size');
      }
      assets.add(
        RepositoryAsset(
          name: name,
          url: assetUri,
          remoteId: id as int?,
          sizeBytes: size as int?,
          sha256Digest: _sha256Digest(repository, uri, entry['digest']),
        ),
      );
    }
    final name = value['name'];
    final notes = value['body'];
    final publishedAt = value['published_at'] ?? value['created_at'];
    return RepositoryRelease(
      repository: repository,
      tag: tag,
      name: name is String && name.trim().isNotEmpty ? name.trim() : tag,
      notes: notes is String ? notes : '',
      publishedAt: publishedAt is String
          ? DateTime.tryParse(publishedAt)
          : null,
      draft: value['draft'] == true,
      prerelease: value['prerelease'] == true,
      assets: List.unmodifiable(assets),
      origin: RepositoryReleaseOrigin.api,
    );
  }

  String? _sha256Digest(ReleaseRepository repository, Uri uri, Object? value) {
    if (value == null) return null;
    if (value is! String ||
        !RegExp(r'^sha256:[0-9a-fA-F]{64}$').hasMatch(value)) {
      throw _invalid(repository, uri, 'Invalid release asset digest');
    }
    return value.substring('sha256:'.length).toLowerCase();
  }

  Future<http.Response> _get(
    ReleaseRepository repository,
    Uri uri, {
    required Map<String, String> headers,
    bool followRedirects = true,
    TaskContext? task,
  }) async {
    task?.checkCancelled();
    final request = http.Request('GET', uri)
      ..followRedirects = followRedirects
      ..headers.addAll(headers);
    final http.Response response;
    try {
      final streamed = await client.send(request).timeout(requestTimeout);
      final contentLength = streamed.contentLength;
      if (contentLength != null && contentLength > maxResponseBytes) {
        await streamed.stream.listen(null).cancel();
        throw RepositoryAccessException(
          'Repository response exceeds $maxResponseBytes bytes',
          repository: repository,
          uri: uri,
        );
      }
      final output = BytesBuilder(copy: false);
      await for (final chunk in streamed.stream.timeout(requestTimeout)) {
        if (output.length + chunk.length > maxResponseBytes) {
          throw RepositoryAccessException(
            'Repository response exceeds $maxResponseBytes bytes',
            repository: repository,
            uri: uri,
          );
        }
        output.add(chunk);
      }
      response = http.Response.bytes(
        output.takeBytes(),
        streamed.statusCode,
        request: request,
        headers: streamed.headers,
        isRedirect: streamed.isRedirect,
        persistentConnection: streamed.persistentConnection,
        reasonPhrase: streamed.reasonPhrase,
      );
    } on RepositoryAccessException {
      rethrow;
    } on TimeoutException catch (error) {
      throw RepositoryAccessException(
        'Repository request timed out',
        repository: repository,
        uri: uri,
        cause: error,
      );
    } on http.ClientException catch (error) {
      throw RepositoryAccessException(
        'Repository request failed',
        repository: repository,
        uri: uri,
        cause: error,
      );
    } on IOException catch (error) {
      throw RepositoryAccessException(
        'Repository request failed',
        repository: repository,
        uri: uri,
        cause: error,
      );
    }
    task?.checkCancelled();
    return response;
  }

  dynamic _decodeJson(
    ReleaseRepository repository,
    Uri uri,
    http.Response response,
  ) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException catch (error) {
      throw RepositoryAccessException(
        'Invalid repository response',
        repository: repository,
        uri: uri,
        cause: error,
      );
    }
  }

  void _throwIfFailed(
    ReleaseRepository repository,
    Uri uri,
    http.Response response,
  ) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    if (_isRateLimited(response)) {
      throw RepositoryRateLimitedException(
        repository: repository,
        apiUri: uri,
        webUri: uri,
        apiResetAt: _rateLimitReset(response),
      );
    }
    throw RepositoryAccessException(
      'Repository request failed: HTTP ${response.statusCode}',
      repository: repository,
      uri: uri,
      statusCode: response.statusCode,
    );
  }

  bool _isRateLimited(http.Response response) {
    if (response.statusCode == HttpStatus.tooManyRequests) return true;
    if (response.statusCode != HttpStatus.forbidden) return false;
    final headers = response.headers;
    if (headers['x-ratelimit-remaining']?.trim() == '0' ||
        headers['retry-after'] != null) {
      return true;
    }
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    return RegExp(
      r'\brate[\s-]*limit(?:ed)?\b|api rate limit exceeded|'
      r'secondary rate limit|too many requests|'
      r'操作过于频繁|访问过于频繁|请求过于频繁',
      caseSensitive: false,
    ).hasMatch(body);
  }

  DateTime? _rateLimitReset(http.Response response) {
    final epoch = int.tryParse(
      response.headers['x-ratelimit-reset']?.trim() ?? '',
    );
    if (epoch != null) {
      return DateTime.fromMillisecondsSinceEpoch(
        epoch * Duration.millisecondsPerSecond,
        isUtc: true,
      );
    }
    final retryAfter = int.tryParse(
      response.headers['retry-after']?.trim() ?? '',
    );
    if (retryAfter != null) {
      return DateTime.now().toUtc().add(Duration(seconds: retryAfter));
    }
    return null;
  }

  RepositoryAccessException _invalid(
    ReleaseRepository repository,
    Uri uri,
    String message, {
    int? statusCode,
  }) => RepositoryAccessException(
    message,
    repository: repository,
    uri: uri,
    statusCode: statusCode,
  );

  static bool _hasNextLink(String? value) =>
      value?.contains('rel="next"') ?? false;

  static bool _validAssetName(String name) =>
      name.isNotEmpty &&
      name != '.' &&
      name != '..' &&
      !name.contains('/') &&
      !name.contains('\\');

  static bool _pathPrefixEquals(List<String> value, List<String> prefix) {
    if (value.length < prefix.length) return false;
    for (var index = 0; index < prefix.length; index++) {
      if (value[index].toLowerCase() != prefix[index].toLowerCase()) {
        return false;
      }
    }
    return true;
  }
}
