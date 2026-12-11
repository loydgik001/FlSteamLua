import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:fl_steam_lua/features/kernel/kernel_config.dart';
import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late CloudService service;
  late SettingsStore settings;
  late File config;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('cloud-plugin-settings-');
    final paths = AppPaths(p.join(temp.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', p.join(temp.path, 'Steam'));
    config = File(p.join(temp.path, 'config', 'config.json'));
    await config.parent.create();
    service = CloudService(
      paths: paths,
      settings: settings,
      configDirectory: config.parent.path,
      processReader: () async => [],
      capabilityProbe: (_) async => const CloudPluginCapabilities(),
      credentialCodec: CredentialCodec(protect: (v) => v, unprotect: (v) => v),
    );
  });
  tearDown(() async {
    await service.shutdown();
    service.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });

  test(
    'uninstalled plugin status does not reject an inactive storage provider',
    () async {
      await config.writeAsString(
        jsonEncode({
          'provider': 'steam',
          'sync_path': p.join(temp.path, 'saves'),
        }),
      );
      final before = await config.readAsBytes();

      await service.refresh(includeRemote: false);
      await service.refresh(includeRemote: false);

      expect(service.pluginStatus?.installed, isFalse);
      expect(service.status.pluginInstalled, isFalse);
      expect(service.status.enabled, isFalse);
      expect(service.status.configured, isFalse);
      expect(service.provider, 'steam');
      expect(service.lastError, isNull);
      expect(service.loading, isFalse);
      expect(await config.readAsBytes(), before);

      for (var attempt = 0; attempt < 2; attempt++) {
        await expectLater(
          service.refreshIfNeeded(),
          throwsA(isA<FormatException>()),
        );
        expect(
          service.lastError,
          contains(localizationsFor(settings.language).cloudUnknownStorage),
        );
        expect(service.saves, isEmpty);
        expect(await config.readAsBytes(), before);
      }
    },
  );

  Future<KernelConfig> prepareEnabledRedirect({
    required String provider,
    required bool installed,
  }) async {
    final kernel = KernelConfig(settings.steamPath);
    await kernel.file.parent.create(recursive: true);
    await kernel.file.writeAsString(
      '[cloud]\nenabled = true\nlibrary = "cloud_redirect.dll"\n',
    );
    if (installed) {
      await File(p.join(settings.steamPath, 'cloud_redirect.dll'))
          .writeAsBytes([77, 90]);
    }
    await config.writeAsString(
      jsonEncode({
        'provider': provider,
        'sync_path': p.join(temp.path, 'saves'),
      }),
    );
    return kernel;
  }

  for (final installed in [false, true]) {
    final provider = installed ? 'steam760' : 'folder';
    test(
      'passive refresh disables redirect with ${installed ? 'unsupported Steam 760' : 'a missing plugin'} and retains storage',
      () async {
        final kernel = await prepareEnabledRedirect(
          provider: provider,
          installed: installed,
        );

        await service.refreshStatus();

        expect(kernel.readSync()['cloud']['enabled'], isFalse);
        expect(service.status.enabled, isFalse);
        expect(service.pluginStatus?.installed, installed);
        expect(service.provider, provider);
        expect(service.storage('current').provider, provider);
        expect(
          (jsonDecode(await config.readAsString()) as Map)['provider'],
          provider,
        );
        if (installed) expect(service.status.configured, isFalse);
      },
    );
  }

  test('selecting an available provider keeps redirect disabled until manually enabled', () async {
    final kernel = await prepareEnabledRedirect(
      provider: 'steam760',
      installed: true,
    );
    await service.refreshStatus();

    await service.configureProvider('folder', {});
    await service.refreshStatus();

    expect(service.provider, 'folder');
    expect(service.status.enabled, isFalse);
    expect(kernel.readSync()['cloud']['enabled'], isFalse);

    await service.enableRedirect();

    expect(service.provider, 'folder');
    expect(service.status.enabled, isTrue);
    expect(kernel.readSync()['cloud']['enabled'], isTrue);
  });

  test(
    'achievement sync defaults to JSON when the setting is absent',
    () async {
      await service.refreshStatus();
      expect(service.status.achievementSyncMode, CloudAchievementSyncMode.json);
      expect(await config.exists(), isFalse);
      await config.writeAsString('{"provider":"folder"}');
      final before = await config.readAsBytes();
      await service.refreshStatus();
      expect(service.status.achievementSyncMode, CloudAchievementSyncMode.json);
      expect(await config.readAsBytes(), before);
    },
  );

  test(
    'unknown achievement sync formats reject without rewriting config',
    () async {
      for (final mode in ['unknown', 'JSON', '', null, 1, true]) {
        await config.writeAsString(
          jsonEncode({'provider': 'folder', 'achievement_sync_mode': mode}),
        );
        final before = await config.readAsBytes();
        await expectLater(service.refreshStatus(), throwsFormatException);
        expect(await config.readAsBytes(), before);
      }
    },
  );

  for (final provider in ['folder', 's3']) {
    test(
      'achievement format round trips for $provider without changing sync switches',
      () async {
        final original = {
          'provider': provider,
          'sync_path': p.join(temp.path, 'saves'),
          'sync_achievements': false,
          'sync_playtime': true,
          'upload_inflight_mb': 49,
          'max_upload_mb': 123,
          'parental_ignore_playtime': true,
          'unrelated_setting': {'retained': true},
        };
        await config.writeAsString(jsonEncode(original));
        final retainedSave = File(
          p.join(temp.path, 'saves', '123', '440', 'slot.sav'),
        );
        await retainedSave.parent.create(recursive: true);
        await retainedSave.writeAsString('retained save');
        await service.refreshStatus();
        for (final mode in [
          CloudAchievementSyncMode.binary,
          CloudAchievementSyncMode.json,
        ]) {
          await service.setAchievementSyncMode(mode);
          final saved = jsonDecode(await config.readAsString()) as Map;
          expect(saved['achievement_sync_mode'], mode.name);
          for (final entry in original.entries) {
            expect(saved[entry.key], entry.value, reason: entry.key);
          }
          expect(service.status.achievementSyncMode, mode);
          expect(service.status.syncAchievements, isFalse);
          expect(service.status.syncPlaytime, isTrue);
          expect(service.status.pendingRestart, isTrue);
          expect(await retainedSave.readAsString(), 'retained save');
        }
        await service.setAchievementSyncMode(CloudAchievementSyncMode.binary);
        await service.setMetadataSync(achievements: true, playtime: false);
        expect(
          service.status.achievementSyncMode,
          CloudAchievementSyncMode.binary,
        );
        final saved = jsonDecode(await config.readAsString()) as Map;
        expect(saved['achievement_sync_mode'], 'binary');
        expect(saved['sync_achievements'], isTrue);
        expect(saved['sync_playtime'], isFalse);
      },
    );
  }

  test('family settings preserve provider and upload configuration', () async {
    await config.writeAsString(
      jsonEncode({
        'provider': 'folder',
        'sync_path': p.join(temp.path, 'saves'),
        'sync_achievements': true,
        'achievement_sync_mode': 'binary',
        'token_paths': {'s3': 'retained.json'},
        'upload_inflight_mb': 49,
        'max_upload_mb': 123,
        'auto_update_dll': true,
      }),
    );
    expect(
      (await service.cloudPluginSettings()).parentalIgnorePlaytime,
      isFalse,
    );
    await service.saveCloudPluginSettings(
      const CloudPluginSettings(
        parentalBypassPlaytime: true,
        parentalIgnorePlaytime: true,
      ),
    );
    final reloaded = await service.cloudPluginSettings();
    expect(reloaded.parentalBypassPlaytime, isTrue);
    expect(reloaded.parentalIgnorePlaytime, isTrue);
    final saved = jsonDecode(await config.readAsString()) as Map;
    expect(saved['provider'], 'folder');
    expect(saved['sync_achievements'], isTrue);
    expect(saved['achievement_sync_mode'], 'binary');
    expect(saved['token_paths'], {'s3': 'retained.json'});
    expect(saved['upload_inflight_mb'], 49);
    expect(saved['max_upload_mb'], 123);
    expect(saved['auto_update_dll'], isFalse);
  });

  test(
    'family settings validate their external fields independently',
    () async {
      await config.writeAsString(
        '{"provider":"folder","parental_ignore_playtime":"true"}',
      );
      final before = await config.readAsBytes();
      await expectLater(service.cloudPluginSettings(), throwsFormatException);
      expect(await config.readAsBytes(), before);
      await config.writeAsString('{"upload_inflight_mb":"32"}');
      expect(
        (await service.cloudPluginSettings()).parentalIgnorePlaytime,
        isFalse,
      );
    },
  );

  Map<String, dynamic> google({int? buffer}) => {
    'refresh_token': 'refresh-fixture',
    'access_token': 'access-fixture',
    'remote_account_id': 'google-fixture',
    'account_label': 'Fixture account',
    'upload_inflight_mb': ?buffer,
  };

  test(
    'Google Drive buffer belongs to each profile and applies on activation',
    () async {
      await config.writeAsString(
        jsonEncode({
          'provider': 'folder',
          'upload_inflight_mb': 34,
          'max_upload_mb': 72,
          'parental_ignore_playtime': true,
        }),
      );
      await service.refreshStatus();
      final a = await service.saveStorage(
        name: 'Drive A',
        kind: 'gdrive',
        values: google(buffer: 44),
      );
      final b = await service.saveStorage(
        name: 'Drive B',
        kind: 'gdrive',
        values: google(),
      );
      expect((await service.storageValues(a.id))['upload_inflight_mb'], 44);
      expect((await service.storageValues(b.id))['upload_inflight_mb'], 24);
      expect(
        (jsonDecode(await config.readAsString()) as Map)['upload_inflight_mb'],
        34,
      );
      await service.activateStorage(a.id);
      expect(
        (jsonDecode(await config.readAsString()) as Map)['upload_inflight_mb'],
        44,
      );
      final identity = (await service.targetFor(b.id)).fingerprint;
      await service.saveStorage(
        id: b.id,
        name: 'Drive B',
        kind: 'gdrive',
        values: google(buffer: 29),
      );
      expect((await service.targetFor(b.id)).fingerprint, identity);
      expect(
        (jsonDecode(await config.readAsString()) as Map)['upload_inflight_mb'],
        44,
      );
      await service.activateStorage(b.id);
      expect(
        (jsonDecode(await config.readAsString()) as Map)['upload_inflight_mb'],
        29,
      );
      await service.saveStorage(
        id: b.id,
        name: 'Drive B',
        kind: 'gdrive',
        values: google(buffer: 64),
      );
      final saved = jsonDecode(await config.readAsString()) as Map;
      expect(saved['upload_inflight_mb'], 64);
      expect(saved['max_upload_mb'], 72);
      expect(saved['parental_ignore_playtime'], isTrue);
    },
  );

  test(
    'current native Google Drive buffer survives switching profiles',
    () async {
      await config.writeAsString(
        '{"provider":"gdrive","upload_inflight_mb":34}',
      );
      await service.credentials.write('gdrive', google());
      await service.refreshStatus();
      expect(
        (await service.storageValues('current'))['upload_inflight_mb'],
        34,
      );
      final profile = await service.saveStorage(
        name: 'Second drive',
        kind: 'gdrive',
        values: google(buffer: 44),
      );
      await service.activateStorage(profile.id);
      expect(
        (await service.storageValues('current'))['upload_inflight_mb'],
        34,
      );
      await service.activateStorage('current');
      expect(
        (jsonDecode(await config.readAsString()) as Map)['upload_inflight_mb'],
        34,
      );
    },
  );

  test('invalid Google Drive buffers cannot be saved', () async {
    await config.writeAsString('{"provider":"folder","upload_inflight_mb":44}');
    final before = await config.readAsBytes();
    for (final buffer in [23, 65, '32', 32.5]) {
      await expectLater(
        service.saveStorage(
          name: 'Invalid drive',
          kind: 'gdrive',
          values: {...google(), 'upload_inflight_mb': buffer},
        ),
        throwsFormatException,
      );
    }
    expect(service.savedStorageProfiles, isEmpty);
    expect(await config.readAsBytes(), before);
  });

  test(
    'diagnostics return canonical change and token bytes without rewriting',
    () async {
      final repository = Directory(p.join(temp.path, 'saves', '123', '440'));
      await repository.create(recursive: true);
      final metadata = {
        'state.cloudredirect': '{"v":1,"cn":5,"files":{}}',
        'cn.cloudredirect': '5\n',
        'root_token.cloudredirect': 'root-A\nroot-B\n',
        'file_tokens.cloudredirect': 'slot.sav\troot-A\n',
      };
      for (final entry in metadata.entries) {
        await File(p.join(repository.path, entry.key))
            .writeAsString(entry.value);
      }
      await File(p.join(repository.path, 'game.sav')).writeAsString('save');
      expect(
        await service.inspectSaveMetadata(
          CloudSave(appId: 440, accountId: '123', path: repository.path),
        ),
        metadata,
      );
      for (final entry in metadata.entries) {
        expect(
          await File(p.join(repository.path, entry.key)).readAsString(),
          entry.value,
        );
      }
    },
  );
}
