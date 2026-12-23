import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_backup.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_config.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_service.dart';
import 'package:fl_steam_lua/features/patching/patch_ini.dart';
import 'package:fl_steam_lua/features/patching/steamless_options.dart';
import 'package:fl_steam_lua/features/patching/ticket_authorization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

class _TicketRegistry extends Fake implements TicketRegistry {
  final tickets = <int, Uint8List>{};
  final reads = <int>[];

  @override
  Map<String, Uint8List?> read(int appId) {
    reads.add(appId);
    return {'ETicket': tickets[appId]};
  }
}

void main() {
  late Directory temporary;
  late Directory game;
  late AppPaths paths;
  late OfflinePatchService service;
  late _TicketRegistry ticketRegistry;
  late Map<String, List<int>> packages;
  late List<Uri> requests;
  late List<Map<String, Object?>> releaseData;
  late int processCalls;

  Future<File> gameFile(String relative, List<int> bytes) async {
    final file = File(p.join(game.path, relative));
    await file.parent.create(recursive: true);
    return file.writeAsBytes(bytes);
  }

  OfflinePatchRelease release(
    String version, {
    OfflinePatchTool tool = OfflinePatchTool.goldberg,
    Map<String, List<int>>? payload,
  }) {
    final name = tool == OfflinePatchTool.goldberg
        ? 'emu-win-release-vs22-$version.zip'
        : 'Steamless.$version.zip';
    final archive = Archive();
    for (final entry in (payload ?? _goldbergPayload(version)).entries) {
      archive.addFile(
        ArchiveFile(
          p.posix.join('release', entry.key),
          entry.value.length,
          entry.value,
        ),
      );
    }
    final bytes = ZipEncoder().encode(archive);
    packages[name] = bytes;
    return OfflinePatchRelease(
      version: version,
      name: version,
      notes: '',
      assets: [
        OfflinePatchAsset(
          name: name,
          url: Uri.https(
            'github.com',
            '/${OfflinePatchService.repositoryForTool(tool).slug}/releases/download/$version/$name',
          ),
          size: bytes.length,
          tool: tool,
          sha256: sha256.convert(bytes).toString(),
        ),
      ],
    );
  }

  Future<void> install(String version) async {
    final selected = release(version);
    await service.install(selected, selected.assets.single);
  }

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('offline-native-test-');
    game = await Directory(p.join(temporary.path, 'game with spaces')).create();
    paths = AppPaths(p.join(temporary.path, 'app'));
    packages = {};
    requests = [];
    releaseData = [];
    processCalls = 0;
    ticketRegistry = _TicketRegistry();
    final client = MockClient((request) async {
      requests.add(request.url);
      if (request.url.host == 'api.github.com') {
        return http.Response(
          jsonEncode(releaseData),
          200,
          headers: {
            'link': '<https://api.github.com/repos/test/test/releases?page=3>; rel="next"',
          },
        );
      }
      final bytes = packages[request.url.pathSegments.last];
      return bytes == null
          ? http.Response('', 404)
          : http.Response.bytes(bytes, 200);
    });
    service = OfflinePatchService(
      paths: paths,
      settings: SettingsStore(paths),
      client: client,
      ticketRegistry: ticketRegistry,
      processRunner:
          (
            executable,
            arguments, {
            required workingDirectory,
            required environment,
            required onLog,
            task,
          }) async {
            processCalls++;
            throw StateError('Deployment must not start another process');
          },
    );
    addTearDown(client.close);
  });

  tearDown(() async {
    service.close();
    if (await temporary.exists()) await temporary.delete(recursive: true);
  });

  test(
    'unpack preferences persist independently without touching game files',
    () async {
      expect(
        (await service.loadSteamlessOptions()).toJson(),
        const SteamlessOptions().toJson(),
      );
      const selected = SteamlessOptions(
        keepBind: false,
        keepStub: true,
        realign: true,
      );
      await service.saveSteamlessOptions(selected);
      final reopened = OfflinePatchService(
        paths: paths,
        settings: service.settings,
      );
      try {
        expect(
          (await reopened.loadSteamlessOptions()).toJson(),
          selected.toJson(),
        );
        expect(await game.list().isEmpty, isTrue);
        expect(processCalls, 0);
      } finally {
        reopened.close();
      }
    },
  );

  test(
    'release history uses the official repository for each independent tool',
    () async {
      final selected = release('v1');
      releaseData = [
        {
          'tag_name': 'v1',
          'name': 'Version 1',
          'body': 'Notes',
          'prerelease': true,
          'published_at': '2026-09-27T00:00:00Z',
          'assets': [
            for (final asset in selected.assets)
              {
                'name': asset.name,
                'browser_download_url': asset.url.toString(),
                'size': asset.size,
                'digest': 'sha256:${asset.sha256}',
              },
            {
              'name': 'emu-linux-release.7z',
              'browser_download_url': 'https://github.com/Detanup01/gbe_fork/releases/download/v1/emu-linux-release.7z',
              'size': 1,
            },
            {
              'name': 'emu-win-debug.7z',
              'browser_download_url': 'https://github.com/Detanup01/gbe_fork/releases/download/v1/emu-win-debug.7z',
              'size': 1,
            },
          ],
        },
      ];
      final page = await service.releases(page: 2);
      expect(requests.single.path, '/repos/Detanup01/gbe_fork/releases');
      expect(requests.single.queryParameters['page'], '2');
      expect(
        page.releases.single.supportedAssets.single.name,
        selected.assets.single.name,
      );
      expect(page.hasMore, isTrue);
      expect(page.releases.single.prerelease, isTrue);
      final steamless = release(
        '3.1',
        tool: OfflinePatchTool.steamless,
        payload: {'Steamless.CLI.exe': _pe(x64: false)},
      );
      releaseData = [
        {
          'tag_name': '3.1',
          'assets': [
            {
              'name': steamless.assets.single.name,
              'browser_download_url': steamless.assets.single.url.toString(),
              'size': steamless.assets.single.size,
            },
          ],
        },
      ];
      final second = await service.releases(tool: OfflinePatchTool.steamless);
      expect(requests.last.path, '/repos/atom0s/Steamless/releases');
      expect(second.releases.single.supportedAssets, hasLength(1));
    },
  );

  test('cache installs selected versions directly and keeps tool downloads independent', () async {
    await install('v1');
    expect((await service.inspect())!.executable, isNull);
    expect(
      await File(
        p.join(service.goldbergTemplateDirectory, 'configs.user.EXAMPLE.ini'),
      ).exists(),
      isTrue,
    );
    await File(p.join(service.installDirectory, 'obsolete.txt'))
        .writeAsString('old');
    await install('v2');
    expect((await service.inspect())!.version, 'v2');
    expect(
      await File(p.join(service.installDirectory, 'obsolete.txt')).exists(),
      isFalse,
    );
    final steamless = release(
      '3.1',
      tool: OfflinePatchTool.steamless,
      payload: {
        'Steamless.CLI.exe': _pe(x64: false),
        'Steamless.Unpacker.dll': [1, 2, 3],
      },
    );
    await service.install(
      steamless,
      steamless.assets.single,
      tool: OfflinePatchTool.steamless,
    );
    expect(
      (await service.inspect(tool: OfflinePatchTool.steamless))!.executable,
      endsWith('Steamless.CLI.exe'),
    );
    expect((await service.inspect())!.version, 'v2');
    expect(
      await Directory(service.dataDirectory)
          .list(recursive: true)
          .where((entity) => entity.path.endsWith('.bak'))
          .isEmpty,
      isTrue,
    );
  });

  test('invalid release payload cannot replace an installed cache', () async {
    await install('v1');
    final invalid = release(
      'bad',
      payload: {'regular/x64/steam_api64.dll': _pe(x64: false)},
    );
    await expectLater(
      service.install(invalid, invalid.assets.single),
      throwsA(isA<OfflinePatchException>()),
    );
    expect((await service.inspect())!.version, 'v1');
    expect(service.busy, isFalse);
  });

  test('native deployment recursively uses PE architecture and original DLL interfaces', () async {
    await install('v1');
    ticketRegistry.tickets[728880] = Uint8List.fromList([0, 1, 2, 128, 255]);
    ticketRegistry.tickets[123] = Uint8List.fromList([9, 8, 7]);
    final original32 = _pe(
      x64: false,
      marker: 'SteamClient020\x00SteamFriends017\x00SteamClient020\x00',
    );
    final original64 = _pe(
      x64: true,
      marker: 'STEAMAPPS_INTERFACE_VERSION008\x00STEAMCONTROLLER_INTERFACE_VERSION\x00',
    );
    final first = await gameFile('steam_api.dll', original32);
    // Deliberately misleading filename: the PE header is authoritative.
    final nested = await gameFile(
      p.join('Plugins', 'steam_api.dll'),
      original64,
    );
    final settingsLocations = [
      p.join('steam_settings'),
      p.join('Plugins', 'steam_settings'),
    ];
    for (final location in settingsLocations) {
      await gameFile(
        p.join(location, 'configs.user.ini'),
        utf8.encode(
          '# Preserve user settings.\n[user::general]\nticket=manual\n'
          '[custom]\nvalue=keep\n',
        ),
      );
      await gameFile(
        p.join(location, 'configs.main.ini'),
        utf8.encode(
          '# Preserve advanced settings.\n[main::connectivity]\ndisable_networking=0\n'
          '[main::stats]\nallow_unknown_stats=1\n',
        ),
      );
      await gameFile(
        p.join(location, 'configs.overlay.ini'),
        utf8.encode(
          '# Preserve overlay settings.\n[overlay::general]\n'
          'enable_experimental_overlay=1\nhook_delay_sec=4\n',
        ),
      );
    }
    Future<void> checkBuildPreset({required bool singlePlayer}) async {
      for (final location in settingsLocations) {
        final main = await File(p.join(game.path, location, 'configs.main.ini'))
            .readAsString();
        final overlay = await File(
          p.join(game.path, location, 'configs.overlay.ini'),
        ).readAsString();
        final userText = await File(
          p.join(game.path, location, 'configs.user.ini'),
        ).readAsString();
        final user = readPatchIniEntries(userText);
        final ticket = user
            .singleWhere(
              (entry) =>
                  entry.section == 'user::general' && entry.key == 'ticket',
            )
            .value;
        expect(base64Decode(ticket), ticketRegistry.tickets[728880]);
        expect(
          user.singleWhere((entry) => entry.key == 'account_steamid').value,
          '76561197960265770',
        );
        expect(userText, contains('# Preserve user settings.'));
        expect(userText, contains('[custom]\nvalue=keep'));
        expect(
          readPatchIniEntries(main)
              .singleWhere(
                (entry) =>
                    entry.section == 'main::connectivity' &&
                    entry.key == 'disable_networking',
              )
              .value,
          singlePlayer ? '1' : '0',
        );
        expect(
          readPatchIniEntries(overlay)
              .singleWhere(
                (entry) =>
                    entry.section == 'overlay::general' &&
                    entry.key == 'enable_experimental_overlay',
              )
              .value,
          singlePlayer ? '0' : '1',
        );
        expect(main, contains('# Preserve advanced settings.'));
        expect(main, contains('allow_unknown_stats=1'));
        expect(overlay, contains('# Preserve overlay settings.'));
        expect(overlay, contains('hook_delay_sec=4'));
      }
    }

    final exe = await gameFile('Game.exe', _pe(x64: true));
    final config = OfflinePatchConfig(
      language: 'schinese',
      accountName: '玩家',
      steamId: '76561197960265770',
      useSteamSavePath: true,
      steamSavePath: r'D:\Steam\userdata\123',
    );
    await service.deploy(
      game.path,
      config,
      appId: '728880',
      executable: exe.path,
    );
    await checkBuildPreset(singlePlayer: true);
    expect(ticketRegistry.reads, [728880]);
    expect(await first.readAsBytes(), _pe(x64: false, marker: 'regular-v1'));
    expect(await nested.readAsBytes(), _pe(x64: true, marker: 'regular-v1'));
    expect(await File('${first.path}.bak').readAsBytes(), original32);
    expect(await File('${nested.path}.bak').readAsBytes(), original64);
    expect(
      await File(p.join(game.path, 'steam_settings', 'steam_interfaces.txt'))
          .readAsLines(),
      ['SteamClient020', 'SteamFriends017'],
    );
    expect(
      await File(
        p.join(game.path, 'Plugins', 'steam_settings', 'steam_interfaces.txt'),
      ).readAsLines(),
      ['STEAMAPPS_INTERFACE_VERSION008', 'STEAMCONTROLLER_INTERFACE_VERSION'],
    );
    final user = readPatchIniEntries(
      await File(p.join(game.path, 'steam_settings', 'configs.user.ini'))
          .readAsString(),
    );
    expect(
      user.singleWhere((entry) => entry.key == 'language').value,
      'schinese',
    );
    expect(
      user.singleWhere((entry) => entry.key == 'local_save_path').value,
      config.steamSavePath,
    );
    expect(
      await File(p.join(game.path, 'steam_settings', 'supported_languages.txt'))
          .readAsString(),
      'schinese\n',
    );
    expect(await exe.readAsBytes(), _pe(x64: true));
    expect(await File('${exe.path}.bak').exists(), isFalse);
    expect(processCalls, 0);
    final state = (await service.inspectGame(game.path))!;
    expect(state.build, OfflinePatchBuild.regular);
    expect(state.settingsLocations, [
      p.join(game.path, 'steam_settings'),
      p.join(game.path, 'Plugins', 'steam_settings'),
    ]);
    await install('v2');
    ticketRegistry.tickets[728880] = Uint8List.fromList([255, 128, 0, 5, 4, 3]);
    await service.deploy(
      game.path,
      config..build = OfflinePatchBuild.experimental,
      appId: '728880',
      executable: exe.path,
    );
    await checkBuildPreset(singlePlayer: false);
    expect(ticketRegistry.reads, [728880, 728880]);
    expect(
      await first.readAsBytes(),
      _pe(x64: false, marker: 'experimental-v2'),
    );
    expect(await File('${first.path}.bak').readAsBytes(), original32);
    expect(
      await File(p.join(game.path, 'steam_settings', 'steam_interfaces.txt'))
          .readAsLines(),
      ['SteamClient020', 'SteamFriends017'],
    );
    expect((await service.inspectGame(game.path))!.version, 'v2');
    await service.deploy(
      game.path,
      config..build = OfflinePatchBuild.regular,
      appId: '728880',
      executable: exe.path,
    );
    await checkBuildPreset(singlePlayer: true);
    expect(ticketRegistry.reads, [728880, 728880, 728880]);
  });

  for (final emptyTicket in [false, true]) {
    test(
      'deployment preserves a configured ticket when registry ticket is ${emptyTicket ? 'empty' : 'missing'}',
      () async {
        await install('v1');
        await gameFile('steam_api64.dll', _pe(x64: true));
        if (emptyTicket) ticketRegistry.tickets[123] = Uint8List(0);
        final original =
            '# Manual ticket.\n[user::general]\nticket=manual-ticket\n';
        final userFile = await gameFile(
          p.join('steam_settings', 'configs.user.ini'),
          utf8.encode(original),
        );

        await service.deploy(game.path, OfflinePatchConfig(), appId: '123');

        final deployed = await userFile.readAsString();
        expect(
          readPatchIniEntries(deployed)
              .singleWhere((entry) => entry.key == 'ticket')
              .value,
          'manual-ticket',
        );
        expect(deployed, contains('# Manual ticket.'));
        expect(ticketRegistry.reads, [123]);
        await service.restore(game.path);
        expect(await userFile.readAsString(), original);
      },
    );
  }

  test('nested Steam API DLLs receive settings only beside each DLL', () async {
    await install('v1');
    final first = await gameFile(
      p.join('Alpha', 'steam_api.dll'),
      _pe(x64: false, marker: 'alpha'),
    );
    final second = await gameFile(
      p.join('Beta', 'Plugins', 'steam_api64.dll'),
      _pe(x64: true, marker: 'beta'),
    );

    await service.deploy(game.path, OfflinePatchConfig(), appId: '728880');

    final state = (await service.inspectGame(game.path))!;
    final locations = [
      p.join(game.path, 'Alpha', 'steam_settings'),
      p.join(game.path, 'Beta', 'Plugins', 'steam_settings'),
    ];
    expect(state.settingsLocations, locations);
    for (final location in locations) {
      expect(
        await File(p.join(location, 'steam_appid.txt'))
            .readAsString(encoding: utf8),
        '728880',
      );
      expect(
        await File(p.join(location, 'configs.overlay.ini'))
            .readAsString(encoding: utf8),
        contains('enable_experimental_overlay=0'),
      );
    }
    expect(
      await Directory(p.join(game.path, 'steam_settings')).exists(),
      isFalse,
    );
    expect(
      await File(p.join(game.path, 'steam_appid.txt')).readAsString(),
      '728880',
    );
    expect(await File('${first.path}.bak').exists(), isTrue);
    expect(await File('${second.path}.bak').exists(), isTrue);
  });

  test('steamclient installs a real architecture-matched loader and preserves the original API', () async {
    await install('v1');
    ticketRegistry.tickets[123] = Uint8List.fromList([0, 255, 128, 6]);
    final original = _pe(x64: true, marker: 'SteamClient020');
    final api = await gameFile(p.join('bin', 'steam_api64.dll'), original);
    final exe = await gameFile(p.join('bin', 'Game.exe'), _pe(x64: false));
    await service.deploy(
      game.path,
      OfflinePatchConfig(),
      appId: '123',
      executable: exe.path,
    );
    final config = OfflinePatchConfig(build: OfflinePatchBuild.steamClient);
    await service.deploy(game.path, config, appId: '123', executable: exe.path);
    final user = readPatchIniEntries(
      await File(p.join(game.path, 'steam_settings', 'configs.user.ini'))
          .readAsString(),
    );
    expect(
      base64Decode(user.singleWhere((entry) => entry.key == 'ticket').value),
      ticketRegistry.tickets[123],
    );
    expect(ticketRegistry.reads, [123, 123]);
    expect(await api.readAsBytes(), original);
    expect(
      await File(p.join(game.path, 'steamclient_loader.exe')).readAsBytes(),
      _pe(x64: false, marker: 'loader-v1'),
    );
    final ini = readPatchIniEntries(
      await File(p.join(game.path, 'ColdClientLoader.ini')).readAsString(),
    );
    String value(String section, String key) => ini
        .singleWhere((entry) => entry.section == section && entry.key == key)
        .value;
    expect(value('SteamClient', 'Exe'), p.join('bin', 'Game.exe'));
    expect(value('SteamClient', 'AppId'), '123');
    expect(value('SteamClient', 'SteamClient64Dll'), 'steamclient64.dll');
    expect(value('Injection', 'ForceInjectSteamClient'), '1');
    expect(value('Injection', 'DllsToInjectFolder'), isEmpty);
    expect(value('Persistence', 'Mode'), '0');
    expect(
      (await service.inspectGame(game.path))!.launcherPath,
      p.join(game.path, 'steamclient_loader.exe'),
    );
    expect(processCalls, 0);
    await service.deploy(
      game.path,
      config..build = OfflinePatchBuild.regular,
      appId: '123',
      executable: exe.path,
    );
    expect(
      await File(p.join(game.path, 'steamclient_loader.exe')).exists(),
      isFalse,
    );
    expect(
      await File(p.join(game.path, 'ColdClientLoader.ini')).exists(),
      isFalse,
    );
    expect(
      await File(p.join(game.path, 'steam_settings', 'configs.overlay.ini'))
          .exists(),
      isFalse,
    );
    expect(
      await File(
        p.join(game.path, 'bin', 'steam_settings', 'configs.overlay.ini'),
      ).exists(),
      isTrue,
    );
    await service.restore(game.path);
    expect(await api.readAsBytes(), original);
    expect(await File('${api.path}.bak').exists(), isFalse);
    expect(await service.hasBackup(game.path), isFalse);
  });

  test('external DLL replacement invalidates deployment status while preserving restore', () async {
    await install('v1');
    final original = _pe(x64: true, marker: 'SteamClient020');
    final api = await gameFile('steam_api64.dll', original);
    await service.deploy(game.path, OfflinePatchConfig(), appId: '123');
    expect(await service.inspectGame(game.path), isNotNull);
    await api.writeAsBytes(original);
    expect(await service.inspectGame(game.path), isNull);
    expect(await service.hasBackup(game.path), isTrue);
    await service.restore(game.path);
    expect(await api.readAsBytes(), original);
  });

  test('restore touches only tracked files and preserves saves and unrelated backups', () async {
    await install('v1');
    final api = await gameFile('steam_api64.dll', _pe(x64: true));
    final existing = await gameFile(
      p.join('steam_settings', 'configs.user.ini'),
      utf8.encode('[custom]\nvalue=keep\n'),
    );
    final save = await gameFile(p.join('steam_settings', 'saves', 'slot.bin'), [
      7,
      8,
    ]);
    final unrelated = await gameFile('other.txt.bak', [9]);
    await service.deploy(game.path, OfflinePatchConfig(), appId: '123');
    final newUserFile = await gameFile(
      p.join('steam_settings', 'manual.json'),
      [5],
    );
    await service.restore(game.path);
    expect(await api.readAsBytes(), _pe(x64: true));
    expect(await existing.readAsString(), '[custom]\nvalue=keep\n');
    expect(await save.readAsBytes(), [7, 8]);
    expect(await unrelated.readAsBytes(), [9]);
    expect(await newUserFile.readAsBytes(), [5]);
    expect(
      await File(p.join(game.path, 'steam_settings', 'configs.app.ini'))
          .exists(),
      isFalse,
    );
    expect(
      await File(p.join(game.path, OfflinePatchBackupStore.manifestName))
          .exists(),
      isFalse,
    );
  });

  test('existing API and same-directory executable .bak files restore without a manifest', () async {
    final api = await gameFile(p.join('bin', 'steam_api.dll'), [99]);
    await gameFile(p.join('bin', 'steam_api.dll.bak'), [1, 2]);
    final exe = await gameFile(p.join('bin', 'Game.exe'), [88]);
    await gameFile(p.join('bin', 'Game.exe.bak'), [3, 4]);
    final unrelated = await gameFile(p.join('data', 'other.exe.bak'), [7]);
    expect(await service.hasBackup(game.path), isTrue);
    await service.restore(game.path);
    expect(await api.readAsBytes(), [1, 2]);
    expect(await exe.readAsBytes(), [3, 4]);
    expect(await unrelated.readAsBytes(), [7]);
    expect(await service.hasBackup(game.path), isFalse);
  });

  test(
    'failed transactions roll back this operation and retain an older .bak',
    () async {
      final first = await gameFile('steam_api.dll', [2]);
      final oldBackup = await gameFile('steam_api.dll.bak', [1]);
      final another = await gameFile('Game.exe', [4]);
      final store = OfflinePatchBackupStore(game.path);
      await expectLater(
        store.transaction<void>((transaction) async {
          await transaction.writeBytes(first.path, [3]);
          await transaction.writeBytes(another.path, [5]);
          await transaction.writeBytes(p.join('new', 'settings.ini'), [6]);
          throw StateError('write failed');
        }),
        throwsStateError,
      );
      expect(await first.readAsBytes(), [2]);
      expect(await oldBackup.readAsBytes(), [1]);
      expect(await another.readAsBytes(), [4]);
      expect(await File('${another.path}.bak').exists(), isFalse);
      expect(await Directory(p.join(game.path, 'new')).exists(), isFalse);
      expect(await File(store.manifestPath).exists(), isFalse);
    },
  );

  test(
    'cancelled deployment rolls back modifications and first-created backups',
    () async {
      await install('v1');
      final original = _pe(x64: false, marker: 'SteamClient020');
      final api = await gameFile('steam_api.dll', original);
      final progress = TaskProgress('test', 'Deploy');
      final task = TaskContext(progress, () {
        if (progress.logs.isNotEmpty) progress.cancellationRequested = true;
      });
      await expectLater(
        service.deploy(
          game.path,
          OfflinePatchConfig(),
          appId: '123',
          task: task,
        ),
        throwsA(isA<TaskCancelled>()),
      );
      expect(await api.readAsBytes(), original);
      expect(await File('${api.path}.bak').exists(), isFalse);
      expect(await service.hasBackup(game.path), isFalse);
      expect(service.busy, isFalse);
    },
  );

  test('deployment rejects invalid PE and missing executable before modifying the game', () async {
    await install('v1');
    final file = await gameFile('steam_api.dll', [1, 2]);
    await expectLater(
      service.deploy(game.path, OfflinePatchConfig(), appId: '123'),
      throwsA(
        isA<OfflinePatchException>().having(
          (error) => error.code,
          'code',
          'invalidPe',
        ),
      ),
    );
    expect(await File('${file.path}.bak').exists(), isFalse);
    await expectLater(
      service.deploy(
        game.path,
        OfflinePatchConfig(build: OfflinePatchBuild.steamClient),
        appId: '123',
      ),
      throwsA(
        isA<OfflinePatchException>().having(
          (error) => error.code,
          'code',
          'executableRequired',
        ),
      ),
    );
    expect(await service.hasBackup(game.path), isFalse);
  });

  test(
    'manifest traversal is rejected without changing files outside the game',
    () async {
      final outside = File(p.join(temporary.path, 'outside.txt'));
      await outside.writeAsString('outside');
      await gameFile(
        OfflinePatchBackupStore.manifestName,
        utf8.encode(
          jsonEncode({
            'format': 1,
            'files': [
              {'path': '../outside.txt', 'existed': false},
            ],
            'directories': <String>[],
            'metadata': <String, Object?>{},
          }),
        ),
      );
      await expectLater(
        service.restore(game.path),
        throwsA(isA<OfflinePatchBackupException>()),
      );
      expect(await outside.readAsString(), 'outside');
    },
  );
}

