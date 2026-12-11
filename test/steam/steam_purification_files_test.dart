import 'dart:convert';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/steam/steam_purification_files.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:win32/win32.dart'
    show FILE_ATTRIBUTE_READONLY, GetFileAttributes, SetFileAttributes;

void main() {
  const files = SteamPurificationFiles();
  late Directory fixtureRoot, fixture, steam;

  Future<File> write(String relative, [String content = 'fixture']) async {
    final file = File(p.join(steam.path, relative));
    await file.parent.create(recursive: true);
    return file.writeAsString(content, encoding: utf8);
  }

  void readOnly(File file, bool enabled) {
    if (!Platform.isWindows) return;
    final native = file.path.toNativeUtf16();
    try {
      final attributes = GetFileAttributes(native);
      expect(attributes, isNot(-1));
      expect(
        SetFileAttributes(
          native,
          enabled
              ? attributes | FILE_ATTRIBUTE_READONLY
              : attributes & ~FILE_ATTRIBUTE_READONLY,
        ),
        isNot(0),
      );
    } finally {
      malloc.free(native);
    }
  }

  setUp(() async {
    fixtureRoot = await Directory(
      p.join(
        Directory.current.path,
        '.temp',
        'steam-purification',
        'files-agent',
        'fixtures',
      ),
    ).create(recursive: true);
    fixture = await fixtureRoot.createTemp('cleanup-');
    steam = await Directory(p.join(fixture.path, 'Steam')).create();
    await write('steam.exe');
  });

  tearDown(() async {
    final config = File(p.join(steam.path, 'Steam.cfg'));
    if (await config.exists()) readOnly(config, false);
    if (!p.isWithin(fixtureRoot.absolute.path, fixture.absolute.path)) {
      throw StateError('Fixture escaped the test workspace');
    }
    await fixture.delete(recursive: true);
  });

  test(
    'cleans client files while retaining libraries and application data',
    () async {
      final preserved = [
        p.join('steamapps', 'common', 'Game', 'game.exe'),
        p.join('userdata', '123', '456', 'remote', 'save.dat'),
        p.join('depotcache', '456.manifest'),
        p.join('steam', 'games', 'icon.ico'),
        p.join('config', 'avatarcache', 'avatar.jpg'),
        p.join('config', 'depotcache', '456.manifest'),
        p.join('config', 'ststeam', '123.lua'),
        p.join('config', 'stplug-in', 'Game.LUA'),
        p.join('config', 'stplug-in', 'Game.KS'),
        p.join('config', 'config.vdf'),
        p.join('config', 'libraryfolders.vdf'),
        p.join('config', 'loginusers.vdf'),
        p.join('config', 'remoteclients.vdf'),
        p.join('config', 'old_DialogConfig_123.VDF'),
        p.join('config', 'autoexec.lua'),
        p.join('appcache', 'stats', 'UserGameStats.bin'),
        p.join('package', 'beta'),
        p.join('cloud_redirect', 'config.json'),
        'OpenSteamTool.toml',
      ];
      final removed = [
        'Steam.cfg',
        'wsock32.dll',
        'cloud_redirect.dll',
        p.join('bin', 'steamclient64.dll'),
        p.join('logs', 'bootstrap_log.txt'),
        p.join('config', 'unmanaged.vdf'),
        p.join('config', 'stplug-in', 'old_SteamTool_Game.lua'),
        p.join('config', 'stplug-in', 'readme.txt'),
        p.join('config', 'stplug-in', 'old', 'game.lua'),
        p.join('appcache', 'httpcache', 'cache.bin'),
        p.join('appcache', 'appinfo', 'appinfo_0.vdf'),
        p.join('appcache', 'appinfo.vdf'),
        p.join('package', 'steam_client_win64.manifest'),
      ];
      for (final path in [...preserved, ...removed]) {
        await write(path);
      }
      readOnly(File(p.join(steam.path, 'Steam.cfg')), true);
      final stool = await Directory(p.join(fixture.path, 'Roaming', 'Stool'))
          .create(recursive: true);
      await File(p.join(stool.path, 'tool.json'))
          .writeAsString('{}', encoding: utf8);

      final plan = await files.prepare(
        steamPath: steam.path,
        stoolPath: stool.path,
      );
      final result = await files.clean(plan);

      expect(result.deletedCount, greaterThan(removed.length));
      expect(result.skippedCount, 0);
      for (final path in ['steam.exe', ...preserved]) {
        expect(
          await File(p.join(steam.path, path)).readAsString(encoding: utf8),
          'fixture',
          reason: path,
        );
      }
      for (final path in removed) {
        expect(
          await File(p.join(steam.path, path)).exists(),
          isFalse,
          reason: path,
        );
      }
      expect(await stool.exists(), isFalse);
    },
  );

  test(
    'protects caller-owned save paths and leaves later-created children',
    () async {
      final save = p.join(steam.path, 'Cloud_Archiving', 'save.dat');
      await write(p.join('Cloud_Archiving', 'save.dat'), 'save');
      await write(p.join('custom', 'preserved.dat'), 'custom');
      await write(p.join('custom', 'removed.dat'));
      await write(p.join('logs', 'old.log'));
      final stool = await Directory(p.join(fixture.path, 'Roaming', 'Stool'))
          .create(recursive: true);
      final stoolSave = await File(p.join(stool.path, 'save.dat'))
          .writeAsString('stool save', encoding: utf8);
      final stoolResidual = await File(p.join(stool.path, 'residual.dat'))
          .writeAsString('residual', encoding: utf8);
      final plan = await files.prepare(
        steamPath: steam.path,
        stoolPath: stool.path,
        protectedPaths: [
          p.dirname(save),
          p.join(steam.path, 'custom', 'preserved.dat'),
          stoolSave.path,
        ],
      );
      await write(p.join('logs', 'new.log'), 'new');

      final result = await files.clean(plan);

      expect(await File(save).readAsString(encoding: utf8), 'save');
      expect(await stoolSave.readAsString(encoding: utf8), 'stool save');
      expect(await stoolResidual.exists(), isFalse);
      expect(await stool.exists(), isTrue);
      expect(
        await File(p.join(steam.path, 'custom', 'preserved.dat'))
            .readAsString(encoding: utf8),
        'custom',
      );
      expect(
        await File(p.join(steam.path, 'custom', 'removed.dat')).exists(),
        isFalse,
      );
      expect(
        await File(p.join(steam.path, 'logs', 'old.log')).exists(),
        isFalse,
      );
      expect(
        await File(p.join(steam.path, 'logs', 'new.log'))
            .readAsString(encoding: utf8),
        'new',
      );
      expect(result.skippedCount, 1);
    },
  );

  test(
    'rejects invalid roots and relative protection before deleting',
    () async {
      await write('wsock32.dll');
      for (final root in [
        'Steam',
        p.rootPrefix(steam.path),
        p.join(fixture.path, 'missing'),
      ]) {
        await expectLater(
          files.prepare(steamPath: root),
          throwsA(isA<SteamPurificationFileException>()),
        );
      }
      await expectLater(
        files.prepare(steamPath: steam.path, protectedPaths: ['relative-save']),
        throwsA(isA<SteamPurificationFileException>()),
      );
      expect(await File(p.join(steam.path, 'wsock32.dll')).exists(), isTrue);
    },
  );

  test('cancellation leaves the prepared files untouched', () async {
    final file = await write('wsock32.dll');
    final plan = await files.prepare(steamPath: steam.path);
    final task = TaskProgress('cleanup', 'Cleanup')
      ..cancellationRequested = true;

    await expectLater(
      files.clean(plan, context: TaskContext(task, () {})),
      throwsA(isA<TaskCancelled>()),
    );

    expect(await file.exists(), isTrue);
  });

  test(
    'removes an external directory link without traversing its target',
    () async {
      final external = await Directory(p.join(fixture.path, 'external'))
          .create();
      final saved = await File(p.join(external.path, 'save.dat'))
          .writeAsString('save', encoding: utf8);
      final link = await Link(p.join(steam.path, 'linked'))
          .create(external.path);

      final result = await files.clean(
        await files.prepare(steamPath: steam.path),
      );

      expect(result.skippedCount, 0);
      expect(
        await FileSystemEntity.type(link.path, followLinks: false),
        FileSystemEntityType.notFound,
      );
      expect(await saved.readAsString(encoding: utf8), 'save');
    },
  );

  test('a parent replaced with a link is skipped and logged', () async {
    await write(p.join('bin', 'client.dll'));
    final plan = await files.prepare(steamPath: steam.path);
    final external = await Directory(p.join(fixture.path, 'external')).create();
    final saved = await File(p.join(external.path, 'client.dll'))
        .writeAsString('outside', encoding: utf8);
    await Directory(p.join(steam.path, 'bin'))
        .rename(p.join(fixture.path, 'original-bin'));
    await Link(p.join(steam.path, 'bin')).create(external.path);
    final task = TaskProgress('cleanup', 'Cleanup');

    final result = await files.clean(plan, context: TaskContext(task, () {}));

    expect(result.skippedCount, greaterThan(0));
    expect(task.logs, isNotEmpty);
    expect(await saved.readAsString(encoding: utf8), 'outside');
  });
}
