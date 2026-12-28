import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/features/patching/patching_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temporary;
  late Directory game;
  late PatchingService patching;
  late PatchTarget target;

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('online-fix-archive-');
    game = await Directory(p.join(temporary.path, 'game')).create();
    final paths = AppPaths(p.join(temporary.path, 'app'));
    patching = PatchingService(paths: paths, settings: SettingsStore(paths));
    target = PatchTarget(appId: 123, directory: game.path, gameVersion: '100');
  });
  tearDown(() => temporary.delete(recursive: true));

  Future<void> existing(String relative, String text) async {
    final file = File(p.join(game.path, relative));
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }

  Future<PatchInstallPlan> prepare(
    Map<String, String> contents, {
    String? archiveRoot,
  }) async {
    final archive = Archive();
    for (final entry in contents.entries) {
      archive.addFile(ArchiveFile.string(entry.key, entry.value));
    }
    final file = File(p.join(temporary.path, 'fix.zip'));
    await file.writeAsBytes(ZipEncoder().encode(archive));
    return patching.prepareArchive(
      target,
      file.path,
      downloadId: 'online-fix',
      archiveSha256: (await sha256.bind(file.openRead()).first).toString(),
      kind: 'fix',
      archiveRoot: archiveRoot,
    );
  }

  test(
    'flat online fix maps the whole package to the unique game folder',
    () async {
      await existing('Binaries/Win64/steam_api64.dll', 'original');
      await existing('Binaries/Win64/game.exe', 'game');
      var plan = await prepare({
        'steam_api64.dll': 'patched',
        'OnlineFix.ini': 'config',
        'game.exe': 'loader',
      });
      expect(plan.destinationRoot, p.join('Binaries', 'Win64'));
      expect(
        plan.preview.replacedFiles,
        contains(p.join('Binaries', 'Win64', 'steam_api64.dll')),
      );
      plan = await patching.selectExecutables(plan, {
        p.join('Binaries', 'Win64', 'game.exe'),
      });
      expect(plan.destinationRoot, p.join('Binaries', 'Win64'));
      final result = await patching.executeInstall(plan);
      expect(
        await File(p.join(game.path, 'Binaries', 'Win64', 'steam_api64.dll'))
            .readAsString(),
        'patched',
      );
      expect(
        await File(p.join(game.path, 'Binaries', 'Win64', 'game.exe'))
            .readAsString(),
        'game',
      );
      expect(await File(p.join(game.path, 'OnlineFix.ini')).exists(), isFalse);
      await File(p.join(temporary.path, 'fix.zip')).delete();
      await patching.executeUninstall(
        await patching.prepareUninstall(target, result.installation.id),
      );
      expect(
        await File(p.join(game.path, 'Binaries', 'Win64', 'steam_api64.dll'))
            .readAsString(),
        'original',
      );
      expect(
        await File(p.join(game.path, 'Binaries', 'Win64', 'OnlineFix.ini'))
            .exists(),
        isFalse,
      );
    },
  );

  test(
    'matched wrapper is removed while actual game subdirectories stay',
    () async {
      await existing('Binaries/Win64/steam_api64.dll', 'original');
      final plan = await prepare({
        'Fix/Binaries/Win64/steam_api64.dll': 'patched',
        'Fix/Binaries/Win64/OnlineFix.ini': 'config',
      });
      expect(plan.archiveRoot, 'Fix');
      expect(plan.destinationRoot, isNull);
      expect(plan.preview.replacedFiles, [
        p.join('Binaries', 'Win64', 'steam_api64.dll'),
      ]);
      expect(plan.preview.addedFiles, [
        p.join('Binaries', 'Win64', 'OnlineFix.ini'),
      ]);
    },
  );

  test(
    'existing relative paths keep bin directory and package root files',
    () async {
      await existing('bin/steam_api64.dll', 'original');
      final plan = await prepare({
        'bin/steam_api64.dll': 'patched',
        'OnlineFix.ini': 'config',
      });
      expect(plan.archiveRoot, isNull);
      expect(plan.destinationRoot, isNull);
      expect(plan.preview.replacedFiles, [p.join('bin', 'steam_api64.dll')]);
      expect(plan.preview.addedFiles, ['OnlineFix.ini']);
    },
  );

  test(
    'archive aligns a wrapped game payload alongside root documentation',
    () async {
      final apiPath = p.join(
        'Raft_Data',
        'Plugins',
        'x86_64',
        'steam_api64.dll',
      );
      final executable = File(p.join(game.path, 'Raft.exe'));
      final api = File(p.join(game.path, apiPath));
      await existing('Raft.exe', 'original executable');
      await existing(apiPath, 'original api');
      const contents = {
        'Raft局域网补丁/Raft.exe': 'patched executable',
        'Raft局域网补丁/Raft_Data/Plugins/x86_64/steam_api64.dll': 'patched api',
        'Raft局域网补丁/winmm.dll': 'loader',
        '使用教程.txt': 'instructions',
      };
      final plan = await prepare(contents);
      expect(
        plan.preview.replacedFiles,
        unorderedEquals(['Raft.exe', apiPath]),
      );
      expect(
        plan.preview.addedFiles,
        unorderedEquals(['winmm.dll', '使用教程.txt']),
      );
      expect(plan.archiveRoot, isNull);
      final installed = await patching.executeInstall(plan);
      expect(await executable.readAsString(), 'patched executable');
      expect(await api.readAsString(), 'patched api');
      expect(
        await File(p.join(game.path, 'winmm.dll')).readAsString(),
        'loader',
      );
      expect(await Directory(p.join(game.path, 'Raft局域网补丁')).exists(), isFalse);
      final repeated = await prepare(
        contents,
        archiveRoot: installed.installation.archiveRoot,
      );
      expect(repeated.isNoOp, isTrue);
      await patching.executeUninstall(
        await patching.prepareUninstall(target, installed.installation.id),
      );
      expect(await executable.readAsString(), 'original executable');
      expect(await api.readAsString(), 'original api');
      expect(await File(p.join(game.path, 'winmm.dll')).exists(), isFalse);
    },
  );

  test(
    'archive realigns files previously added under a packaging wrapper',
    () async {
      await existing('api.dll', 'original');
      const contents = {'Fix/api.dll': 'patch', 'Fix/helper.dll': 'helper'};
      await patching.executeInstall(
        await patching.prepareFiles(
          target,
          {
            for (final entry in contents.entries)
              entry.key: Uint8List.fromList(utf8.encode(entry.value)),
          },
          downloadId: 'online-fix',
          kind: 'fix',
        ),
      );
      final plan = await prepare(contents);
      expect(plan.preview.replacedFiles, ['api.dll']);
      expect(plan.preview.addedFiles, ['helper.dll']);
      final installed = await patching.executeInstall(plan);
      expect(await File(p.join(game.path, 'api.dll')).readAsString(), 'patch');
      expect(await File(p.join(game.path, 'Fix', 'api.dll')).exists(), isFalse);
      expect(
        await File(p.join(game.path, 'helper.dll')).readAsString(),
        'helper',
      );
      await patching.executeUninstall(
        await patching.prepareUninstall(target, installed.installation.id),
      );
      expect(
        await File(p.join(game.path, 'api.dll')).readAsString(),
        'original',
      );
    },
  );

  test(
    'ambiguous and unmatched destinations retain the package structure',
    () async {
      await existing('first/steam_api64.dll', 'first');
      await existing('second/steam_api64.dll', 'second');
      final ambiguous = await prepare({'steam_api64.dll': 'patched'});
      expect(ambiguous.destinationRoot, isNull);
      expect(ambiguous.preview.addedFiles, ['steam_api64.dll']);
      final installed = await patching.executeInstall(ambiguous);
      expect(
        await File(p.join(game.path, 'steam_api64.dll')).readAsString(),
        'patched',
      );
      await patching.executeUninstall(
        await patching.prepareUninstall(target, installed.installation.id),
      );
      final unmatched = await prepare({'unrelated.dll': 'patched'});
      expect(unmatched.destinationRoot, isNull);
      expect(unmatched.preview.addedFiles, ['unrelated.dll']);
      expect(
        await File(p.join(game.path, 'first', 'steam_api64.dll'))
            .readAsString(),
        'first',
      );
      expect(
        await File(p.join(game.path, managedPatchManifestFileName)).exists(),
        isFalse,
      );
    },
  );

  test(
    'alignment preserves distinct files when mapped paths collide',
    () async {
      await existing('steam_api64.dll', 'original');
      final plan = await prepare({
        'Fix/steam_api64.dll': 'patched',
        'Fix/settings.ini': 'inside',
        'settings.ini': 'outside',
      });
      expect(plan.archiveRoot, isNull);
      expect(plan.preview.replacedFiles, isEmpty);
      final installed = await patching.executeInstall(plan);
      expect(
        await File(p.join(game.path, 'Fix', 'settings.ini')).readAsString(),
        'inside',
      );
      expect(
        await File(p.join(game.path, 'settings.ini')).readAsString(),
        'outside',
      );
      await patching.executeUninstall(
        await patching.prepareUninstall(target, installed.installation.id),
      );
      expect(
        await File(p.join(game.path, 'steam_api64.dll')).readAsString(),
        'original',
      );
    },
  );

  test('data patches align against existing nonbinary game files', () async {
    await existing('Data/game.pak', 'original');
    final plan = await prepare({
      'Fix/Data/game.pak': 'patched',
      'Fix/Data/new.pak': 'new',
      'readme.txt': 'instructions',
    });
    expect(plan.preview.replacedFiles, [p.join('Data', 'game.pak')]);
    expect(
      plan.preview.addedFiles,
      unorderedEquals([p.join('Data', 'new.pak'), 'readme.txt']),
    );
  });

  test(
    'external decoder rejects unsafe paths and duplicates before extraction',
    () async {
      for (final names in [
        ['../escape.dll'],
        ['same.dll', 'SAME.dll'],
      ]) {
        final content = Archive();
        for (final name in names) {
          content.addFile(ArchiveFile.string(name, 'fixture'));
        }
        // 7-Zip detects the format from bytes, independently of the extension.
        final archive = File(p.join(temporary.path, 'renamed.rar'));
        await archive.writeAsBytes(ZipEncoder().encode(content));
        await expectLater(
          readArchiveFiles(archive.path),
          throwsA(isA<FormatException>()),
        );
        expect(
          await File(p.join(temporary.path, 'escape.dll')).exists(),
          isFalse,
        );
      }
    },
    skip: !Platform.isWindows,
  );

  test(
    'bundled decoder reads encrypted 7z and rejects the wrong password',
    () async {
      final archive = File(p.join(temporary.path, 'encrypted.7z'));
      await archive.writeAsBytes(
        base64Decode(
          'N3q8ryccAAQJdDoZsAAAAAAAAAAwAAAAAAAAAHCTjiP6xMW+ykoxYH2sZfqIX3Wi9O52iBVFGbgy4t9kDFsnwi/O+9jebbimmNqlJog4BFiTBaqFltJaBX2cN2MLxhOg/ukwEDaJK1VL+6W+0H3HPZHapAk0Xtj2FyjGj9ChOOlvOGOhFElRFPxmFE6k2v6SoyH7HNsJ49V7ZpAt0I5atOHme0v9F6rApGYXVrO64D7ZFwdIGHaYgrvnxBkiBtCPxAppA0GcxjWvbvyUoJHp9RcGIAEJgJAABwsBAAEkBvEHARJTD74lg7CLx3h2m0xoS8HGIk4MgIoKAeB3yUAAAA==',
        ),
      );
      expect(
        supportsPatchArchive(archive.path, password: 'online-fix.me'),
        isTrue,
      );
      final files = await readArchiveFiles(
        archive.path,
        password: 'online-fix.me',
      );
      expect(utf8.decode(files['steam_api64.dll']!), 'archive-fixture');
      await expectLater(
        readArchiveFiles(archive.path, password: 'wrong'),
        throwsA(isA<FormatException>()),
      );
    },
    skip: !Platform.isWindows,
  );
}
