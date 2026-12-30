import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/release_repository_client.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/steam_process_actions.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_models.dart';
import 'package:fl_steam_lua/features/kernel/kernel_config.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:fl_steam_lua/features/kernel/local_toml_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late Directory steam;
  late AppPaths paths;
  late SettingsStore settings;
  late KernelService service;

  Future<String> zip(String name, Map<String, String> files) async {
    final archive = Archive();
    for (final entry in files.entries) {
      archive.addFile(ArchiveFile.string(entry.key, entry.value));
    }
    final file = File(p.join(temp.path, name));
    await file.writeAsBytes(ZipEncoder().encode(archive));
    return file.path;
  }

  Future<KernelPackage> importFull(String name, String value) async {
    return service.importLocal(
      await zip(name, {
        'Release/OpenSteamTool.dll': 'core-$value',
        'Release/xinput1_4.dll': 'side-$value',
        'Release/dwmapi.dll': 'dwm-$value',
        'Release/version.dll.disabled': 'version-$value',
        'Release/README.md': 'ignored',
      }),
    );
  }

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('flsteamlua-kernel-test-');
    steam = await Directory(p.join(temp.path, 'Steam')).create();
    await File(p.join(steam.path, 'steam.exe')).writeAsString('fixture');
    paths = AppPaths(p.join(temp.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', steam.path);
    service = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => false,
      client: MockClient((_) async => http.Response('[]', 200)),
    );
    await service.loadLocal();
  });

  tearDown(() async {
    service.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });

  test('kernel downloads report progress in the current language', () async {
    final bytes = ZipEncoder().encode(
      Archive()..addFile(ArchiveFile.string('OpenSteamTool.dll', 'fixture')),
    );
    service.dispose();
    service = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => false,
      client: MockClient((_) async => http.Response.bytes(bytes, 200)),
    );
    final tasks = TaskCenter();
    addTearDown(tasks.dispose);
    for (final (language, message) in [
      ('zh', '正在下载 v2.0.0'),
      ('en', 'Downloading v2.0.0'),
    ]) {
      await settings.set('language', language);
      final task = tasks.begin('Fixture kernel download');
      await service.download(
        KernelPackage(
          id: 'localized-$language',
          version: 'v2.0.0',
          displayName: 'Fixture kernel',
          source: KernelSource.official,
          repository: 'example/kernel',
          downloadUrl: 'https://github.com/example/kernel/releases/download/v2.0.0/kernel.zip',
        ),
        context: task,
      );
      expect(task.task.message, message);
      expect(task.task.progress, 1);
      tasks.complete(task);
    }
  });

  test(
    'dedicated installation migrates managed files and uses external launch',
    () async {
      final dedicated = Directory(p.join(temp.path, 'profile', 'FlSteamLua'));
      service.dispose();
      service = KernelService(
        paths: paths,
        settings: settings,
        dedicatedRoot: dedicated.path,
        createDedicatedShortcut: () async => r'C:\Desktop\FlSteamLua Steam.lnk',
        isSteamRunning: () async => false,
        client: MockClient((_) async => http.Response('[]', 200)),
      );
      await service.loadLocal();
      final package = await importFull('dedicated.zip', 'v1');
      expect((await service.switchTo(package)).success, isTrue);
      await KernelConfig(steam.path).update('lua', {
        'paths': ['config/lua'],
      });
      await KernelConfig(
        steam.path,
      ).update('cloud', {'library': p.join(steam.path, 'cloud_redirect.dll')});
      await File(p.join(steam.path, 'opensteamtool', 'state.toml'))
          .create(recursive: true);
      await File(p.join(steam.path, 'cloud_redirect', 'storage', 'save.bin'))
          .create(recursive: true);
      await File(p.join(steam.path, 'cloud_redirect.dll')).writeAsString('dll');

      await service.setInstallMode(KernelInstallMode.dedicatedDirectory);

      expect(service.installMode, KernelInstallMode.dedicatedDirectory);
      expect(service.installRoot, dedicated.path);
      expect(
        await service.createDedicatedLaunchShortcut(),
        r'C:\Desktop\FlSteamLua Steam.lnk',
      );
      expect(service.installed.installed, isTrue);
      expect(service.installed.entryState, InjectionEntryState.external);
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).exists(),
        isFalse,
      );
      expect(
        await File(p.join(dedicated.path, 'OpenSteamTool.dll')).exists(),
        isTrue,
      );
      expect(
        await File(p.join(dedicated.path, 'opensteamtool', 'state.toml'))
            .exists(),
        isTrue,
      );
      expect(
        await File(
          p.join(dedicated.path, 'cloud_redirect', 'storage', 'save.bin'),
        ).exists(),
        isTrue,
      );
      final luaPaths =
          KernelConfig(dedicated.path).readSync()['lua']['paths'] as List;
      expect(luaPaths, contains(p.join(steam.path, 'config', 'lua')));
      expect(
        KernelConfig(dedicated.path).readSync()['cloud']['library'],
        'cloud_redirect.dll',
      );
      expect(
        KernelConfig(dedicated.path).readSync()['diversion']['enabled'],
        isTrue,
      );

      await File(p.join(steam.path, 'opensteamtool', 'stale.toml'))
          .create(recursive: true);
      await File(p.join(steam.path, 'opensteamtool.toml'))
          .writeAsString('[stale]\nvalue = true\n');
      await service.setInstallMode(KernelInstallMode.steamDirectory);
      expect(service.installMode, KernelInstallMode.steamDirectory);
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).exists(),
        isTrue,
      );
      expect(
        await File(p.join(dedicated.path, 'OpenSteamTool.dll')).exists(),
        isFalse,
      );
      expect(
        KernelConfig(steam.path).readSync()['diversion']['enabled'],
        isFalse,
      );
      expect(
        await File(p.join(steam.path, 'opensteamtool', 'stale.toml')).exists(),
        isFalse,
      );
      final migrationBackups = Directory(
        paths.file(p.join('backups', 'kernel-install-mode')),
      );
      final backup = await migrationBackups
          .list()
          .where((entry) => entry is Directory)
          .cast<Directory>()
          .single;
      expect(
        await File(p.join(backup.path, 'opensteamtool', 'stale.toml')).exists(),
        isTrue,
      );
    },
  );

  test(
    'repository source defaults to huanyuejue and accepts maintained switches',
    () async {
      expect(service.repositorySlug, 'huanyuejue/OpenSteamTool');

      await service.setRepository(kernelMaintainedRepository);

      expect(service.repositorySlug, kernelMaintainedRepository);
    },
  );

  test(
    'imports content-addressed local packages and reloads metadata',
    () async {
      final package = await importFull('first.zip', 'v1');
      expect(package.id, startsWith('local-'));
      expect(service.isCached(package), isTrue);
      expect(package.sha256Digest, hasLength(64));
      await service.loadLocal();
      expect(service.packages.single.id, package.id);
      expect(service.packages.single.displayName, 'first');
      expect(service.isCached(service.packages.single), isTrue);
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).exists(),
        isFalse,
      );
    },
  );

  test('rejects package without known DLL and unsafe ZIP paths', () async {
    final unrelated = await zip('unrelated.zip', {'readme.txt': 'text'});
    await expectLater(service.importLocal(unrelated), throwsFormatException);
    final traversal = await zip('traversal.zip', {
      '../OpenSteamTool.dll': 'bad',
    });
    await expectLater(service.importLocal(traversal), throwsFormatException);
    final rooted = await zip('rooted.zip', {'C:/OpenSteamTool.dll': 'bad'});
    await expectLater(service.importLocal(rooted), throwsFormatException);
    expect(service.packages, isEmpty);
  });

  test('rejects ambiguous duplicate known DLL filenames', () async {
    final archive = await zip('duplicates.zip', {
      'a/OpenSteamTool.dll': 'one',
      'b/opensteamtool.dll': 'two',
    });
    await expectLater(service.importLocal(archive), throwsFormatException);
  });

  test('switches known DLLs with one primary entry and backup entry', () async {
    final package = await importFull('full.zip', 'v1');
    final result = await service.switchTo(package);
    expect(result.success, isTrue);
    expect(result.backupId, isNotNull);
    expect(service.activePackageId, package.id);
    expect(service.installed.installed, isTrue);
    expect(service.installed.enabled, isTrue);
    expect(service.installed.entryState, InjectionEntryState.active);
    expect(service.installed.injectionEntry, InjectionEntry.dwmapi);
    expect(service.installed.availableInjectionEntries, [
      InjectionEntry.dwmapi,
      InjectionEntry.version,
      InjectionEntry.xinput1_4,
    ]);
    expect(service.installed.backupEntryEnabled, isTrue);
    expect(await File(p.join(steam.path, 'xinput1_4.dll')).exists(), isTrue);
    expect(await File(p.join(steam.path, 'version.dll')).exists(), isFalse);
    expect(
      await File(p.join(steam.path, 'version.dll.disabled')).readAsString(),
      'version-v1',
    );
    expect(await File(p.join(steam.path, 'README.md')).exists(), isFalse);
    await service.setInjectionEntry(InjectionEntry.version);
    expect(service.installed.entryState, InjectionEntryState.active);
    expect(service.installed.injectionEntry, InjectionEntry.version);
    expect(service.installed.backupEntryEnabled, isTrue);
    expect(await File(p.join(steam.path, 'version.dll')).exists(), isTrue);
    expect(await File(p.join(steam.path, 'xinput1_4.dll')).exists(), isTrue);
    expect(
      await File(p.join(steam.path, 'dwmapi.dll.disabled')).readAsString(),
      'dwm-v1',
    );
  });

  test('only exposes injection entries present in the package', () async {
    final package = await service.importLocal(
      await zip('primary-only.zip', {
        'Release/OpenSteamTool.dll': 'core',
        'Release/dwmapi.dll': 'dwm',
      }),
    );
    expect((await service.switchTo(package)).success, isTrue);
    expect(service.installed.availableInjectionEntries, [
      InjectionEntry.dwmapi,
    ]);
    expect(service.installed.injectionEntry, InjectionEntry.dwmapi);
    expect(service.installed.backupEntryEnabled, isFalse);
    expect(service.installed.entryState, InjectionEntryState.active);
    expect(await File(p.join(steam.path, 'version.dll')).exists(), isFalse);
    expect(await File(p.join(steam.path, 'xinput1_4.dll')).exists(), isFalse);
  });

  test(
    'backup entry toggles independently and can be the only entry',
    () async {
      final package = await importFull('full.zip', 'v1');
      await service.switchTo(package);
      await service.setBackupEntryEnabled(false);
      expect(service.installed.injectionEntry, InjectionEntry.dwmapi);
      expect(service.installed.backupEntryEnabled, isFalse);
      expect(service.installed.entryState, InjectionEntryState.active);
      expect(await File(p.join(steam.path, 'dwmapi.dll')).exists(), isTrue);
      expect(await File(p.join(steam.path, 'xinput1_4.dll')).exists(), isFalse);
      expect(
        await File(p.join(steam.path, 'xinput1_4.dll.disabled')).exists(),
        isTrue,
      );
      await service.setBackupEntryEnabled(true);
      expect(service.installed.backupEntryEnabled, isTrue);
      expect(await File(p.join(steam.path, 'xinput1_4.dll')).exists(), isTrue);

      final backupOnly = await service.importLocal(
        await zip('backup-only.zip', {
          'Release/OpenSteamTool.dll': 'core',
          'Release/xinput1_4.dll': 'backup',
        }),
      );
      expect((await service.switchTo(backupOnly)).success, isTrue);
      expect(service.installed.availableInjectionEntries, [
        InjectionEntry.xinput1_4,
      ]);
      expect(service.installed.injectionEntry, isNull);
      expect(service.installed.backupEntryEnabled, isTrue);
      expect(service.installed.entryState, InjectionEntryState.active);
      expect(service.installed.enabled, isTrue);
      expect(await service.setEnabled(false), 2);
      expect(await service.setEnabled(true), 2);
      expect(service.installed.entryState, InjectionEntryState.active);
    },
  );

  test('reports conflicting primary entries and resolves to one', () async {
    await File(p.join(steam.path, 'OpenSteamTool.dll')).writeAsString('core');
    await File(p.join(steam.path, 'dwmapi.dll')).writeAsString('dwm');
    await File(p.join(steam.path, 'version.dll')).writeAsString('version');
    await File(p.join(steam.path, 'xinput1_4.dll')).writeAsString('backup');
    await service.loadLocal();

    expect(service.installed.availableInjectionEntries, [
      InjectionEntry.dwmapi,
      InjectionEntry.version,
      InjectionEntry.xinput1_4,
    ]);
    expect(service.installed.entryState, InjectionEntryState.conflict);
    expect(service.installed.enabled, isFalse);

    await service.setInjectionEntry(InjectionEntry.version);
    expect(service.installed.entryState, InjectionEntryState.active);
    expect(service.installed.injectionEntry, InjectionEntry.version);
    expect(service.installed.backupEntryEnabled, isTrue);
    expect(
      await File(p.join(steam.path, 'dwmapi.dll.disabled')).exists(),
      isTrue,
    );
    expect(await File(p.join(steam.path, 'version.dll')).exists(), isTrue);
    expect(await File(p.join(steam.path, 'xinput1_4.dll')).exists(), isTrue);
  });

  test(
    'switch prepares signatures and backs up conflicting kernel files',
    () async {
      await File(p.join(steam.path, 'steamclient64.dll'))
          .writeAsBytes([1, 2, 3]);
      await File(p.join(steam.path, 'steamui.dll')).writeAsBytes([4, 5, 6]);
      await File(p.join(steam.path, 'OpenSteamTool.dll'))
          .writeAsString('old core');
      await File(p.join(steam.path, 'hid.dll')).writeAsString('steamtools');
      await File(p.join(steam.path, 'winmm.dll')).writeAsString('tb');
      await File(p.join(steam.path, 'wsock32.dll')).writeAsString('keysteam');
      await File(p.join(steam.path, 'GreenLuma_2025.dll'))
          .writeAsString('greenluma');
      final oldBinVersion = File(p.join(steam.path, 'bin', 'version.dll'));
      await oldBinVersion.parent.create(recursive: true);
      await oldBinVersion.writeAsString('old bin entry');
      final package = await importFull('full.zip', 'v1');

      service.dispose();
      service = KernelService(
        paths: paths,
        settings: settings,
        isSteamRunning: () async => false,
        client: MockClient(
          (request) async =>
              http.Response('signature = "${request.url.path}"', 200),
        ),
      );
      await service.loadLocal();

      final result = await service.switchTo(package);
      expect(result.success, isTrue);
      for (final name in [
        'hid.dll',
        'winmm.dll',
        'wsock32.dll',
        'GreenLuma_2025.dll',
        p.join('bin', 'version.dll'),
      ]) {
        expect(await File(p.join(steam.path, name)).exists(), isFalse);
      }
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
        'core-v1',
      );
      final info = await service.detectSteamDllInfo();
      for (final target in [
        ('pattern', 'steamclient', info!.clientSha),
        ('pattern', 'steamui', info.uiSha),
        ('ipc', 'steamclient', info.clientSha),
      ]) {
        final file = File(
          p.join(
            steam.path,
            'opensteamtool',
            target.$1,
            target.$2,
            '${target.$3}.toml',
          ),
        );
        expect(await file.exists(), isTrue);
        expect(await file.length(), greaterThan(0));
      }
      await service.restore(result.backupId!);
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
        'old core',
      );
      expect(
        await File(p.join(steam.path, 'hid.dll')).readAsString(),
        'steamtools',
      );
      expect(await File(p.join(steam.path, 'winmm.dll')).readAsString(), 'tb');
      expect(
        await File(p.join(steam.path, 'wsock32.dll')).readAsString(),
        'keysteam',
      );
      expect(
        await File(p.join(steam.path, 'GreenLuma_2025.dll')).readAsString(),
        'greenluma',
      );
      expect(await oldBinVersion.readAsString(), 'old bin entry');
    },
  );

  test(
    'missing Steam signatures stop installation before kernel files change',
    () async {
      await File(p.join(steam.path, 'steamclient64.dll'))
          .writeAsBytes([1, 2, 3]);
      await File(p.join(steam.path, 'steamui.dll')).writeAsBytes([4, 5, 6]);
      await File(p.join(steam.path, 'hid.dll')).writeAsString('foreign');
      final package = await importFull('full.zip', 'v1');
      service.dispose();
      service = KernelService(
        paths: paths,
        settings: settings,
        isSteamRunning: () async => false,
        client: MockClient((_) async => http.Response('missing', 404)),
        localTomlBuilderRunner:
            ({required steamPath, configRoot, onEvent}) async {
              return const LocalTomlBuildReport(
                clientSha: 'client',
                uiSha: 'ui',
                components: [],
              );
            },
      );
      await service.loadLocal();

      await expectLater(service.switchTo(package), throwsStateError);
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).exists(),
        isFalse,
      );
      expect(
        await File(p.join(steam.path, 'hid.dll')).readAsString(),
        'foreign',
      );
    },
  );

  test('detects and toggles the bin/dwmapi injection entry', () async {
    final bin = await Directory(p.join(steam.path, 'bin')).create();
    await File(p.join(steam.path, 'OpenSteamTool.dll')).writeAsString('core');
    await File(p.join(steam.path, 'xinput1_4.dll')).writeAsString('side');
    await File(p.join(bin.path, 'dwmapi.dll')).writeAsString('entry');
    await service.loadLocal();

    expect(service.installed.installed, isTrue);
    expect(service.installed.enabled, isTrue);
    expect(service.installed.entryState, InjectionEntryState.active);
    expect(service.installed.injectionEntry, InjectionEntry.dwmapi);
    expect(service.installed.availableInjectionEntries, [
      InjectionEntry.dwmapi,
      InjectionEntry.xinput1_4,
    ]);
    expect(service.installed.backupEntryEnabled, isTrue);
    expect(service.installed.files, contains(p.join('bin', 'dwmapi.dll')));

    await service.setEnabled(false);
    expect(
      await File(p.join(steam.path, 'OpenSteamTool.dll.off')).exists(),
      isTrue,
    );
    expect(
      await File(p.join(steam.path, 'bin', 'dwmapi.dll.off')).exists(),
      isTrue,
    );
    expect(
      await File(p.join(steam.path, 'xinput1_4.dll.off')).exists(),
      isTrue,
    );

    await service.setEnabled(true);
    expect(
      await File(p.join(steam.path, 'bin', 'dwmapi.dll')).exists(),
      isTrue,
    );
    expect(await File(p.join(steam.path, 'xinput1_4.dll')).exists(), isTrue);
    expect(service.installed.entryState, InjectionEntryState.active);
    expect(service.installed.injectionEntry, InjectionEntry.dwmapi);
  });

  test(
    'failed mid-switch restores complete preimage and old active package',
    () async {
      final initial = await importFull('old.zip', 'old');
      expect((await service.switchTo(initial)).success, isTrue);
      await File(p.join(steam.path, 'xinput1_4.dll')).delete();
      final replacement = await importFull('new.zip', 'new');
      service.dispose();
      var writes = 0;
      service = KernelService(
        paths: paths,
        settings: settings,
        isSteamRunning: () async => false,
        fileWriter: (file, bytes) async {
          writes++;
          await file.writeAsBytes(bytes);
          if (writes == 2) {
            throw const FileSystemException('Injected locked file');
          }
        },
      );
      await service.loadLocal();
      final result = await service.switchTo(replacement);
      expect(result.success, isFalse);
      expect(result.rollbackSucceeded, isTrue);
      expect(service.activePackageId, initial.id);
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
        'core-old',
      );
      expect(
        await File(p.join(steam.path, 'dwmapi.dll')).readAsString(),
        'dwm-old',
      );
      expect(await File(p.join(steam.path, 'xinput1_4.dll')).exists(), isFalse);
      await service.loadLocal();
      expect(service.activePackageId, initial.id);
    },
  );

  test('active cached package cannot be deleted', () async {
    final active = await importFull('active.zip', 'one');
    await service.switchTo(active);
    await expectLater(service.deletePackage(active), throwsStateError);
    expect(service.isCached(active), isTrue);
    final inactive = await importFull('inactive.zip', 'two');
    await service.deletePackage(inactive);
    expect(service.isCached(inactive), isFalse);
    expect(service.packages.map((p) => p.id), [active.id]);
  });

  test(
    'uninstall preserves unrelated files and can restore snapshot',
    () async {
      final active = await importFull('active.zip', 'one');
      await service.switchTo(active);
      final config = File(p.join(steam.path, 'steam.cfg'));
      await config.writeAsString('user configuration');
      final lua = File(p.join(steam.path, 'config', 'lua', '440.lua'));
      await lua.parent.create(recursive: true);
      await lua.writeAsString('addappid(440)');
      final orphan = File(p.join(steam.path, 'bin', 'dwmapi.dll'));
      await orphan.parent.create(recursive: true);
      await orphan.writeAsString('old orphan');
      final preview = await service.previewUninstall();
      expect(preview, contains(p.join('bin', 'dwmapi.dll')));
      final backupId = await service.uninstall();
      expect(service.installed.installed, isFalse);
      expect(service.activePackageId, isNull);
      expect(await config.readAsString(), 'user configuration');
      expect(await lua.readAsString(), 'addappid(440)');
      expect(await orphan.exists(), isFalse);
      expect((await service.restore(backupId)).success, isTrue);
      expect(service.activePackageId, active.id);
      expect(await orphan.readAsString(), 'old orphan');
    },
  );

  test('disable and enable preserve chosen version entry', () async {
    final package = await importFull('full.zip', 'one');
    await service.switchTo(package);
    await service.setInjectionEntry(InjectionEntry.version);
    expect(await service.setEnabled(false), 3);
    expect(service.installed.enabled, isFalse);
    expect(await File(p.join(steam.path, 'version.dll.off')).exists(), isTrue);
    expect(await service.setEnabled(true), 3);
    expect(service.installed.enabled, isTrue);
    expect(service.installed.entryState, InjectionEntryState.active);
    expect(service.installed.injectionEntry, InjectionEntry.version);
    expect(service.installed.backupEntryEnabled, isTrue);
  });

  test(
    'disable turns off every active injection entry and enable normalizes',
    () async {
      final package = await importFull('full.zip', 'one');
      await service.switchTo(package);
      await service.setInjectionEntry(InjectionEntry.version);
      await File(p.join(steam.path, 'dwmapi.dll.disabled'))
          .rename(p.join(steam.path, 'dwmapi.dll'));

      expect(await service.setEnabled(false), 4);
      expect(
        await File(p.join(steam.path, 'version.dll.off')).exists(),
        isTrue,
      );
      expect(await File(p.join(steam.path, 'dwmapi.dll.off')).exists(), isTrue);
      expect(service.installed.enabled, isFalse);

      expect(await service.setEnabled(true), 3);
      expect(await File(p.join(steam.path, 'version.dll')).exists(), isTrue);
      expect(await File(p.join(steam.path, 'xinput1_4.dll')).exists(), isTrue);
      expect(
        await File(p.join(steam.path, 'dwmapi.dll.disabled')).exists(),
        isTrue,
      );
      expect(service.installed.entryState, InjectionEntryState.active);
      expect(service.installed.injectionEntry, InjectionEntry.version);
    },
  );

  test('refuses file mutations while Steam is running', () async {
    final package = await importFull('full.zip', 'one');
    service.dispose();
    service = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => true,
    );
    await service.loadLocal();
    await expectLater(
      service.switchTo(package),
      throwsA(isA<SteamRunningException>()),
    );
    expect(
      await File(p.join(steam.path, 'OpenSteamTool.dll')).exists(),
      isFalse,
    );
  });

  test(
    'foreign cleanup only accepts detected filenames and backs up them',
    () async {
      await File(p.join(steam.path, 'hid.dll')).writeAsString('foreign');
      await File(p.join(steam.path, 'steam.cfg')).writeAsString('keep');
      expect((await service.scanForeignKernels()).single.owner, 'SteamTools');
      await expectLater(
        service.cleanupForeign(['../steam.cfg']),
        throwsArgumentError,
      );
      final result = await service.cleanupForeign(['hid.dll']);
      expect(result.removed, ['hid.dll']);
      expect(result.failed, isEmpty);
      expect(
        await File(p.join(steam.path, 'steam.cfg')).readAsString(),
        'keep',
      );
      expect(
        await File(
          p.join(service.repositoryRoot, 'backup', result.backupId, 'hid.dll'),
        ).readAsString(),
        'foreign',
      );
    },
  );

  test(
    'residual scan covers known folders, files, severity, and backup cleanup',
    () async {
      final openSteamTool = Directory(
        p.join(steam.path, 'opensteamtool', 'pattern'),
      );
      await openSteamTool.create(recursive: true);
      final nested = File(p.join(openSteamTool.path, 'steamclient.toml'));
      await nested.writeAsString('toml-data');
      final steamTools = Directory(p.join(steam.path, 'stplug-in'));
      await steamTools.create();
      await File(p.join(steamTools.path, '440.lua')).writeAsString('lua');
      await File(p.join(steam.path, 'midimap.dll')).writeAsString('midimap');
      await File(p.join(steam.path, 'GreenLuma_2025.dll'))
          .writeAsString('greenluma');
      await File(p.join(steam.path, 'opensteamtool.toml'))
          .writeAsString('config');
      final config = File(p.join(steam.path, 'steam.cfg'));
      await config.writeAsString('steam-config');

      final scan = await service.scanResiduals();
      expect(
        scan.items.map((item) => item.relativePath),
        containsAll([
          'opensteamtool',
          'stplug-in',
          'midimap.dll',
          'GreenLuma_2025.dll',
          'opensteamtool.toml',
          'steam.cfg',
        ]),
      );
      final toml = scan.items.singleWhere(
        (item) => item.relativePath == 'opensteamtool.toml',
      );
      expect(toml.canClean, isFalse);
      final openSteamToolItem = scan.items.singleWhere(
        (item) => item.relativePath == 'opensteamtool',
      );
      expect(openSteamToolItem.isDirectory, isTrue);
      expect(openSteamToolItem.fileCount, 1);
      expect(openSteamToolItem.sizeBytes, greaterThan(0));
      expect(openSteamToolItem.severity, KernelResidualSeverity.warning);

      final plan = service.createResidualCleanupPlan([
        openSteamToolItem.id,
        scan.items.singleWhere((item) => item.relativePath == 'steam.cfg').id,
        toml.id,
      ]);
      expect(plan.items, hasLength(2));
      final result = await service.executeResidualCleanup(plan);
      expect(result.success, isTrue);
      expect(result.deletedCount, 2);
      expect(
        await Directory(p.join(steam.path, 'opensteamtool')).exists(),
        isFalse,
      );
      expect(await config.exists(), isFalse);
      expect(
        await File(p.join(steam.path, 'opensteamtool.toml')).readAsString(),
        'config',
      );
      expect(
        await File(
          p.join(
            result.backupRoot,
            'opensteamtool',
            'pattern',
            'steamclient.toml',
          ),
        ).readAsString(),
        'toml-data',
      );
      expect(
        await File(p.join(result.backupRoot, 'steam.cfg')).readAsString(),
        'steam-config',
      );
    },
  );

  test(
    'detects Steam DLL fingerprints and fetches previewed signatures',
    () async {
      await File(p.join(steam.path, 'steamclient64.dll'))
          .writeAsBytes([1, 2, 3]);
      await File(p.join(steam.path, 'steamui.dll')).writeAsBytes([4, 5, 6]);
      final packageDir = Directory(p.join(steam.path, 'package'));
      await packageDir.create();
      await File(p.join(packageDir.path, 'steam_client_win64.manifest'))
          .writeAsString('"version" "123456"');
      service.dispose();
      service = KernelService(
        paths: paths,
        settings: settings,
        isSteamRunning: () async => false,
        client: MockClient(
          (_) async => http.Response('signature = "fixture"', 200),
        ),
      );
      await service.loadLocal();

      final info = await service.detectSteamDllInfo();
      expect(info, isNotNull);
      expect(info!.buildId, '123456');
      expect(info.clientSha, hasLength(64));
      expect(info.uiSha, hasLength(64));
      final results = await service.fetchTomlFiles(info: info);
      expect(results, hasLength(3));
      expect(results.every((result) => result.success), isTrue);
      expect(
        await File(
          p.join(
            steam.path,
            'opensteamtool',
            'pattern',
            'steamclient',
            '${info.clientSha}.toml',
          ),
        ).exists(),
        isTrue,
      );
    },
  );

  test('kernel update check exposes the newest repository package', () async {
    await settings.set('kernelRepository', kernelMaintainedRepository);
    service.dispose();
    service = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => false,
      client: MockClient((request) async {
        if (request.url.path == '/api/v5/repos/LoyDgIk/OpenSteamTool') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'full_name': kernelMaintainedRepository,
                'fork': true,
                'parent': {'full_name': kernelCommunityRepository},
                'default_branch': 'main',
                'archived': false,
                'pushed_at': '2026-11-02T00:00:00Z',
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode([
            {
              'tag_name': 'v2.0.0',
              'draft': false,
              'body': 'Important update announcement',
              'published_at': '2026-11-01T00:00:00Z',
              'assets': [
                {
                  'name': 'OpenSteamTool-Release.zip',
                  'size': 100,
                  'browser_download_url':
                      '$kernelMaintainedRepository/releases/download/v2.0.0/OpenSteamTool-Release.zip',
                },
              ],
            },
          ]),
          200,
        );
      }),
    );
    final update = await service.checkForUpdate();
    expect(update, isNotNull);
    expect(update!.package.version, 'v2.0.0');
    expect(update.package.releaseNotes, 'Important update announcement');
    expect(update.hasUpdate, isTrue);
    expect(service.updateInfo?.package.id, update.package.id);
  });

  test('release refresh selects repository ZIP and retains local cache', () async {
    await settings.set('kernelRepository', kernelMaintainedRepository);
    final local = await importFull('local.zip', 'one');
    service.dispose();
    service = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => false,
      client: MockClient((request) async {
        expect(request.url.host, 'gitee.com');
        if (request.url.path == '/api/v5/repos/LoyDgIk/OpenSteamTool') {
          return http.Response(
            jsonEncode({
              'full_name': kernelMaintainedRepository,
              'fork': true,
              'parent': {'full_name': kernelCommunityRepository},
              'default_branch': 'main',
              'archived': false,
              'pushed_at': '2026-11-02T00:00:00Z',
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode([
            {
              'tag_name': 'v2.0.0',
              'draft': false,
              'published_at': '2026-11-01T00:00:00Z',
              'assets': [
                {
                  'name': 'OpenSteamTool-Release.zip',
                  'size': 123,
                  'browser_download_url':
                      '$kernelMaintainedRepository/releases/download/v2.0.0/OpenSteamTool-Release.zip',
                },
              ],
            },
            {'tag_name': 'draft', 'draft': true, 'assets': <Object?>[]},
            {'tag_name': 'source-only', 'draft': false, 'assets': <Object?>[]},
          ]),
          200,
        );
      }),
    );
    await service.refresh();
    expect(service.repositoryInfo?.fork, isTrue);
    expect(service.repositoryInfo?.parent, kernelCommunityRepository);
    expect(service.packages.length, 2);
    expect(service.packages.first.id, local.id);
    expect(service.packages.last.version, 'v2.0.0');
  });

  test('local kernel mode never checks repository updates', () async {
    service.dispose();
    await settings.set('kernelSourceMode', 'local');
    service = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => false,
      client: MockClient((request) async {
        throw StateError('network must not be used in local mode');
      }),
    );
    final local = await importFull('local-only.zip', 'local');
    final packages = await service.refresh();
    expect(packages.single.id, local.id);
    expect(await service.checkForUpdate(), isNull);
    expect(service.repositoryInfo, isNull);
  });

  test('same version on Gitee and GitHub uses separate kernel caches', () async {
    await settings.set('kernelRepository', kernelMaintainedRepository);
    final giteeZip = await File(
      await zip('gitee.zip', {'OpenSteamTool.dll': 'gitee'}),
    ).readAsBytes();
    final githubZip = await File(
      await zip('github.zip', {'OpenSteamTool.dll': 'github'}),
    ).readAsBytes();
    service.dispose();
    final downloads = <String>[];
    service = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => false,
      client: MockClient((request) async {
        final gitee = request.url.host == 'gitee.com';
        final root = gitee
            ? kernelMaintainedRepository
            : 'https://github.com/$kernelCommunityRepository';
        if (request.url.path.contains('/releases/download/')) {
          downloads.add(request.url.host);
          return http.Response.bytes(gitee ? giteeZip : githubZip, 200);
        }
        if (!request.url.path.endsWith('/releases')) {
          return http.Response('{"default_branch":"main"}', 200);
        }
        return http.Response(
          jsonEncode([
            {
              'tag_name': 'v2.0.0',
              'assets': [
                {
                  'name': 'v2.0.0.zip',
                  'browser_download_url': '$root/archive/refs/tags/v2.0.0.zip',
                },
                {
                  'name': 'OpenSteamTool-Source.zip',
                  'browser_download_url':
                      '$root/releases/download/v2.0.0/OpenSteamTool-Source.zip',
                },
                {
                  'name': 'OpenSteamTool.zip',
                  'browser_download_url':
                      '$root/releases/download/v2.0.0/OpenSteamTool.zip',
                },
              ],
            },
          ]),
          200,
        );
      }),
    );
    final gitee = (await service.refresh()).single;
    expect(gitee.downloadUrl, endsWith('/OpenSteamTool.zip'));
    final first = await service.download(gitee);
    await service.setRepository(kernelCommunityRepository);
    final github = (await service.refresh()).single;
    expect(github.id, isNot(gitee.id));
    expect(service.isCached(github), isFalse);
    final second = await service.download(github);
    expect(first.zipPath, isNot(second.zipPath));
    expect(downloads, ['gitee.com', 'github.com']);
    expect(await File(first.zipPath!).readAsBytes(), giteeZip);
    expect(await File(second.zipPath!).readAsBytes(), githubZip);
    await service.setRepository(kernelMaintainedRepository);
    expect(service.isCached((await service.refresh()).single), isTrue);
  });

  test('Gitee TOML repository writes a direct raw URL', () async {
    await service.saveTomlChannelSettings(
      const KernelTomlChannelSettings(
        repository: 'https://gitee.com/example/steam-monitor.git',
        channel: 'main',
        mode: KernelTomlChannelMode.directory,
      ),
    );
    expect(
      service.tomlChannelSettings.urlTemplate,
      'https://gitee.com/example/steam-monitor/raw/main/{channel}/{component}/{sha256}.toml',
    );
    expect(
      await File(p.join(steam.path, 'opensteamtool.toml')).readAsString(),
      contains(service.tomlChannelSettings.urlTemplate),
    );
  });

  test(
    'custom manifest settings bridge through Lua and convert JSON',
    () async {
      service.dispose();
      service = KernelService(
        paths: paths,
        settings: settings,
        isSteamRunning: () async => false,
        client: MockClient((request) async {
          expect(request.url.toString(), 'https://manifest.test/440/1/22');
          expect(request.headers['X-Test'], 'yes');
          return http.Response('{"content":"123456"}', 200);
        }),
      );
      await service.saveManifestSettings(
        const KernelManifestSettings(
          mode: KernelManifestMode.custom,
          provider: '20770407',
          customUrl: 'https://manifest.test/{appId}/{depotId}/{gid}',
          customHeader: 'X-Test: yes',
          format: KernelManifestFormat.jsonContent,
          failover: false,
        ),
      );
      final toml = await File(p.join(steam.path, 'opensteamtool.toml'))
          .readAsString();
      expect(toml, contains("url = '20770407'"));
      final bridge = await File(
        p.join(steam.path, 'config', 'lua', 'flsteamlua_manifest.lua'),
      ).readAsString();
      expect(bridge, contains('fetch_manifest_code_ex'));
      expect(bridge, contains('127.0.0.1:47831'));
      await service.saveTomlChannelSettings(
        const KernelTomlChannelSettings(
          repository: 'owner/steam-monitor',
          channel: 'channel-a',
          mode: KernelTomlChannelMode.directory,
        ),
      );
      expect(service.tomlChannelSettings.repository, 'owner/steam-monitor');
      expect(service.tomlChannelSettings.channel, 'channel-a');
      expect(service.tomlChannelSettings.mode, KernelTomlChannelMode.directory);
      final code = await service.fetchManifestCode(
        appId: 440,
        depotId: 1,
        gid: '22',
      );
      expect(code, '123456');
    },
  );

  test('Steam data channel defaults to the maintained core source', () {
    expect(service.tomlChannelSettings.repository, kernelDefaultTomlRepository);
    expect(service.tomlChannelSettings.channel, 'main');
    expect(service.tomlChannelSettings.mode, KernelTomlChannelMode.directory);
  });

  test('channel selection writes the automatic core URL without removing other remote options', () async {
    final file = File(p.join(steam.path, 'opensteamtool.toml'));
    await file.writeAsString('[remote]\norder = "github-first" # keep\n');
    await service.saveTomlChannelSettings(
      const KernelTomlChannelSettings(
        repository: 'huanyuejue/steam-monitor',
        channel: 'main',
        mode: KernelTomlChannelMode.directory,
      ),
    );
    final source = await file.readAsString();
    expect(source, contains('order = "github-first" # keep'));
    expect(source, contains('main/{channel}/{component}/{sha256}.toml'));
  });

  test(
    'manifest editing preserves timeouts and built-in fallback uses the GID',
    () async {
      final file = File(p.join(steam.path, 'opensteamtool.toml'));
      await file.writeAsString(
        '[manifest]\ntimeout_recv_ms = 4321 # keep\nurl = "wudrm"\n',
      );
      service.dispose();
      service = KernelService(
        paths: paths,
        settings: settings,
        client: MockClient((request) async {
          expect(
            request.url.toString(),
            'https://manifest.manifestdex.com/9876543210987654321',
          );
          return http.Response('12345', 200);
        }),
      );
      await service.saveManifestSettings(
        const KernelManifestSettings(provider: 'manifestdex', failover: false),
      );
      expect(
        await file.readAsString(),
        contains('timeout_recv_ms = 4321 # keep'),
      );
      expect(
        await service.fetchManifestCode(
          appId: 440,
          depotId: 441,
          gid: '9876543210987654321',
        ),
        '12345',
      );
    },
  );

  test('missing entry is not reported as enabled', () async {
    await File(p.join(steam.path, 'OpenSteamTool.dll'))
        .writeAsString('fixture');
    await service.loadLocal();
    expect(service.installed.entryState, InjectionEntryState.none);
    expect(service.installed.enabled, isFalse);
    expect(service.installed.injectionEntry, isNull);
    expect(service.installed.availableInjectionEntries, isEmpty);
  });

  test('local TOML build delegates only after Steam is stopped', () async {
    service.dispose();
    var eventDelivered = false;
    service = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => false,
      client: MockClient((_) async => http.Response('', 500)),
      localTomlBuilderRunner:
          ({required steamPath, configRoot, onEvent}) async {
            expect(steamPath, steam.path);
            onEvent?.call(
              const LocalTomlBuildEvent(
                kind: LocalTomlBuildEventKind.completed,
                resolved: 1,
                total: 3,
              ),
            );
            return const LocalTomlBuildReport(
              clientSha: 'client',
              uiSha: 'ui',
              components: [
                LocalTomlComponentResult(
                  component: 'ipc/steamclient',
                  success: true,
                  written: true,
                  resolved: 1,
                  total: 1,
                ),
              ],
            );
          },
    );
    final report = await service.buildLocalTomlFiles(
      onEvent: (event) {
        eventDelivered = event.kind == LocalTomlBuildEventKind.completed;
      },
    );
    expect(report.writtenCount, 1);
    expect(eventDelivered, isTrue);
  });

  test(
    'local manifest proxy resolves request codes from content sources',
    () async {
      service.dispose();
      service = KernelService(
        paths: paths,
        settings: settings,
        isSteamRunning: () async => false,
        manifestCodeSources: () => const [
          ContentSourceDefinition(
            id: 'script:request-codes',
            name: 'Request codes',
            kind: ContentSourceKind.query,
            capabilities: {ContentCapability.manifestRequestCodes},
          ),
        ],
        resolveManifestRequestCode:
            ({
              required sourceId,
              required appId,
              required depotId,
              required gid,
            }) async {
              expect(sourceId, 'script:request-codes');
              expect(appId, 440);
              expect(depotId, 123);
              expect(gid, '456');
              return '987654321';
            },
      );
      await service.saveManifestSettings(
        const KernelManifestSettings(
          mode: KernelManifestMode.localProxy,
          provider: '20770407',
          failover: false,
          sourceIds: ['script:request-codes'],
        ),
      );
      final client = HttpClient();
      try {
        final request = await client.getUrl(
          Uri.parse('http://127.0.0.1:47831/manifest/440/123/456'),
        );
        final response = await request.close();
        expect(response.statusCode, HttpStatus.ok);
        expect(await utf8.decodeStream(response), '987654321');
      } finally {
        client.close(force: true);
      }
    },
  );

  test(
    'Gitee uses its API by default and falls back to the page when limited',
    () async {
      await settings.set('kernelRepository', kernelMaintainedRepository);
      service.dispose();
      final requested = <Uri>[];
      service = KernelService(
        paths: paths,
        settings: settings,
        isSteamRunning: () async => false,
        client: MockClient((request) async {
          requested.add(request.url);
          if (request.url.path == '/LoyDgIk/OpenSteamTool/releases') {
            return http.Response(
              '''
<div class="releases-layout">
  <div class="release-tag-item" data-tag="v1.5.5.5">
    <a class="title" href="/LoyDgIk/OpenSteamTool/releases/tag/v1.5.5.5">
      OpenSteamTool v1.5.5.5
    </a>
    <textarea>Important update announcement</textarea>
    <div class="releases-download-list">
      <div class="item">
        <a href="/LoyDgIk/OpenSteamTool/releases/download/v1.5.5.5/OpenSteamTool-1.5.5.5-Release.zip">
          OpenSteamTool-1.5.5.5-Release.zip
        </a>
      </div>
    </div>
  </div>
</div>
''',
              200,
              headers: const {'content-type': 'text/html; charset=utf-8'},
            );
          }
          return http.Response('rate limited', 403);
        }),
      );

      await service.refresh();

      expect(requested, hasLength(2));
      expect(
        requested.first.path,
        '/api/v5/repos/LoyDgIk/OpenSteamTool/releases',
      );
      expect(requested.last.path, '/LoyDgIk/OpenSteamTool/releases');
      expect(service.warnings, isEmpty);
      final package = service.packages.single;
      expect(package.version, 'v1.5.5.5');
      expect(package.releaseNotes, 'Important update announcement');
      expect(
        package.downloadUrl,
        'https://gitee.com/LoyDgIk/OpenSteamTool/releases/download/'
        'v1.5.5.5/OpenSteamTool-1.5.5.5-Release.zip',
      );
    },
  );

  test('setup keeps the configured GitHub repository when pages back up a rate limit', () async {
    const repository = 'Example/CustomKernel';
    await settings.set('kernelRepository', repository);
    service.dispose();
    final requested = <Uri>[];
    service = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => false,
      client: MockClient((request) async {
        requested.add(request.url);
        if (request.url.host == 'api.github.com' &&
            request.url.path == '/repos/$repository/releases/latest') {
          return http.Response(
            '{"message":"API rate limit exceeded"}',
            403,
            headers: {'x-ratelimit-remaining': '0'},
          );
        }
        if (request.url.path == '/$repository/releases/latest') {
          return http.Response(
            '',
            302,
            headers: {'location': '/$repository/releases/tag/1.6.0'},
          );
        }
        if (request.url.path == '/$repository/releases/expanded_assets/1.6.0') {
          return http.Response(
            '''
<a href="/$repository/releases/download/1.6.0/OpenSteamTool-1.6.0-Debug.zip">debug</a>
<a href="/$repository/releases/download/1.6.0/OpenSteamTool-Source.zip">source</a>
<a href="/$repository/releases/download/1.6.0/OpenSteamTool-1.6.0-Release.zip">release</a>
''',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        throw StateError('Unexpected request: ${request.url}');
      }),
    );

    final update = await service.checkLatestForSetup();

    expect(requested.map((uri) => '${uri.host}${uri.path}'), [
      'api.github.com/repos/$repository/releases/latest',
      'github.com/$repository/releases/latest',
      'github.com/$repository/releases/expanded_assets/1.6.0',
    ]);
    expect(update, isNotNull);
    expect(update!.package.version, '1.6.0');
    expect(update.package.repository, repository);
    expect(
      update.package.downloadUrl,
      'https://github.com/$repository/releases/download/'
      '1.6.0/OpenSteamTool-1.6.0-Release.zip',
    );
    expect(service.updateInfo, isNull);
  });

  test(
    'Gitee update selects a newer release ahead of a cached official package',
    () async {
      await settings.set('kernelRepository', kernelMaintainedRepository);
      final oldZip = await File(
        await zip('cached-release.zip', {'OpenSteamTool.dll': 'old core'}),
      ).readAsBytes();
      await File(p.join(steam.path, 'OpenSteamTool.dll')).writeAsBytes([
        255,
        255,
        255,
        255,
        0,
        0,
        0,
        0,
        ...ascii.encode('1.5.5.5'),
        0,
      ]);
      var tags = ['v1.5.5.5'];
      service.dispose();
      service = KernelService(
        paths: paths,
        settings: settings,
        isSteamRunning: () async => false,
        client: MockClient((request) async {
          if (request.url.path.endsWith('.zip')) {
            return http.Response.bytes(oldZip, 200);
          }
          if (request.url.path == '/api/v5/repos/LoyDgIk/OpenSteamTool') {
            return http.Response('{"default_branch":"main"}', 200);
          }
          expect(
            request.url.path,
            '/api/v5/repos/LoyDgIk/OpenSteamTool/releases',
          );
          return http.Response(
            jsonEncode([
              for (final tag in tags)
                {
                  'tag_name': tag,
                  'body': 'Announcement for $tag',
                  'assets': [
                    {
                      'name': 'OpenSteamTool-Release.zip',
                      'browser_download_url':
                          '$kernelMaintainedRepository/releases/download/'
                          '$tag/OpenSteamTool-Release.zip',
                    },
                  ],
                },
            ]),
            200,
          );
        }),
      );
      final old = (await service.refresh()).single;
      final cached = await service.download(old);
      expect(cached.importedAt, isNotNull);
      tags = ['v1.5.5.6', 'v1.5.5.5'];

      final update = await service.checkForUpdate();
      expect(update!.localVersion, '1.5.5.5');
      expect(update.package.version, 'v1.5.5.6');
      expect(update.package.releaseNotes, 'Announcement for v1.5.5.6');
      expect(update.hasUpdate, isTrue);
      expect(service.packages.first.version, 'v1.5.5.6');
      expect(service.isCached(service.packages.last), isTrue);
      expect(await File(cached.zipPath!).readAsBytes(), oldZip);

      // All four components are numeric; an out-of-order feed must not win.
      tags = ['v1.5.5.6', 'v1.5.5.10', 'v1.5.5.5'];
      expect((await service.checkForUpdate())!.package.version, 'v1.5.5.10');
    },
  );

  test(
    'both release transports rate-limited raises explicit rate limit',
    () async {
      final local = await importFull('local.zip', 'one');
      service.dispose();
      service = KernelService(
        paths: paths,
        settings: settings,
        client: MockClient((_) async => http.Response('rate limited', 403)),
      );
      await expectLater(
        service.refresh(),
        throwsA(isA<RepositoryRateLimitedException>()),
      );
      expect(service.packages.single.id, local.id);
      expect(service.warnings, isEmpty);
    },
  );

  test('rejects non-official release URL before network request', () async {
    const package = KernelPackage(
      id: 'foreign',
      version: 'foreign',
      displayName: 'foreign',
      source: KernelSource.official,
      downloadUrl: 'https://example.com/kernel.zip',
    );
    await expectLater(service.download(package), throwsFormatException);
  });
}
