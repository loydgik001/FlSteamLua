import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/logs/app_log_service.dart';
import 'package:fl_steam_lua/features/logs/log_entry.dart';
import 'package:fl_steam_lua/features/multiplayer/multiplayer_service.dart';
import 'package:fl_steam_lua/features/multiplayer/plugin_installer.dart';
import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:toml/toml.dart';

class _Catalog extends MultiplayerService {
  _Catalog(super.paths)
    : super(settings: SettingsStore(paths), tasks: TaskCenter());

  @override
  RoomPhase phase = RoomPhase.idle;

  @override
  Future<MultiplayerPlugin> inspectPlugin(
    String root, {
    String? manifestPath,
  }) async {
    final manifest = File(
      manifestPath ??
          p.join(
            Directory(root).listSync().whereType<Directory>().single.path,
            'plugin.toml',
          ),
    );
    final data = TomlDocument.parse(await manifest.readAsString()).toMap();
    return MultiplayerPlugin(manifest.path, {
      'id': data['id'],
      'version': data['version'],
      'entry': data['entry'],
      'name': {'en': 'Demo'},
      'description': {'en': 'Demo plugin'},
      'room': <String, dynamic>{},
      'capabilities': <String, dynamic>{},
      'forwarding': <String, dynamic>{},
      'fields': <dynamic>[],
      'errors': <String, dynamic>{},
    });
  }

  @override
  Future<void> refresh() async {
    plugins = [
      if (Directory(pluginFolder).listSync().isNotEmpty)
        await inspectPlugin(pluginFolder),
    ];
  }
}

const _manifest = '''
protocol = 1
id = "demo"
name = "name"
description = "description"
entry = { type = "exe", path = "demo.exe" }
''';

Map<String, String> _package(String version) => {
  'plugin.toml': '$_manifest\nversion = "$version"',
  'lang/en.toml': 'name = "Demo"\ndescription = "Demo plugin"',
  'lang/zh.toml': 'name = "示例"\ndescription = "示例插件"',
  'demo.exe': version,
};

List<int> _zip(Map<String, String> files) {
  final archive = Archive();
  files.forEach(
    (name, text) => archive.addFile(ArchiveFile.string(name, text)),
  );
  return ZipEncoder().encode(archive);
}

