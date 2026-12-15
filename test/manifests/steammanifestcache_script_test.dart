import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:fl_steam_lua/features/manifests/manifest_source_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemorySecrets implements SecretValueStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

Future<String> _envelope(List<int> plaintext) async {
  final iv = List.generate(16, (index) => index + 16);
  final key = [...iv]..setRange(0, 3, [83, 65, 73]);
  final cipher = await Cryptography.instance
      .aesCbc(macAlgorithm: MacAlgorithm.empty, secretKeyLength: 16)
      .encrypt(plaintext, secretKey: SecretKey(key), nonce: iv);
  return base64Encode([83, 65, 73, ...cipher.cipherText, ...iv]);
}

List<int> _keyRecords() {
  final bytes = BytesBuilder();
  final ids = [701160, 701161, 701162, 701163, 988810];
  for (var index = 0; index < ids.length; index++) {
    final header = ByteData(8)
      ..setUint32(0, ids[index], Endian.little)
      ..setUint32(4, 32, Endian.little);
    bytes
      ..add(header.buffer.asUint8List())
      ..add(List.filled(32, index + 1));
  }
  return bytes.takeBytes();
}

List<int> _tokenRecords() {
  final token = ByteData(24)
    ..setUint32(0, 701160, Endian.little)
    ..setUint32(4, 0xffffffff, Endian.little)
    ..setUint32(8, 0xffffffff, Endian.little)
    ..setUint32(12, 701161, Endian.little);
  return token.buffer.asUint8List();
}

