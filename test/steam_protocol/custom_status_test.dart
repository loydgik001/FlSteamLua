import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/steam_protocol/cm_client.dart';
import 'package:fl_steam_lua/features/steam_protocol/steam_protocol_service.dart';
import 'package:fl_steam_lua/features/steam_protocol/wire/cm_packet.dart';
import 'package:fl_steam_lua/features/steam_protocol/wire/protobuf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Matcher _failure(String code) => isA<SteamCustomStatusException>().having(
  (error) => error.code,
  'code',
  code,
);

void main() {
  late _StatusFixture fixture;
  setUp(() async => fixture = await _StatusFixture.create());
  tearDown(() async => fixture.close());

  test(
    'explicit start encodes shortcut uint64, game AppID and empty stop',
    () async {
      await expectLater(
        fixture.service.setCustomStatus(appId: 0, text: 'Fixture'),
        throwsA(_failure('notConnected')),
      );
      expect(fixture.packets, isEmpty);
      await fixture.service.restoreSession();
      expect(fixture.service.currentAccountName, 'fixture');
      expect(fixture.presencePackets, isEmpty);
      await fixture.service.setCustomStatus(appId: 0, text: '  测试状态  ');
      await fixture.waitForStatuses(1);
      expect(fixture.presencePackets.map((p) => p.messageType), [716, 5410]);
      expect(ProtoReader(fixture.presencePackets.first.body).intValue(1), 1);
      var game = ProtoReader(fixture.statusPackets.first.body)
          .messages(1)
          .single;
      expect(game.field(2)!.wireType, 1);
      expect(game.bigInt(2), BigInt.parse('15190414816125648896'));
      expect(game.stringValue(7), '测试状态');
      expect(fixture.service.customStatus!.text, '测试状态');
      await fixture.service.setCustomStatus(appId: 480, text: 'Fixture game');
      await fixture.waitForStatuses(2);
      game = ProtoReader(fixture.statusPackets.last.body).messages(1).single;
      expect(game.bigInt(2), BigInt.from(480));
      expect(game.stringValue(7), 'Fixture game');
      await fixture.service.stopCustomStatus();
      await fixture.waitForStatuses(3);
      expect(ProtoReader(fixture.statusPackets.last.body).messages(1), isEmpty);
      expect(fixture.service.customStatus, isNull);
      await fixture.waitForMessage(716, 2);
      expect(fixture.presencePackets.map((p) => p.messageType), [
        716,
        5410,
        5410,
        5410,
        716,
      ]);
      expect(
        ProtoReader(fixture.presencePackets.last.body)
            .intValue(1, defaultValue: -1),
        0,
      );
      expect(fixture.packets.any((p) => p.messageType == 9601), isFalse);
    },
  );

  test(
    'playing-session fields 2/3 block without kicking and clear active status',
    () async {
      await fixture.service.restoreSession();
      await fixture.playingState(blocked: true, appId: 10);
      expect(fixture.service.isPlayingBlocked, isTrue);
      expect(fixture.service.playingAppId, 10);
      await expectLater(
        fixture.service.setCustomStatus(appId: 0, text: 'Fixture'),
        throwsA(_failure('playingElsewhere')),
      );
      expect(fixture.statusPackets, isEmpty);
      await fixture.playingState(blocked: false, appId: 0);
      expect(fixture.service.customStatus, isNull);
      expect(fixture.statusPackets, isEmpty);
      await fixture.service.setCustomStatus(appId: 0, text: 'Fixture');
      await fixture.waitForStatuses(1);
      await fixture.playingState(blocked: true, appId: 20);
      expect(fixture.service.customStatus, isNull);
      await fixture.waitForMessage(716, 2);
      expect(fixture.statusPackets.last.body, isEmpty);
      expect(
        ProtoReader(fixture.presencePackets.last.body)
            .intValue(1, defaultValue: -1),
        0,
      );
      await fixture.playingState(blocked: false, appId: 0);
      expect(fixture.service.customStatus, isNull);
      expect(fixture.statusPackets, hasLength(2));
      expect(fixture.presencePackets, hasLength(4));
      expect(fixture.packets.any((p) => p.messageType == 9601), isFalse);
    },
  );

  test(
    'disconnect clears local status and logoff sends stop before logout',
    () async {
      await fixture.service.restoreSession();
      await fixture.service.setCustomStatus(appId: 0, text: 'Fixture');
      await fixture.waitForStatuses(1);
      final changed = fixture.nextChange();
      await fixture.socket!.close();
      await changed;
      expect(fixture.service.isLoggedOn, isFalse);
      expect(fixture.service.customStatus, isNull);
      expect(fixture.service.isPlayingBlocked, isFalse);
      await fixture.service.restoreSession();
      expect(fixture.service.customStatus, isNull);
      expect(fixture.statusPackets, hasLength(1));
      await fixture.service.setCustomStatus(appId: 480, text: 'Fixture');
      await fixture.waitForStatuses(2);
      await fixture.service.logOff(forget: false);
      await fixture.waitForStatuses(3);
      await fixture.waitForMessage(706, 1);
      expect(fixture.statusPackets.last.body, isEmpty);
      expect(fixture.service.customStatus, isNull);
      final statusIndex = fixture.packets.lastIndexWhere(
        (p) => p.messageType == 5410,
      );
      expect(
        fixture.packets.skip(statusIndex + 1).any((p) => p.messageType == 706),
        isTrue,
      );
    },
  );

  test('input validation does not submit a packet', () async {
    await fixture.service.restoreSession();
    for (final appId in [-1, 0x1000000]) {
      await expectLater(
        fixture.service.setCustomStatus(appId: appId, text: 'Fixture'),
        throwsA(_failure('invalidAppId')),
      );
    }
    await expectLater(
      fixture.service.setCustomStatus(appId: 0, text: '   '),
      throwsA(_failure('emptyText')),
    );
    expect(fixture.presencePackets, isEmpty);
  });

  test(
    'explicit prepare tries local then saved session without broadcasting',
    () async {
      final service = _PrepareService(
        paths: fixture.service.paths,
        settings: fixture.service.settings,
        client: fixture.httpClient,
        account: fixture.cm,
      );
      try {
        expect(await service.prepareCustomStatus(), isTrue);
        expect(service.calls, ['local', 'saved']);
        expect(service.customStatus, isNull);
        expect(fixture.packets, isEmpty);
        fixture.cm.isLoggedOn = false;
        service.calls.clear();
        service.localAvailable = true;
        expect(await service.prepareCustomStatus(), isTrue);
        expect(service.calls, ['local']);
        fixture.cm.isLoggedOn = false;
        service.calls.clear();
        service.localAvailable = false;
        await service.settings.set('steamSession', '');
        expect(await service.prepareCustomStatus(), isFalse);
        expect(service.calls, ['local']);
        expect(fixture.packets, isEmpty);
      } finally {
        service.dispose();
      }
    },
  );
}

