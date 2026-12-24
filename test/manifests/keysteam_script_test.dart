import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fl_steam_lua/features/manifests/manifest_models.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:flutter_test/flutter_test.dart';

// Public verification configuration captured on 2026-11-28. Its signature and
// encrypted link were independently verified with Node/OpenSSL. No user ticket
// or device secret is included.
const _publicConfig = <String, dynamic>{
  'success': true,
  'share_link': 'shiki~6lQzOVl2scw_zh-VClyB_AygsKXLBX-1XNg4FszekXVHXSz8JgEY7hpjzY_iwoUgth5uUoCPxzOLH0dvD4rk-5S12a8hQ8HaaJu_9AXVSV4SplDmNpBJ',
  'published_at': '2026-11-27T16:00:08.681457+00:00',
  'server_time': '2026-11-28T10:26:22.551154+00:00',
  'sig': 'isIX4MrjEgOdr60QgtE0Gqlw8y5JyF0BAesoyyiSvPle2W92TeszuHYk/WKx68az26y2wPqQ7t9vYryh/tfuDg==',
};
const _publicLink =
    'https://key.steamofl.com/q/50da94aaa844098cb7c759aa533d17e7';

// Independent Node/OpenSSL ChaCha20-Poly1305 vector containing plain Lua.
const _luaEnvelope =
    'S1NMNQMAAQIDBAUGBwgJCguk6Dk2ibDFpp7UbKmCmrSQms3pXzbHoS18OgeSuw3+VjV6e9xP85DV8WzzIPZCBury';
const _luaDownloadUrl =
    'https://downloads.example.test/release%20one/993090.ks?fixture=1';
