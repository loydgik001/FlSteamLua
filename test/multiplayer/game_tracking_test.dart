import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/multiplayer/multiplayer_service.dart';
import 'package:fl_steam_lua/features/multiplayer/port_plan.dart';
import 'package:flutter_test/flutter_test.dart';

class _Service extends MultiplayerService {
  _Service(super.paths)
    : super(settings: SettingsStore(paths), tasks: TaskCenter());

  @override
  JsonObject get presets => {'empty': <String, dynamic>{}};
}

void main() {
  const firstPath = r'C:\Games\One.exe';
  const secondPath = r'C:\Games\Two.exe';
  const first = GameEntry(appId: 1, name: 'One', executablePath: firstPath);
  const second = GameEntry(appId: 2, name: 'Two', executablePath: secondPath);
  final manual = PortPlan()
    ..tracked[firstPath.toLowerCase()] = firstPath
    ..exclude = '27000';
  late MultiplayerService service;

  setUp(() {
    service = _Service(AppPaths('.temp/multiplayer/game-tracking'));
    service.core = MultiplayerPreferences.fromJson({
      'history': true,
      'showStatus': true,
      'avatars': true,
      'rememberRoom': true,
      'rememberPorts': 'all',
      'trackGame': true,
      'hideTemporary': true,
      'trackSeconds': 3,
      'excludeTcp': '',
      'excludeUdp': '',
    });
    service.choose(
      MultiplayerPlugin('plugin.toml', {
        'id': 'demo',
        'entry': {'type': 'exe', 'path': 'demo.exe'},
        'name': {'en': 'Demo'},
        'description': {'en': 'Demo'},
        'room': <String, dynamic>{},
        'capabilities': <String, dynamic>{},
        'forwarding': {'udp': true},
        'fields': <dynamic>[],
        'errors': <String, dynamic>{},
      }),
    );
  });

  tearDown(() {
    service.dispose();
    service.tasks.dispose();
    service.settings.dispose();
  });

  test('library setup starts fresh and cancellation clears the game', () async {
    await service.changePlan(manual.toJson());
    service.selectGame(second, fromLibrary: true);
    expect(service.plan, {
      ...PortPlan().toJson(),
      'track': [secondPath],
    });
    service.discardSetup();
    expect(service.game, isNull);
    expect(service.plan, PortPlan().toJson());
  });

  test('picking, replacing and clearing a game update automatic tracking', () {
    service.selectGame(first);
    expect(service.plan['track'], [firstPath]);
    service.selectGame(second);
    expect(service.plan['track'], [secondPath]);
    service.selectGame(null);
    expect(service.plan['track'], isEmpty);
  });

  test('a manually tracked game stays in the plan when switching', () async {
    await service.changePlan(manual.toJson());
    service.selectGame(first);
    service.selectGame(second);
    expect(service.plan['track'], unorderedEquals([firstPath, secondPath]));
    service.selectGame(null);
    expect(service.plan, manual.toJson());
  });

  test('applying a preset respects manual removal of the game', () async {
    service.selectGame(first);
    service.applyPreset('empty');
    expect(service.plan['track'], [firstPath]);
    await service.changePlan(PortPlan().toJson());
    service.applyPreset('empty');
    expect(service.game, first);
    expect(service.plan['track'], isEmpty);
  });

  test('disabling game tracking applies to both entry points', () {
    service.core!.trackGame = false;
    service.selectGame(first, fromLibrary: true);
    expect(service.plan['track'], isEmpty);
    service.selectGame(second);
    expect(service.plan['track'], isEmpty);
  });
}