void main() {
  late Directory root;
  late _Catalog service;
  late PluginInstaller installer;
  late File executable;
  late Directory folder;
  late List<int> payload;
  late String digest;
  late List<Uri> requests;
  late int assetId;
  const repo = 'https://github.com/example/demo';
  const asset = 'demo-windows-x64.zip';
  const link = '$repo/releases/download/v1/$asset';
  Future<bool> accept(PluginPreview preview) async => true;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('plugin-install-');
    service = _Catalog(AppPaths(p.join(root.path, 'app')));
    executable = File(p.join(service.pluginFolder, 'demo', 'demo.exe'));
    folder = Directory(p.join(root.path, 'local plugin'));
    for (final entry in _package('local').entries) {
      final file = File(p.join(folder.path, entry.key));
      await file.parent.create(recursive: true);
      await file.writeAsString(entry.value);
    }
    payload = _zip(
      _package('release').map((path, text) => MapEntry('demo/$path', text)),
    );
    digest = sha256.convert(payload).toString();
    requests = [];
    assetId = 1;
    final client = MockClient.streaming((request, _) async {
      requests.add(request.url);
      if (request.url.toString() == link) {
        final split = payload.length ~/ 2;
        return http.StreamedResponse(
          Stream.fromIterable([
            payload.sublist(0, split),
            payload.sublist(split),
          ]),
          200,
        );
      }
      expect(
        request.url.toString(),
        'https://api.github.com/repos/example/demo/releases/latest',
      );
      final metadata = jsonEncode({
        'tag_name': 'v1',
        'assets': [
          for (final name in [
            'demo-linux-amd64.zip',
            'demo-windows-arm64.zip',
            asset,
          ])
            {
              'id': assetId,
              'name': name,
              'size': payload.length,
              'digest': 'sha256:$digest',
              'browser_download_url': '$repo/releases/download/v1/$name',
            },
        ],
      });
      return http.StreamedResponse(Stream.value(utf8.encode(metadata)), 200);
    });
    addTearDown(client.close);
    installer = PluginInstaller(service, client);
  });

  tearDown(() async {
    await service.tasks.cancelAndWait();
    service.dispose();
    service.tasks.dispose();
    service.settings.dispose();
    await root.delete(recursive: true);
  });

  test(
    'preview precedes installation and local replacement removes stale files',
    () async {
      final cancelled = await installer.installLocal(
        folder.path,
        confirm: (preview) async {
          expect(preview.source, folder.path);
          expect(preview.destination, executable.parent.path);
          expect(preview.replacing, isFalse);
          expect(preview.plugin.version, 'local');
          expect(preview.plugin.entryType, 'exe');
          expect(preview.plugin.entryPath, 'demo.exe');
          expect(executable.existsSync(), isFalse);
          return false;
        },
      );
      expect(cancelled, PluginInstallResult.cancelled);
      expect(service.tasks.tasks.single.status, TaskStatus.cancelled);
      expect(executable.existsSync(), isFalse);
      await installer.installLocal(folder.path, confirm: accept);
      final old = File(p.join(executable.parent.path, 'obsolete'))
        ..createSync();
      final zip = File(p.join(root.path, 'update.zip'))
        ..writeAsBytesSync(payload);
      final result = await installer.installLocal(
        zip.path,
        target: service.plugins.single,
        confirm: (preview) async {
          expect(preview.replacing, isTrue);
          expect(preview.previous?.version, 'local');
          expect(preview.plugin.version, 'release');
          expect(executable.readAsStringSync(), 'local');
          return true;
        },
      );
      expect(result, PluginInstallResult.updated);
      expect(service.tasks.tasks.first.outputPath, executable.parent.path);
      expect(executable.readAsStringSync(), 'release');
      expect(old.existsSync(), isFalse);
      await installer.uninstall(service.plugins.single);
      expect(service.tasks.tasks.first.status, TaskStatus.succeeded);
      expect(executable.parent.existsSync(), isFalse);
      expect(service.plugins, isEmpty);
      expect(requests, isEmpty);
    },
  );

  test(
    'GitHub installation checks the release asset and tracks updates by id',
    () async {
      final installed = await installer.installGithub(
        '$repo.git',
        confirm: (preview) async {
          expect(preview.source, link);
          expect(preview.releaseTag, 'v1');
          return true;
        },
      );
      expect(installed, PluginInstallResult.installed);
      expect(service.tasks.tasks.single.status, TaskStatus.succeeded);
      expect(service.tasks.tasks.single.outputPath, executable.parent.path);
      expect(executable.readAsStringSync(), 'release');
      final target = service.plugins.single;
      final origin = (await installer.origin(target))!;
      expect(origin.repository.webUrl.toString(), repo);
      expect(origin.tag, 'v1');
      expect(
        await installer.installGithub(repo, confirm: accept, target: target),
        PluginInstallResult.current,
      );
      expect(requests.length, 3);
      assetId++;
      payload = _zip(_package('replacement'));
      await expectLater(
        installer.installGithub(repo, confirm: accept, target: target),
        throwsA(PluginInstallError.download),
      );
      expect(service.tasks.tasks.first.status, TaskStatus.failed);
      expect(service.tasks.tasks.first.outputPath, isNull);
      expect(executable.readAsStringSync(), 'release');
      digest = sha256.convert(payload).toString();
      expect(
        await installer.installGithub(repo, confirm: accept, target: target),
        PluginInstallResult.updated,
      );
      expect(executable.readAsStringSync(), 'replacement');
    },
  );

  test('cancelling a partial download discards the staged ZIP', () async {
    final tasks = service.tasks;
    double? progress;
    void cancelAfterChunk() {
      final task = tasks.tasks.single;
      final value = task.progress;
      if (value != null &&
          value > 0 &&
          value < 1 &&
          !task.cancellationRequested) {
        progress = value;
        tasks.cancel(task.id);
      }
    }

    tasks.addListener(cancelAfterChunk);
    final result = await installer.installGithub(
      repo,
      confirm: (_) => fail('unexpected preview'),
    );
    tasks.removeListener(cancelAfterChunk);
    expect(progress, (payload.length ~/ 2) / payload.length);
    expect(result, PluginInstallResult.cancelled);
    expect(tasks.tasks.single.status, TaskStatus.cancelled);
    expect(tasks.tasks.single.error, isNull);
    expect(tasks.activities, isEmpty);
    expect(
      Directory(service.pluginFolder).parent.listSync().single.path,
      service.pluginFolder,
    );
    expect(executable.existsSync(), isFalse);
  });

  test(
    'cancelling while waiting for approval prevents a late install',
    () async {
      final waiting = Completer<PluginPreview>();
      final approval = Completer<bool>();
      final operation = installer.installLocal(
        folder.path,
        confirm: (preview) {
          waiting.complete(preview);
          return approval.future;
        },
      );
      final preview = await waiting.future;
      expect(PluginInstaller(service).busy, isTrue);
      await service.tasks.cancelAndWait();
      await preview.cancelled;
      approval.complete(true);
      expect(await operation, PluginInstallResult.cancelled);
      expect(service.tasks.tasks.single.status, TaskStatus.cancelled);
      expect(installer.busy, isFalse);
      expect(executable.existsSync(), isFalse);
      expect(File(preview.plugin.path).existsSync(), isFalse);
    },
  );

  test('GitHub rate limits are distinct from other access failures', () async {
    final rateLimitMessage = localizationsFor(service.settings.language)
        .mpGithubRateLimited;
    final logs = AppLogService(paths: service.paths)
      ..attachTasks(service.tasks);
    addTearDown(() async {
      await logs.close();
      logs.dispose();
    });
    for (final remaining in ['0', '1']) {
      var requestCount = 0;
      final client = MockClient((_) async {
        requestCount++;
        return http.Response(
          'private response data',
          HttpStatus.forbidden,
          headers: {
            'x-ratelimit-remaining': remaining,
            'set-cookie': 'private header data',
          },
        );
      });
      addTearDown(client.close);
      final github = PluginInstaller(service, client);
      await expectLater(
        github.installGithub(repo, confirm: accept),
        throwsA(
          remaining == '0'
              ? PluginInstallError.rateLimited
              : PluginInstallError.download,
        ),
      );
      final task = service.tasks.tasks.first;
      expect(task.status, TaskStatus.failed);
      expect(
        task.logs,
        contains(remaining == '0' ? rateLimitMessage : 'HTTP 403'),
      );
      expect(task.logs.join(), isNot(contains('private')));
      expect(requestCount, 1);
    }
    await logs.flush();
    expect(
      logs.entries.where((entry) => entry.level == LogLevel.error),
      hasLength(2),
    );
    expect(logs.entries.map((entry) => entry.message), contains('HTTP 403'));
    expect(
      logs.entries.map((entry) => entry.message),
      contains(rateLimitMessage),
    );
    expect(
      logs.entries.map((entry) => entry.message).join(),
      isNot(contains('private')),
    );
  });

  test('a replaced plugin directory cannot be updated or uninstalled from stale rows', () async {
    await installer.installLocal(folder.path, confirm: accept);
    final stale = service.plugins.single;
    final replacement = _manifest.replaceFirst('id = "demo"', 'id = "other"');
    await expectLater(
      installer.installLocal(
        folder.path,
        target: stale,
        confirm: (_) async {
          await File(stale.path).writeAsString(replacement);
          return true;
        },
      ),
      throwsA(PluginInstallError.conflict),
    );
    await expectLater(
      installer.uninstall(stale),
      throwsA(PluginInstallError.conflict),
    );
    expect(await File(stale.path).readAsString(), replacement);
  });

  test('unsafe and ambiguous archives fail before confirmation', () async {
    final zip = File(p.join(root.path, 'invalid.zip'));
    for (final path in [
      '../escape',
      r'C:\escape',
      'demo.exe:stream',
      'DEMO.EXE',
      'nested/plugin.toml',
    ]) {
      zip.writeAsBytesSync(_zip({..._package('bad'), path: 'bad'}));
      await expectLater(
        installer.installLocal(
          zip.path,
          confirm: (_) => fail('unexpected preview'),
        ),
        throwsA(PluginInstallError.package),
        reason: path,
      );
    }
    expect(executable.existsSync(), isFalse);
  });

  test(
    'a late lock aborts an update and a failed swap restores the old files',
    () async {
      await installer.installLocal(folder.path, confirm: accept);
      await expectLater(
        installer.installLocal(
          folder.path,
          confirm: (preview) async {
            service.phase = RoomPhase.active;
            return true;
          },
        ),
        throwsA(PluginInstallError.locked),
      );
      service.phase = RoomPhase.idle;
      await expectLater(
        installer.installLocal(
          folder.path,
          confirm: (preview) async {
            await File(preview.plugin.path).parent.delete(recursive: true);
            return true;
          },
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(executable.readAsStringSync(), 'local');
    },
  );

  test('a bundled plugin cannot be overwritten or uninstalled', () async {
    final bundled = await service.inspectPlugin(folder.parent.path);
    service.plugins = [bundled];
    await expectLater(
      installer.installLocal(folder.path, confirm: accept),
      throwsA(PluginInstallError.conflict),
    );
    await expectLater(
      installer.uninstall(bundled),
      throwsA(PluginInstallError.conflict),
    );
    expect(folder.existsSync(), isTrue);
  });
}
