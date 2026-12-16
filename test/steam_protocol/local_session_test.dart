import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/steam_protocol/cm_client.dart';
import 'package:fl_steam_lua/features/steam_protocol/steam_protocol_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

class _AccountClient extends SteamCmClient {
  _AccountClient(super.client);
  final logins = <String>[];
  Completer<void>? logOnGate;
  @override
  Future<void> logOn({
    String? accountName,
    String? refreshToken,
    BigInt? userSteamId,
  }) async {
    await logOnGate?.future;
    logins.add(accountName!);
    isLoggedOn = true;
    steamId = userSteamId!;
  }

  @override
  Future<void> close() async {
    isLoggedOn = false;
  }
}

String _token(String steamId) =>
    'eyJhbGciOiJSUzI1NiJ9.${base64Url.encode(utf8.encode(jsonEncode({'sub': steamId, 'exp': 4102444800}))).replaceAll('=', '')}.signature';

void main() {
  test('selected local account restores while Steam is signed out and keeps the default session independent', () async {
    final directory = await Directory.systemTemp.createTemp(
      'local-extraction-account-',
    );
    final paths = AppPaths(directory.path);
    final settings = SettingsStore(paths);
    final first = _token('76561198000000001');
    final second = _token('76561198000000002');
    final client = MockClient(
      (request) => throw StateError('Unexpected network request'),
    );
    final account = _AccountClient(client);
    final local = File(p.join(directory.path, 'local.vdf'));
    await local.writeAsString(
      '"MachineUserConfigStore" { "Software" { "Valve" { "Steam" { "ConnectCache" { "fixture" "${'01' * 64}" } } } } }',
      encoding: utf8,
    );
    await settings.set('steamAccountName', 'first');
    await settings.set(
      'steamSession',
      jsonEncode({'accountName': 'first', 'refreshToken': first}),
    );
    final entropies = <String>[];
    final service = SteamProtocolService(
      paths: paths,
      settings: settings,
      accountClient: account,
      httpClient: client,
      protect: (value) => value,
      unprotect: (value) => value,
      localSessionFile: local,
      saveAsDefault: false,
      decryptLocalToken: (_, entropy) {
        entropies.add(utf8.decode(entropy));
        return utf8.encode(second);
      },
    );
    try {
      expect(service.isLoggedOn, isFalse);
      expect(await service.restoreLocalSession(accountName: 'second'), isTrue);
      expect(entropies, ['second']);
      expect(service.currentAccountName, 'second');
      expect(service.savedAccountName, 'first');
      expect(service.savedAccountNames.toSet(), {'first', 'second'});
      await service.restoreSession(accountName: 'first');
      expect(service.currentAccountName, 'first');
      await service.restoreSession(accountName: 'second');
      expect(service.currentAccountName, 'second');
      expect(account.logins, ['second', 'first', 'second']);
      await service.logOff(forget: false);
      account.logOnGate = Completer<void>();
      Object? cancelled;
      final pending = service.restoreSession(accountName: 'first').catchError((
        Object error,
      ) {
        cancelled = error;
      });
      final closing = service.close();
      account.logOnGate!.complete();
      await pending;
      await closing;
      expect(service.isLoggedOn, isFalse);
      expect(cancelled, isA<TaskCancelled>());
    } finally {
      await service.close();
      service.dispose();
      settings.dispose();
      client.close();
      await directory.delete(recursive: true);
    }
  });
}
