import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/resource_coordinator.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:fl_steam_lua/features/kernel/kernel_config.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory directory, steam, dedicated;
  late AppPaths paths;
  late SettingsStore settings;
  late KernelService kernel;
  late CloudService cloud;

  Future<File> write(String root, String name, List<int> bytes) async {
    final file = File(p.join(root, name));
    await file.parent.create(recursive: true);
    return file.writeAsBytes(bytes);
  }

  setUp(() async {
    final fixtureRoot = await Directory(
      p.join(
        Directory.current.path,
        '.temp',
        'steam-purification',
        'restore-tests',
      ),
    ).create(recursive: true);
    directory = await fixtureRoot.createTemp();
    steam = await Directory(p.join(directory.path, 'Steam')).create();
    dedicated = await Directory(p.join(directory.path, 'ost')).create();
    await write(steam.path, 'steam.exe', [77, 90]);
    paths = AppPaths(p.join(directory.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', steam.path);
    kernel = KernelService(
      paths: paths,
      settings: settings,
      dedicatedRoot: dedicated.path,
      isSteamRunning: () async => false,
      client: MockClient((_) async => throw StateError('No network allowed')),
    );
    cloud = CloudService(
      paths: paths,
      settings: settings,
      configDirectory: p.join(directory.path, 'cloud-config'),
      credentialCodec: CredentialCodec(protect: (v) => v, unprotect: (v) => v),
      processReader: () async => const [],
      client: MockClient((_) async => throw StateError('No network allowed')),
    );
  });

  tearDown(() async {
    await cloud.shutdown();
    cloud.dispose();
    kernel.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  test('restores exact kernel filenames and disabled state offline', () async {
    final originals = {
      'OpenSteamTool.dll.off': [77, 90, 1],
      'xinput1_4.dll.off': [77, 90, 2],
      'version.dll': [77, 90, 3],
      'dwmapi.dll.disabled': [77, 90, 4],
      p.join('bin', 'dwmapi.dll.disabled'): [77, 90, 5],
    };
    for (final entry in originals.entries) {
      await write(steam.path, entry.key, entry.value);
    }
    final snapshot = (await kernel.preparePurification())!;
    expect(snapshot.fileCount, originals.length);
    for (final name in originals.keys) {
      await File(p.join(steam.path, name)).delete();
    }

    await kernel.restorePurification(snapshot);

    for (final entry in originals.entries) {
      expect(
        await File(p.join(steam.path, entry.key)).readAsBytes(),
        entry.value,
      );
    }
    expect(kernel.installed.installed, isTrue);
    expect(kernel.installed.enabled, isFalse);
    expect(kernel.installed.entryState, InjectionEntryState.active);
    expect(kernel.installed.injectionEntry, InjectionEntry.version);
    expect(kernel.installed.backupEntryEnabled, isTrue);
    expect(
      await File(p.join(steam.path, 'OpenSteamTool.dll')).exists(),
      isFalse,
    );
  });

  test(
    'dedicated kernel restoration stays in its selected directory',
    () async {
      await settings.set(
        'kernelInstallMode',
        KernelInstallMode.dedicatedDirectory.name,
      );
      final original = await write(dedicated.path, 'OpenSteamTool.dll', [
        77,
        90,
        8,
      ]);
      final snapshot = (await kernel.preparePurification())!;
      await original.delete();

      await kernel.restorePurification(snapshot);

      expect(await original.readAsBytes(), [77, 90, 8]);
      expect(kernel.installed.entryState, InjectionEntryState.external);
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).exists(),
        isFalse,
      );
      await settings.set('steamPath', p.join(directory.path, 'other'));
      await expectLater(kernel.restorePurification(snapshot), throwsStateError);
    },
  );

  test(
    'restores custom CloudRedirect target without changing configuration',
    () async {
      final relative = p.join('plugins', 'cloud', 'custom.dll');
      const original = [77, 90, 12, 13];
      final dll = await write(steam.path, relative, original);
      final config = KernelConfig(steam.path);
      await config.update('cloud', {'enabled': true, 'library': relative});
      final metadata = File(paths.file('data/cloud-redirect-plugin.json'));
      await metadata.parent.create(recursive: true);
      await metadata.writeAsString(
        jsonEncode({
          'repository': cloudPluginDefaultRepository,
          'tag': 'v2.6.10',
          'sha256': sha256.convert(original).toString(),
          'path': dll.path,
          'installedAt': DateTime.utc(2026).toIso8601String(),
        }),
      );
      final beforeConfig = await config.file.readAsBytes();
      final beforeMetadata = await metadata.readAsBytes();
      final snapshot = (await cloud.preparePluginPurification())!;
      await dll.delete();

      await cloud.restorePluginPurification(snapshot);

      expect(await dll.readAsBytes(), original);
      expect(await config.file.readAsBytes(), beforeConfig);
      expect(await metadata.readAsBytes(), beforeMetadata);
      expect(cloud.pluginStatus!.enabled, isTrue);
      expect(cloud.pluginInstallation!.tag, 'v2.6.10');
      expect(
        await File(p.join(steam.path, 'cloud_redirect.dll')).exists(),
        isFalse,
      );
    },
  );

  test(
    'uninstalled components are not installed by purification preparation',
    () async {
      expect(await kernel.preparePurification(), isNull);
      expect(await cloud.preparePluginPurification(), isNull);
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).exists(),
        isFalse,
      );
      expect(
        await File(p.join(steam.path, 'cloud_redirect.dll')).exists(),
        isFalse,
      );
    },
  );

  test(
    'protects persisted save paths without requiring an installed plugin',
    () async {
      final activeSaves = p.join(steam.path, 'custom-saves');
      final otherSaves = p.join(steam.path, 'other-saves');
      final config = File(p.join(cloud.configDirectory, 'config.json'));
      await config.parent.create(recursive: true);
      await config.writeAsString(
        jsonEncode({'provider': 'steam760', 'sync_path': activeSaves}),
      );
      final profiles = File(paths.file('data/cloud-storages.json'));
      await profiles.parent.create(recursive: true);
      await profiles.writeAsString(
        jsonEncode({
          'profiles': [
            CloudStorageProfile(
              id: 'local-saves',
              name: 'Local saves',
              provider: 'folder',
              summary: otherSaves,
              folder: otherSaves,
            ).toJson(),
          ],
        }),
      );
      final before = await config.readAsBytes();

      final protectedPaths = await cloud.purificationProtectedPaths();

      expect(
        protectedPaths,
        containsAll([
          activeSaves,
          otherSaves,
          cloud.configDirectory,
          p.join(steam.path, 'cloud_redirect'),
        ]),
      );
      expect(await config.readAsBytes(), before);
      expect(await cloud.preparePluginPurification(), isNull);
    },
  );

  test('queued automatic disable rechecks a restored CloudRedirect DLL', () async {
    await cloud.shutdown();
    cloud.dispose();
    final coordinator = ResourceCoordinator();
    addTearDown(coordinator.dispose);
    cloud = CloudService(
      paths: paths,
      settings: settings,
      configDirectory: p.join(directory.path, 'cloud-config'),
      credentialCodec: CredentialCodec(protect: (v) => v, unprotect: (v) => v),
      capabilityProbe: (_) async => const CloudPluginCapabilities(),
      processReader: () async => const [],
      coordinator: coordinator,
      client: MockClient((_) async => throw StateError('No network allowed')),
    );
    final config = KernelConfig(steam.path);
    await config.update('cloud', {'enabled': true});
    final before = await config.file.readAsBytes();
    final acquired = Completer<void>();
    final release = Completer<void>();
    final held = coordinator.run(
      [ResourceAccess.write(ResourceScope.application())],
      () async {
        acquired.complete();
        await release.future;
      },
    );
    await acquired.future;

    final disableQueued = Completer<void>();
    void onQueued() {
      if (!disableQueued.isCompleted) disableQueued.complete();
    }

    coordinator.addListener(onQueued);
    Future<void>? refresh;
    try {
      // The missing DLL is observed before the pending config write can commit.
      refresh = cloud.refreshStatus();
      await disableQueued.future.timeout(const Duration(seconds: 5));
      await write(steam.path, 'cloud_redirect.dll', [77, 90, 9]);
      release.complete();
      await held;
      await refresh;

      expect(await config.file.readAsBytes(), before);
      expect((await cloud.inspectPlugin()).enabled, isTrue);
      expect(cloud.status.enabled, isTrue);
    } finally {
      coordinator.removeListener(onQueued);
      if (!release.isCompleted) release.complete();
      await held;
      await refresh;
    }
  });
}