const _luaContent = 'addappid(993090)\n-- fixture only\n';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String source;
  late Map<String, dynamic> innerVectors;
  final now = DateTime.parse(_publicConfig['server_time']! as String)
      .millisecondsSinceEpoch;

  setUpAll(() async {
    if (Platform.environment['FLUTTER_QJS_NEXT_LIBRARY'] == null) {
      for (final mode in ['Release', 'Debug', 'Profile']) {
        final file = File(
          'build/windows/x64/runner/$mode/flutter_qjs_next_plugin.dll',
        );
        if (file.existsSync()) {
          DynamicLibrary.open(file.absolute.path);
          break;
        }
      }
    }
    source = await File('assets/manifest_sources/keysteam.js')
        .readAsString(encoding: utf8);
    innerVectors = jsonDecode(
      await File('test/content_sources/fixtures/keysteam_inner_vectors.json')
          .readAsString(encoding: utf8),
    ) as Map<String, dynamic>;
  });

  Future<Object?> invoke({
    required String function,
    String append = '',
    Map<String, Object?> params = const {},
    Map<String, Object?> input = const {},
    Map<String, Object?> session = const {},
    ManifestRequestHandler? request,
    List<String>? logs,
  }) => const QuickJsManifestRunner().invoke(
    script: '$source\n$append',
    function: function,
    params: params,
    environment: {
      'locale': 'en',
      'now': now,
      'input': input,
      'session': session,
    },
    request:
        request ??
        (_) async {
          fail('This test must not make an HTTP request');
        },
    log: (message) => logs?.add(message),
  );

  // Only the signed URL lookup is stubbed: download(), KSL5, inner field
  // decoding and the QuickJS-to-Dart cryptographic bridge all run normally.
  Future<Map<Object?, Object?>> downloadInnerVector(
    Map<Object?, Object?> vector, {
    List<String>? logs,
    Map<String, dynamic>? fixtureSet,
  }) async {
    final fixtures = fixtureSet ?? innerVectors;
    var requests = 0;
    final result = await invoke(
      function: 'download',
      append: r'''
        ksJson = async function(ctx, method, path, body) {
          if (method !== 'POST' || path !== '/lua-urls' ||
              body.app_ids.length !== 1 ||
              body.app_ids[0] !== String(ctx.params.appid)) {
            throw new Error('Unexpected fixture URL lookup');
          }
          return {urls: {[String(ctx.params.appid)]: ctx.params.fixtureUrl}};
        };
      ''',
      params: {
        'appid': fixtures['appId'],
        'fixtureUrl': fixtures['downloadUrl'],
      },
      session: {
        'ticket': 'synthetic-session-not-an-authorization-ticket',
        'deviceSecret': List.filled(32, '42').join(),
        'machineId': List.filled(16, '24').join(),
        'expiresAt': '2099-01-01T00:00:00Z',
      },
      logs: logs,
      request: (request) async {
        requests++;
        expect(request['method'], 'GET');
        expect(request['url'], fixtures['downloadUrl']);
        expect(
          (request['options'] as Map<Object?, Object?>)['responseType'],
          'base64',
        );
        return {'ok': true, 'status': 200, 'base64': vector['envelopeBase64']};
      },
    );
    expect(requests, 1);
    return result as Map<Object?, Object?>;
  }

  Future<void> expectInnerFailure(
    Map<Object?, Object?> vector, {
    Map<String, dynamic>? fixtureSet,
  }) async {
    final fixtures = fixtureSet ?? innerVectors;
    final logs = <String>[];
    final result = await downloadInnerVector(
      vector,
      logs: logs,
      fixtureSet: fixtures,
    );
    expect(
      result['errorKind'],
      'invalid_response',
      reason: vector['name'] as String,
    );
    expect(
      result.containsKey('content'),
      isFalse,
      reason: vector['name'] as String,
    );
    expect(
      result.containsKey('filename'),
      isFalse,
      reason: vector['name'] as String,
    );
    final visible = [...logs, '${result['error']}'].join('\n');
    expect(
      visible,
      isNot(contains('shiki~')),
      reason: vector['name'] as String,
    );
    expect(
      visible,
      isNot(contains('shikii~')),
      reason: vector['name'] as String,
    );
    expect(
      visible,
      isNot(contains('shikiii~')),
      reason: vector['name'] as String,
    );
    for (final secret in fixtures['syntheticSecrets'] as List) {
      expect(
        visible,
        isNot(contains(secret as String)),
        reason: vector['name'] as String,
      );
    }
  }

  test(
    'authorization status without refresh never requests the network',
    () async {
      expect(
        await invoke(function: 'authorization', input: {'refresh': false}),
        {'authorized': false, 'expiresAt': null},
      );
    },
  );

  test(
    'authorization refresh verifies and decodes the public config',
    () async {
      final requests = <String>[];
      final result = await invoke(
        function: 'authorization',
        input: {'refresh': true},
        request: (request) async {
          expect(request['method'], 'GET');
          expect(request['url'], 'https://key.steamofl.com/api/verification');
          requests.add(request['url'] as String);
          return {'ok': true, 'status': 200, 'data': _publicConfig};
        },
      ) as Map<Object?, Object?>;

      expect(requests, hasLength(1));
      expect(result.containsKey('error'), isFalse);
      expect(result['authorized'], isFalse);
      expect(result['link'], _publicLink);
      expect(result['publishedAt'], _publicConfig['published_at']);
      final session = result['session'] as Map<Object?, Object?>;
      expect(session['machineId'], matches(r'^[0-9a-f]{32}$'));
      expect(session['publishedAt'], _publicConfig['published_at']);
      expect(session.containsKey('ticket'), isFalse);
    },
  );

  test('authorization rejects a changed signed configuration', () async {
    final result = await invoke(
      function: 'authorization',
      input: {'refresh': true},
      request: (_) async => {
        'ok': true,
        'status': 200,
        'data': {..._publicConfig, 'success': false},
      },
    ) as Map<Object?, Object?>;
    expect(result['errorKind'], 'invalid_response');
    expect(result['error'], contains('signature'));
    expect(result.containsKey('session'), isFalse);
  });

  test(
    'download without authorization returns an error without HTTP',
    () async {
      final result = await invoke(
        function: 'download',
        params: {'appid': 993090},
      ) as Map<Object?, Object?>;
      expect(result['errorKind'], 'missing_key');
      expect(result.containsKey('content'), isFalse);
    },
  );

  test(
    'source code encoding matches the fixed independent cipher vector',
    () async {
      final result = await invoke(
        function: 'test',
        append: '''
        test = async function(ctx) {
          ctx.crypto.randomHex = async function(count) {
            if (count !== 12) throw new Error('Unexpected nonce length');
            return '000102030405060708090a0b';
          };
          return await ksEncodeCode(ctx, 'TEST-CODE-NOT-A-REAL-AUTH-CODE');
        };
      ''',
      );
      expect(
        result,
        'shiki~AAECAwQFBgcICQoLuV5IGMU2X4nljazQqu0bQn-lDaVjlW7Iwk99ma59pnDsOVI_w1jS7w_keDHbiQ',
      );
    },
  );

  test('KSL5 binary fixture crosses the real HMAC and AEAD bridge', () async {
    final fixture = jsonDecode(
      await File('test/content_sources/fixtures/keysteam_content_vector.json')
          .readAsString(encoding: utf8),
    ) as Map<String, dynamic>;
    final result = await invoke(
      function: 'test',
      params: {
        'url': fixture['downloadUrl'],
        'envelope': fixture['envelopeBase64'],
      },
      append: r'''
        test = async function(ctx) {
          var packed = ksBytes(ctx.params.envelope);
          var binding = ctx.params.url.split('?')[0].split('/')
            .filter(function(part) { return part.length > 0; }).slice(-2).join('/');
          var key = await ctx.crypto.hmacSha256({
            keyHex: KS_CONTENT_ROOT, data: 'KSL5-CONTENT\u0000' + binding,
            encoding: 'utf8'
          });
          return await ctx.crypto.decryptChaCha20Poly1305({
            keyHex: key, nonceHex: ksHex(packed.subarray(5, 17)),
            dataBase64: ksBase64(packed.subarray(17)),
            aadBase64: ksBase64(ksUtf8('KSL5\u0003\u0000KSL5-AAD\u0000' + binding))
          });
        };
      ''',
    );
    expect(result, fixture['plaintextBase64']);
  });

  test('source KSL5 helper decrypts Lua with encoded URL segments', () async {
    final result = await invoke(
      function: 'test',
      params: {'url': _luaDownloadUrl, 'envelope': _luaEnvelope},
      append: '''
        test = async function(ctx) {
          return await ksContent(ctx, ksBytes(ctx.params.envelope), ctx.params.url);
        };
      ''',
    );
    expect(result, _luaContent);
  });

  test('source KSL5 helper rejects an altered authentication tag', () async {
    final bytes = base64Decode(_luaEnvelope);
    bytes[bytes.length - 1] ^= 1;
    await expectLater(
      invoke(
        function: 'test',
        params: {'url': _luaDownloadUrl, 'envelope': base64Encode(bytes)},
        append: '''
          test = async function(ctx) {
            return await ksContent(ctx, ksBytes(ctx.params.envelope), ctx.params.url);
          };
        ''',
      ),
      throwsA(isA<ManifestSourceException>()),
    );
  });

  test(
    'download opens both encryption layers and preserves surrounding Lua bytes',
    () async {
      final vector = innerVectors['mixed'] as Map<Object?, Object?>;
      final result = await downloadInnerVector(vector);
      expect(result['filename'], '${innerVectors['appId']}.lua');
      expect(result['capability'], 'lua');
      expect(result['encoding'], 'text');
      expect(result['contentType'], 'text/plain; charset=utf-8');
      expect(result['content'], vector['expectedLua']);
      expect((result['content'] as String).startsWith('\ufeff'), isTrue);
      expect(result['content'], contains('18446744073709551615'));
    },
  );

  test('download preserves ordinary Lua with no wrapped parameters', () async {
    final vector = innerVectors['plain'] as Map<Object?, Object?>;
    final result = await downloadInnerVector(vector);
    expect(result.containsKey('error'), isFalse);
    expect(result['content'], vector['expectedLua']);
  });

  test(
    'download rejects inner nonce ciphertext and tag tampering atomically',
    () async {
      for (final vector in innerVectors['tampered'] as List) {
        await expectInnerFailure(vector as Map<Object?, Object?>);
      }
    },
  );

  test(
    'download rejects malformed inner envelopes without exposing data',
    () async {
      for (final vector in innerVectors['malformed'] as List) {
        await expectInnerFailure(vector as Map<Object?, Object?>);
      }
    },
  );

  test(
    'download rejects authenticated but invalid key and token plaintext',
    () async {
      for (final vector in innerVectors['invalidPlaintext'] as List) {
        await expectInnerFailure(vector as Map<Object?, Object?>);
      }
    },
  );

  test('download binds field purpose but not numeric AppID', () async {
    final reused = innerVectors['differentId'] as Map<Object?, Object?>;
    final result = await downloadInnerVector(reused);
    expect(result['content'], reused['expectedLua']);
    await expectInnerFailure(
      innerVectors['wrongPurpose'] as Map<Object?, Object?>,
    );
  });

  test(
    'local conversion preserves ordinary arguments with a shiki comment',
    () async {
      final content = '-- shiki fixture\naddappid(480,0,"${'a' * 64}")\n';
      final result = await invoke(
        function: 'convert',
        input: {'content': content},
      ) as Map<Object?, Object?>;

      expect(result.containsKey('error'), isFalse);
      expect(result['content'], content);
    },
  );

  group('shikii Lua parameters', () {
    late Map<String, dynamic> fixtures;

    setUpAll(() async {
      fixtures = jsonDecode(
        await File('test/content_sources/fixtures/keysteam_shikii_vectors.json')
            .readAsString(encoding: utf8),
      ) as Map<String, dynamic>;
    });

    test('download decrypts new and old fields in the same Lua', () async {
      final vector = fixtures['mixed'] as Map<Object?, Object?>;
      final result = await downloadInnerVector(vector, fixtureSet: fixtures);

      expect(result['filename'], '${fixtures['appId']}.lua');
      expect(result['capability'], 'lua');
      expect(result['encoding'], 'text');
      expect(result['content'], vector['expectedLua']);
      expect((result['content'] as String).startsWith('\ufeff'), isTrue);
      expect(result['content'], contains('18446744073709551615'));
    });

    test('download binds new fields to their numeric ID and purpose', () async {
      for (final vector in fixtures['invalidBindings'] as List) {
        await expectInnerFailure(
          vector as Map<Object?, Object?>,
          fixtureSet: fixtures,
        );
      }
    });

    test(
      'download rejects damaged and unknown parameters atomically',
      () async {
        for (final vector in fixtures['invalid'] as List) {
          await expectInnerFailure(
            vector as Map<Object?, Object?>,
            fixtureSet: fixtures,
          );
        }
      },
    );

    test(
      'unknown prefixes outside target parameters remain unchanged',
      () async {
        final vector = fixtures['nonParameters'] as Map<Object?, Object?>;
        final result = await downloadInnerVector(vector, fixtureSet: fixtures);

        expect(result.containsKey('error'), isFalse);
        expect(result['content'], vector['expectedLua']);
      },
    );
  });

  group('shiki AES-GCM Lua parameters', () {
    late Map<String, dynamic> fixtures;

    setUpAll(() async {
      fixtures = jsonDecode(
        await File(
          'test/content_sources/fixtures/keysteam_shiki_gcm_vectors.json',
        ).readAsString(encoding: utf8),
      ) as Map<String, dynamic>;
    });

    test('download preserves all three protocols and plain fields', () async {
      final vector = fixtures['mixed'] as Map<Object?, Object?>;
      final result = await downloadInnerVector(vector, fixtureSet: fixtures);

      expect(result.containsKey('error'), isFalse);
      expect(result['filename'], '${fixtures['appId']}.lua');
      expect(result['capability'], 'lua');
      expect(result['encoding'], 'text');
      expect(result['content'], vector['expectedLua']);
    });

    test('download rejects GCM binding, authentication and plaintext failures atomically', () async {
      for (final vector in fixtures['invalid'] as List) {
        await expectInnerFailure(
          vector as Map<Object?, Object?>,
          fixtureSet: fixtures,
        );
      }
    });
  });
}
