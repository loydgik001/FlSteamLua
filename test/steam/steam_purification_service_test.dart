import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/resource_coordinator.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/steam_process_actions.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/cloud/cloud_service.dart';
import 'package:fl_steam_lua/features/kernel/kernel_config.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/steam/steam_purification_files.dart';
import 'package:fl_steam_lua/features/steam/steam_purification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

class _CancellingFiles extends SteamPurificationFiles {
  @override
  Future<SteamPurificationFileResult> clean(
    SteamPurificationPlan plan, {
    TaskContext? context,
  }) async {
    await super.clean(plan, context: context);
    context!.task.cancellationRequested = true;
    context.checkCancelled();
    throw StateError('Cancellation must interrupt the task');
  }
}

void main() {
  late Directory directory, steam;
  late AppPaths paths;
  late SettingsStore settings;
  late KernelService kernel;
  late CloudService cloud;
  late LibraryService library;
  late SteamProcessActions process;
  late TaskCenter tasks;
  var running = false;
  var starts = 0;
  var stops = 0;

  Future<File> write(String relative, String value) async {
    final file = File(p.join(steam.path, relative));
    await file.parent.create(recursive: true);
    return file.writeAsString(value, encoding: utf8);
  }

  SteamPurificationService service({SteamPurificationFiles? files}) {
    final result = SteamPurificationService(
      kernel: kernel,
      cloud: cloud,
      library: library,
      steam: process,
      files: files ?? const SteamPurificationFiles(),
    );
    addTearDown(result.dispose);
    return result;
  }

  setUp(() async {
    final fixtureRoot = await Directory(
      p.join(
        Directory.current.path,
        '.temp',
        'steam-purification',
        'service-tests',
      ),
    ).create(recursive: true);
    directory = await fixtureRoot.createTemp();
    steam = await Directory(p.join(directory.path, 'Steam')).create();
    await write('steam.exe', 'fixture executable');
    await write('OpenSteamTool.dll', 'fixture core');
    await write('dwmapi.dll', 'fixture entry');
    await write('cloud_redirect.dll', 'fixture cloud');
    await write(p.join('bin', 'steamclient64.dll'), 'old client');
    await write(p.join('config', 'lua', '42.lua'), 'addappid(42)');
    await write(p.join('depotcache', '42.manifest'), 'manifest');
    paths = AppPaths(p.join(directory.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', steam.path);
    await KernelConfig(steam.path).update('cloud', {'enabled': true});
    library = LibraryService(paths: paths, settings: settings);
    running = true;
    starts = 0;
    stops = 0;
    kernel = KernelService(
      paths: paths,
      settings: settings,
      isSteamRunning: () async => running,
      client: MockClient((_) async => throw StateError('Unexpected network')),
    );
    cloud = CloudService(
      paths: paths,
      settings: settings,
      configDirectory: p.join(directory.path, 'cloud-config'),
      credentialCodec: CredentialCodec(protect: (v) => v, unprotect: (v) => v),
      processReader: () async => const [],
      client: MockClient((_) async => throw StateError('Unexpected network')),
    );
    process = SteamProcessActions(
      isRunning: () async => running,
      stop: () async {
        stops++;
        running = false;
      },
      start: () async {
        expect(
          await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
          'fixture core',
        );
        expect(
          await File(p.join(steam.path, 'cloud_redirect.dll')).readAsString(),
          'fixture cloud',
        );
        expect(
          (await library.readSteamUpdateControl()).disableUpdateCheck,
          isFalse,
        );
        starts++;
        running = true;
      },
      restart: () async => throw StateError('Purification owns stop and start'),
    );
    tasks = TaskCenter();
  });

  tearDown(() async {
    await tasks.cancelAndWait();
    await ResourceCoordinator.shared.idle;
    tasks.dispose();
    await cloud.shutdown();
    cloud.dispose();
    kernel.dispose();
    library.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  test(
    'restores installed components and protected data before restarting',
    () async {
      await library.setSteamUpdateControl(
        const SteamUpdateControlSettings(
          disableUpdateCheck: true,
          disableForcedUpdate: true,
        ),
      );
      final saves = p.join(steam.path, 'custom-saves');
      await write(p.join('custom-saves', 'save.dat'), 'saved game');
      final config = File(p.join(cloud.configDirectory, 'config.json'));
      await config.parent.create(recursive: true);
      await config.writeAsString(
        jsonEncode({'provider': 'folder', 'sync_path': saves}),
      );
      final purification = service();
      final steps = <SteamPurificationStep>{};
      purification.addListener(() {
        if (purification.activeStep case final step?) steps.add(step);
      });

      final result = await tasks.run(
        'purification',
        (task) => purification.run(context: task),
        exclusive: true,
      );

      expect(stops, 1);
      expect(starts, 1);
      expect(running, isTrue);
      expect(result.deletedCount, greaterThan(0));
      expect(result.skippedCount, 0);
      expect(
        await File(p.join(steam.path, 'bin', 'steamclient64.dll')).exists(),
        isFalse,
      );
      expect(
        await File(p.join(steam.path, 'config', 'lua', '42.lua'))
            .readAsString(),
        'addappid(42)',
      );
      expect(
        await File(p.join(saves, 'save.dat')).readAsString(),
        'saved game',
      );
      expect(
        await File(p.join(steam.path, 'depotcache', '42.manifest')).exists(),
        isTrue,
      );
      expect(kernel.installed.enabled, isTrue);
      expect(cloud.pluginStatus!.enabled, isTrue);
      expect(steps, SteamPurificationStep.values.toSet());
      expect(tasks.tasks.single.status, TaskStatus.succeeded);
      expect(tasks.tasks.single.resultSummary, isNotEmpty);
      expect(purification.busy, isFalse);
    },
  );

  test(
    'cancellation after cleaning restores components and leaves Steam stopped',
    () async {
      await library.setSteamUpdateControl(
        const SteamUpdateControlSettings(disableUpdateCheck: true),
      );
      final purification = service(files: _CancellingFiles());

      await expectLater(
        tasks.run(
          'purification',
          (task) => purification.run(context: task),
          exclusive: true,
        ),
        throwsA(isA<TaskCancelled>()),
      );

      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
        'fixture core',
      );
      expect(
        await File(p.join(steam.path, 'cloud_redirect.dll')).readAsString(),
        'fixture cloud',
      );
      expect(
        await File(p.join(steam.path, 'bin', 'steamclient64.dll')).exists(),
        isFalse,
      );
      expect(starts, 0);
      expect(running, isFalse);
      expect(tasks.tasks.single.status, TaskStatus.cancelled);
      expect(library.steamUpdateControl.confirmed!.disableUpdateCheck, isFalse);
      expect(purification.busy, isFalse);
    },
  );

  test(
    'rejects a changed installation before any queued cleanup begins',
    () async {
      final purification = service();
      final gate = Completer<void>();
      final blocker = ResourceCoordinator.shared.run([
        ResourceAccess.write(ResourceScope.application()),
      ], () => gate.future);
      final other = await Directory(p.join(directory.path, 'OtherSteam'))
          .create();
      await File(p.join(other.path, 'steam.exe')).writeAsString('other');
      final changed = settings.set('steamPath', other.path);
      final work = purification.run();
      final rejected = expectLater(work, throwsStateError);
      gate.complete();
      await blocker;
      await changed;
      await rejected;

      expect(stops, 0);
      expect(starts, 0);
      expect(
        await File(p.join(steam.path, 'bin', 'steamclient64.dll')).exists(),
        isTrue,
      );
      expect(purification.busy, isFalse);
    },
  );
}