Future<String> _appResponse({
  List<int>? keys,
  List<int>? tokens,
  List<String>? manifests,
}) async {
  final data = {
    'config': {
      'appId': 701160,
      'depots': [701161, 701162, 701163, 988810],
      'dlcs': [980450, 988810, 1299270],
      'configs': [900010],
      'packagedlcs': [
        {
          'appId': 900020,
          'depots': [900021],
          'dlcs': [900022],
          'configs': <int>[],
          'packagedlcs': <Object?>[],
        },
      ],
    },
    'manifests':
        manifests ??
        [
          '701161_18446744073709551615',
          '701162_8192917642263231940',
          '701163_5358682222126950472',
          '988810_9153904362077354978',
        ],
    'keys': await _envelope(keys ?? _keyRecords()),
    'tokens': await _envelope(tokens ?? <int>[]),
    'ts': 1797348002,
    'title': 'Synthetic SAI fixture',
    'used': 2,
    'share': true,
  };
  return jsonEncode(await _envelope(utf8.encode(jsonEncode(data))));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const api = 'http://smd.1024dream.net/api/SteamManifest';
  const token = 'fixture-github-token';
  late String source;

  setUpAll(() async {
    if (Platform.environment['FLUTTER_QJS_NEXT_LIBRARY'] == null) {
      for (final mode in ['Release', 'Debug', 'Profile']) {
        final library = File(
          'build/windows/x64/runner/$mode/flutter_qjs_next_plugin.dll',
        );
        if (library.existsSync()) {
          DynamicLibrary.open(library.absolute.path);
          break;
        }
      }
    }
    source = await File('assets/manifest_sources/steammanifestcache.js')
        .readAsString(encoding: utf8);
  });

  Future<Map<Object?, Object?>> invoke({
    String function = 'download',
    Map<String, Object?> params = const {},
    required ManifestRequestHandler request,
  }) async => await const QuickJsManifestRunner().invoke(
    script: source,
    function: function,
    params: {'appid': 701160, 'githubToken': token, ...params},
    environment: const {'locale': 'en'},
    request: request,
    log: (_) {},
  ) as Map<Object?, Object?>;

  Map<String, Object?> response(String text, {int status = 200}) => {
    'status': status,
    'ok': status >= 200 && status < 300,
    'contentType': 'application/json; charset=utf-8',
    'text': text,
  };

  test('built-in source downloads Lua and pins through the service', () async {
    final body = await _appResponse();
    final directory = await Directory.systemTemp.createTemp('sai-source-');
    addTearDown(() => directory.delete(recursive: true));
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      expect(request.method, 'GET');
      expect(request.url.toString(), '$api/GetAppInfo?appId=701160');
      expect(request.headers['token'], token);
      return http.Response(
        body,
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    addTearDown(client.close);
    final service = ManifestSourceService(
      paths: AppPaths(directory.path),
      secrets: _MemorySecrets(),
      client: client,
      assetLoader: (path) => File(path).readAsString(encoding: utf8),
    );
    addTearDown(service.dispose);
    await service.initialize();
    expect(
      service.sources.any((item) => item.id == 'steammanifestcache'),
      isTrue,
    );
    await service.saveConfig('steammanifestcache', {'githubToken': token});
    final content = await service.downloadContent('steammanifestcache', 701160);
    expect(requests, 1);
    expect(content.artifacts.single.filename, '701160.lua');
    expect(content.artifacts.single.capability, ContentCapability.lua);
    final lua = utf8.decode(content.artifacts.single.bytes);
    expect(
      lua,
      startsWith('addappid(701160, 1, "${List.filled(32, '01').join()}")\n'),
    );
    expect(
      RegExp(r'^addappid\(988810[,)]', multiLine: true).allMatches(lua).length,
      1,
    );
    for (final id in [900010, 900020, 900021, 900022]) {
      expect(lua, contains('addappid($id)'));
    }
    expect(lua, contains('setManifestid(701161, "18446744073709551615", 0)'));
    expect(
      content.manifestPins.map((pin) => pin.manifestId).first,
      '18446744073709551615',
    );
    expect(content.logs.join(), isNot(contains(token)));
  });

  test(
    'uint64 token records preserve precision and skip zero values',
    () async {
      final body = await _appResponse(tokens: _tokenRecords());
      final result = await invoke(request: (_) async => response(body));
      final lua =
          ((result['artifacts'] as List).single as Map)['content'] as String;
      expect(lua, contains('addtoken(701160, "18446744073709551615")'));
      expect(lua, isNot(contains('addtoken(701161')));
    },
  );

  test(
    'empty key records and manifest lists still produce configured Lua',
    () async {
      final body = await _appResponse(keys: [], manifests: []);
      final result = await invoke(request: (_) async => response(body));
      final lua =
          ((result['artifacts'] as List).single as Map)['content'] as String;
      expect(lua, startsWith('addappid(701160)\n'));
      expect(result['manifestPins'], isEmpty);
      final idsOnly = await invoke(
        params: {
          'requestedCapabilities': ['manifestIds'],
        },
        request: (_) async => response(body),
      );
      expect(idsOnly['errorKind'], 'not_found');
    },
  );

  test(
    'exact IDs requests do not decode unrelated key or token records',
    () async {
      final body = await _appResponse(keys: [1], tokens: [2]);
      final result = await invoke(
        params: {
          'requestedCapabilities': ['manifestIds'],
          'depotid': 701161,
          'gid': '18446744073709551615',
        },
        request: (_) async => response(body),
      );
      expect(result['artifacts'], isEmpty);
      expect(result['manifestPins'], [
        {'depotId': 701161, 'manifestId': '18446744073709551615'},
      ]);
      final missing = await invoke(
        params: {
          'requestedCapabilities': ['manifestIds'],
          'depotid': 701161,
          'gid': '18446744073709551614',
        },
        request: (_) async => response(body),
      );
      expect(missing['errorKind'], 'not_found');
    },
  );

  test('malformed envelopes and nested binary records are rejected', () async {
    for (final body in [
      '{}',
      jsonEncode('U0FJAA=='),
      await _appResponse(keys: _keyRecords().sublist(0, 39)),
      await _appResponse(tokens: _tokenRecords().sublist(0, 11)),
    ]) {
      final result = await invoke(request: (_) async => response(body));
      expect(result['errorKind'], 'invalid_response');
      expect(result.containsKey('artifacts'), isFalse);
    }
  });

  test('test uses Ver and HTTP failures omit private response text', () async {
    final version = jsonEncode(
      await _envelope(
        utf8.encode(
          jsonEncode({
            'ver': '2.1.11',
            'ts': 1797348002,
            'used': 2,
            'coreUrl': 'https://example.invalid/core',
            'coreMd5': List.filled(32, '1').join(),
          }),
        ),
      ),
    );
    final result = await invoke(
      function: 'test',
      request: (request) async {
        expect(request['url'], '$api/Ver');
        expect((request['options'] as Map)['headers']['token'], token);
        return response(version);
      },
    );
    expect(result['ok'], isTrue);
    for (final (status, kind) in [
      (401, 'invalid_key'),
      (403, 'permission_denied'),
      (404, 'not_found'),
      (429, 'quota'),
      (503, 'network'),
    ]) {
      final failed = await invoke(
        request: (_) async =>
            response('private-response-$token', status: status),
      );
      expect(failed['errorKind'], kind);
      expect(failed['statusCode'], status);
      expect(failed['error'], isNot(contains('private-response')));
      expect(failed['error'], isNot(contains(token)));
    }
  });
}
