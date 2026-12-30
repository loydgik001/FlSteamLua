import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/multiplayer/multiplayer_page.dart';
import 'package:fl_steam_lua/features/multiplayer/multiplayer_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

class _RoomService extends MultiplayerService {
  _RoomService(super.paths)
    : super(settings: SettingsStore(paths), tasks: TaskCenter());

  @override
  RoomPhase get phase => RoomPhase.active;
}

void main() {
  late _RoomService service;
  setUp(() {
    service = _RoomService(AppPaths('.temp/room-layout'))
      ..plugin = MultiplayerPlugin('plugin.toml', {
        'id': 'demo',
        'entry': {'type': 'exe', 'path': 'demo.exe'},
        'name': {'en': 'Demo'},
        'description': {'en': 'Demo'},
        'room': {
          'chat': true,
          'members': true,
          'latency': true,
          'moderation': true,
        },
        'capabilities': <String, dynamic>{},
        'forwarding': {'tcp': true},
        'fields': <JsonObject>[],
        'errors': <String, dynamic>{},
      })
      ..code = '123456'
      ..members = [
        {'id': '1', 'host': true, 'isSelf': true, 'name': 'Player one'},
      ];
  });
  tearDown(() {
    service.dispose();
    service.tasks.dispose();
    service.settings.dispose();
  });

  testWidgets(
    'resizing a room keeps the composer accessible and the draft intact',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(1219, 680));
      await tester.pumpWidget(
        TestApp(home: MultiplayerRoomPage(service: service)),
      );
      final input = find.byType(EditableText);
      await tester.enterText(input, 'draft');

      for (final size in [const Size(1219, 656), const Size(712, 528)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pump();
        final member = tester.getRect(find.text('Player one'));
        final composer = tester.getRect(input);
        expect(member.right, lessThan(composer.left));
        expect(composer.bottom, lessThan(size.height));
        expect(find.text('Send').hitTestable(), findsOneWidget);
        expect(find.text('Close room').hitTestable(), findsOneWidget);
        expect(find.text('Configure ports').hitTestable(), findsOneWidget);
      }

      await tester.binding.setSurfaceSize(const Size(600, 528));
      await tester.pump();
      expect(find.text('Send').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Members'));
      await tester.pump();
      expect(find.text('Player one').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Game ports'));
      await tester.pump();
      expect(find.text('Configure ports').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Room chat'));
      await tester.pump();
      expect(find.text('draft'), findsOneWidget);
      expect(find.text('Send').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Members'));
      await tester.pump();
      await tester.binding.setSurfaceSize(const Size(1219, 656));
      await tester.pump();
      await tester.enterText(input, 'editing');
      await tester.binding.setSurfaceSize(const Size(600, 528));
      await tester.pump();
      expect(find.text('editing'), findsOneWidget);
      expect(tester.widget<EditableText>(input).focusNode.hasFocus, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'wrapped details and large text leave room for chat and shared ports',
    (tester) async {
      service.roomDescription = '欢迎加入游戏，一起探索新的世界。' * 4;
      service.address = '192.168.100.101:25565';
      service.shared = [
        {'protocol': 'tcp', 'port': 25565},
      ];
      service.messages.add((
        name: 'Player one',
        text: '你好',
        time: DateTime(2026),
      ));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(712, 528));
      await tester.pumpWidget(
        TestApp(
          textScale: 1.5,
          locale: const Locale('zh'),
          home: MultiplayerRoomPage(service: service),
        ),
      );
      expect(find.text('发送').hitTestable(), findsOneWidget);
      expect(find.text('关闭房间').hitTestable(), findsOneWidget);
      await tester.binding.setSurfaceSize(const Size(1219, 656));
      await tester.pump();
      expect(find.text('你好').hitTestable(), findsOneWidget);
      expect(find.text('发送').hitTestable(), findsOneWidget);
      await tester.ensureVisible(find.text('TCP  25565'));
      await tester.pump();
      expect(find.text('TCP  25565').hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
