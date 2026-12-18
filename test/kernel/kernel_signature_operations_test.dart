import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/resource_coordinator.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:fl_steam_lua/features/kernel/local_toml_builder.dart';
import 'package:fl_steam_lua/features/library/lua_resources.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory directory;
  late Directory steam;
  late AppPaths paths;
  late SettingsStore settings;
  final kernels = <KernelService>[];
  final clients = <http.Client>[];
  final gates = <Completer<void>>[];

  Future<File> write(String path, String contents) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    return file.writeAsString(contents);
  }

  Completer<void> gate() {
    final value = Completer<void>();
    gates.add(value);
    return value;
  }

  KernelService kernel({
    Future<http.Response> Function(http.Request)? respond,
    LocalTomlBuilderRunner? build,
  }) {
    final client = MockClient(
      respond ?? (_) async => http.Response('missing', 404),
    );
    clients.add(client);
    final value = KernelService(
      paths: paths,
      settings: settings,
      client: client,
      isSteamRunning: () async => false,
      localTomlBuilderRunner: build,
    );
    kernels.add(value);
    return value;
  }

  Future<void> waitForResource(ResourceScope resource) async {
    final coordinator = ResourceCoordinator.shared;
    if (coordinator.hasPending(resource)) return;
    final started = Completer<void>();
    void changed() {
      if (coordinator.hasPending(resource) && !started.isCompleted) {
        started.complete();
      }
    }

    coordinator.addListener(changed);
    try {
      changed();
      await started.future.timeout(const Duration(seconds: 5));
    } finally {
      coordinator.removeListener(changed);
    }
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'kernel-signature-operations-',
    );
    steam = await Directory(p.join(directory.path, 'steam')).create();
    await write(p.join(steam.path, 'steam.exe'), 'fixture');
    await write(p.join(steam.path, 'steamclient64.dll'), 'fixture client');
    await write(p.join(steam.path, 'SteamUI.dll'), 'fixture UI');
    paths = AppPaths(p.join(directory.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', steam.path);
    await settings.set('language', 'en');
  });

  tearDown(() async {
    for (final pending in gates) {
      if (!pending.isCompleted) pending.complete();
    }
    await ResourceCoordinator.shared.idle;
    for (final value in kernels) {
      value.dispose();
    }
    for (final client in clients) {
      client.close();
    }
    kernels.clear();
    clients.clear();
    gates.clear();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  test('signature downloads leave preparation unlocked and reject commits after installation migration', () async {
    final responseReady = Completer<void>();
    final responseGate = gate();
    final service = kernel(
      respond: (_) async {
        if (!responseReady.isCompleted) responseReady.complete();
        await responseGate.future;
        return http.Response('signature = "fixture"', 200);
      },
    );
    final info = (await service.detectSteamDllInfo())!;
    final download = service.fetchTomlFiles(info: info);
    await responseReady.future;

    await service.setInstallMode(KernelInstallMode.dedicatedDirectory);
    expect(responseGate.isCompleted, isFalse);
    responseGate.complete();
    final results = await download;

    expect(results, hasLength(3));
    expect(results.every((result) => !result.success), isTrue);
    expect(
      results.every(
        (result) => result.error!.contains('Installation mode changed'),
      ),
      isTrue,
    );
    expect(
      await Directory(p.join(steam.path, 'opensteamtool')).exists(),
      isFalse,
    );
    expect(
      await Directory(p.join(service.dedicatedRoot, 'opensteamtool')).exists(),
      isFalse,
    );
  });

  test('a signature commit waits for its actual file and rechecks the captured storage root', () async {
    final service = kernel(
      respond: (_) async => http.Response('signature = "fixture"', 200),
    );
    final info = (await service.detectSteamDllInfo())!;
    final file = File(
      p.join(
        steam.path,
        'opensteamtool',
        'pattern',
        'steamclient',
        '${info.clientSha}.toml',
      ),
    );
    final commitGate = gate();
    final blocker = ResourceCoordinator.shared.run([
      ResourceAccess.write(ResourceScope.file(file.path)),
    ], () => commitGate.future);
    final download = service.fetchTomlFiles(info: info);
    final root = p.normalize(p.absolute(steam.path));
    await waitForResource(
      LuaResources.root(Platform.isWindows ? root.toLowerCase() : root),
    );

    expect(await file.exists(), isFalse);
    paths.configureBasePath(p.join(directory.path, 'moved-storage'));
    commitGate.complete();
    await blocker;
    final results = await download;

    expect(results.every((result) => !result.success), isTrue);
    expect(
      results.every(
        (result) => result.error!.contains('Installation mode changed'),
      ),
      isTrue,
    );
    expect(
      await Directory(p.join(steam.path, 'opensteamtool')).exists(),
      isFalse,
    );
  });

  test('a local builder keeps its output resources until the worker completes and allows another AppID', () async {
    final workerStarted = Completer<void>();
    final workerGate = gate();
    final service = kernel(
      build: ({required steamPath, configRoot, onEvent}) async {
        workerStarted.complete();
        await workerGate.future;
        await write(
          p.join(
            configRoot!,
            'opensteamtool',
            'pattern',
            'steamclient',
            'built.toml',
          ),
          'signature',
        );
        return const LocalTomlBuildReport(
          clientSha: 'client',
          uiSha: 'ui',
          components: [],
        );
      },
    );
    final build = service.buildLocalTomlFiles();
    await workerStarted.future;
    final root = p.normalize(p.absolute(steam.path));
    var luaCommitted = false;
    await ResourceCoordinator.shared
        .run([
          ResourceAccess.write(
            LuaResources.app(
              Platform.isWindows ? root.toLowerCase() : root,
              10,
            ),
          ),
        ], () async => luaCommitted = true)
        .timeout(const Duration(seconds: 5));
    expect(luaCommitted, isTrue);

    final migration = service.setInstallMode(
      KernelInstallMode.dedicatedDirectory,
    );
    await waitForResource(ResourceScope.file(service.dedicatedRoot));
    expect(service.installMode, KernelInstallMode.steamDirectory);
    expect(workerGate.isCompleted, isFalse);
    workerGate.complete();
    await build;
    await migration;

    expect(service.installMode, KernelInstallMode.dedicatedDirectory);
    expect(
      await File(
        p.join(
          service.dedicatedRoot,
          'opensteamtool',
          'pattern',
          'steamclient',
          'built.toml',
        ),
      ).readAsString(),
      'signature',
    );
    expect(
      await Directory(p.join(steam.path, 'opensteamtool')).exists(),
      isFalse,
    );
  });

  test('a queued local build rejects a completed storage relocation before starting its worker', () async {
    var workerCalls = 0;
    final service = kernel(
      build: ({required steamPath, configRoot, onEvent}) async {
        workerCalls++;
        return const LocalTomlBuildReport(
          clientSha: 'client',
          uiSha: 'ui',
          components: [],
        );
      },
    );
    final relocationGate = gate();
    final relocation = ResourceCoordinator.shared.run(
      [ResourceAccess.write(ResourceScope.application())],
      () async {
        await relocationGate.future;
        paths.configureBasePath(p.join(directory.path, 'new-storage'));
      },
    );
    final build = service.buildLocalTomlFiles();
    final rejected = expectLater(
      build,
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Installation mode changed',
        ),
      ),
    );
    relocationGate.complete();
    await relocation;
    await rejected;

    expect(workerCalls, 0);
    expect(
      await Directory(p.join(steam.path, 'opensteamtool')).exists(),
      isFalse,
    );
  });

  test('kernel installation can build missing signatures within its declared exclusive resources', () async {
    late KernelService service;
    var workerCalls = 0;
    service = kernel(
      build: ({required steamPath, configRoot, onEvent}) async {
        workerCalls++;
        final info = (await service.detectSteamDllInfo())!;
        for (final target in [
          ('pattern', 'steamclient', info.clientSha),
          ('pattern', 'steamui', info.uiSha),
          ('ipc', 'steamclient', info.clientSha),
        ]) {
          await write(
            p.join(
              configRoot!,
              'opensteamtool',
              target.$1,
              target.$2,
              '${target.$3}.toml',
            ),
            'signature',
          );
        }
        return LocalTomlBuildReport(
          clientSha: info.clientSha,
          uiSha: info.uiSha,
          components: const [],
        );
      },
    );
    final archive = Archive()
      ..addFile(ArchiveFile.string('OpenSteamTool.dll', 'fixture core'))
      ..addFile(ArchiveFile.string('xinput1_4.dll', 'fixture side'))
      ..addFile(ArchiveFile.string('dwmapi.dll', 'fixture entry'));
    final packageFile = File(p.join(directory.path, 'kernel.zip'));
    await packageFile.writeAsBytes(ZipEncoder().encode(archive));
    final package = await service.importLocal(packageFile.path);

    final result = await service.switchTo(package);

    expect(result.success, isTrue);
    expect(workerCalls, 1);
    expect(
      await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
      'fixture core',
    );
  });
}
