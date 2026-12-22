import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:fl_steam_lua/features/cloud/remote/cloud_remote.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

class _PluginRefreshService extends CloudService {
  _PluginRefreshService({
    required super.paths,
    required super.settings,
    required super.configDirectory,
    required super.credentialCodec,
    required super.client,
  }) : super(
         processReader: () async => [],
         capabilityProbe: (_) async => const CloudPluginCapabilities(),
       );

  var refreshCalls = 0;

  @override
  Future<void> refresh({
    int? appId,
    TaskContext? context,
    bool includeRemote = true,
  }) {
    refreshCalls++;
    return super.refresh(
      appId: appId,
      context: context,
      includeRemote: includeRemote,
    );
  }
}

void main() {
  late Directory temp;
  late AppPaths paths;
  late SettingsStore settings;
  late CloudService service;
  final codec = CredentialCodec(
    protect: (bytes) => Uint8List.fromList(bytes.map((b) => b ^ 0x58).toList()),
    unprotect: (bytes) =>
        Uint8List.fromList(bytes.map((b) => b ^ 0x58).toList()),
  );

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('flsteam-cloud-');
    paths = AppPaths(p.join(temp.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    final steam = Directory(p.join(temp.path, 'steam'));
    await steam.create();
    await File(p.join(steam.path, 'steam.exe')).writeAsBytes([77, 90]);
    await settings.set('steamPath', steam.path);
    service = CloudService(
      paths: paths,
      settings: settings,
      configDirectory: p.join(temp.path, 'config'),
      credentialCodec: codec,
      client: MockClient((request) async => http.Response('not found', 404)),
    );
    await service.setSyncPath(p.join(temp.path, 'saves'));
  });

  tearDown(() async {
    service.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });

  Future<File> save(String relative, String body) async {
    final file = File(p.join(service.syncPath, relative));
    await file.parent.create(recursive: true);
    return file.writeAsString(body);
  }

  test(
    'changing save folder copies current saves and retains originals',
    () async {
      final source = await save('123/440/remote/save.dat', 'current progress');
      await Directory(p.join(service.syncPath, '123', '440', 'empty')).create();
      final destination = p.join(temp.path, 'new-saves');
      await service.setSyncPath(destination);
      final resolvedDestination = await Directory(destination)
          .resolveSymbolicLinks();
      expect(p.equals(service.syncPath, resolvedDestination), isTrue);
      expect(await source.readAsString(), 'current progress');
      expect(
        await File(p.join(destination, '123', '440', 'remote', 'save.dat'))
            .readAsString(),
        'current progress',
      );
      expect(
        await Directory(p.join(destination, '123', '440', 'empty')).exists(),
        isTrue,
      );
      expect(service.saves.single.appId, 440);
      final config = jsonDecode(
        await File(p.join(service.configDirectory, 'config.json'))
            .readAsString(),
      ) as Map<String, dynamic>;
      expect(p.equals(config['sync_path'] as String, service.syncPath), isTrue);
    },
  );

  test(
    'changing to a nonempty folder never overwrites or changes config',
    () async {
      final source = await save('123/440/save.dat', 'current progress');
      final originalPath = service.syncPath;
      final existing = File(
        p.join(temp.path, 'new-saves', '123', '440', 'save.dat'),
      );
      await existing.parent.create(recursive: true);
      await existing.writeAsString('destination progress');
      await expectLater(
        service.setSyncPath(p.join(temp.path, 'new-saves')),
        throwsA(isA<FileSystemException>()),
      );
      expect(service.syncPath, originalPath);
      expect(await source.readAsString(), 'current progress');
      expect(await existing.readAsString(), 'destination progress');
      final config = jsonDecode(
        await File(p.join(service.configDirectory, 'config.json'))
            .readAsString(),
      ) as Map<String, dynamic>;
      expect(config['sync_path'], originalPath);
    },
  );

  test(
    'save folders cannot be descendants or ancestors of one another',
    () async {
      await save('123/440/save.dat', 'keep');
      final originalPath = service.syncPath;
      await expectLater(
        service.setSyncPath(p.join(originalPath, 'child')),
        throwsArgumentError,
      );
      await expectLater(service.setSyncPath(temp.path), throwsArgumentError);
      expect(service.syncPath, originalPath);
      expect(await Directory(p.join(originalPath, 'child')).exists(), isFalse);
    },
  );

  test('config failure rolls back an existing empty destination', () async {
    final source = await save('123/440/save.dat', 'keep');
    final originalPath = service.syncPath;
    final destination = Directory(p.join(temp.path, 'new-saves'));
    await destination.create();
    final config = File(p.join(service.configDirectory, 'config.json'));
    await config.delete();
    await Directory(config.path).create();
    await expectLater(
      service.setSyncPath(destination.path),
      throwsA(isA<FileSystemException>()),
    );
    expect(service.syncPath, originalPath);
    expect(await source.readAsString(), 'keep');
    expect(await destination.exists(), isTrue);
    expect(await destination.list().isEmpty, isTrue);
    expect(
      (await temp.list().toList()).where(
        (entry) => p.basename(entry.path).contains('.flsteam-migrate-'),
      ),
      isEmpty,
    );
  });

  test(
    'cancelled save-folder change retains current config and saves',
    () async {
      final source = await save('123/440/save.dat', 'keep');
      final originalPath = service.syncPath;
      final tasks = TaskCenter();
      final destination = p.join(temp.path, 'new-saves');
      final operation = tasks.run('change folder', (context) async {
        tasks.cancel(context.task.id);
        await service.setSyncPath(destination, context: context);
      });
      await expectLater(operation, throwsA(isA<TaskCancelled>()));
      expect(service.syncPath, originalPath);
      expect(await source.readAsString(), 'keep');
      expect(await Directory(destination).exists(), isFalse);
      tasks.dispose();
    },
  );

  test(
    'scans all account directories without merging distinct saves',
    () async {
      await save('123/440/remote/save.dat', 'one');
      await save('456/440/slot.dat', 'two');
      await save('not-account/440/ignored', 'ignore');
      await save('123/not-app/ignored', 'ignore');
      await service.refresh();
      expect(service.saves, hasLength(2));
      expect(service.saves.map((s) => s.accountId).toSet(), {'123', '456'});
      expect(service.saves.every((s) => s.appId == 440 && !s.isRemote), isTrue);
      expect(service.saves.every((s) => !s.detailsLoaded), isTrue);
      for (final save in service.saves) {
        await service.inspectSave(save);
      }
      expect(service.saves.fold<int>(0, (sum, s) => sum + s.size), 6);
      expect(service.status.remoteSyncConfigured, isFalse);
    },
  );

  test('backup delete and restore preserves verified files', () async {
    final file = await save('123/440/remote/save.dat', 'progress');
    await service.refresh();
    final preview = await service.previewDelete(440);
    expect(preview.fileCount, 1);
    final backup = await service.delete(preview);
    expect(await file.exists(), isFalse);
    expect((await service.backups(appId: 440)).single.path, backup.path);
    await service.restore(backup);
    expect(await file.readAsString(), 'progress');
  });

  test('changed delete preview is rejected before deleting sources', () async {
    final file = await save('123/440/slot.dat', 'first');
    final preview = await service.previewDelete(440);
    await file.writeAsString('changed length');
    await expectLater(service.delete(preview), throwsStateError);
    expect(await file.readAsString(), 'changed length');
  });

  test('restore validates all checksums before overwriting', () async {
    final file = await save('123/440/slot.dat', 'first');
    final backup = await service.backup(440);
    await file.writeAsString('current');
    await File(p.join(backup.path, '0', 'slot.dat')).writeAsString('corrupted');
    await expectLater(service.restore(backup), throwsFormatException);
    expect(await file.readAsString(), 'current');
  });

  test('restore keeps previous content as a managed snapshot', () async {
    final file = await save('123/440/slot.dat', 'first');
    final backup = await service.backup(440);
    await file.writeAsString('current');
    await service.restore(backup);
    final previous = (await service.backups(appId: 440))
        .where((v) => v.reason == 'beforeRestore')
        .single;
    expect(
      await File(p.join(previous.path, '0', 'slot.dat')).readAsString(),
      'current',
    );
    expect(await file.readAsString(), 'first');
  });

  test('cancelled operation leaves source files intact', () async {
    final file = await save('123/440/slot.dat', 'keep');
    final tasks = TaskCenter();
    final future = tasks.run('backup', (context) async {
      tasks.cancel(context.task.id);
      await service.backup(440, context: context);
    });
    await expectLater(future, throwsA(isA<TaskCancelled>()));
    expect(await file.readAsString(), 'keep');
    expect(tasks.tasks.single.status, TaskStatus.cancelled);
  });

  test(
    'credentials use encrypted native-file schema and preserve config keys',
    () async {
      final config = File(p.join(service.configDirectory, 'config.json'));
      final value =
          jsonDecode(await config.readAsString()) as Map<String, dynamic>;
      value['other_native_key'] = 42;
      await config.writeAsString(jsonEncode(value));
      // Saving credentials does not depend on the remote connection.
      await service.configureProvider('s3', {
        'endpoint': 'https://s3.example.test',
        'bucket': 'saves',
        'region': 'test-1',
        'access_key_id': 'user',
        'secret_access_key': 'secret',
      });
      await expectLater(
        service.refresh(),
        throwsA(isA<RemoteStoreException>()),
      );
      final raw = await File(service.credentials.path('s3')).readAsBytes();
      expect(utf8.decode(raw, allowMalformed: true), isNot(contains('secret')));
      expect(
        (await service.providerConfiguration('s3'))!['secret_access_key'],
        'secret',
      );
      final current =
          jsonDecode(await config.readAsString()) as Map<String, dynamic>;
      expect(current['other_native_key'], 42);
      expect(current['token_paths']['s3'], service.credentials.path('s3'));
      (current['token_paths'] as Map<String, dynamic>)['s3'] =
          r'Z:\missing-user\s3_credentials.json';
      await config.writeAsString(jsonEncode(current));
      await service.loadProfiles();
      expect(
        (await service.storageValues('current'))['secret_access_key'],
        'secret',
      );
    },
  );

  test('enable validates DLL checksum and preserves unrelated TOML', () async {
    await settings.set('cloudPluginRepository', cloudPluginUpstreamRepository);
    final bytes = [77, 90, 1, 2, 3];
    final client = MockClient((request) async {
      if (request.url.host == 'api.github.com') {
        return http.Response(
          jsonEncode({
            'tag_name': 'v2.0.0',
            'assets': [
              {
                'name': 'cloud_redirect.dll',
                'browser_download_url': 'https://github.com/huanyuejue/CloudRedirect/releases/download/v2.0.0/cloud_redirect.dll',
              },
              {
                'name': 'cloud_redirect.dll.sha256',
                'browser_download_url': 'https://github.com/huanyuejue/CloudRedirect/releases/download/v2.0.0/cloud_redirect.dll.sha256',
              },
            ],
          }),
          200,
        );
      }
      return request.url.path.endsWith('.sha256')
          ? http.Response('${sha256.convert(bytes)} cloud_redirect.dll', 200)
          : http.Response.bytes(bytes, 200);
    });
    final other = CloudService(
      paths: paths,
      settings: settings,
      client: client,
      configDirectory: service.configDirectory,
      credentialCodec: codec,
    );
    final toml = File(p.join(settings.steamPath, 'opensteamtool.toml'));
    await toml.writeAsString(
      '# keep\n[manifest]\nfailover = true\n[cloud]\n# keep cloud\nenabled = false\n[other]\nvalue = 7\n',
    );
    await other.installPlugin();
    await other.enableRedirect();
    final result = await toml.readAsString();
    expect(result, contains('# keep cloud'));
    expect(result, contains('[other]\nvalue = 7'));
    expect(result, contains('enabled = true'));
    expect(
      await File(p.join(settings.steamPath, 'cloud_redirect.dll'))
          .readAsBytes(),
      bytes,
    );
    expect(other.status.enabled, isTrue);
    final installed = await other.inspectPlugin();
    expect(installed.installed, isTrue);
    expect(installed.enabled, isTrue);
    expect(installed.size, bytes.length);
    expect(installed.managedVersion, 'v2.0.0');
    await other.disableRedirect();
    expect(other.status.enabled, isFalse);
    await other.removePlugin();
    final removed = await other.inspectPlugin();
    expect(removed.installed, isFalse);
    expect(removed.enabled, isFalse);
    other.dispose();
  });

  test('dedicated kernel root owns the CloudRedirect plugin', () async {
    final dedicated = Directory(p.join(temp.path, 'profile', 'FlSteamLua'));
    await File(p.join(dedicated.path, 'opensteamtool.toml'))
        .create(recursive: true);
    await File(p.join(dedicated.path, 'opensteamtool.toml')).writeAsString(
      '[cloud]\nenabled = true\nlibrary = "cloud_redirect.dll"\n',
    );
    await File(p.join(dedicated.path, 'OpenSteamTool.dll'))
        .writeAsString('kernel');
    await File(p.join(dedicated.path, 'cloud_redirect.dll'))
        .writeAsString('plugin');
    final dedicatedService = CloudService(
      paths: paths,
      settings: settings,
      configDirectory: p.join(temp.path, 'dedicated-config'),
      credentialCodec: codec,
      kernelRoot: () => dedicated.path,
      processReader: () async => const [],
      client: MockClient((_) async => http.Response('not found', 404)),
    );
    try {
      final plugin = await dedicatedService.inspectPlugin();
      expect(plugin.installed, isTrue);
      expect(plugin.enabled, isTrue);
      expect(plugin.path, p.join(dedicated.path, 'cloud_redirect.dll'));
      await dedicatedService.refresh(includeRemote: false);
      expect(dedicatedService.status.coreReady, isTrue);
    } finally {
      dedicatedService.dispose();
    }
  });

  test(
    'core readiness accepts backup-only entries and rejects conflicts',
    () async {
      final steam = settings.steamPath;
      await File(p.join(steam, 'OpenSteamTool.dll')).writeAsString('kernel');
      await File(p.join(steam, 'xinput1_4.dll')).writeAsString('backup');
      await service.refresh(includeRemote: false);
      expect(service.status.coreReady, isTrue);

      await File(p.join(steam, 'dwmapi.dll')).writeAsString('dwmapi');
      await File(p.join(steam, 'version.dll')).writeAsString('version');
      await service.refresh(includeRemote: false);
      expect(service.status.coreReady, isFalse);

      await File(p.join(steam, 'version.dll')).delete();
      await service.refresh(includeRemote: false);
      expect(service.status.coreReady, isTrue);
    },
  );

  test(
    'removing an externally deleted plugin refreshes its saved status once',
    () async {
      final plugin = File(p.join(settings.steamPath, 'cloud_redirect.dll'));
      await plugin.writeAsBytes([77, 90, 1, 2]);
      final other = _PluginRefreshService(
        paths: paths,
        settings: settings,
        configDirectory: service.configDirectory,
        credentialCodec: codec,
        client: MockClient((_) async => http.Response('not found', 404)),
      );
      try {
        await other.refresh(includeRemote: false);
        expect(other.status.pluginInstalled, isTrue);
        await plugin.delete();
        other.refreshCalls = 0;

        await other.removePlugin();

        expect(other.refreshCalls, 1);
        expect(other.status.pluginInstalled, isFalse);
        expect(other.status.enabled, isFalse);
        expect(await plugin.exists(), isFalse);
      } finally {
        await other.shutdown();
        other.dispose();
      }
    },
  );

  test('bad DLL checksum does not deploy files or enable kernel', () async {
    await settings.set('cloudPluginRepository', cloudPluginUpstreamRepository);
    final other = CloudService(
      paths: paths,
      settings: settings,
      client: MockClient((request) async {
        if (request.url.host == 'api.github.com') {
          return http.Response(
            jsonEncode({
              'tag_name': 'v2.0.0',
              'assets': [
                {
                  'name': 'cloud_redirect.dll',
                  'browser_download_url': 'https://github.com/huanyuejue/CloudRedirect/releases/download/v2.0.0/cloud_redirect.dll',
                },
                {
                  'name': 'cloud_redirect.dll.sha256',
                  'browser_download_url': 'https://github.com/huanyuejue/CloudRedirect/releases/download/v2.0.0/cloud_redirect.dll.sha256',
                },
              ],
            }),
            200,
          );
        }
        return request.url.path.endsWith('.sha256')
            ? http.Response('0' * 64, 200)
            : http.Response.bytes([77, 90], 200);
      }),
      configDirectory: service.configDirectory,
      credentialCodec: codec,
    );
    await expectLater(other.installPlugin(), throwsFormatException);
    expect(
      await File(p.join(settings.steamPath, 'cloud_redirect.dll')).exists(),
      isFalse,
    );
    expect(
      await File(p.join(settings.steamPath, 'opensteamtool.toml')).exists(),
      isFalse,
    );
    other.dispose();
  });

  test('remote save backup deletion restore and download use the same logical root', () async {
    final remote = _MemoryRemoteStore({
      '123/440/remote/progress.sav': utf8.encode('remote progress'),
    });
    final other = CloudService(
      paths: paths,
      settings: settings,
      configDirectory: p.join(temp.path, 'remote-config'),
      credentialCodec: codec,
      remoteStore: remote,
    );
    await other.configureProvider('s3', {
      'endpoint': 'https://example.test',
      'bucket': 'saves',
      'region': 'test-1',
      'access_key_id': 'test',
      'secret_access_key': 'secret',
    });
    await other.refresh();
    expect(other.saves.single.isRemote, isTrue);
    await other.inspectSave(other.saves.single);
    expect(other.saves.single.fileCount, 1);
    final destination = p.join(temp.path, 'download');
    await other.download(other.saves.single, destination);
    expect(
      await File(p.join(destination, 'remote', 'progress.sav')).readAsString(),
      'remote progress',
    );
    final backup = await other.delete(await other.previewDelete(440));
    expect(remote.files, isEmpty);
    await other.restore(backup);
    expect(
      utf8.decode(remote.files['123/440/remote/progress.sav']!),
      'remote progress',
    );
    other.dispose();
  });
  test('cloud browsing excludes folder saves and keeps caches with the active target', () async {
    await save('123/999/old-folder.sav', 'old folder storage');
    final cached = File(
      p.join(
        settings.steamPath,
        'cloud_redirect',
        'storage',
        '123',
        '440',
        'cache',
      ),
    );
    await cached.parent.create(recursive: true);
    await cached.writeAsString('active cache');
    final other = CloudService(
      paths: paths,
      settings: settings,
      configDirectory: service.configDirectory,
      credentialCodec: codec,
      processReader: () async => [],
      remoteStore: _MemoryRemoteStore({
        '123/440/slot': [1],
      }),
    );
    try {
      await other.configureProvider('webdav', {
        'url': 'https://fixture.test',
        'auth': 'none',
      });
      await other.refresh();
      expect(
        other.saves.where((v) => v.location == CloudSaveLocation.folder),
        isEmpty,
      );
      expect(other.saves.map((v) => v.appId).toSet(), {440});
      final inactive = await other.saveStorage(
        name: 'Other cloud',
        kind: 'webdav',
        values: {'url': 'https://other.test', 'auth': 'none'},
      );
      await other.browseStorage(inactive.id);
      expect(other.activeStorageId, 'current');
      expect(other.browsingStorageId, inactive.id);
      expect(other.saves.singleWhere((v) => v.isRemote).storageId, inactive.id);
      final cache = other.saves.singleWhere(
        (v) => v.location == CloudSaveLocation.cache,
      );
      expect(cache.storageId, other.activeStorageId);
      expect(cache.path, cached.parent.path);
      expect(
        other.saves
            .where((v) => v.storageId == inactive.id)
            .every((v) => v.isRemote),
        isTrue,
      );
      expect(await cached.readAsString(), 'active cache');
    } finally {
      other.dispose();
    }
  });

  test('inactive folder details do not inherit the active cache', () async {
    final cached = File(
      p.join(
        settings.steamPath,
        'cloud_redirect',
        'storage',
        '123',
        '440',
        'cache',
      ),
    );
    await cached.parent.create(recursive: true);
    await cached.writeAsString('active cache');
    final inactive = await service.saveStorage(
      name: 'Other folder',
      kind: 'folder',
      values: {'folder': p.join(temp.path, 'other saves')},
    );
    final stored = File(p.join(inactive.folder, '123', '440', 'slot'));
    await stored.parent.create(recursive: true);
    await stored.writeAsString('other storage');
    await service.browseStorage(inactive.id);
    final selected = service.saves
        .where((v) => v.storageId == inactive.id)
        .toList();
    expect(selected, hasLength(1));
    expect(selected.single.location, CloudSaveLocation.folder);
    expect(selected.single.path, stored.parent.path);
    expect(
      service.saves
          .singleWhere((v) => v.location == CloudSaveLocation.cache)
          .storageId,
      'current',
    );
  });

  test(
    'remote mode scans native cache and preserves independent sync flags',
    () async {
      final config = File(p.join(service.configDirectory, 'config.json'));
      await config.writeAsString(
        jsonEncode({
          'provider': 'folder',
          'sync_path': service.syncPath,
          'sync_achievements': false,
          'sync_playtime': true,
        }),
      );
      final cached = File(
        p.join(
          settings.steamPath,
          'cloud_redirect',
          'storage',
          '123',
          '440',
          'slot.sav',
        ),
      );
      await cached.parent.create(recursive: true);
      await cached.writeAsString('cache');
      final other = CloudService(
        paths: paths,
        settings: settings,
        configDirectory: service.configDirectory,
        credentialCodec: codec,
        remoteStore: _MemoryRemoteStore({}),
      );
      await other.configureProvider('webdav', {
        'url': 'https://fixture.test',
        'auth': 'none',
      });
      await other.refresh();
      final local = other.saves.single;
      expect(local.location, CloudSaveLocation.cache);
      expect(local.path, cached.parent.path);
      expect(other.status.syncAchievements, isFalse);
      expect(other.status.syncPlaytime, isTrue);
      await expectLater(other.upload(local), throwsArgumentError);
      other.dispose();
    },
  );

  test('existing plugin enables offline in real TOML without altering example or metadata gates', () async {
    final example = File(
      p.join(settings.steamPath, 'opensteamtool.example.toml'),
    );
    await example.writeAsString('[cloud]\nenabled = false\n');
    await File(p.join(settings.steamPath, 'cloud_redirect.dll'))
        .writeAsBytes([77, 90]);
    final other = CloudService(
      paths: paths,
      settings: settings,
      configDirectory: service.configDirectory,
      credentialCodec: codec,
      client: MockClient(
        (_) async => throw StateError('no network for enable'),
      ),
    );
    await other.enableRedirect();
    expect(other.status.enabled, isTrue);
    expect(other.status.pluginInstalled, isTrue);
    expect(
      await File(p.join(settings.steamPath, 'opensteamtool.toml'))
          .readAsString(),
      contains('enabled = true'),
    );
    expect(await example.readAsString(), '[cloud]\nenabled = false\n');
    final saved = jsonDecode(
      await File(p.join(service.configDirectory, 'config.json')).readAsString(),
    ) as Map;
    expect(saved.containsKey('sync_achievements'), isFalse);
    expect(saved.containsKey('sync_playtime'), isFalse);
    other.dispose();
  });

  test(
    'row deletion affects only its account and location and can restore it',
    () async {
      final selected = await save('123/440/slot.sav', 'selected');
      final otherAccount = await save('456/440/slot.sav', 'retain');
      final cached = File(
        p.join(
          settings.steamPath,
          'cloud_redirect',
          'storage',
          '123',
          '440',
          'slot.sav',
        ),
      );
      await cached.parent.create(recursive: true);
      await cached.writeAsString('retain cache');
      await service.refresh();
      final row = service.saves.firstWhere(
        (s) => s.accountId == '123' && s.location == CloudSaveLocation.folder,
      );
      final preview = await service.previewDelete(440, selection: row);
      expect(
        p.normalize(preview.targets.single.path),
        p.normalize(selected.parent.path),
      );
      final backup = await service.delete(preview);
      expect(await selected.exists(), isFalse);
      expect(await otherAccount.readAsString(), 'retain');
      expect(await cached.readAsString(), 'retain cache');
      await service.restore(backup);
      expect(await selected.readAsString(), 'selected');
    },
  );
}

class _MemoryRemoteStore implements RemoteStore {
  _MemoryRemoteStore(this.files);
  final Map<String, List<int>> files;

  @override
  Future<List<RemoteEntry>> list(String path) async {
    final prefix = path.isEmpty ? '' : '$path/';
    final values = <String, RemoteEntry>{};
    for (final file in files.entries.where(
      (entry) => entry.key.startsWith(prefix),
    )) {
      final suffix = file.key.substring(prefix.length);
      final slash = suffix.indexOf('/');
      final child = slash < 0
          ? file.key
          : '$prefix${suffix.substring(0, slash)}';
      values[child] = RemoteEntry(
        path: child,
        isDirectory: slash >= 0,
        size: slash < 0 ? file.value.length : 0,
      );
    }
    return values.values.toList();
  }

  @override
  Future<Uint8List> read(String path) async => Uint8List.fromList(files[path]!);
  @override
  Future<void> write(String path, List<int> bytes) async {
    files[path] = List.of(bytes);
  }

  @override
  Future<void> delete(String path) async {
    files.removeWhere((key, _) => key == path || key.startsWith('$path/'));
  }

  @override
  Future<void> testConnection() async {}
}
