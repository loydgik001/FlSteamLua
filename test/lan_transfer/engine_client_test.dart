import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/features/lan_transfer/lan_transfer_engine_client.dart';
import 'package:fl_steam_lua/features/lan_transfer/lan_transfer_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('closing the engine releases an outstanding native request', () async {
    final executable = p.join(
      Directory.current.path,
      'build/windows/x64/runner/Release/lan_transfer_engine.exe',
    );
    final directory = await Directory.systemTemp.createTemp('fl-engine-close-');
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final connected = Completer<Socket>();
    final listener = server.listen(connected.complete);
    final client = LanTransferEngineClient(executablePathOverride: executable);
    Socket? socket;
    try {
      final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = listener.port;
      await listener.close();
      final discovery = await RawDatagramSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      final discoveryPort = discovery.port;
      discovery.close();
      await client.start(directory.path);
      await client.request('configure', {
        'dataDir': directory.path,
        'displayName': 'Close fixture',
        'receiveEnabled': false,
        'port': port,
        'discoveryPort': discoveryPort,
      });
      final pending = expectLater(
        client.request('peer.probe', {
          'address': '127.0.0.1',
          'port': server.port,
        }, timeout: const Duration(seconds: 6)),
        throwsStateError,
      );
      socket = await connected.future.timeout(const Duration(seconds: 2));
      final closing = client.close();
      expect(identical(closing, client.close()), isTrue);
      await pending.timeout(const Duration(seconds: 1));
      await closing.timeout(const Duration(seconds: 7));
      expect(client.isRunning, isFalse);
    } finally {
      socket?.destroy();
      await listener.cancel();
      await server.close();
      await client.close();
      await directory.delete(recursive: true);
    }
  });

  test('Rust engine process completes JSON-RPC handshake', () async {
    final executable = p.join(
      Directory.current.path,
      'build',
      'windows',
      'x64',
      'runner',
      'Release',
      'lan_transfer_engine.exe',
    );
    if (!await File(executable).exists()) {
      markTestSkipped('native engine has not been built');
      return;
    }
    final directory = await Directory.systemTemp.createTemp('fl-engine-rpc-');
    final client = LanTransferEngineClient(executablePathOverride: executable);
    try {
      final events = <LanTransferEngineEvent>[];
      final subscription = client.events.listen(events.add);
      final starting = client.start(directory.path);
      final concurrent = client.start(directory.path);
      expect(identical(starting, concurrent), isTrue);
      await concurrent;
      final hello = await client.request('hello', const {});
      expect(hello, isA<Map<Object?, Object?>>());
      expect(
        (hello as Map<Object?, Object?>)['lanProtocol'],
        lanTransferProtocol,
      );
      expect((hello)['engineProtocol'], lanTransferEngineProtocol);
      expect((hello)['implementation'], 'rust');
      await subscription.cancel();
    } finally {
      await client.close();
      await directory.delete(recursive: true);
    }
  });
}
