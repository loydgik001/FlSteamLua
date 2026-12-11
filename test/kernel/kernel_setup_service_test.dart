import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/steam_process_actions.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/cloud/cloud_worker.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:fl_steam_lua/features/kernel/kernel_setup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

class _SetupBackend implements KernelSetupBackend {
  final completed = <KernelSetupStep>{};
  final calls = <KernelSetupStep>[];
  KernelSetupStep? failAt;
  KernelSetupStep? ignoreAt;
  bool supports760 = true;
  void Function(KernelSetupStep)? afterStep;

  @override
  Future<KernelSetupSnapshot> inspect() async => KernelSetupSnapshot(
    kernelInstalled: completed.contains(KernelSetupStep.kernelInstall),
    kernelEnabled: completed.contains(KernelSetupStep.kernelEnable),
    cloudInstalled: completed.contains(KernelSetupStep.cloudInstall),
    cloudEnabled: completed.contains(KernelSetupStep.cloudEnable),
    steam760Selected: completed.contains(KernelSetupStep.steam760),
    supportsSteam760:
        supports760 && completed.contains(KernelSetupStep.cloudInstall),
  );

  @override
  Future<void> perform(KernelSetupStep step, {TaskContext? context}) async {
    calls.add(step);
    if (step == failAt) throw StateError('Fixture installation failure');
    if (step != ignoreAt) completed.add(step);
    afterStep?.call(step);
  }
}

class _Kernel extends KernelService {
  _Kernel({required super.paths, required super.settings})
    : super(
        client: MockClient((_) async => throw StateError('Unexpected HTTP')),
      );

  bool failLookup = false;
  bool failSwitch = false;
  int lookups = 0;
  int switches = 0;
  bool hasUpdate = true;
  KernelSourceMode? lookupMode;
  KernelInstallation installation = const KernelInstallation();

  @override
  KernelInstallation get installed => installation;

  @override
  Future<void> refreshInstallation() async {}

  @override
  Future<KernelUpdateInfo?> checkForUpdate({TaskContext? context}) async {
    lookups++;
    lookupMode = sourceMode;
    if (failLookup) throw StateError('Fixture release lookup failed');
    return KernelUpdateInfo(
      localVersion: null,
      package: const KernelPackage(
        id: 'latest',
        version: 'v9.0.0',
        displayName: 'Latest',
        source: KernelSource.official,
      ),
      hasUpdate: hasUpdate,
    );
  }

  @override
  Future<KernelSwitchResult> switchTo(
    KernelPackage package, {
    TaskContext? context,
  }) async {
    switches++;
    if (!failSwitch) {
      installation = const KernelInstallation(installed: true);
    }
    return KernelSwitchResult(success: !failSwitch, message: 'Fixture switch');
  }
}

class _Cloud extends CloudService {
  _Cloud({required super.paths, required super.settings})
    : super(client: MockClient((_) async => http.Response('unexpected', 500)));

  @override
  Future<void> refreshStatus() async {}

  @override
  Future<CloudPluginStatus> inspectPlugin() async =>
      const CloudPluginStatus(installed: false, enabled: false, path: '');
}

