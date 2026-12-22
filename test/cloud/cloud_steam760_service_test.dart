import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:fl_steam_lua/features/cloud/remote/native_provider_store.dart';
import 'package:fl_steam_lua/features/cloud/remote/remote_store.dart';
import 'package:fl_steam_lua/features/kernel/kernel_config.dart';
import 'package:fl_steam_lua/features/library/process_observer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _ObservedWorker extends CloudWorker {
  _ObservedWorker(this.account);
  final String Function() account;
  var cancelled760 = 0;
  var providerQuotaCalls = 0;
  Object? providerQuotaError;
  Map<String, dynamic> providerQuotaResponse = {
    'success': true,
    'provider': 'steam760',
    'layout': 'files',
    'requires_steam_session': true,
    'identity': '123',
    'used_bytes': 2500000000,
    'used_files': 2,
    'max_bytes': 20000000000,
    'max_files': 10000,
  };
  final requests = <Map<String, dynamic>>[];
  final _files = <String, Map<String, List<int>>>{};

  Map<String, List<int>> get files => _files.putIfAbsent(
    account(),
    () => {
      '${account()}/12/存档 1.sav': List<int>.filled(20, 7),
      '${account()}/123/another.sav': List<int>.filled(30, 8),
    },
  );

  @override
  void cancelPluginSession() => cancelled760++;

  @override
  Future<CloudProviderCapabilities> providerInfo(
    String library,
    String provider,
  ) async => CloudProviderCapabilities(
    provider: provider,
    layout: 'files',
    requiresSteamSession: true,
  );

  // This fixture represents the native provider's logical output. The host
  // receives account/app/file paths and never constructs physical Steam names.
  @override
  Future<Map<String, dynamic>> providerFiles({
    required String library,
    required String provider,
    required String initPath,
    required Map<String, dynamic> request,
    required bool requiresSteamSession,
    TaskContext? context,
  }) async {
    requests.add({...request});
    expect(requiresSteamSession, isTrue);
    final configuration =
        jsonDecode(await File(initPath).readAsString()) as Map;
    expect(configuration['steam_path'], isA<String>());
    expect(configuration.containsKey('steam760_helper_path'), isFalse);
    final result = <String, dynamic>{
      'success': true,
      'provider': provider,
      'layout': 'files',
      'requires_steam_session': true,
    };
    final path = request['path'] as String;
    if (path.isNotEmpty && path.split('/').first != account()) {
      return {...result, 'success': false, 'error': 'account_changed'};
    }
    switch (request['operation']) {
      case 'list':
        return {
          ...result,
          'identity': account(),
          'complete': true,
          'entries': [
            for (final file in files.entries)
              if (path.isEmpty || file.key.startsWith('$path/'))
                {
                  'path': file.key,
                  'size': file.value.length,
                  'modified_time': file.key.contains('/12/') ? 1234 : 1235,
                },
          ],
        };
      case 'read':
        final bytes = files[path];
        if (bytes == null) {
          return {...result, 'success': false, 'error': 'missing'};
        }
        await File(request['payload_path'] as String).writeAsBytes(bytes);
        return {...result, 'size': bytes.length};
      case 'write':
        final bytes = await File(request['payload_path'] as String)
            .readAsBytes();
        files[path] = bytes;
        return {...result, 'size': bytes.length};
      case 'delete':
        if (files.keys.any((file) => file.startsWith('$path/'))) {
          return {...result, 'success': false, 'error': 'directory_not_empty'};
        }
        files.remove(path);
        return {...result, 'accepted': true};
      case 'check':
        return {...result, 'exists': path.isEmpty || files.containsKey(path)};
      default:
        throw StateError('Unexpected native provider request');
    }
  }

  @override
  Future<Map<String, dynamic>> providerQuota({
    required String library,
    required String provider,
    required String initPath,
    required bool requiresSteamSession,
    TaskContext? context,
  }) async {
    providerQuotaCalls++;
    expect(provider, 'steam760');
    expect(requiresSteamSession, isTrue);
    final configuration =
        jsonDecode(await File(initPath).readAsString()) as Map;
    expect(configuration['steam_path'], isA<String>());
    if (providerQuotaError case final error?) throw error;
    return providerQuotaResponse;
  }
}

