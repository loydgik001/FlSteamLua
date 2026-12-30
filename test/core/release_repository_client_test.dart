import 'dart:convert';

import 'package:fl_steam_lua/core/release_repository.dart';
import 'package:fl_steam_lua/core/release_repository_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const repository = ReleaseRepository(
    host: RepositoryHost.github,
    slug: 'Example/Kernel',
  );

  test('latest uses the GitHub API by default', () async {
    final requested = <Uri>[];
    final client = RepositoryReleaseClient(
      MockClient((request) async {
        requested.add(request.url);
        return http.Response(
          jsonEncode({
            'tag_name': '1.6.0',
            'name': 'Kernel 1.6.0',
            'body': 'Release notes',
            'published_at': '2026-12-29T00:00:00Z',
            'assets': [
              {
                'id': 42,
                'name': 'Kernel-1.6.0-Release.zip',
                'size': 1234,
                'digest': 'sha256:${'a' * 64}',
                'browser_download_url':
                    'https://github.com/Example/Kernel/releases/download/'
                    '1.6.0/Kernel-1.6.0-Release.zip',
              },
            ],
          }),
          200,
        );
      }),
    );

    final release = await client.latest(repository);

    expect(requested, [
      Uri.parse('https://api.github.com/repos/Example/Kernel/releases/latest'),
    ]);
    expect(release!.tag, '1.6.0');
    expect(release.name, 'Kernel 1.6.0');
    expect(release.assets.single.remoteId, 42);
    expect(release.assets.single.sizeBytes, 1234);
    expect(release.assets.single.sha256Digest, 'a' * 64);
  });

  test(
    'latest falls back to the release page after API rate limiting',
    () async {
      final requested = <Uri>[];
      final client = RepositoryReleaseClient(
        MockClient((request) async {
          requested.add(request.url);
          if (request.url.host == 'api.github.com') {
            return http.Response(
              '{"message":"API rate limit exceeded"}',
              403,
              headers: {
                'x-ratelimit-remaining': '0',
                'x-ratelimit-reset': '1798550000',
              },
            );
          }
          if (request.url.path == '/Example/Kernel/releases/latest') {
            return http.Response(
              '',
              302,
              headers: {'location': '/Example/Kernel/releases/tag/1.6.0'},
            );
          }
          if (request.url.path ==
              '/Example/Kernel/releases/expanded_assets/1.6.0') {
            return http.Response('''
<li class="Box-row">
  <a href="/Example/Kernel/releases/download/1.6.0/Kernel-1.6.0-Release.zip">
    Kernel-1.6.0-Release.zip
  </a>
  <clipboard-copy value="sha256:${'b' * 64}"></clipboard-copy>
  <relative-time datetime="2026-12-28T12:00:00Z"></relative-time>
</li>
''', 200);
          }
          throw StateError('Unexpected request: ${request.url}');
        }),
      );

      final release = await client.latest(repository);

      expect(requested.map((uri) => uri.host), [
        'api.github.com',
        'github.com',
        'github.com',
      ]);
      expect(release!.tag, '1.6.0');
      expect(release.assets.single.name, 'Kernel-1.6.0-Release.zip');
      expect(release.assets.single.sha256Digest, 'b' * 64);
      expect(release.publishedAt, DateTime.utc(2026, 12, 28, 12));
    },
  );

  test(
    'latest reports rate limiting when API and web are both limited',
    () async {
      final client = RepositoryReleaseClient(
        MockClient((request) async {
          if (request.url.host == 'api.github.com') {
            return http.Response(
              '{"message":"API rate limit exceeded"}',
              403,
              headers: {'x-ratelimit-remaining': '0'},
            );
          }
          return http.Response('Too many requests', 429);
        }),
      );

      await expectLater(
        client.latest(repository),
        throwsA(
          isA<RepositoryRateLimitedException>()
              .having((error) => error.apiUri.host, 'apiUri', 'api.github.com')
              .having((error) => error.webUri.host, 'webUri', 'github.com'),
        ),
      );
    },
  );

  test('non-rate-limit API failures do not fall back to web', () async {
    var requests = 0;
    final client = RepositoryReleaseClient(
      MockClient((request) async {
        requests++;
        return http.Response('Unavailable', 500);
      }),
    );

    await expectLater(
      client.latest(repository),
      throwsA(isA<RepositoryAccessException>()),
    );
    expect(requests, 1);
  });

  test('Gitee uses its API by default and falls back to its page', () async {
    const gitee = ReleaseRepository(
      host: RepositoryHost.gitee,
      slug: 'Example/Kernel',
    );
    final requested = <Uri>[];
    final client = RepositoryReleaseClient(
      MockClient((request) async {
        requested.add(request.url);
        if (request.url.host == 'gitee.com' &&
            request.url.path.startsWith('/api/v5/')) {
          return http.Response(
            'rate limited',
            403,
            headers: {'x-ratelimit-remaining': '0'},
          );
        }
        if (request.url.path == '/Example/Kernel/releases') {
          return http.Response('''
<div class="releases-layout">
  <div class="release-tag-item" data-tag="1.6.0">
    <textarea>Notes</textarea>
    <div class="releases-download-list"><div class="item">
      <a href="/Example/Kernel/releases/download/1.6.0/Kernel-Release.zip">zip</a>
    </div></div>
  </div>
</div>
''', 200);
        }
        throw StateError('Unexpected request: ${request.url}');
      }),
    );

    final release = await client.latest(gitee);

    expect(requested.map((uri) => uri.toString()), [
      contains('/api/v5/repos/Example/Kernel/releases'),
      'https://gitee.com/Example/Kernel/releases',
    ]);
    expect(release!.notes, 'Notes');
    expect(release.assets.single.name, 'Kernel-Release.zip');
  });
}