Uint8List _pe({required bool x64, String marker = ''}) {
  final bytes = Uint8List(512 + marker.length);
  final data = ByteData.sublistView(bytes);
  data.setUint16(0, 0x5a4d, Endian.little);
  data.setUint32(0x3c, 0x80, Endian.little);
  data.setUint32(0x80, 0x4550, Endian.little);
  data.setUint16(0x84, x64 ? 0x8664 : 0x14c, Endian.little);
  bytes.setRange(512, bytes.length, latin1.encode(marker));
  return bytes;
}

Map<String, List<int>> _goldbergPayload(String version) => {
  for (final build in ['regular', 'experimental']) ...{
    '$build/x86/steam_api.dll': _pe(x64: false, marker: '$build-$version'),
    '$build/x64/steam_api64.dll': _pe(x64: true, marker: '$build-$version'),
  },
  'steamclient_experimental/steamclient.dll': _pe(x64: false, marker: version),
  'steamclient_experimental/steamclient64.dll': _pe(x64: true, marker: version),
  'steamclient_experimental/GameOverlayRenderer.dll': _pe(x64: false),
  'steamclient_experimental/GameOverlayRenderer64.dll': _pe(x64: true),
  'steamclient_experimental/steamclient_loader_x86.exe': _pe(
    x64: false,
    marker: 'loader-$version',
  ),
  'steamclient_experimental/steamclient_loader_x64.exe': _pe(
    x64: true,
    marker: 'loader-$version',
  ),
  'steam_settings.EXAMPLE/configs.user.EXAMPLE.ini': utf8.encode(
    '[user::general]\nlanguage=english\n',
  ),
};
