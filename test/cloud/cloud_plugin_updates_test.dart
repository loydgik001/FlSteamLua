import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/release_repository_client.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:fl_steam_lua/features/kernel/kernel_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late AppPaths paths;
  late SettingsStore settings;
  late CloudService service;
  late List<Uri> requests;
  const githubBytes = [77, 90, 1, 2, 3];
  const giteeBytes = [77, 90, 9, 8, 7];
  const tag = 'v2.6.10';

  http.Response releaseResponse(Uri uri) {
    if (uri.host == 'api.github.com') {
      final repository = uri.pathSegments.skip(1).take(2).join('/');
      final base = 'https://github.com/$repository/releases/download/$tag';
      return http.Response(
        jsonEncode({
          'tag_name': tag,
          'assets': [
            {
              'name': 'cloud_redirect.dll',
              'browser_download_url': '$base/cloud_redirect.dll',
            },
            {
              'name': 'cloud_redirect.dll.sha256',
              'browser_download_url': '$base/cloud_redirect.dll.sha256',
            },
          ],
        }),
        200,
      );
    }
    if (uri.host == 'gitee.com' && uri.path.startsWith('/api/v5/')) {
      final repository = uri.pathSegments.skip(3).take(2).join('/');
      final base = 'https://gitee.com/$repository/releases/download/$tag';
      return http.Response(
        jsonEncode([
          {
            'tag_name': tag,
            'body': 'Core DLL release',
            'assets': [
              {
                'name': 'cloud_redirect.dll',
                'browser_download_url': '$base/cloud_redirect.dll',
              },
              {
                'name': 'cloud_redirect.dll.sha256',
                'browser_download_url': '$base/cloud_redirect.dll.sha256',
              },
            ],
          },
        ]),
        200,
      );
    }
    if (uri.path.endsWith('/releases')) {
      return http.Response('''
<div class="releases-layout">
  <div class="release-tag-item" data-tag="$tag">
    <textarea>Core DLL release</textarea>
    <div class="releases-download-list">
      <div class="item"><a href="/LoyDgIk/CloudRedirect/releases/download/$tag/cloud_redirect.dll">cloud_redirect.dll</a></div>
      <div class="item"><a href="/LoyDgIk/CloudRedirect/releases/download/$tag/cloud_redirect.dll.sha256">cloud_redirect.dll.sha256</a></div>
    </div>
  </div>
</div>''', 200);
    }
    final bytes = uri.host == 'gitee.com' ? giteeBytes : githubBytes;
    if (uri.path.endsWith('.sha256')) {
      return http.Response(
        '${sha256.convert(bytes)}  cloud_redirect.dll\n',
        200,
      );
    }
    return http.Response.bytes(bytes, 200);
  }

  CloudService createService({
    Future<http.Response> Function(http.Request)? handler,
    CloudCapabilityProbe? probe,
  }) => CloudService(
    paths: paths,
    settings: settings,
    configDirectory: p.join(temp.path, 'config'),
    credentialCodec: CredentialCodec(
      protect: (value) => Uint8List.fromList(value),
      unprotect: (value) => Uint8List.fromList(value),
    ),
    processReader: () async => const [],
    capabilityProbe: probe,
    client: MockClient((request) async {
      requests.add(request.url);
      return handler == null ? releaseResponse(request.url) : handler(request);
    }),
  );

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('flsteam-cloud-updates-');
    paths = AppPaths(p.join(temp.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    final steam = Directory(p.join(temp.path, 'Steam 中文 path'));
    await steam.create();
    await File(p.join(steam.path, 'steam.exe')).writeAsBytes([77, 90]);
    await settings.set('steamPath', steam.path);
    await settings.set('cloudPluginRepository', cloudPluginUpstreamRepository);
    requests = [];
    service = createService();
    await service.setSyncPath(p.join(temp.path, 'saves'));
  });

  tearDown(() async {
    await service.shutdown();
    service.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });

  File getDll() => File(p.join(settings.steamPath, 'cloud_redirect.dll'));
  File getMetadata() => File(paths.file('data/cloud-redirect-plugin.json'));
  File getConfig() => File(p.join(service.configDirectory, 'config.json'));

  test('unconfigured plugin repository defaults to Gitee', () async {
    await settings.set('cloudPluginRepository', null);
    expect(service.pluginRepository, cloudPluginCommunityRepository);
    final release = await service.cachedPluginRelease();
    expect(release.repository.value, cloudPluginCommunityRepository);
    expect(requests.single.host, 'gitee.com');
    expect(requests.single.path, startsWith('/api/v5/repos/'));
  });

  test(
    'reinstalling identical plugin bytes does not create redundant history',
    () async {
      await service.installPlugin();
      await service.installPlugin();
      expect(
        await Directory(paths.file('backups/cloud-dll')).exists(),
        isFalse,
      );
      expect((await service.installedPluginMetadata())!.tag, tag);
    },
  );

  test('automatic release checks reuse the session result and manual checks refresh', () async {
    final first = await service.cachedPluginRelease();
    expect(await service.cachedPluginRelease(), same(first));
    expect(requests, hasLength(1));
    await service.refreshPluginRelease();
    expect(requests, hasLength(2));
    await service.cachedPluginRelease();
    expect(requests, hasLength(2));
    await service.setPluginRepository(cloudPluginCommunityRepository);
    await service.cachedPluginRelease();
    expect(requests, hasLength(3));
    expect(requests.last.host, 'gitee.com');
  });

  test('failed automatic release checks wait for an explicit retry', () async {
    service.dispose();
    service = createService(
      handler: (_) async => http.Response('offline', 503),
    );
    await expectLater(
      service.cachedPluginRelease(),
      throwsA(isA<RepositoryAccessException>()),
    );
    await expectLater(
      service.cachedPluginRelease(),
      throwsA(isA<RepositoryAccessException>()),
    );
    expect(requests, hasLength(1));
    await expectLater(
      service.refreshPluginRelease(),
      throwsA(isA<RepositoryAccessException>()),
    );
    expect(requests, hasLength(2));
  });

  test('concurrent release checks share one network request', () async {
    service.dispose();
    final gate = Completer<void>();
    final entered = Completer<void>();
    service = createService(
      handler: (request) async {
        entered.complete();
        await gate.future;
        return releaseResponse(request.url);
      },
    );
    var checkedNotifications = 0;
    service.pluginReleaseChecked.addListener(() => checkedNotifications++);
    final first = service.cachedPluginRelease();
    await entered.future;
    final second = service.refreshPluginRelease();
    final third = service.cachedPluginRelease();
    gate.complete();
    final results = await Future.wait([first, second, third]);
    expect(requests, hasLength(1));
    expect(results.map((release) => release.tag), everyElement(tag));
    expect(checkedNotifications, 1);
    expect(service.pluginReleaseChecked.value, same(results[1]));
  });

  test('Gitee default and custom GitHub repository are normalized', () async {
    await settings.set('cloudPluginRepository', null);
    expect(service.pluginRepository, cloudPluginDefaultRepository);
    final release = await service.setPluginRepository(
      'https://github.com/Example/CloudFork.git/',
    );
    expect(service.pluginRepository, 'Example/CloudFork');
    expect(release.repository.value, 'Example/CloudFork');
    expect(requests.single.path, '/repos/Example/CloudFork/releases/latest');
    expect(await getDll().exists(), isFalse);
    final reloaded = SettingsStore(paths);
    await reloaded.load();
    expect(reloaded.get('cloudPluginRepository', ''), 'Example/CloudFork');
    reloaded.dispose();
  });

  test(
    'GitHub and Gitee same tag retain separate bytes and provenance',
    () async {
      await service.installPlugin();
      final original = await service.installedPluginMetadata();
      expect(original?.repository, cloudPluginUpstreamRepository);
      expect(original?.tag, tag);
      expect(original?.sha256Digest, sha256.convert(githubBytes).toString());
      final release = await service.setPluginRepository(
        cloudPluginCommunityRepository,
      );
      expect(release.tag, tag);
      expect(release.notes, 'Core DLL release');
      expect(await getDll().readAsBytes(), githubBytes);
      final old = (await service.inspectPlugin()).managedVersion;
      expect(old, tag);
      String? candidatePath;
      await service.installPlugin(
        release: release,
        validateCandidate: (value) async {
          candidatePath = value;
          expect(await File(value).readAsBytes(), giteeBytes);
          expect(await getDll().readAsBytes(), githubBytes);
        },
      );
      expect(candidatePath, isNotNull);
      expect(await getDll().readAsBytes(), giteeBytes);
      final installed = await service.installedPluginMetadata();
      expect(installed?.repository, cloudPluginCommunityRepository);
      expect(installed?.sha256Digest, sha256.convert(giteeBytes).toString());
      final cachedDlls = await Directory(paths.file('cache/cloud-plugin'))
          .list(recursive: true)
          .where(
            (file) =>
                file is File && p.basename(file.path) == 'cloud_redirect.dll',
          )
          .toList();
      expect(cachedDlls, hasLength(2));
      final config = jsonDecode(await getConfig().readAsString()) as Map;
      expect(config['auto_update_dll'], isFalse);
    },
  );

  test(
    'release from previous repository cannot be deployed after switching',
    () async {
      final old = await service.refreshPluginRelease();
      await service.setPluginRepository(cloudPluginCommunityRepository);
      requests.clear();
      await expectLater(
        service.installPlugin(release: old),
        throwsFormatException,
      );
      expect(requests, isEmpty);
      expect(await getDll().exists(), isFalse);
    },
  );

  test('checksum mismatch keeps installed DLL config and provenance', () async {
    await service.installPlugin();
    final previousMetadata = await getMetadata().readAsBytes();
    final previousConfig = await getConfig().readAsBytes();
    service.dispose();
    service = createService(
      handler: (request) async {
        if (request.url.path.endsWith('.sha256')) {
          return http.Response('0' * 64, 200);
        }
        return releaseResponse(request.url);
      },
    );
    await expectLater(service.installPlugin(), throwsFormatException);
    expect(await getDll().readAsBytes(), githubBytes);
    expect(await getMetadata().readAsBytes(), previousMetadata);
    expect(await getConfig().readAsBytes(), previousConfig);
  });

  test('failed download keeps installed DLL and provenance', () async {
    await service.installPlugin();
    final previousMetadata = await getMetadata().readAsBytes();
    service.dispose();
    service = createService(
      handler: (request) async {
        if (request.url.path.endsWith('/cloud_redirect.dll')) {
          return http.Response('download unavailable', 503);
        }
        return releaseResponse(request.url);
      },
    );
    await expectLater(service.installPlugin(), throwsA(isA<HttpException>()));
    expect(await getDll().readAsBytes(), githubBytes);
    expect(await getMetadata().readAsBytes(), previousMetadata);
  });

  test('replacing a 760 plugin with an unsupported DLL disables redirect and retains storage', () async {
    await service.shutdown();
    service.dispose();
    service = createService(
      probe: (path) async => CloudPluginCapabilities(
        steam760: (await File(path).readAsBytes()).last == githubBytes.last,
      ),
    );
    await service.installPlugin();
    final storage = await service.saveStorage(
      name: 'Selected 760 storage',
      kind: 'steam760',
      values: {},
    );
    await service.activateStorage(storage.id);
    await service.enableRedirect();
    expect(service.status.enabled, isTrue);
    final profiles = service.savedStorageProfiles
        .map((profile) => profile.toJson())
        .toList();

    final replacement = await service.setPluginRepository(
      cloudPluginCommunityRepository,
    );
    await service.installPlugin(release: replacement);

    expect(await getDll().readAsBytes(), giteeBytes);
    expect(service.status.enabled, isFalse);
    expect(service.supportsSteam760, isFalse);
    expect(service.provider, 'steam760');
    expect(service.activeStorageId, storage.id);
    expect(
      service.savedStorageProfiles.map((profile) => profile.toJson()),
      profiles,
    );
    final config = jsonDecode(await getConfig().readAsString()) as Map;
    expect(config['provider'], 'steam760');
    expect(config['flsteamlua_storage_id'], storage.id);
    final toml = KernelConfig.decode(
      await KernelConfig(settings.steamPath).file.readAsString(),
    );
    expect((toml['cloud'] as Map)['enabled'], isFalse);
  });

  test(
    'candidate rejection occurs before any installed file changes',
    () async {
      await service.installPlugin();
      final previousMetadata = await getMetadata().readAsBytes();
      await service.setPluginRepository(cloudPluginCommunityRepository);
      await expectLater(
        service.installPlugin(
          validateCandidate: (_) async {
            throw StateError('Active storage requires the Steam760 interface');
          },
        ),
        throwsStateError,
      );
      expect(await getDll().readAsBytes(), githubBytes);
      expect(await getMetadata().readAsBytes(), previousMetadata);
    },
  );

  test('metadata write failure rolls DLL and config back', () async {
    await service.installPlugin();
    await service.setPluginRepository(cloudPluginCommunityRepository);
    final previousConfig = await getConfig().readAsBytes();
    await getMetadata().delete();
    final obstructed = Directory(getMetadata().path);
    await obstructed.create();
    final marker = File(p.join(obstructed.path, 'preserve'));
    await marker.writeAsString('existing user file');
    await expectLater(
      service.installPlugin(),
      throwsA(isA<FileSystemException>()),
    );
    expect(await getDll().readAsBytes(), githubBytes);
    expect(await getConfig().readAsBytes(), previousConfig);
    expect(await marker.readAsString(), 'existing user file');
  });

  test('external DLL replacement invalidates managed provenance', () async {
    await service.installPlugin();
    await getDll().writeAsBytes(giteeBytes);
    expect(await service.installedPluginMetadata(), isNull);
    expect((await service.inspectPlugin()).managedVersion, isNull);
  });

  test('release assets remain restricted to the selected repository', () async {
    service.dispose();
    service = createService(
      handler: (request) async {
        if (request.url.path.startsWith('/api/v5/')) {
          return http.Response(
            jsonEncode([
              {
                'tag_name': tag,
                'assets': [
                  {
                    'name': 'cloud_redirect.dll',
                    'browser_download_url':
                        'https://gitee.com/Other/CloudRedirect/releases/download/$tag/cloud_redirect.dll',
                  },
                  {
                    'name': 'cloud_redirect.dll.sha256',
                    'browser_download_url':
                        'https://gitee.com/LoyDgIk/CloudRedirect/releases/download/$tag/cloud_redirect.dll.sha256',
                  },
                ],
              },
            ]),
            200,
          );
        }
        return releaseResponse(request.url);
      },
    );
    await expectLater(
      service.setPluginRepository(cloudPluginCommunityRepository),
      throwsA(isA<RepositoryAccessException>()),
    );
    expect(service.latestPluginRelease, isNull);
    expect(await getDll().exists(), isFalse);
  });

  test(
    'rate-limited API falls back to the configured GitHub release pages',
    () async {
      service.dispose();
      service = createService(
        handler: (request) async {
          if (request.url.host == 'api.github.com') {
            return http.Response(
              '{"message":"API rate limit exceeded"}',
              403,
              headers: {'x-ratelimit-remaining': '0'},
            );
          }
          if (request.url.path == '/huanyuejue/CloudRedirect/releases/latest') {
            return http.Response(
              '',
              302,
              headers: {
                'location': '/huanyuejue/CloudRedirect/releases/tag/$tag',
              },
            );
          }
          if (request.url.path ==
              '/huanyuejue/CloudRedirect/releases/expanded_assets/$tag') {
            return http.Response('''
<a href="/huanyuejue/CloudRedirect/releases/download/$tag/cloud_redirect.dll">dll</a>
<a href="/huanyuejue/CloudRedirect/releases/download/$tag/cloud_redirect.dll.sha256">sha</a>
''', 200);
          }
          throw StateError('Unexpected request: ${request.url}');
        },
      );

      final release = await service.refreshPluginRelease();

      expect(release.tag, tag);
      expect(release.repository.value, cloudPluginUpstreamRepository);
      expect(requests.map((uri) => uri.host), [
        'api.github.com',
        'github.com',
        'github.com',
      ]);
    },
  );

  test('both rate-limited endpoints surface a rate-limit error', () async {
    service.dispose();
    service = createService(
      handler: (request) async {
        if (request.url.host == 'api.github.com') {
          return http.Response(
            '{"message":"API rate limit exceeded"}',
            403,
            headers: {'x-ratelimit-remaining': '0'},
          );
        }
        return http.Response('Too many requests', 429);
      },
    );

    await expectLater(
      service.refreshPluginRelease(),
      throwsA(isA<RepositoryRateLimitedException>()),
    );
  });
}
