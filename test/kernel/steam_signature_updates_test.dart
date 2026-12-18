import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/resource_coordinator.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/steam_process_actions.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temporary;
  late Directory steam;
  late AppPaths paths;
  late SettingsStore settings;
  late KernelService service;
  late MockClient client;
  late Future<http.Response> Function(http.Request) respond;
  final requests = <Uri>[];
  var running = false;
  const signature = 'signature = "current"\n';

  Future<File> write(String path, String contents) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    return file.writeAsString(contents);
  }

  Future<List<File>> oldSignatures(String root) async => [
    for (final path in [
      'pattern/steamclient',
      'pattern/steamui',
      'ipc/steamclient',
    ])
      await write(
        p.join(root, 'opensteamtool', path, 'old.toml'),
        'old signature',
      ),
  ];

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp(
      'steam-signature-updates-',
    );
    steam = await Directory(p.join(temporary.path, 'Steam')).create();
    await write(p.join(steam.path, 'steam.exe'), 'fixture');
    await write(p.join(steam.path, 'steamclient64.dll'), 'client');
    await write(p.join(steam.path, 'SteamUI.dll'), 'ui');
    paths = AppPaths(p.join(temporary.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', steam.path);
    await settings.set('kernelTomlRepository', 'fixture/steam-monitor');
    await settings.set('kernelTomlChannel', 'compatibility');
    requests.clear();
    running = false;
    respond = (_) async => http.Response(signature, 200);
    client = MockClient((request) async {
      requests.add(request.url);
      return respond(request);
    });
    service = KernelService(
      paths: paths,
      settings: settings,
      client: client,
      isSteamRunning: () async => running,
    );
  });

  tearDown(() async {
    await ResourceCoordinator.shared.idle;
    service.dispose();
    client.close();
    settings.dispose();
    await temporary.delete(recursive: true);
  });

  test('checks the saved source, keeps pending updates and replaces old signatures on apply', () async {
    final old = await oldSignatures(service.installRoot);
    final lua = await write(
      p.join(steam.path, 'config', 'lua', '10.lua'),
      'addappid(10)',
    );
    final updates = service.signatureUpdates;
    await updates.checkForUpdate();
    expect(requests, hasLength(3));
    expect(
      requests.every(
        (uri) => uri.path.startsWith('/fixture/steam-monitor/compatibility/'),
      ),
      isTrue,
    );
    expect(updates.updateInfo!.files, hasLength(3));
    expect(settings.get<String>('steamSignatureCheckedVersion', ''), isEmpty);
    for (final file in old) {
      expect(await file.exists(), isTrue);
    }

    running = true;
    await expectLater(
      updates.applyUpdate(),
      throwsA(isA<SteamRunningException>()),
    );
    expect(updates.isUpdating, isFalse);
    expect(updates.updateInfo, isNotNull);
    running = false;
    expect(await updates.applyUpdate(), 3);
    expect(updates.updateInfo, isNull);
    expect(
      settings.get<String>('steamSignatureCheckedVersion', ''),
      isNotEmpty,
    );
    for (final file in old) {
      expect(await file.exists(), isFalse);
      final files = await file.parent
          .list()
          .where((entity) => entity.path.endsWith('.toml'))
          .toList();
      expect(files, hasLength(1));
      expect(await File(files.single.path).readAsString(), signature);
    }
    expect(await lua.readAsString(), 'addappid(10)');

    service.dispose();
    service = KernelService(
      paths: paths,
      settings: settings,
      client: client,
      isSteamRunning: () async => running,
    );
    await service.signatureUpdates.checkForUpdate();
    expect(requests, hasLength(3));
    await write(p.join(steam.path, 'SteamUI.dll'), 'updated ui');
    await service.signatureUpdates.checkForUpdate();
    expect(service.signatureUpdates.updateInfo!.files, hasLength(1));
    expect(await service.signatureUpdates.applyUpdate(), 1);
    expect(await old[1].parent.list().toList(), hasLength(1));
  });

  test('missing upstream files are retried after partial updates and manual clearing resets state', () async {
    var published = false;
    respond = (request) async => http.Response(
      signature,
      !published && request.url.path.contains('/steamui/') ? 404 : 200,
    );
    await service.signatureUpdates.checkForUpdate();
    expect(await service.signatureUpdates.applyUpdate(), 2);
    expect(settings.get<String>('steamSignatureCheckedVersion', ''), isEmpty);
    published = true;
    await service.signatureUpdates.checkForUpdate();
    expect(service.signatureUpdates.updateInfo!.files, hasLength(1));
    expect(await service.signatureUpdates.applyUpdate(), 1);
    final source = service.tomlChannelSettings.urlTemplate;
    final notes = await write(
      p.join(
        service.installRoot,
        'opensteamtool',
        'pattern',
        'steamclient',
        'notes.txt',
      ),
      'keep',
    );
    expect(await service.clearSteamSignatures(), 3);
    expect(settings.get<String>('steamSignatureCheckedVersion', ''), isEmpty);
    expect(service.signatureUpdates.updateInfo, isNull);
    expect(service.tomlChannelSettings.urlTemplate, source);
    expect(await notes.readAsString(), 'keep');
    await service.signatureUpdates.checkForUpdate();
    expect(service.signatureUpdates.updateInfo!.files, hasLength(3));
  });

  test('download failures keep the failed component old signature and successful saves remove theirs', () async {
    final old = await oldSignatures(service.installRoot);
    respond = (request) async => http.Response(
      request.url.path.contains('/steamui/') ? '<html>error</html>' : signature,
      200,
    );
    final results = await service.fetchTomlFiles();
    expect(results.map((result) => result.success), [true, false, true]);
    expect(await old[0].exists(), isFalse);
    expect(await old[1].readAsString(), 'old signature');
    expect(await old[2].exists(), isFalse);
  });

  test('changing Steam after a check rejects stale signatures without deleting old files', () async {
    final old = await oldSignatures(service.installRoot);
    await service.signatureUpdates.checkForUpdate();
    await write(p.join(steam.path, 'SteamUI.dll'), 'different ui');
    await expectLater(service.signatureUpdates.applyUpdate(), throwsStateError);
    expect(service.signatureUpdates.updateInfo, isNull);
    for (final file in old) {
      expect(await file.readAsString(), 'old signature');
    }
  });

  test('a source change discards an in-flight check and cleanup targets the dedicated installation', () async {
    final started = Completer<void>();
    final gate = Completer<void>();
    respond = (_) async {
      if (!started.isCompleted) started.complete();
      await gate.future;
      return http.Response(signature, 200);
    };
    final checking = service.signatureUpdates.checkForUpdate();
    await started.future;
    await settings.set('kernelTomlRepository', 'fixture/other-monitor');
    gate.complete();
    await checking;
    expect(service.signatureUpdates.updateInfo, isNull);
    expect(settings.get<String>('steamSignatureCheckedVersion', ''), isEmpty);

    await settings.set(
      'kernelInstallMode',
      KernelInstallMode.dedicatedDirectory.name,
    );
    final regular = await oldSignatures(steam.path);
    final dedicated = await oldSignatures(service.installRoot);
    expect(await service.clearSteamSignatures(), 3);
    for (final file in dedicated) {
      expect(await file.exists(), isFalse);
    }
    for (final file in regular) {
      expect(await file.exists(), isTrue);
    }
  });
}
