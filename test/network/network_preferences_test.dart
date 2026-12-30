import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/download_manager.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/network/github_download_environment.dart';
import 'package:fl_steam_lua/features/network/network_preferences.dart';
import 'package:fl_steam_lua/features/network/network_proxy.dart';
import 'package:fl_steam_lua/features/store/store_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Directory root;
  late SettingsStore settings;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('fl-network-');
    settings = SettingsStore(AppPaths(root.path));
  });
  tearDown(() async {
    settings.dispose();
    await root.delete(recursive: true);
  });

  test('preset GitHub mirrors include the configured public proxies', () {
    expect(
      NetworkPreferences.mirrorHosts,
      containsAll([
        'ghfast.top',
        'github.moeyy.xyz',
        'gh-proxy.com',
        'ghps.cc',
        'gh.api.99988866.xyz',
        'fastly.jsdelivr.net',
      ]),
    );
    expect(
      NetworkPreferences.mirrorHosts.toSet(),
      hasLength(NetworkPreferences.mirrorHosts.length),
    );
  });

  test('Gitee API, release and raw requests bypass GitHub mirrors', () async {
    await settings.set('githubMirror', 'ghfast.top');
    final requested = <Uri>[];
    final client = NetworkHttpClient(
      settings: settings,
      inner: MockClient((request) async {
        requested.add(request.url);
        return http.Response('direct', 200);
      }),
    );
    addTearDown(client.close);
    final urls = [
      'https://gitee.com/api/v5/repos/LoyDgIk/FlSteamLua/releases',
      'https://gitee.com/LoyDgIk/FlSteamLua/releases/download/v1/setup.exe',
      'https://gitee.com/LoyDgIk/steam-monitor/raw/main/pattern/file.toml',
    ].map(Uri.parse).toList();
    for (final url in urls) {
      await client.get(url);
    }
    expect(requested, urls);
  });

  test(
    'heybox is default and invalid stored options do not route requests',
    () async {
      final preferences = NetworkPreferences(
        settings,
        client: MockClient((request) async {
          fail('Direct cover selection must not look up metadata');
        }),
      );
      expect(preferences.coverSourceId, 'heybox');
      expect(preferences.mirrorHost, NetworkPreferences.smartMirrorId);
      await preferences.setCoverSource('direct');
      expect(
        await preferences.coverUrls(440, fallback: 'https://example.com/a.jpg'),
        ['https://example.com/a.jpg'],
      );
      await settings.set('githubMirror', 'unknown.example');
      expect(preferences.mirrorHost, 'direct');
      expect(
        () => preferences.setMirror('unknown.example'),
        throwsFormatException,
      );
      preferences.dispose();
    },
  );

  test('CDN template choice retains original image fallback', () async {
    final preferences = NetworkPreferences(settings);
    await preferences.setCoverSource('cloudflare');
    final urls = await preferences.coverUrls(
      440,
      fallback: 'https://example.com/cover.jpg',
    );
    expect(Uri.parse(urls.first).host, 'cdn.cloudflare.steamstatic.com');
    expect(urls.last, 'https://example.com/cover.jpg');
    preferences.dispose();
  });

  test('auto cover source is selectable', () async {
    final preferences = NetworkPreferences(
      settings,
      client: MockClient((_) async => http.Response('', 500)),
    );
    expect(preferences.coverSourceId, 'heybox');
    await preferences.setCoverSource('auto');
    expect(preferences.coverSourceId, 'auto');
    expect(
      NetworkPreferences.coverSources.map((source) => source.id),
      contains('auto'),
    );
    preferences.dispose();
  });

  test('fastly covers gain Dart-compatible Steam CDN fallbacks', () async {
    final preferences = NetworkPreferences(settings);
    await preferences.setCoverSource('direct');
    final urls = await preferences.coverUrls(
      440,
      fallback: 'https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/440/header.jpg',
    );
    expect(Uri.parse(urls.first).host, 'shared.fastly.steamstatic.com');
    expect(
      urls.map((url) => Uri.parse(url).host),
      containsAll([
        'shared.akamai.steamstatic.com',
        'cdn.akamai.steamstatic.com',
        'cdn.cloudflare.steamstatic.com',
      ]),
    );
    preferences.dispose();
  });

  test(
    'metadata sources parse provider response without guessing image URLs',
    () async {
      final client = MockClient((request) async {
        if (request.url.host == 'store.steampowered.com') {
          return http.Response(
            jsonEncode({
              '440': {
                'success': true,
                'data': {'header_image': 'https://cdn.example.com/store.jpg'},
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'result': {'image': 'https://cdn.example.com/heybox.jpg'},
          }),
          200,
        );
      });
      final preferences = NetworkPreferences(settings, client: client);
      await preferences.setCoverSource('store');
      expect(
        (await preferences.coverUrls(440)).first,
        'https://cdn.example.com/store.jpg',
      );
      await preferences.setCoverSource('heybox');
      expect(
        (await preferences.coverUrls(440)).first,
        'https://cdn.example.com/heybox.jpg',
      );
      preferences.dispose();
      client.close();
    },
  );

  test(
    'Heybox scraping gets localized names and images without calling Steam',
    () async {
      final requests = <Uri>[];
      var englishName = 'Dota 2';
      final client = MockClient((request) async {
        requests.add(request.url);
        expect(request.url.host, 'api.xiaoheihe.cn');
        expect(request.url.path, '/game/get_game_detail/');
        expect(request.url.queryParameters['steam_appid'], '570');
        expect(request.url.queryParameters, isNot(contains('appid')));
        expect(request.url.queryParameters['_time'], matches(r'^\d+$'));
        expect(
          request.url.queryParameters['nonce'],
          matches(r'^[A-F0-9]{32}$'),
        );
        expect(request.url.queryParameters['hkey'], matches(r'^[A-Z0-9]{7}$'));
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'result': {
              'name': '刀塔2',
              'name_en': englishName,
              'image': 'https://cdn.example.com/dota.jpg',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final store = StoreService(
        client: MockClient((_) async {
          fail('Heybox scraping must not call Steam');
        }),
      );
      final preferences = NetworkPreferences(settings, client: client);
      addTearDown(client.close);
      addTearDown(store.dispose);
      addTearDown(preferences.dispose);
      await settings.set('language', 'zh');
      expect(await preferences.scrapeGame(570, store: store), (
        name: '刀塔2',
        coverUrl: 'https://cdn.example.com/dota.jpg',
      ));
      await settings.set('language', 'en');
      expect((await preferences.scrapeGame(570, store: store)).name, 'Dota 2');
      englishName = '';
      expect((await preferences.scrapeGame(570, store: store)).name, '刀塔2');
      expect(requests, hasLength(3));
      expect(
        requests.map((uri) => uri.queryParameters['nonce']).toSet(),
        hasLength(3),
      );
    },
  );

  test(
    'image-only scraping gets names from Steam and keeps selected artwork',
    () async {
      final requested = <Uri>[];
      final client = MockClient((request) async {
        requested.add(request.url);
        expect(request.url.host, 'store.steampowered.com');
        return http.Response(
          jsonEncode({
            '440': {
              'success': true,
              'data': {
                'name': 'Team Fortress 2',
                'header_image': 'https://cdn.example.com/440.jpg',
              },
            },
          }),
          200,
        );
      });
      final store = StoreService(client: client);
      final preferences = NetworkPreferences(
        settings,
        client: MockClient((_) async {
          fail('Image-only providers have no metadata endpoint');
        }),
      );
      addTearDown(client.close);
      addTearDown(store.dispose);
      addTearDown(preferences.dispose);
      for (final source in NetworkPreferences.coverSources.where(
        (source) => !source.providesName || source.id == 'store',
      )) {
        await preferences.setCoverSource(source.id);
        final result = await preferences.scrapeGame(440, store: store);
        expect(result.name, 'Team Fortress 2');
        expect(
          result.coverUrl,
          source.template?.replaceAll('{id}', '440') ??
              'https://cdn.example.com/440.jpg',
        );
      }
      expect(requested, hasLength(6));
    },
  );

  test(
    'a selected Heybox failure does not silently fetch Steam metadata',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'status': 'ok',
            'result': {'image': 'https://cdn.example.com/440.jpg'},
          }),
          200,
        ),
      );
      final store = StoreService(
        client: MockClient((_) async {
          fail('A missing Heybox name must not trigger a hidden Steam request');
        }),
      );
      final preferences = NetworkPreferences(settings, client: client);
      addTearDown(client.close);
      addTearDown(store.dispose);
      addTearDown(preferences.dispose);
      await expectLater(
        preferences.scrapeGame(440, store: store),
        throwsFormatException,
      );
    },
  );

  test(
    'Heybox business failure at HTTP 200 is reported without using its result',
    () async {
      await settings.set('language', 'en');
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'status': 'failed',
            'msg': 'Missing request signature',
            'result': {
              'name': 'Must not be used',
              'image': 'https://cdn.example.com/a.jpg',
            },
          }),
          200,
        ),
      );
      final store = StoreService(
        client: MockClient((_) async {
          fail('The selected provider must not change on an error');
        }),
      );
      final preferences = NetworkPreferences(settings, client: client);
      addTearDown(client.close);
      addTearDown(store.dispose);
      addTearDown(preferences.dispose);
      await expectLater(
        preferences.scrapeGame(701160, store: store),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'provider error',
            contains('Missing request signature'),
          ),
        ),
      );
    },
  );

  test(
    'explicit mirror applies to a public release asset and falls back direct',
    () async {
      await settings.set('githubMirror', 'ghfast.top');
      final requests = <Uri>[];
      final client = NetworkHttpClient(
        settings: settings,
        inner: MockClient((request) async {
          requests.add(request.url);
          return http.Response(
            request.url.host == 'ghfast.top' ? 'unavailable' : 'asset',
            request.url.host == 'ghfast.top' ? 502 : 200,
          );
        }),
      );
      final url = Uri.parse(
        'https://github.com/owner/repo/releases/download/v1/asset.zip',
      );
      expect((await client.get(url)).body, 'asset');
      expect(requests.map((url) => url.host), ['ghfast.top', 'github.com']);
      expect(
        requests.first.path,
        '/https://github.com/owner/repo/releases/download/v1/asset.zip',
      );
      client.close();
    },
  );

  test('jsDelivr maps raw files and skips release assets', () async {
    final preferences = NetworkPreferences(settings);
    final raw = Uri.parse(
      'https://raw.githubusercontent.com/owner/repo/main/scripts/file.lua',
    );
    expect(
      preferences
          .downloadUriFor(NetworkPreferences.jsdelivrMirrorHost, raw)
          .toString(),
      'https://fastly.jsdelivr.net/gh/owner/repo@main/scripts/file.lua',
    );
    final release = Uri.parse(
      'https://github.com/owner/repo/releases/download/v1/asset.zip',
    );
    expect(
      preferences.downloadUriFor(
        NetworkPreferences.jsdelivrMirrorHost,
        release,
      ),
      isNull,
    );

    await settings.set('githubMirror', NetworkPreferences.jsdelivrMirrorHost);
    final seen = <Uri>[];
    final client = NetworkHttpClient(
      settings: settings,
      inner: MockClient((request) async {
        seen.add(request.url);
        return http.Response('asset', 200);
      }),
    );
    addTearDown(client.close);
    await client.get(release);
    expect(seen, [release]);
    seen.clear();
    await client.get(raw);
    expect(seen.single.toString(), contains('fastly.jsdelivr.net/gh/'));
    expect(seen.single.path, '/gh/owner/repo@main/scripts/file.lua');
    preferences.dispose();
  });

  test('authorization cookies queries API endpoints and private headers stay direct', () async {
    final seen = <Uri>[];
    final client = NetworkHttpClient(
      settings: settings,
      inner: MockClient((request) async {
        seen.add(request.url);
        return http.Response('ok', 200);
      }),
    );
    final asset = Uri.parse(
      'https://github.com/owner/repo/releases/download/v1/asset.zip',
    );
    for (final mode in [NetworkPreferences.smartMirrorId, 'ghfast.top']) {
      await settings.set('githubMirror', mode);
      seen.clear();
      await client.get(asset, headers: {'Authorization': 'Bearer secret'});
      await client.get(asset, headers: {'Cookie': 'session=secret'});
      await client.get(asset, headers: {'X-Api-Key': 'secret'});
      await client.get(asset.replace(query: 'token=secret'));
      await client.get(
        Uri.parse('https://api.github.com/repos/owner/repo/releases'),
      );
      await client.post(asset);
      expect(seen, hasLength(6));
      expect(
        seen.every(
          (url) => {'github.com', 'api.github.com'}.contains(url.host),
        ),
        isTrue,
      );
    }
    client.close();
  });

  test(
    'raw public download keeps abort trigger across mirror transport',
    () async {
      await settings.set('githubMirror', 'gh-proxy.org');
      final abort = Completer<void>();
      final client = NetworkHttpClient(
        settings: settings,
        inner: _InspectClient((request) async {
          expect(request.url.host, 'gh-proxy.org');
          expect(request, isA<http.Abortable>());
          expect((request as http.Abortable).abortTrigger, same(abort.future));
          await request.finalize().drain<void>();
          return http.StreamedResponse(
            Stream.value(utf8.encode('public data')),
            200,
          );
        }),
      );
      final response = await client.send(
        http.AbortableRequest(
          'GET',
          Uri.parse(
            'https://raw.githubusercontent.com/owner/repo/main/file.lua',
          ),
          abortTrigger: abort.future,
        ),
      );
      expect(await response.stream.bytesToString(), 'public data');
      client.close();
    },
  );

  test(
    'custom GitHub mirror supports a base path and falls back direct',
    () async {
      final preferences = NetworkPreferences(settings);
      await preferences.setMirror(
        NetworkPreferences.customMirrorId,
        custom: 'https://mirror.example.com/proxy/',
      );
      expect(preferences.mirrorSelection, NetworkPreferences.customMirrorId);
      expect(preferences.customMirror, 'https://mirror.example.com/proxy');
      expect(
        () => preferences.setMirror(
          NetworkPreferences.customMirrorId,
          custom: 'http://insecure.example.com',
        ),
        throwsFormatException,
      );

      final requests = <Uri>[];
      final client = NetworkHttpClient(
        settings: settings,
        inner: MockClient((request) async {
          requests.add(request.url);
          return http.Response(
            request.url.host == 'mirror.example.com' ? 'unavailable' : 'asset',
            request.url.host == 'mirror.example.com' ? 502 : 200,
          );
        }),
      );
      final url = Uri.parse(
        'https://github.com/owner/repo/releases/download/v1/asset.zip',
      );
      expect((await client.get(url)).body, 'asset');
      expect(requests.map((uri) => uri.host), [
        'mirror.example.com',
        'github.com',
      ]);
      expect(
        requests.first.path,
        '/proxy/https://github.com/owner/repo/releases/download/v1/asset.zip',
      );
      client.close();
      preferences.dispose();
    },
  );

  test(
    'smart downloads probe concurrently, select the fastest, and reuse it',
    () async {
      final url = Uri.parse(
        'https://raw.githubusercontent.com/owner/repo/main/file.lua',
      );
      final gates = <String, Completer<http.Response>>{};
      final allStarted = Completer<void>();
      final actualDownloads = <Uri>[];
      final expectedProbes = NetworkPreferences.mirrorHosts.length;
      final runtime = GithubSmartDownloadRuntime(
        environment: _FixedEnvironment(forceDirect: false),
      );
      final client = NetworkHttpClient(
        settings: settings,
        inner: MockClient((request) async {
          if (request.url.path.endsWith('/LICENSE')) {
            expect(request.headers['Range'], 'bytes=0-127');
            final gate = Completer<http.Response>();
            gates[request.url.host] = gate;
            if (gates.length == expectedProbes) allStarted.complete();
            return gate.future;
          }
          actualDownloads.add(request.url);
          return http.Response('asset', 200);
        }),
        smartRuntime: runtime,
      );
      addTearDown(client.close);
      final pending = client.get(url);
      await allStarted.future;
      expect(gates, hasLength(expectedProbes));
      expect(gates.keys, contains('fastly.jsdelivr.net'));
      gates['ghps.cc']!.complete(
        http.Response('GNU GENERAL PUBLIC LICENSE', 206),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      for (final entry in gates.entries) {
        if (!entry.value.isCompleted) {
          entry.value.complete(http.Response('Unavailable', 503));
        }
      }
      expect((await pending).body, 'asset');
      expect(actualDownloads.single.host, 'ghps.cc');
      expect(actualDownloads.single.path, '/$url');

      final secondDownloads = <Uri>[];
      final secondClient = NetworkHttpClient(
        settings: settings,
        inner: MockClient((request) async {
          secondDownloads.add(request.url);
          return http.Response('asset', 200);
        }),
        smartRuntime: runtime,
      );
      addTearDown(secondClient.close);
      expect((await secondClient.get(url)).body, 'asset');
      expect(gates, hasLength(expectedProbes));
      expect(secondDownloads.single.host, 'ghps.cc');
      expect(NetworkPreferences.mirrorSelectionFor(settings), 'auto');
    },
  );

  test('smart mode includes a valid custom base', () async {
    await settings.set('githubMirrorCustom', 'https://mirror.example/proxy/');
    var probes = 0;
    final actualDownloads = <Uri>[];
    final client = NetworkHttpClient(
      settings: settings,
      inner: MockClient((request) async {
        if (request.url.path.endsWith('/LICENSE')) {
          probes++;
          return http.Response(
            request.url.host == 'mirror.example'
                ? 'GNU GENERAL PUBLIC LICENSE'
                : 'Unavailable',
            request.url.host == 'mirror.example' ? 200 : 503,
          );
        }
        actualDownloads.add(request.url);
        return http.Response('asset', 200);
      }),
      smartRuntime: GithubSmartDownloadRuntime(
        environment: _FixedEnvironment(forceDirect: false),
      ),
    );
    addTearDown(client.close);
    final url = Uri.parse(
      'https://raw.githubusercontent.com/owner/repo/main/file.lua',
    );
    expect((await client.get(url)).body, 'asset');
    expect(probes, NetworkPreferences.mirrorHosts.length + 1);
    expect(
      actualDownloads.single.toString(),
      'https://mirror.example/proxy/$url',
    );
  });

  test(
    'a TLS failure in one smart probe does not abort healthy mirrors',
    () async {
      final url = Uri.parse(
        'https://raw.githubusercontent.com/owner/repo/main/file.lua',
      );
      final actualDownloads = <Uri>[];
      final client = NetworkHttpClient(
        settings: settings,
        inner: MockClient((request) async {
          if (request.url.path.endsWith('/LICENSE')) {
            if (request.url.host == 'ghps.cc') {
              throw HandshakeException('fixture TLS failure');
            }
            return http.Response(
              'GNU GENERAL PUBLIC LICENSE',
              request.url.host == 'gh-proxy.com' ? 206 : 503,
            );
          }
          actualDownloads.add(request.url);
          return http.Response('asset', 200);
        }),
        smartRuntime: GithubSmartDownloadRuntime(
          environment: _FixedEnvironment(forceDirect: false),
        ),
      );
      addTearDown(client.close);

      expect((await client.get(url)).body, 'asset');
      expect(actualDownloads.single.host, 'gh-proxy.com');
    },
  );

  test('mirror probes stop reading after validating a small prefix', () async {
    final controller = StreamController<List<int>>(sync: true);
    var cancelled = false;
    controller.onListen = () {
      controller.add(utf8.encode('GNU GENERAL PUBLIC LICENSE'));
    };
    controller.onCancel = () {
      cancelled = true;
    };
    final preferences = NetworkPreferences(
      settings,
      client: _InspectClient((request) async {
        await request.finalize().drain<void>();
        return http.StreamedResponse(controller.stream, 206, request: request);
      }),
    );
    addTearDown(preferences.dispose);

    final result = await preferences.testMirror('gh-proxy.com');

    expect(result.succeeded, isTrue);
    expect(cancelled, isTrue);
  });

  test(
    'environment gate forces public downloads direct without probing',
    () async {
      final seen = <Uri>[];
      final environment = _FixedEnvironment(forceDirect: true);
      final client = NetworkHttpClient(
        settings: settings,
        inner: MockClient((request) async {
          seen.add(request.url);
          return http.Response('asset', 200);
        }),
        smartRuntime: GithubSmartDownloadRuntime(environment: environment),
      );
      addTearDown(client.close);
      final url = Uri.parse(
        'https://raw.githubusercontent.com/owner/repo/main/file.lua',
      );
      expect((await client.get(url)).body, 'asset');
      expect(seen, [url]);
      expect(environment.checks, 1);
    },
  );

  test(
    'a slow cached download clears the best source for the next request',
    () async {
      final url = Uri.parse(
        'https://raw.githubusercontent.com/owner/repo/main/file.lua',
      );
      var probes = 0;
      var downloads = 0;
      final client = NetworkHttpClient(
        settings: settings,
        inner: _InspectClient((request) async {
          await request.finalize().drain<void>();
          if (request.url.path.endsWith('/LICENSE')) {
            probes++;
            return http.StreamedResponse(
              Stream.value(
                utf8.encode(
                  request.url.host == 'ghfast.top'
                      ? 'GNU GENERAL PUBLIC LICENSE'
                      : 'Unavailable',
                ),
              ),
              request.url.host == 'ghfast.top' ? 206 : 503,
            );
          }
          downloads++;
          if (downloads == 2) {
            return http.StreamedResponse(
              Stream<List<int>>.fromFuture(
                Future<List<int>>.delayed(
                  const Duration(milliseconds: 80),
                  () => List<int>.filled(16, 1),
                ),
              ),
              200,
            );
          }
          return http.StreamedResponse(Stream.value(utf8.encode('asset')), 200);
        }),
        smartRuntime: GithubSmartDownloadRuntime(
          environment: _FixedEnvironment(forceDirect: false),
          slowDownloadWindow: const Duration(milliseconds: 40),
          minimumSampleBytes: 1024,
        ),
      );
      addTearDown(client.close);
      expect((await client.get(url)).body, 'asset');
      expect(probes, NetworkPreferences.mirrorHosts.length);
      expect((await client.get(url)).body, hasLength(16));
      expect(probes, NetworkPreferences.mirrorHosts.length);
      expect((await client.get(url)).body, 'asset');
      expect(probes, NetworkPreferences.mirrorHosts.length * 2);
      expect(downloads, 3);
    },
  );

  test('a failed cached direct source triggers fresh probing', () async {
    final url = Uri.parse(
      'https://github.com/owner/repo/releases/download/v1/asset.zip',
    );
    final expectedProbes = NetworkPreferences.mirrorHosts.length - 1;
    var probes = 0;
    var downloads = 0;
    final client = NetworkHttpClient(
      settings: settings,
      inner: MockClient((request) async {
        if (request.url.path.endsWith('/LICENSE')) {
          probes++;
          return request.url.host == 'raw.githubusercontent.com'
              ? http.Response('GNU GENERAL PUBLIC LICENSE', 206)
              : http.Response('Unavailable', 503);
        }
        downloads++;
        if (downloads == 2) {
          throw http.ClientException('offline', request.url);
        }
        return http.Response('asset', 200);
      }),
      smartRuntime: GithubSmartDownloadRuntime(
        environment: _FixedEnvironment(forceDirect: false),
      ),
    );
    addTearDown(client.close);
    expect((await client.get(url)).body, 'asset');
    expect(probes, expectedProbes);
    await expectLater(client.get(url), throwsA(isA<http.ClientException>()));
    expect(probes, expectedProbes);
    expect((await client.get(url)).body, 'asset');
    expect(probes, expectedProbes * 2);
    expect(downloads, 3);
  });

  test('cached direct TLS failures clear the source and reprobe', () async {
    final url = Uri.parse(
      'https://github.com/owner/repo/releases/download/v1/asset.zip',
    );
    final expectedProbes = NetworkPreferences.mirrorHosts.length - 1;
    var probes = 0;
    var downloads = 0;
    final client = NetworkHttpClient(
      settings: settings,
      inner: MockClient((request) async {
        if (request.url.path.endsWith('/LICENSE')) {
          probes++;
          return request.url.host == 'raw.githubusercontent.com'
              ? http.Response('GNU GENERAL PUBLIC LICENSE', 206)
              : http.Response('Unavailable', 503);
        }
        downloads++;
        if (downloads == 2) {
          throw HandshakeException('offline TLS');
        }
        return http.Response('asset', 200);
      }),
      smartRuntime: GithubSmartDownloadRuntime(
        environment: _FixedEnvironment(forceDirect: false),
      ),
    );
    addTearDown(client.close);

    expect((await client.get(url)).body, 'asset');
    expect(probes, expectedProbes);
    await expectLater(client.get(url), throwsA(isA<HandshakeException>()));
    expect(probes, expectedProbes);
    expect((await client.get(url)).body, 'asset');
    expect(probes, expectedProbes * 2);
    expect(downloads, 3);
  });

  test(
    'cached mirror TLS failures invalidate and fall back to direct',
    () async {
      final url = Uri.parse(
        'https://raw.githubusercontent.com/owner/repo/main/file.lua',
      );
      var probes = 0;
      var downloads = 0;
      final client = NetworkHttpClient(
        settings: settings,
        inner: MockClient((request) async {
          if (request.url.path.endsWith('/LICENSE')) {
            probes++;
            return request.url.host == 'gh-proxy.com'
                ? http.Response('GNU GENERAL PUBLIC LICENSE', 206)
                : http.Response('Unavailable', 503);
          }
          downloads++;
          if (downloads == 2 && request.url.host == 'gh-proxy.com') {
            throw HandshakeException('cached mirror TLS failure');
          }
          return http.Response(
            request.url.host == 'gh-proxy.com' ? 'mirror' : 'direct',
            200,
          );
        }),
        smartRuntime: GithubSmartDownloadRuntime(
          environment: _FixedEnvironment(forceDirect: false),
        ),
      );
      addTearDown(client.close);

      expect((await client.get(url)).body, 'mirror');
      expect(probes, NetworkPreferences.mirrorHosts.length);
      expect((await client.get(url)).body, 'direct');
      expect(probes, NetworkPreferences.mirrorHosts.length);
      expect((await client.get(url)).body, 'mirror');
      expect(probes, NetworkPreferences.mirrorHosts.length * 2);
      expect(downloads, 4);
    },
  );

  test('smart download cancellation aborts every concurrent probe', () async {
    final abort = Completer<void>();
    final allStarted = Completer<void>();
    final expectedProbes = NetworkPreferences.mirrorHosts.length;
    var requests = 0;
    final client = NetworkHttpClient(
      settings: settings,
      inner: _InspectClient((request) async {
        final requestNumber = ++requests;
        await request.finalize().drain<void>();
        if (requestNumber == expectedProbes) allStarted.complete();
        await (request as http.Abortable).abortTrigger;
        throw http.RequestAbortedException(request.url);
      }),
      smartRuntime: GithubSmartDownloadRuntime(
        environment: _FixedEnvironment(forceDirect: false),
      ),
    );
    addTearDown(client.close);
    final result = client.send(
      http.AbortableRequest(
        'GET',
        Uri.parse('https://raw.githubusercontent.com/owner/repo/main/file.lua'),
        abortTrigger: abort.future,
      ),
    );
    final rejected = expectLater(
      result,
      throwsA(isA<http.RequestAbortedException>()),
    );
    await allStarted.future;
    abort.complete();
    await rejected;
    expect(requests, expectedProbes);
  });

  test(
    'explicit direct skips smart probes and keeps the original URL',
    () async {
      await settings.set('githubMirror', 'direct');
      final seen = <Uri>[];
      final client = NetworkHttpClient(
        settings: settings,
        inner: MockClient((request) async {
          seen.add(request.url);
          return http.Response('asset', 200);
        }),
      );
      addTearDown(client.close);
      final url = Uri.parse(
        'https://github.com/owner/repo/releases/download/v1/asset.zip',
      );
      await client.get(url);
      expect(seen, [url]);
    },
  );

  test(
    'streamed download reuses the best source without probing again',
    () async {
      var probes = 0;
      var downloads = 0;
      final client = NetworkHttpClient(
        settings: settings,
        inner: _InspectClient((request) async {
          await request.finalize().drain<void>();
          if (request.url.path.endsWith('/LICENSE')) {
            probes++;
            return http.StreamedResponse(
              Stream.value(utf8.encode('GNU GENERAL PUBLIC LICENSE')),
              206,
            );
          }
          downloads++;
          return http.StreamedResponse(
            Stream.fromIterable([
              [1, 2],
              [3],
              [4, 5],
            ]),
            200,
          );
        }),
        smartRuntime: GithubSmartDownloadRuntime(
          environment: _FixedEnvironment(forceDirect: false),
        ),
      );
      addTearDown(client.close);
      final manager = DownloadManager(client);
      final url = Uri.parse(
        'https://raw.githubusercontent.com/owner/repo/main/file.lua',
      );
      expect(await manager.bytes(url), [1, 2, 3, 4, 5]);
      expect(probes, NetworkPreferences.mirrorHosts.length);
      expect(downloads, 1);
      expect(await manager.bytes(url), [1, 2, 3, 4, 5]);
      expect(probes, NetworkPreferences.mirrorHosts.length);
      expect(downloads, 2);
    },
  );

  test('Dart proxy modes resolve system manual and direct routes', () async {
    final uri = Uri.parse('https://example.com/file');
    expect(
      DartProxySettings.findProxyFor(
        settings,
        uri,
        systemResolver: (_) => 'PROXY 127.0.0.1:7890',
      ),
      'PROXY 127.0.0.1:7890',
    );

    await DartProxySettings.setManualProxy(settings, '127.0.0.1:7891');
    await DartProxySettings.setMode(settings, DartProxyMode.manual);
    expect(DartProxySettings.manualProxyFor(settings), contains(':7891'));
    expect(
      DartProxySettings.findProxyFor(settings, uri),
      'PROXY 127.0.0.1:7891',
    );

    await DartProxySettings.setMode(settings, DartProxyMode.direct);
    expect(
      DartProxySettings.findProxyFor(
        settings,
        uri,
        systemResolver: (_) => 'PROXY ignored.example:8080',
      ),
      'DIRECT',
    );
  });

  test('manual Dart proxy rejects unsupported or unsafe URLs', () {
    expect(DartProxySettings.normalizeManualProxy('127.0.0.1:7890'), isNotNull);
    expect(
      DartProxySettings.normalizeManualProxy('https://proxy.example:443'),
      'https://proxy.example',
    );
    expect(
      DartProxySettings.normalizeManualProxy('socks5://127.0.0.1:7890'),
      isNull,
    );
    expect(
      DartProxySettings.normalizeManualProxy('http://user:pass@127.0.0.1:7890'),
      isNull,
    );
    expect(
      DartProxySettings.normalizeManualProxy('http://127.0.0.1:7890/path'),
      isNull,
    );
  });

  test(
    'latency tests report HTTP failure and never change selected options',
    () async {
      final preferences = NetworkPreferences(
        settings,
        client: MockClient((request) async {
          return http.Response(
            request.url.host == 'raw.githubusercontent.com'
                ? 'GNU GENERAL PUBLIC LICENSE'
                : 'unavailable',
            request.url.host == 'raw.githubusercontent.com' ? 200 : 503,
          );
        }),
      );
      final results = await preferences.testMirrors();
      expect(results.first.succeeded, isTrue);
      expect(results.skip(1).every((result) => !result.succeeded), isTrue);
      expect(preferences.mirrorHost, NetworkPreferences.smartMirrorId);
      preferences.dispose();
    },
  );
}

class _InspectClient extends http.BaseClient {
  _InspectClient(this.handle);
  final Future<http.StreamedResponse> Function(http.BaseRequest) handle;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      handle(request);
}

class _FixedEnvironment implements GithubDownloadEnvironment {
  _FixedEnvironment({required this.forceDirect});

  final bool forceDirect;
  int checks = 0;

  @override
  Future<bool> shouldForceDirect(
    http.Client client, {
    DartProxyMode proxyMode = DartProxyMode.system,
    Future<void>? cancelled,
  }) async {
    checks++;
    return forceDirect;
  }
}
