import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/library/game_versions.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/multiplayer/multiplayer_service.dart';
import 'package:fl_steam_lua/features/multiplayer/port_plan.dart';
import 'package:fl_steam_lua/features/multiplayer/room_game_launch.dart';
import 'package:fl_steam_lua/features/steam_protocol/app_info.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _Library extends LibraryService {
  _Library({
    required super.paths,
    required super.settings,
    required super.uriOpener,
  });

  @override
  List<GameEntry> games = [];

  void update(GameEntry entry) {
    games = [entry];
    notifyListeners();
  }
}

class _Service extends MultiplayerService {
  _Service(_Library library)
    : super(
        library.paths,
        settings: library.settings,
        tasks: TaskCenter(),
        library: library,
        loadGameVersion: (appId, language) async => SteamGameVersion.fromInfo(
          SteamAppInfo.fromData(appId, {
            'config': {
              'launch': {
                '1': {
                  'type': 'option1',
                  'description': 'Play co-op',
                  'executable': 'Coop.exe',
                },
                '2': {
                  'type': 'option2',
                  'description': 'Beta only',
                  'executable': 'Beta.exe',
                  'config': {'betakey': 'beta'},
                },
              },
            },
          }),
          language: language,
        ),
      );

  @override
  RoomPhase phase = RoomPhase.idle;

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
  late _Service service;
  late _Library library;
  final launches = <Uri>[];

  setUp(() {
    final paths = AppPaths('.temp/multiplayer/game-tracking');
    launches.clear();
    library = _Library(
      paths: paths,
      settings: SettingsStore(paths),
      uriOpener: (uri) async {
        launches.add(uri);
        return true;
      },
    );
    service = _Service(library);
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
        'forwarding': {
          'tcp': true,
          'udp': true,
          'overrides': [
            {
              'when': {'protocol': 'single'},
              'port_selection': 'fixed',
              'max_ports': 1,
              'udp': false,
            },
          ],
        },
        'fields': [
          {
            'key': 'protocol',
            'purpose': 'room_protocol',
            'scope': 'room',
            'kind': 'choice',
            'label': {'en': 'Protocol'},
            'default': 'multi',
            'choices': {
              'multi': {'en': 'Multiple'},
              'single': {'en': 'Single'},
            },
            'when': <String, String>{},
          },
        ],
        'errors': <String, dynamic>{},
      }),
    );
  });

  tearDown(() {
    service.dispose();
    library.dispose();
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

  test('a fixed port takes precedence over late game detection', () async {
    final fixed = PortPlan()
      ..manual.add((
        protocol: 'tcp',
        address: '127.0.0.1',
        port: 25565,
        exposed: 25565,
      ));
    service.update('protocol', 'single');
    service.selectGame(const GameEntry(appId: 1, name: 'One'));
    expect(service.waitingForExecutable, isTrue);
    await service.changePlan(fixed.toJson());
    expect(service.waitingForExecutable, isFalse);
    library.update(first.copyWith(isInstalled: true));
    expect(service.plan, fixed.toJson());
    service.update('protocol', 'multi');
    expect(service.plan['track'], [firstPath]);
    service.update('protocol', 'single');
    expect(service.plan, fixed.toJson());
    service.selectGame(second);
    expect(service.plan, fixed.toJson());
  });

  test('disabling game tracking applies to both entry points', () {
    service.core!.trackGame = false;
    service.selectGame(first, fromLibrary: true);
    expect(service.plan['track'], isEmpty);
    service.selectGame(second);
    expect(service.plan['track'], isEmpty);
  });

  testWidgets(
    'room launch follows Steam installation and running state independently of port tracking',
    (tester) async {
      const installed = GameEntry(appId: 42, name: 'Coop', isInstalled: true);
      library.update(installed);
      service.core!.trackGame = false;
      service.selectGame(installed, fromLibrary: true);
      expect(service.launchableGame, isNull);
      service.phase = RoomPhase.active;
      await tester.pumpWidget(
        TestApp(
          home: TestPage(
            child: Center(
              child: ListenableBuilder(
                listenable: service,
                builder: (_, _) => RoomGameLaunch(
                  service: service,
                  game: service.launchableGame!,
                  compact: false,
                ),
              ),
            ),
          ),
        ),
      );
      final launch = find.byKey(const ValueKey('mp-room-launch'));
      final menu = find.byKey(const ValueKey('game-launch-options-42'));
      final busy = service.tasks.begin('Install', appId: installed.appId);
      await tester.pump();
      await tester.tap(launch);
      await tester.tap(menu);
      await tester.pump();
      expect(find.text('Goldberg LAN play'), findsNothing);
      expect(launches, isEmpty);
      service.tasks.complete(busy);
      await tester.pump();
      await tester.tap(launch);
      await tester.pump();
      expect(launches, [Uri.parse('steam://rungameid/42')]);
      await tester.tap(menu);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Goldberg LAN play'), findsOneWidget);
      expect(find.text('Beta only'), findsNothing);
      await tester.ensureVisible(find.text('Play co-op'));
      await tester.pump();
      await tester.tap(find.text('Play co-op'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(launches.last, Uri.parse('steam://launch/42/option1'));
      library.update(installed.copyWith(isRunning: true));
      await tester.pump();
      await tester.tap(launch);
      await tester.pump();
      expect(launches, hasLength(2));
      expect(service.tasks.tasks, hasLength(3));
      await tester.pumpWidget(const SizedBox.shrink());
      library.update(installed.copyWith(isInstalled: false));
      expect(service.launchableGame, isNull);
    },
  );
}
