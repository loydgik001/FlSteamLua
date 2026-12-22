import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/features/patching/goldberg_game_settings.dart';
import 'package:fl_steam_lua/features/patching/goldberg_capabilities.dart';
import 'package:fl_steam_lua/features/patching/offline_patch_config.dart';
import 'package:fl_steam_lua/features/patching/patch_ini.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temporary;
  late Directory templates;
  late Directory game;
  late GoldbergGameSettingsService service;

  Future<void> writeTemplate(String relative, String text) async {
    final file = File(p.joinAll([templates.path, ...p.posix.split(relative)]));
    await file.parent.create(recursive: true);
    await file.writeAsString(text, encoding: utf8);
  }

  Future<void> writeGenerated(String root, String relative, String text) async {
    final file = File(p.joinAll([root, ...p.posix.split(relative)]));
    await file.parent.create(recursive: true);
    await file.writeAsString(text, encoding: utf8);
  }

  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('goldberg-settings-');
    templates = Directory(p.join(temporary.path, 'steam_settings.EXAMPLE'));
    game = Directory(p.join(temporary.path, 'game'));
    await templates.create();
    await game.create();
    service = GoldbergGameSettingsService(
      packageTemplateDirectory: templates.path,
    );
  });

  tearDown(() async {
    await temporary.delete(recursive: true);
  });

  test(
    'discovers only Steam API DLL parents and falls back to the game root',
    () async {
      final root = p.normalize(game.absolute.path);
      expect(await service.configurationLocations(game.path), [root]);
      await writeGenerated(
        game.path,
        'Game_Data/Plugins/steam_api.dll',
        'fixture',
      );
      expect(await service.configurationLocations(game.path), [
        p.join(root, 'Game_Data', 'Plugins'),
      ]);
      for (final relative in [
        'steam_api.dll',
        'steam_api64.dll',
        'Game_Data/Plugins/steam_api.dll',
        'Game_Data/Plugins/steam_api64.dll',
        'Alpha/x64/STEAM_API64.DLL',
        'unused/steam_api.dll.bak',
      ]) {
        await writeGenerated(game.path, relative, 'fixture');
      }

      final locations = await service.configurationLocations(
        p.join(game.path, 'unused', '..'),
      );

      expect(locations, [
        root,
        p.join(root, 'Alpha', 'x64'),
        p.join(root, 'Game_Data', 'Plugins'),
      ]);
    },
  );

  test(
    'loads bundled templates in memory without creating game files',
    () async {
      await writeTemplate(
        'configs.main.EXAMPLE.ini',
        '# preserve this comment\n[main::connectivity]\nlisten_port=47584\n',
      );
      await writeTemplate('controller.EXAMPLE/MenuControls.txt', 'A=ButtonA\n');
      await writeTemplate('achievements_EXAMPLE.json', '[{"name":"first"}]');

      final profile = await service.load(game.path);
      expect(profile['configs.main.ini'].existsOnDisk, isFalse);
      expect(
        profile['configs.main.ini'].templateText,
        contains('# preserve this comment'),
      );
      expect(profile['configs.main.ini'].rawText, isEmpty);
      expect(profile['configs.main.ini'].iniEntries, isEmpty);
      expect(profile['achievements.json'].templateText, '[{"name":"first"}]');
      expect(
        profile['controller/MenuControls.txt'].templateText,
        'A=ButtonA\n',
      );
      expect(await Directory(profile.settingsDirectory).exists(), isFalse);
    },
  );

  test(
    'saves only changed dirty documents and preserves untouched files',
    () async {
      final settingsDirectory = Directory(p.join(game.path, 'steam_settings'));
      await settingsDirectory.create();
      final userFile = File(p.join(settingsDirectory.path, 'configs.user.ini'));
      await userFile.writeAsString(
        '[user::general]\n# user note\naccount_name=Before\nunknown_key=keep\n',
        encoding: utf8,
      );
      final mainFile = File(p.join(settingsDirectory.path, 'configs.main.ini'));
      await mainFile.writeAsString('[main::general]\nunknown=untouched\n');
      await writeTemplate(
        'configs.main.EXAMPLE.ini',
        '[main::general]\nflag=0\n',
      );

      final profile = await service.load(game.path);
      final changedUser = profile['configs.user.ini'].withIniEntries([
        const PatchIniEntry(
          section: 'user::general',
          key: 'account_name',
          value: 'After',
        ),
      ]);
      final changedMain = profile['configs.main.ini'].withRawText(
        'should not save',
      );
      final staged = profile
          .withDocument(changedUser)
          .withDocument(changedMain);

      final saved = await service.save(
        staged,
        dirtyPaths: {'configs.user.ini'},
      );
      final userText = await userFile.readAsString(encoding: utf8);
      expect(userText, contains('# user note'));
      expect(userText, contains('account_name=After'));
      expect(userText, contains('unknown_key=keep'));
      expect(
        await mainFile.readAsString(),
        '[main::general]\nunknown=untouched\n',
      );
      expect(
        saved['configs.main.ini'].rawText,
        '[main::general]\nunknown=untouched\n',
      );
      expect(saved['configs.user.ini'].isDirty, isFalse);
    },
  );

  test('single-player save preserves existing LAN values and permits offline compatibility changes', () async {
    const original =
        '# Keep local notes\n[main::connectivity]\n'
        'listen_port=47584\ndisable_networking=1\noffline=0\n'
        '[overlay::general]\nenable_experimental_overlay=0\n';
    await writeGenerated(
      game.path,
      'steam_settings/configs.main.ini',
      original,
    );
    final profile = await service.load(game.path);
    final changed = profile['configs.main.ini'].withIniEntries([
      const PatchIniEntry(
        section: 'main::connectivity',
        key: 'offline',
        value: '1',
      ),
      const PatchIniEntry(
        section: 'main::misc',
        key: 'force_steamhttp_success',
        value: '1',
      ),
    ]);

    final saved = await service.save(
      profile.withDocument(changed),
      capabilities: const GoldbergCapabilities.fromBuild(
        OfflinePatchBuild.regular,
      ),
    );
    final text = saved['configs.main.ini'].rawText;
    expect(text, contains('# Keep local notes'));
    expect(text, contains('listen_port=47584'));
    expect(text, contains('disable_networking=1'));
    expect(text, contains('enable_experimental_overlay=0'));
    expect(text, contains('offline=1'));
    expect(text, contains('force_steamhttp_success=1'));
    expect(saved['configs.main.ini'].isDirty, isFalse);
  });

  test('single-player save rejects LAN and overlay edits before any dirty file is written', () async {
    const original =
        '[main::connectivity]\nlisten_port=47584\ndisable_networking=1\n';
    const originalUser = '[user::general]\naccount_name=Before\n';
    await writeGenerated(
      game.path,
      'steam_settings/configs.main.ini',
      original,
    );
    await writeGenerated(
      game.path,
      'steam_settings/configs.user.ini',
      originalUser,
    );
    final profile = await service.load(game.path);
    final changedUser = profile['configs.user.ini'].withIniEntries([
      const PatchIniEntry(
        section: 'user::general',
        key: 'account_name',
        value: 'After',
      ),
    ]);
    final drafts = [
      original.replaceFirst('47584', '47585'),
      original.replaceFirst('listen_port=47584\n', ''),
      '$original[overlay::general]\nenable_experimental_overlay=1\n',
    ];
    for (final draft in drafts) {
      await expectLater(
        service.save(
          profile
              .withDocument(changedUser)
              .withDocument(profile['configs.main.ini'].withRawText(draft)),
          dirtyPaths: {'configs.user.ini', 'configs.main.ini'},
          capabilities: const GoldbergCapabilities.fromBuild(
            OfflinePatchBuild.regular,
          ),
        ),
        throwsA(isA<GoldbergUnsupportedFeatureException>()),
      );
      expect(
        await File(p.join(game.path, 'steam_settings', 'configs.user.ini'))
            .readAsString(encoding: utf8),
        originalUser,
      );
      expect(
        await File(p.join(game.path, 'steam_settings', 'configs.main.ini'))
            .readAsString(encoding: utf8),
        original,
      );
    }

    for (final path in ['configs.overlay.ini', 'custom_broadcasts.txt']) {
      await expectLater(
        service.save(
          profile.withDocument(profile[path].withRawText('changed\n')),
          capabilities: const GoldbergCapabilities.fromBuild(
            OfflinePatchBuild.regular,
          ),
        ),
        throwsA(isA<GoldbergUnsupportedFeatureException>()),
      );
      expect(
        await File(p.join(game.path, 'steam_settings', path)).exists(),
        isFalse,
      );
    }
  });

  test(
    'experimental and Steam client saves permit LAN and overlay edits',
    () async {
      for (final build in [
        OfflinePatchBuild.experimental,
        OfflinePatchBuild.steamClient,
      ]) {
        final profile = await service.load(game.path);
        final main = profile['configs.main.ini'].withRawText(
          '[main::connectivity]\nlisten_port=47585\ndisable_networking=0\n',
        );
        final overlay = profile['configs.overlay.ini'].withRawText(
          '[overlay::general]\nenable_experimental_overlay=1\n',
        );
        final saved = await service.save(
          profile.withDocument(main).withDocument(overlay),
          capabilities: GoldbergCapabilities.fromBuild(build),
        );
        expect(saved['configs.main.ini'].rawText, main.rawText);
        expect(saved['configs.overlay.ini'].rawText, overlay.rawText);
      }
    },
  );

  test('supports editing JSON without losing unknown fields', () async {
    const original = '{\n  "known": 1,\n  "new_to_ui": {"keep": true}\n}\n';
    await writeGenerated(
      game.path,
      'steam_settings/achievements.json',
      original,
    );
    final profile = await service.load(game.path);
    final value = Map<String, dynamic>.from(
      profile['achievements.json'].jsonValue! as Map,
    )..['known'] = 2;
    final updated = profile['achievements.json'].withJsonValue(value);
    expect(updated.jsonValue, {
      'known': 2,
      'new_to_ui': {'keep': true},
    });
    expect(updated.isDirty, isTrue);
  });

  test('delete only removes explicitly selected managed files', () async {
    final settingsDirectory = Directory(p.join(game.path, 'steam_settings'));
    await settingsDirectory.create();
    final achievements = File(
      p.join(settingsDirectory.path, 'achievements.json'),
    );
    final custom = File(p.join(settingsDirectory.path, 'custom.txt'));
    await achievements.writeAsString('[]');
    await custom.writeAsString('keep');

    final profile = await service.load(game.path);
    final afterDelete = await service.delete(profile, {'achievements.json'});
    expect(await achievements.exists(), isFalse);
    expect(await custom.readAsString(), 'keep');
    expect(afterDelete['achievements.json'].existsOnDisk, isFalse);
    await expectLater(
      service.delete(profile, {'../outside.txt'}),
      throwsArgumentError,
    );
  });

  test(
    'merges generated INI defaults but leaves game values and JSON intact',
    () async {
      final settingsDirectory = Directory(p.join(game.path, 'steam_settings'));
      await settingsDirectory.create();
      final currentIni = File(
        p.join(settingsDirectory.path, 'configs.main.ini'),
      );
      await currentIni.writeAsString(
        '# game comment\n[main::general]\ncustom=1\nlisten_port=12345\n',
        encoding: utf8,
      );
      final currentJson = File(
        p.join(settingsDirectory.path, 'achievements.json'),
      );
      await currentJson.writeAsString('{"game":"custom"}');
      final generated = Directory(p.join(temporary.path, 'generated'));
      await generated.create();
      await writeGenerated(
        generated.path,
        'configs.main.ini',
        '[main::general]\nlisten_port=47584\nnew_default=1\n',
      );
      await writeGenerated(
        generated.path,
        'achievements.json',
        '{"game":"generated"}',
      );
      await writeGenerated(generated.path, 'stats.json', '[{"name":"score"}]');

      await service.load(game.path);
      final merged = await service.mergeGeneratedSettings(
        await service.load(game.path),
        generatedSettingsDirectory: generated.path,
      );
      final ini = await currentIni.readAsString(encoding: utf8);
      expect(ini, contains('# game comment'));
      expect(ini, contains('listen_port=12345'));
      expect(ini, contains('new_default=1'));
      expect(await currentJson.readAsString(), '{"game":"custom"}');
      expect(
        await File(p.join(settingsDirectory.path, 'stats.json')).readAsString(),
        '[{"name":"score"}]',
      );
      expect(merged['stats.json'].existsOnDisk, isTrue);

      await service.mergeGeneratedSettings(
        merged,
        generatedSettingsDirectory: generated.path,
        replacePaths: {'achievements.json'},
      );
      expect(await currentJson.readAsString(), '{"game":"generated"}');
    },
  );

  test(
    'exposes bundled files by type/category and reads additional text configs',
    () async {
      await writeTemplate('configs.user.EXAMPLE.ini', '[user::general]\n');
      await writeGenerated(
        game.path,
        'steam_settings/auto_accept_invite.txt',
        '76561198000000001\n',
      );
      await writeGenerated(
        game.path,
        'steam_settings/controller/CustomActions.txt',
        'Jump=A\n',
      );
      final profile = await service.load(game.path);
      expect(
        profile['configs.user.ini'].category,
        GoldbergSettingsCategory.user,
      );
      expect(profile['configs.user.ini'].format, GoldbergSettingsFormat.ini);
      expect(
        profile['auto_accept_invite.txt'].format,
        GoldbergSettingsFormat.text,
      );
      expect(
        profile['controller/CustomActions.txt'].category,
        GoldbergSettingsCategory.controller,
      );
      expect(
        GoldbergGameSettingsService.supportedFiles.map((file) => file.path),
        containsAll([
          'configs.main.ini',
          'configs.user.ini',
          'configs.app.ini',
          'configs.overlay.ini',
          'achievements.json',
          'stats.json',
          'items.json',
          'default_items.json',
          'leaderboards.txt',
          'mods.json',
          'controller/InGameControls.txt',
          'controller/MenuControls.txt',
        ]),
      );
    },
  );
}