void main() {
  late Directory temp;
  late AppPaths paths;
  late SettingsStore settings;
  late CloudService service;
  late File library;
  late _ObservedWorker worker;
  var supported = true;
  var running = true;
  var calls = 0;
  var inventoryAccount = '123';
  CloudPluginCapabilities capabilities() =>
      CloudPluginCapabilities(steam760: supported);

  CloudService create({CloudCapabilityProbe? probe}) => CloudService(
    paths: paths,
    settings: settings,
    configDirectory: p.join(temp.path, '配置 folder'),
    worker: worker,
    capabilityProbe: probe ?? (_) async => capabilities(),
    processReader: () async => [
      if (running)
        RunningProcess(
          pid: 123,
          executablePath: p.join(settings.steamPath, 'steam.exe'),
        ),
    ],
    credentialCodec: CredentialCodec(protect: (v) => v, unprotect: (v) => v),
    steam760Runner: ({required steamPath, required request, context}) async {
      calls++;
      expect(steamPath, settings.steamPath);
      if (request['operation'] == 'list') {
        return {
          'ok': true,
          'app_id': 760,
          'inventory': 'steam_known_files',
          'account_id': inventoryAccount,
          'files': [
            {
              'name': 'st/12/存档 1.sav',
              'size': 20,
              'timestamp': 1234,
              'persisted': true,
            },
            {
              'name': 'st/123/another.sav',
              'size': 30,
              'timestamp': 1235,
              'persisted': false,
            },
            {
              'name': 'screenshots/image.jpg',
              'size': 40,
              'timestamp': 1236,
              'persisted': true,
            },
            {
              'name': 'cr/123/0/stats.json',
              'size': 50,
              'timestamp': 1237,
              'persisted': true,
            },
          ],
        };
      }
      if (request['operation'] == 'quota') {
        return {
          'ok': true,
          'app_id': 760,
          'quota': {
            'total_bytes': 20000000000,
            'available_bytes': 17500000000,
            'account_enabled': true,
            'app_enabled': true,
          },
        };
      }
      return {
        'ok': false,
        'app_id': 760,
        'accepted': 1,
        'failed': 1,
        'results': [
          {'name': 'st/12/one.sav', 'accepted': true},
          {'name': 'st/12/two.sav', 'accepted': false},
        ],
      };
    },
  );

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('fl-cloud760 中文 path-');
    paths = AppPaths(p.join(temp.path, 'FlSteamLua data'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('language', 'en');
    await settings.set('steamPath', p.join(temp.path, 'Steam 安装 path'));
    library = File(p.join(settings.steamPath, 'cloud_redirect.dll'));
    await library.parent.create(recursive: true);
    await library.writeAsBytes([77, 90, 1]);
    worker = _ObservedWorker(() => inventoryAccount);
    supported = true;
    running = true;
    calls = 0;
    inventoryAccount = '123';
    service = create();
  });

  tearDown(() async {
    await service.shutdown();
    service.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });

  test('native provider proof enables plugin synchronization independently of management', () async {
    var proof = const CloudPluginCapabilities();
    service.dispose();
    service = create(probe: (_) async => proof);
    for (final (candidate, expected) in [
      (const CloudPluginCapabilities(), false),
      (const CloudPluginCapabilities(steam760: true), true),
    ]) {
      proof = candidate;
      await service.refreshPluginCapabilities(force: true);
      expect(service.supportsSteam760, expected);
      expect(service.availableProviders.contains('steam760'), expected);
    }
  });

  test(
    'inventory, 64-bit server quota and partial deletion preserve outcomes',
    () async {
      final files = await service.listSteam760();
      expect(files.map((v) => v.gameAppId), [12, 123, null, null]);
      expect(files.first.name, 'st/12/存档 1.sav');
      final quota = await service.quotaSteam760();
      expect(quota['total_bytes'], 20000000000);
      expect(quota['available_bytes'], 17500000000);
      expect(quota['account_id'], '123');
      final deletion = await service.runSteam760({
        'operation': 'clear-game',
        'account_id': 123,
        'game_app_id': 12,
      });
      expect(deletion['ok'], false);
      expect(deletion['accepted'], 1);
      expect(deletion['failed'], 1);
      expect((deletion['results'] as List).last['accepted'], false);
      expect(calls, 2);
      expect(worker.providerQuotaCalls, 1);
    },
  );

  test(
    'plugin files use common provider browsing with the signed-in identity',
    () async {
      final oldFolder = File(
        p.join(temp.path, 'old storage', '999', '440', 'slot'),
      );
      await service.setSyncPath(p.join(temp.path, 'old storage'));
      await oldFolder.parent.create(recursive: true);
      await oldFolder.writeAsString('not a 760 save');
      await service.configureProvider('steam760', {});
      inventoryAccount = '456';
      await service.refresh();
      expect(service.saves, hasLength(2));
      expect(
        service.saves.every((save) => !save.isRepository && save.isRemote),
        isTrue,
      );
      expect(service.saves.map((save) => save.accountId).toSet(), {'456'});
      expect(service.saves.map((save) => save.appId).toSet(), {12, 123});
      final game = service.saves.singleWhere((save) => save.appId == 12);
      expect(game.path, '456/12');
      expect(game.detailsLoaded, isFalse);
      expect(
        game.modifiedAt,
        DateTime.fromMillisecondsSinceEpoch(1234000, isUtc: true),
      );
      expect((await service.inspectSave(game)).single.path, '存档 1.sav');
      expect(
        service.saves.singleWhere((save) => save.appId == 12).isRepository,
        isFalse,
      );
      final loaded = service.saves.singleWhere((save) => save.appId == 12);
      expect(loaded.fileCount, 1);
      expect(loaded.size, 20);
      expect(
        calls,
        0,
        reason: 'ordinary browsing must not invoke the raw 760 manager',
      );
      inventoryAccount = '789';
      await expectLater(
        service.inspectSave(game),
        throwsA(isA<RemoteStoreException>()),
      );
      await service.refresh(appId: 12);
      expect(service.saves.map((save) => save.accountId).toSet(), {'789'});
      supported = false;
      await service.refreshPluginCapabilities(force: true);
      expect(service.saves.where((save) => !save.isRepository), isEmpty);
    },
  );

  test(
    'plugin identity binds backups and exports to the observed account',
    () async {
      await service.configureProvider('steam760', {});
      await service.refresh();
      final firstTarget = await service.targetFor(service.activeStorageId);
      final game = service.saves.singleWhere((save) => save.appId == 12);
      final backup = await service.backup(12, selection: game);
      expect(backup.fileCount, 1);
      expect(backup.size, 20);
      expect(backup.target!.matches(firstTarget), isTrue);
      await service.verifyBackup(backup);
      final destination = p.join(temp.path, 'export 中文 space');
      await service.download(game, destination);
      expect(
        await File(p.join(destination, '存档 1.sav')).readAsBytes(),
        List<int>.filled(20, 7),
      );
      expect(calls, 0);
      expect(
        worker.requests.every(
          (request) => !(request['path'] as String).startsWith('st/'),
        ),
        isTrue,
      );

      inventoryAccount = '456';
      final nextTarget = await service.targetFor(service.activeStorageId);
      expect(nextTarget.matches(firstTarget), isFalse);
      await expectLater(service.restore(backup), throwsStateError);
      expect(worker.files['456/12/存档 1.sav'], List<int>.filled(20, 7));
      expect(
        worker.requests.where((request) => request['operation'] == 'write'),
        isEmpty,
      );
    },
  );

  test(
    'common game cleanup and backup restore preserve adjacent AppIDs',
    () async {
      await service.configureProvider('steam760', {});
      await service.refresh();
      final game = service.saves.singleWhere((save) => save.appId == 12);
      final preview = await service.previewDelete(12, selection: game);
      expect(preview.targets, hasLength(1));
      expect(preview.targets.single.path, '123/12');
      expect(preview.targets.single.isRemote, isTrue);
      final backup = await service.delete(preview);
      expect(worker.files.containsKey('123/12/存档 1.sav'), isFalse);
      expect(worker.files['123/123/another.sav'], List<int>.filled(30, 8));
      await service.verifyBackup(backup);
      await service.restore(backup);
      expect(worker.files['123/12/存档 1.sav'], List<int>.filled(20, 7));
      expect(worker.files['123/123/another.sav'], List<int>.filled(30, 8));
      expect(calls, 0);
    },
  );

  test('inventory rejects missing or invalid account attribution', () {
    for (final account in [null, '', '0', '-1', '123x', '4294967296', 123]) {
      expect(
        () => Cloud760Inventory.fromJson({
          'inventory': 'steam_known_files',
          'account_id': ?account,
          'files': <Object?>[],
        }),
        throwsFormatException,
      );
    }
  });

  test(
    '760 core settings use Steam directly without a helper dependency',
    () async {
      await service.configureProvider('steam760', {});
      await service.setMetadataSync(achievements: true, playtime: true);
      final config = jsonDecode(
        await File(p.join(service.configDirectory, 'config.json'))
            .readAsString(),
      );
      expect(config['provider'], 'steam760');
      expect(config['sync_achievements'], true);
      expect(config['sync_playtime'], true);
      expect(config['steam_path'], settings.steamPath);
      expect(config.containsKey('steam760_helper_path'), isFalse);
      expect(service.status.syncAchievements, true);
      expect(service.status.syncPlaytime, true);
    },
  );

  test(
    '760 metadata enablement requires the complete current interface',
    () async {
      await service.configureProvider('steam760', {});
      supported = false;
      await service.refreshPluginCapabilities(force: true);
      expect(service.supportsSteam760, false);
      await expectLater(
        service.setMetadataSync(achievements: true, playtime: true),
        throwsStateError,
      );
      await service.setMetadataSync(achievements: false, playtime: false);
    },
  );

  test('management works without a plugin but still requires Steam', () async {
    supported = false;
    await library.delete();
    expect(await service.listSteam760(), hasLength(4));
    expect(calls, 1);
    running = false;
    await expectLater(service.listSteam760(), throwsStateError);
    expect(calls, 1);
  });

  test('quota uses the helper when plugin capabilities fail', () async {
    service.dispose();
    service = create(probe: (_) async => throw StateError('probe failed'));
    expect(await service.listSteam760(), hasLength(4));
    expect((await service.quotaSteam760())['total_bytes'], 20000000000);
    expect(calls, 2);
    expect(worker.providerQuotaCalls, 0);
  });

  test(
    'quota prefers provider-quota and falls back on provider errors',
    () async {
      expect((await service.quotaSteam760())['available_bytes'], 17500000000);
      expect(worker.providerQuotaCalls, 1);
      expect(calls, 0);

      worker.providerQuotaError = const ProcessException(
        'cloud_sync_worker.exe',
        ['provider-quota'],
        'provider failed',
        1,
      );
      expect((await service.quotaSteam760())['available_bytes'], 17500000000);
      expect(worker.providerQuotaCalls, 2);
      expect(calls, 1);

      worker.providerQuotaError = null;
      worker.providerQuotaResponse = {
        ...worker.providerQuotaResponse,
        'max_bytes': 'invalid',
      };
      expect((await service.quotaSteam760())['available_bytes'], 17500000000);
      expect(worker.providerQuotaCalls, 3);
      expect(calls, 2);
    },
  );

  test(
    'separate core directory and explicit plugin path are actually probed',
    () async {
      final core = Directory(p.join(temp.path, 'OpenSteamTool 专用目录'));
      await core.create();
      final plugin = File(
        p.join(temp.path, '插件 separated', 'cloud_redirect.dll'),
      );
      await plugin.parent.create();
      await plugin.writeAsBytes([77, 90, 3]);
      await KernelConfig(core.path).update('cloud', {'library': plugin.path});
      String? probed;
      service.dispose();
      service = CloudService(
        paths: paths,
        settings: settings,
        configDirectory: p.join(temp.path, '配置 folder'),
        kernelRoot: () => core.path,
        worker: worker,
        capabilityProbe: (path) async {
          probed = path;
          return capabilities();
        },
      );
      await service.refreshPluginCapabilities(force: true);
      expect(probed, plugin.path);
      expect(service.supportsSteam760, true);
    },
  );

  test(
    'capability loss cancels plugin work while management remains available',
    () async {
      final config = File(p.join(service.configDirectory, 'config.json'));
      await config.parent.create(recursive: true);
      await config.writeAsString(jsonEncode({'provider': 'steam760'}));
      await service.refreshPluginCapabilities(force: true);
      supported = false;
      await service.refreshPluginCapabilities(force: true);
      expect(worker.cancelled760, 1);
      expect(await service.listSteam760(), hasLength(4));
      await service.refreshStatus();
      expect(service.provider, 'steam760');
      expect(jsonDecode(await config.readAsString())['provider'], 'steam760');
      await service.configureProvider('folder', {});
      expect(service.provider, 'folder');
      expect(jsonDecode(await config.readAsString())['provider'], 'folder');
    },
  );

  test(
    'plugin watcher ignores unrelated Steam writes and probes DLL changes',
    () async {
      final probes = StreamController<int>.broadcast();
      var probeCalls = 0;
      service.dispose();
      service = create(
        probe: (_) async {
          probes.add(++probeCalls);
          return capabilities();
        },
      );
      await service.refreshPluginCapabilities();
      expect(probeCalls, 1);

      final unrelated = File(p.join(library.parent.path, 'Steam.log'));
      final unrelatedWrite = Completer<void>();
      final directoryEvents = library.parent.watch().listen((event) {
        if (p.equals(event.path, unrelated.path) &&
            !unrelatedWrite.isCompleted) {
          unrelatedWrite.complete();
        }
      });
      try {
        await unrelated.writeAsString('Steam log entry');
        await unrelatedWrite.future.timeout(const Duration(seconds: 5));
        expect(probeCalls, 1);
        final unexpectedProbe = await probes.stream.first.timeout(
          const Duration(seconds: 1),
          onTimeout: () => -1,
        );
        expect(unexpectedProbe, -1);
        expect(probeCalls, 1);

        final changedProbe = probes.stream.first.timeout(
          const Duration(seconds: 5),
        );
        await library.writeAsBytes([77, 90, 1, 2]);
        expect(await changedProbe, 2);
        expect(probeCalls, 2);
      } finally {
        await service.shutdown();
        await directoryEvents.cancel();
        await probes.close();
      }
    },
  );

  test(
    'created plugin directory starts watching subsequent DLL changes',
    () async {
      final core = Directory(
        p.join(temp.path, 'core with missing plugin directory'),
      );
      await core.create();
      final plugin = File(
        p.join(core.path, 'new plugins', 'cloud_redirect.dll'),
      );
      await KernelConfig(core.path).update('cloud', {'library': plugin.path});
      service.dispose();
      service = CloudService(
        paths: paths,
        settings: settings,
        configDirectory: p.join(temp.path, '配置 folder'),
        kernelRoot: () => core.path,
        worker: worker,
        capabilityProbe: (_) async => capabilities(),
      );
      await service.refreshPluginCapabilities(force: true);
      expect(service.supportsSteam760, false);

      await plugin.parent.create();
      await plugin.writeAsBytes([77, 90, 4]);
      await service.refreshPluginCapabilities(force: true);
      expect(service.supportsSteam760, true);

      final lostCapability = Completer<void>();
      service.addListener(() {
        if (!service.supportsSteam760 && !lostCapability.isCompleted) {
          lostCapability.complete();
        }
      });
      await plugin.delete();
      await lostCapability.future.timeout(const Duration(seconds: 5));
      expect(worker.cancelled760, 1);
    },
  );

  test(
    'probe finishing after shutdown never notifies or reenables capability',
    () async {
      final started = Completer<void>();
      final finish = Completer<CloudPluginCapabilities>();
      service.dispose();
      service = create(
        probe: (_) {
          started.complete();
          return finish.future;
        },
      );
      final refresh = service.refreshPluginCapabilities(force: true);
      await started.future;
      await service.shutdown();
      finish.complete(capabilities());
      await refresh;
      expect(service.supportsSteam760, false);
    },
  );

  test(
    'worker shutdown owns in-flight setup before a process can be launched',
    () async {
      final runtime = CloudWorker(
        executable: 'must-not-start-cloud-worker.exe',
      );
      final result = runtime.probe(library.path);
      final expectation = expectLater(result, throwsA(isA<TaskCancelled>()));
      await runtime.close();
      await expectation;
      await expectLater(
        runtime.probe(library.path),
        throwsA(isA<TaskCancelled>()),
      );
    },
  );
}