void main() {
  test('one-click setup executes sequentially and selects 760 before enabling cloud', () async {
    final backend = _SetupBackend();
    final service = KernelSetupService.withBackend(backend);
    addTearDown(service.dispose);
    final completed = <int>[];
    service.addListener(() => completed.add(service.completedCount));

    await service.runAll();

    expect(backend.calls, KernelSetupStep.values);
    expect(service.complete, isTrue);
    expect(completed, containsAll([1, 2, 3, 4, 5]));
    expect(service.activeStep, isNull);
    expect(service.busy, isFalse);
  });

  test(
    'one-click setup completes with a plugin that does not support 760',
    () async {
      final backend = _SetupBackend()..supports760 = false;
      final service = KernelSetupService.withBackend(backend);
      addTearDown(service.dispose);

      await service.runAll();

      expect(backend.calls, [
        KernelSetupStep.kernelInstall,
        KernelSetupStep.kernelEnable,
        KernelSetupStep.cloudInstall,
        KernelSetupStep.cloudEnable,
      ]);
      expect(service.complete, isTrue);
      expect(service.completedCount, 4);
      expect(service.stepCount, 4);
      expect(
        service.statusOf(KernelSetupStep.steam760),
        KernelSetupStepStatus.skipped,
      );
      expect(service.error, isNull);
      expect(service.snapshot.steam760Selected, isFalse);
    },
  );

  test('installed setup still checks both latest releases and skips completed configuration', () async {
    final backend = _SetupBackend()..completed.addAll(KernelSetupStep.values);
    final service = KernelSetupService.withBackend(backend);
    addTearDown(service.dispose);

    await service.refresh();
    expect(service.complete, isTrue);
    await service.runAll();

    expect(backend.calls, [
      KernelSetupStep.kernelInstall,
      KernelSetupStep.cloudInstall,
    ]);
  });

  test('failed steps stop setup and can be retried without erasing earlier completion', () async {
    final backend = _SetupBackend()..failAt = KernelSetupStep.cloudInstall;
    final service = KernelSetupService.withBackend(backend);
    addTearDown(service.dispose);

    await expectLater(service.runAll(), throwsStateError);
    expect(
      service.statusOf(KernelSetupStep.kernelEnable),
      KernelSetupStepStatus.complete,
    );
    expect(
      service.statusOf(KernelSetupStep.cloudInstall),
      KernelSetupStepStatus.failed,
    );
    expect(backend.calls, isNot(contains(KernelSetupStep.steam760)));
    expect(service.error, isA<StateError>());
    backend.failAt = null;

    await service.runStep(KernelSetupStep.cloudInstall);
    expect(
      service.statusOf(KernelSetupStep.cloudInstall),
      KernelSetupStepStatus.complete,
    );
    expect(service.error, isNull);
  });

  test(
    'an operation returning without installation cannot earn a checkmark',
    () async {
      final backend = _SetupBackend()..ignoreAt = KernelSetupStep.kernelInstall;
      final service = KernelSetupService.withBackend(backend);
      addTearDown(service.dispose);

      await expectLater(service.runAll(), throwsStateError);
      expect(
        service.statusOf(KernelSetupStep.kernelInstall),
        KernelSetupStepStatus.failed,
      );
      expect(service.completedCount, 0);
      expect(backend.calls, [KernelSetupStep.kernelInstall]);
    },
  );

  test(
    'single-step dependencies prevent enabling an unconfigured cloud target',
    () async {
      final backend = _SetupBackend();
      final service = KernelSetupService.withBackend(backend);
      addTearDown(service.dispose);

      expect(service.canRun(KernelSetupStep.kernelInstall), isTrue);
      expect(service.canRun(KernelSetupStep.cloudEnable), isFalse);
      await expectLater(
        service.runStep(KernelSetupStep.cloudEnable),
        throwsStateError,
      );
      expect(backend.calls, isEmpty);
    },
  );

  test(
    'installed and enabled cloud stays complete when 760 is unavailable',
    () async {
      final backend = _SetupBackend()
        ..supports760 = false
        ..completed.addAll([
          KernelSetupStep.kernelInstall,
          KernelSetupStep.kernelEnable,
          KernelSetupStep.cloudInstall,
          KernelSetupStep.cloudEnable,
        ]);
      final service = KernelSetupService.withBackend(backend);
      addTearDown(service.dispose);

      await service.refresh();

      expect(
        service.statusOf(KernelSetupStep.cloudInstall),
        KernelSetupStepStatus.complete,
      );
      expect(
        service.statusOf(KernelSetupStep.cloudEnable),
        KernelSetupStepStatus.complete,
      );
      expect(
        service.statusOf(KernelSetupStep.steam760),
        KernelSetupStepStatus.skipped,
      );
      expect(service.completedCount, 4);
      expect(service.complete, isTrue);
      expect(service.canRun(KernelSetupStep.steam760), isFalse);
      expect(service.canRun(KernelSetupStep.cloudEnable), isTrue);
      expect(backend.calls, isEmpty);
    },
  );

  test(
    'a newly supported 760 provider becomes configurable after refreshing',
    () async {
      final backend = _SetupBackend()
        ..supports760 = false
        ..completed.addAll([
          KernelSetupStep.kernelInstall,
          KernelSetupStep.kernelEnable,
          KernelSetupStep.cloudInstall,
          KernelSetupStep.cloudEnable,
        ]);
      final service = KernelSetupService.withBackend(backend);
      addTearDown(service.dispose);
      await service.refresh();
      expect(service.complete, isTrue);

      backend.supports760 = true;
      await service.refresh();

      expect(service.stepCount, 5);
      expect(service.complete, isFalse);
      expect(service.canRun(KernelSetupStep.steam760), isTrue);
      expect(
        service.statusOf(KernelSetupStep.steam760),
        KernelSetupStepStatus.pending,
      );
    },
  );

  test(
    'an existing non-760 target can enable cloud without changing providers',
    () async {
      final backend = _SetupBackend()
        ..supports760 = false
        ..completed.addAll([
          KernelSetupStep.kernelInstall,
          KernelSetupStep.kernelEnable,
          KernelSetupStep.cloudInstall,
        ]);
      final service = KernelSetupService.withBackend(backend);
      addTearDown(service.dispose);

      await service.runStep(KernelSetupStep.cloudEnable);

      expect(backend.calls, [KernelSetupStep.cloudEnable]);
      expect(
        service.statusOf(KernelSetupStep.cloudEnable),
        KernelSetupStepStatus.complete,
      );
      expect(service.snapshot.steam760Selected, isFalse);
    },
  );

  test(
    'cancellation between steps preserves work and prevents later writes',
    () async {
      final backend = _SetupBackend();
      final service = KernelSetupService.withBackend(backend);
      addTearDown(service.dispose);
      final progress = TaskProgress('setup', 'Setup');
      backend.afterStep = (_) => progress.cancellationRequested = true;

      await expectLater(
        service.runAll(context: TaskContext(progress, () {})),
        throwsA(isA<TaskCancelled>()),
      );
      expect(backend.calls, [KernelSetupStep.kernelInstall]);
      expect(
        service.statusOf(KernelSetupStep.kernelInstall),
        KernelSetupStepStatus.complete,
      );
      expect(service.busy, isFalse);
    },
  );

  group('installed service adapter', () {
    late Directory directory;
    late SettingsStore settings;
    late _Kernel kernel;
    late CloudService cloud;
    late KernelSetupService setup;
    bool running = false;
    int stopCalls = 0;

    setUp(() async {
      final root = await Directory(
        p.join(Directory.current.path, '.temp', 'kernel-setup-test'),
      ).create(recursive: true);
      directory = await root.createTemp();
      final paths = AppPaths(directory.path);
      await paths.initialize();
      settings = SettingsStore(paths);
      kernel = _Kernel(paths: paths, settings: settings);
      cloud = _Cloud(paths: paths, settings: settings);
      running = false;
      stopCalls = 0;
      setup = KernelSetupService(
        kernel: kernel,
        cloud: cloud,
        steam: SteamProcessActions(
          isRunning: () async => running,
          start: () async {},
          stop: () async {
            stopCalls++;
          },
          restart: () async {},
        ),
      );
    });

    tearDown(() async {
      setup.dispose();
      kernel.dispose();
      cloud.dispose();
      settings.dispose();
      await directory.delete(recursive: true);
    });

    test('latest lookup temporarily uses repository mode and restores the local preference', () async {
      await kernel.setSourceMode(KernelSourceMode.local);
      await setup.runStep(KernelSetupStep.kernelInstall);
      expect(kernel.lookupMode, KernelSourceMode.repository);
      expect(kernel.sourceMode, KernelSourceMode.local);
      expect(
        setup.statusOf(KernelSetupStep.kernelInstall),
        KernelSetupStepStatus.complete,
      );
    });

    test('failed latest lookup restores local preference without claiming completion', () async {
      await kernel.setSourceMode(KernelSourceMode.local);
      kernel.failLookup = true;
      await expectLater(
        setup.runStep(KernelSetupStep.kernelInstall),
        throwsStateError,
      );
      expect(kernel.sourceMode, KernelSourceMode.local);
      expect(
        setup.statusOf(KernelSetupStep.kernelInstall),
        KernelSetupStepStatus.failed,
      );
    });

    test('a failed kernel switch result stops the setup', () async {
      kernel.failSwitch = true;
      await expectLater(
        setup.runStep(KernelSetupStep.kernelInstall),
        throwsStateError,
      );
      expect(setup.completedCount, 0);
    });

    test(
      'an installed current version does not need a managed package ID',
      () async {
        kernel.installation = const KernelInstallation(
          installed: true,
          version: 'v9.0.0',
        );
        kernel.hasUpdate = false;
        await setup.runStep(KernelSetupStep.kernelInstall);
        expect(kernel.lookups, 1);
        expect(kernel.switches, 0);
        expect(
          setup.statusOf(KernelSetupStep.kernelInstall),
          KernelSetupStepStatus.complete,
        );
      },
    );

    test('running Steam is reported to the UI without stopping it or looking up releases', () async {
      running = true;
      await expectLater(
        setup.runStep(KernelSetupStep.kernelInstall),
        throwsA(isA<SteamRunningException>()),
      );
      expect(stopCalls, 0);
      expect(kernel.lookups, 0);
    });

    for (final initialProvider in ['folder', 'steam']) {
      test(
        '760 configuration reuses the saved target from $initialProvider without opening a Steam session',
        () async {
          setup.dispose();
          cloud.dispose();
          final steamRoot = await Directory(p.join(directory.path, 'Steam'))
              .create();
          await settings.set('steamPath', steamRoot.path);
          await File(p.join(steamRoot.path, 'cloud_redirect.dll'))
              .writeAsBytes([77, 90]);
          final saveRoot = await Directory(p.join(directory.path, 'saves'))
              .create();
          final save = File(p.join(saveRoot.path, 'save.dat'));
          const saveBytes = [1, 2, 3];
          await save.writeAsBytes(saveBytes);
          final configDirectory = await Directory(
            p.join(directory.path, 'cloud-config'),
          ).create();
          await File(p.join(configDirectory.path, 'config.json')).writeAsString(
            jsonEncode({
              'provider': initialProvider,
              'sync_path': saveRoot.path,
            }),
          );
          cloud = CloudService(
            paths: kernel.paths,
            settings: settings,
            configDirectory: configDirectory.path,
            processReader: () async => [],
            capabilityProbe: (_) async =>
                const CloudPluginCapabilities(steam760: true),
            client: MockClient(
              (_) async => throw StateError('Setup must not connect'),
            ),
          );
          await cloud.refreshStatus();
          final target = await cloud.saveStorage(
            name: 'My 760',
            kind: 'steam760',
            values: {},
          );
          setup = KernelSetupService(
            kernel: kernel,
            cloud: cloud,
            steam: SteamProcessActions(
              isRunning: () async => false,
              start: () async {},
              stop: () async {},
              restart: () async {},
            ),
          );

          await setup.runStep(KernelSetupStep.steam760);
          await setup.runStep(KernelSetupStep.steam760);

          expect(cloud.activeStorageId, target.id);
          expect(cloud.provider, 'steam760');
          expect(
            cloud.savedStorageProfiles.where(
              (profile) => profile.provider == 'steam760',
            ),
            hasLength(1),
          );
          expect(cloud.storage(target.id).name, 'My 760');
          expect(
            cloud.savedStorageProfiles
                .where((profile) => profile.id == 'current')
                .single
                .provider,
            initialProvider,
          );
          expect(cloud.syncPath, saveRoot.path);
          expect(await save.readAsBytes(), saveBytes);
          expect(
            setup.statusOf(KernelSetupStep.steam760),
            KernelSetupStepStatus.complete,
          );
        },
      );
    }

    test('setup accepts a non-760 cloud release without reinstalling it on retry', () async {
      setup.dispose();
      cloud.dispose();
      final steamRoot = await Directory(p.join(directory.path, 'Steam'))
          .create();
      await settings.set('steamPath', steamRoot.path);
      await settings.set('cloudPluginRepository', 'huanyuejue/CloudRedirect');
      await File(p.join(steamRoot.path, 'steam.exe')).writeAsBytes([77, 90]);
      final plugin = File(p.join(steamRoot.path, 'cloud_redirect.dll'));
      const previous = [77, 90, 1];
      const candidate = [77, 90, 2];
      await plugin.writeAsBytes(previous);
      var downloads = 0;
      cloud = CloudService(
        paths: kernel.paths,
        settings: settings,
        configDirectory: p.join(directory.path, 'cloud-config'),
        processReader: () async => [],
        capabilityProbe: (library) async => CloudPluginCapabilities(
          steam760: (await File(library).readAsBytes()).last == 1,
        ),
        client: MockClient((request) async {
          if (request.url.host == 'api.github.com') {
            return http.Response(
              jsonEncode({
                'tag_name': 'v9.0.0',
                'assets': [
                  for (final name in [
                    'cloud_redirect.dll',
                    'cloud_redirect.dll.sha256',
                  ])
                    {
                      'name': name,
                      'browser_download_url':
                          'https://github.com/huanyuejue/CloudRedirect/releases/download/v9.0.0/$name',
                    },
                ],
              }),
              200,
            );
          }
          if (request.url.path.endsWith('.sha256')) {
            return http.Response(
              '${sha256.convert(candidate)}  cloud_redirect.dll',
              200,
            );
          }
          downloads++;
          return http.Response.bytes(candidate, 200);
        }),
      );
      kernel.installation = const KernelInstallation(
        installed: true,
        enabled: true,
      );
      setup = KernelSetupService(
        kernel: kernel,
        cloud: cloud,
        steam: SteamProcessActions(
          isRunning: () async => false,
          start: () async {},
          stop: () async {},
          restart: () async {},
        ),
      );

      await setup.runStep(KernelSetupStep.cloudInstall);
      expect(await plugin.readAsBytes(), candidate);
      expect(cloud.supportsSteam760, isFalse);
      expect(setup.snapshot.cloudVersion, 'v9.0.0');
      expect(
        setup.statusOf(KernelSetupStep.cloudInstall),
        KernelSetupStepStatus.complete,
      );
      await setup.runStep(KernelSetupStep.cloudInstall);
      expect(downloads, 1);
    });
  });
}