class _PrepareService extends SteamProtocolService {
  _PrepareService({
    required super.paths,
    required super.settings,
    required http.Client client,
    required this.account,
  }) : super(httpClient: client, accountClient: account);
  final SteamCmClient account;
  final calls = <String>[];
  bool localAvailable = false;
  @override
  Future<bool> restoreLocalSession({
    String? accountName,
    TaskContext? task,
  }) async {
    calls.add('local');
    account.isLoggedOn = localAvailable;
    return localAvailable;
  }

  @override
  Future<void> restoreSession({String? accountName}) async {
    calls.add('saved');
    account.isLoggedOn = true;
  }
}

class _StatusFixture {
  _StatusFixture(this.directory, this.server, this.httpClient);
  final Directory directory;
  final HttpServer server;
  final http.Client httpClient;
  late final SteamCmClient cm;
  late final SteamProtocolService service;
  late final StreamSubscription<HttpRequest> listener;
  WebSocket? socket;
  final packets = <CmPacket>[];
  Completer<void>? _packetChanged;
  List<CmPacket> get presencePackets => packets
      .where(
        (packet) => packet.messageType == 716 || packet.messageType == 5410,
      )
      .toList();
  List<CmPacket> get statusPackets =>
      packets.where((p) => p.messageType == 5410).toList();

  static Future<_StatusFixture> create() async {
    final directory = await Directory.systemTemp.createTemp(
      'custom-status-fixture-',
    );
    final paths = AppPaths(directory.path);
    await paths.initialize();
    final settings = SettingsStore(paths);
    final token =
        'header.${base64Url.encode(utf8.encode(jsonEncode({'sub': '76561198000000001', 'exp': 4102444800}))).replaceAll('=', '')}.signature';
    await settings.set('steamAccountName', 'fixture');
    await settings.set(
      'steamSession',
      jsonEncode({'accountName': 'fixture', 'refreshToken': token}),
    );
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'response': {
            'serverlist': [
              {'endpoint': 'fixture.invalid:443'},
            ],
          },
        }),
        200,
      ),
    );
    final result = _StatusFixture(directory, server, client);
    result.listener = server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      result.socket = socket;
      socket.listen((event) {
        for (final packet in CmPacket.decode(event as List<int>)) {
          result.packets.add(packet);
          result._packetChanged?.complete();
          result._packetChanged = null;
          if (packet.messageType == 5514) {
            socket.add(
              CmPacket.encode(
                751,
                ProtoWriter()..varint(2, 7),
                ProtoWriter()
                  ..varint(1, 1)
                  ..varint(3, 60),
              ),
            );
          }
        }
      });
    });
    result.cm = SteamCmClient(
      client,
      timeout: const Duration(seconds: 3),
      socketConnector: (_) =>
          WebSocket.connect('ws://127.0.0.1:${server.port}/cmsocket/'),
    );
    result.service = SteamProtocolService(
      paths: paths,
      settings: settings,
      httpClient: client,
      accountClient: result.cm,
      protect: (value) => value,
      unprotect: (value) => value,
    );
    return result;
  }

  Future<void> waitForStatuses(int count) async {
    while (statusPackets.length < count) {
      _packetChanged = Completer<void>();
      await _packetChanged!.future.timeout(const Duration(seconds: 3));
    }
  }

  Future<void> waitForMessage(int messageType, int count) async {
    while (packets.where((packet) => packet.messageType == messageType).length <
        count) {
      _packetChanged = Completer<void>();
      await _packetChanged!.future.timeout(const Duration(seconds: 3));
    }
  }

  Future<void> nextChange() {
    final completer = Completer<void>();
    void changed() {
      service.removeListener(changed);
      completer.complete();
    }

    service.addListener(changed);
    return completer.future.timeout(const Duration(seconds: 3));
  }

  Future<void> playingState({required bool blocked, required int appId}) async {
    final changed = nextChange();
    socket!.add(
      CmPacket.encode(
        9600,
        ProtoWriter(),
        ProtoWriter()
          ..varint(2, blocked ? 1 : 0)
          ..varint(3, appId),
      ),
    );
    await changed;
  }

  Future<void> close() async {
    service.dispose();
    await cm.close();
    await socket?.close();
    await listener.cancel();
    await server.close(force: true);
    httpClient.close();
    await directory.delete(recursive: true);
  }
}
