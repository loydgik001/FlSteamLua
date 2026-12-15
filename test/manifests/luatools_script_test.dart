import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fl_steam_lua/features/manifests/manifest_http_host.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _cookie =
    'sb-db-auth-token=fixture-session; cf_clearance=fixture-clearance';
const _session = <String, Object?>{'cookie': _cookie};
const _params = <String, Object?>{'appid': 440, 'source': 'Luie'};
const _available = <String, Object?>{
  'Luie': 'available',
  'Ryuu': 'unavailable',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String script;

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
    script = await File('assets/manifest_sources/luatools.js')
        .readAsString(encoding: utf8);
  });

  http.Response jsonResponse(Object value, [int status = 200]) => http.Response(
    jsonEncode(value),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Future<({Map<Object?, Object?> result, List<http.Request> requests})> invoke({
    String function = 'download',
    Map<String, Object?> params = _params,
    Map<String, Object?> session = _session,
    Map<String, Object?> input = const {},
    http.Response Function(http.Request)? respond,
  }) async {
    final requests = <http.Request>[];
    final messages = <String>[];
    final client = MockClient((request) async {
      requests.add(request);
      return respond?.call(request) ?? http.Response('Unexpected request', 500);
    });
    try {
      final output =
          await const QuickJsManifestRunner(
            timeout: Duration(seconds: 10),
          ).invoke(
            script: script,
            function: function,
            params: params,
            environment: {'locale': 'en', 'session': session, 'input': input},
            request: ManifestHttpHost(client).request,
            log: messages.add,
          );
      expect(output, isA<Map<Object?, Object?>>());
      final result = output as Map<Object?, Object?>;
      for (final secret in [_cookie, 'fixture-session', 'fixture-clearance']) {
        expect(messages.join('\n'), isNot(contains(secret)));
        expect(
          '${result['error']} ${result['message']}',
          isNot(contains(secret)),
        );
      }
      return (result: result, requests: requests);
    } finally {
      client.close();
    }
  }

  void expectRequest(
    http.Request request,
    String path, {
    String cookie = _cookie,
  }) {
    expect(request.method, 'GET');
    expect(request.url.scheme, 'https');
    expect(request.url.host, 'lua.tools');
    expect(request.url.path, path);
    expect(request.headers['cookie'], cookie);
    expect(request.headers.keys, isNot(contains('authorization')));
  }

  test(
    'authorizes a website Cookie using the protected manifest check',
    () async {
      final output = await invoke(
        function: 'authorize',
        session: {},
        input: {'code': '  $_cookie\n'},
        respond: (_) => jsonResponse(_available),
      );
      expect(output.requests, hasLength(1));
      expectRequest(output.requests.single, '/api/manifest/check');
      expect(output.requests.single.url.queryParameters, {'appid': '440'});
      expect(output.result['authorized'], isTrue);
      expect(output.result['session'], _session);
      expect(output.result.containsKey('expiresAt'), isFalse);
    },
  );

  test('authorizes a Cookie even when every provider is unavailable', () async {
    final output = await invoke(
      function: 'authorize',
      session: {},
      input: {'code': _cookie},
      respond: (_) => jsonResponse({
        'Luie': 'unavailable',
        'Ryuu': 'unavailable',
        'Sushi': 'unavailable',
      }),
    );
    expect(output.requests, hasLength(1));
    expectRequest(output.requests.single, '/api/manifest/check');
    expect(output.result['authorized'], isTrue);
    expect(output.result['session'], _session);
  });

  test('accepts the website session split across Cookie chunks', () async {
    const cookie =
        'sb-db-auth-token.0=fixture-part-zero; '
        'sb-db-auth-token.1=fixture-part-one; cf_clearance=fixture-clearance';
    final output = await invoke(
      function: 'authorize',
      session: {},
      input: {'code': cookie},
      respond: (_) => jsonResponse(_available),
    );
    expect(output.requests, hasLength(1));
    expectRequest(
      output.requests.single,
      '/api/manifest/check',
      cookie: cookie,
    );
    expect(output.result['authorized'], isTrue);
    expect(output.result['session'], {'cookie': cookie});
  });

  test(
    'authorization status is local and exposes the website Cookie form',
    () async {
      for (final session in [<String, Object?>{}, _session]) {
        final offline = await invoke(
          function: 'authorization',
          session: session,
          input: {'refresh': false},
        );
        expect(offline.requests, isEmpty);
        expect(offline.result['authorized'], session.isNotEmpty);
        expect(offline.result.containsKey('expiresAt'), isFalse);

        final refresh = await invoke(
          function: 'authorization',
          session: session,
          input: {'refresh': true},
          respond: (_) => jsonResponse(_available),
        );
        expect(refresh.result['authorized'], session.isNotEmpty);
        expect(refresh.result['link'], 'https://lua.tools');
        expect(refresh.result['inputType'], 'cookie');
        expect(refresh.result['description'], isA<String>());
        expect(refresh.requests, hasLength(session.isEmpty ? 0 : 1));
        if (session.isNotEmpty) {
          expectRequest(refresh.requests.single, '/api/manifest/check');
        }
        expect(refresh.result.containsKey('expiresAt'), isFalse);
      }
    },
  );

  test(
    'malformed Cookie inputs are rejected before a network request',
    () async {
      for (final value in [
        '',
        'Bearer fixture-session',
        'theme=dark; cf_clearance=fixture-clearance',
        'sb-db-auth-token=fixture-session\r\nX-Injected: value',
      ]) {
        final output = await invoke(
          function: 'authorize',
          session: {},
          input: {'code': value},
        );
        expect(output.requests, isEmpty);
        expect(output.result['authorized'], isNot(isTrue));
        expect(output.result['error'], isA<String>());
        expect(output.result.containsKey('session'), isFalse);
      }
    },
  );

  test('old Bearer configuration cannot authorize a Cookie source', () async {
    for (final function in ['download', 'test']) {
      final output = await invoke(
        function: function,
        params: {..._params, 'token': 'fixture-token'},
        session: {},
      );
      expect(output.requests, isEmpty);
      expect(output.result['errorKind'], 'missing_key');
      if (function == 'test') expect(output.result['ok'], isFalse);
    }
  });

  test(
    'only the protected provider-status response verifies credentials',
    () async {
      for (final response in [
        jsonResponse({'isSupporter': false}),
        jsonResponse({}),
        jsonResponse({
          'Luie': {'status': 'available'},
        }),
        jsonResponse({'Luie': ''}),
        jsonResponse({'error': 'Unauthorized'}),
        jsonResponse({'error': 'Not found'}, 404),
        http.Response(
          '<html>Sign in</html>',
          200,
          headers: {'content-type': 'text/html'},
        ),
      ]) {
        final output = await invoke(
          function: 'authorize',
          session: {},
          input: {'code': _cookie},
          respond: (_) => response,
        );
        expect(output.requests, hasLength(1));
        expectRequest(output.requests.single, '/api/manifest/check');
        expect(output.result['authorized'], isNot(isTrue));
        expect(output.result['error'], isA<String>());
        expect(output.result.containsKey('session'), isFalse);
      }
    },
  );

  test(
    'connection testing checks protected access without downloading',
    () async {
      final output = await invoke(
        function: 'test',
        respond: (_) => jsonResponse(_available),
      );
      expect(output.requests, hasLength(1));
      expectRequest(output.requests.single, '/api/manifest/check');
      expect(output.requests.single.url.queryParameters, {'appid': '440'});
      expect(output.result['ok'], isTrue);
      expect(output.result['message'], isA<String>());

      final invalid = await invoke(
        function: 'test',
        respond: (_) => jsonResponse({'isSupporter': false}),
      );
      expect(invalid.result['ok'], isFalse);
      expect(invalid.result['errorKind'], 'invalid_response');
    },
  );

  test(
    'downloads the ZIP with Cookie, default Luie and encoded game name',
    () async {
      const bytes = [80, 75, 3, 4, 1, 2, 3, 4];
      final output = await invoke(
        params: {'appid': 440, 'gameName': 'Fixture & game/with spaces'},
        respond: (_) => http.Response.bytes(
          bytes,
          200,
          headers: {'content-type': 'application/zip'},
        ),
      );
      expect(output.requests, hasLength(1));
      expectRequest(output.requests.single, '/api/manifest/download');
      expect(output.requests.single.url.queryParameters, {
        'appid': '440',
        'source': 'Luie',
        'game_name': 'Fixture & game/with spaces',
      });
      expect(output.result['filename'], '440.zip');
      expect(output.result['encoding'], 'base64');
      expect(output.result['content'], base64Encode(bytes));
      expect(output.result['contentType'], 'application/zip');
    },
  );

  test('downloads a raw Lua file from Luie for the requested app', () async {
    const lua =
        '-- fixture 中文\n'
        'addappid(3357650)\n'
        'addappid(3357651)\n'
        'setManifestid(3357651,"1234567890123456789",0)\n';
    final output = await invoke(
      params: {
        'appid': 3357650,
        'source': 'Luie',
        'requestedCapabilities': ['lua'],
      },
      respond: (_) => http.Response.bytes(
        utf8.encode(lua),
        200,
        headers: {
          'content-type': 'text/plain',
          'content-disposition': 'attachment; filename="3357650.lua"',
        },
      ),
    );
    expect(output.requests, hasLength(1));
    expectRequest(output.requests.single, '/api/manifest/download');
    expect(output.requests.single.url.queryParameters, {
      'appid': '3357650',
      'source': 'Luie',
    });
    expect(output.result['filename'], '3357650.lua');
    expect(output.result['encoding'], 'text');
    expect(output.result['content'], lua);
    expect(output.result['capability'], 'lua');
  });

  test(
    'unavailable downloads identify and preserve the selected provider',
    () async {
      const source = 'Sadie (Morrenus)';
      final output = await invoke(
        params: {'appid': 3357650, 'source': source},
        respond: (_) => jsonResponse({'error': 'Manifest not found'}, 404),
      );
      expect(output.requests, hasLength(1));
      expectRequest(output.requests.single, '/api/manifest/download');
      expect(output.requests.single.url.queryParameters, {
        'appid': '3357650',
        'source': source,
      });
      expect(output.result['errorKind'], 'not_found');
      expect(output.result['statusCode'], 404);
      expect(output.result['error'], contains(source));
      expect(output.result.containsKey('content'), isFalse);
    },
  );

  test(
    'HTTP 200 error bodies and invalid download content are rejected',
    () async {
      for (final response in [
        http.Response(
          '<html>Challenge PK</html>',
          200,
          headers: {'content-type': 'text/html'},
        ),
        jsonResponse({'error': 'Unavailable'}),
        http.Response(
          'Manifest not found',
          200,
          headers: {'content-type': 'text/plain'},
        ),
        http.Response.bytes(
          [0xff, ...utf8.encode('\naddappid(440)\n')],
          200,
          headers: {'content-type': 'text/plain'},
        ),
        http.Response.bytes([], 200),
        http.Response.bytes([80, 75], 200),
      ]) {
        final output = await invoke(respond: (_) => response);
        expect(output.result['error'], isA<String>());
        expect(output.result['errorKind'], 'invalid_response');
        expect(output.result.containsKey('content'), isFalse);
        expect(output.result.containsKey('session'), isFalse);
      }
    },
  );

  test('HTTP errors distinguish expired credentials from access and network failures', () async {
    for (final failure in [
      (
        status: 401,
        body: '{"error":"Unauthorized"}',
        type: 'application/json',
        kind: 'invalid_key',
      ),
      (
        status: 403,
        body: '{"error":"Forbidden"}',
        type: 'application/json',
        kind: 'permission_denied',
      ),
      (
        status: 403,
        body: '<html>Challenge</html>',
        type: 'text/html',
        kind: 'network',
      ),
      (
        status: 404,
        body: '{"error":"Not found"}',
        type: 'application/json',
        kind: 'not_found',
      ),
      (
        status: 429,
        body: '{"error":"Too many requests"}',
        type: 'application/json',
        kind: 'quota',
      ),
      (status: 503, body: 'Unavailable', type: 'text/plain', kind: 'network'),
    ]) {
      final output = await invoke(
        respond: (_) => http.Response(
          failure.body,
          failure.status,
          headers: {'content-type': failure.type},
        ),
      );
      expect(output.result['errorKind'], failure.kind);
      expect(output.result['statusCode'], failure.status);
      expect(output.result.containsKey('content'), isFalse);
      expect(output.result.containsKey('session'), failure.status == 401);
      if (failure.status == 401) expect(output.result['session'], isNull);
    }

    for (final function in ['authorization', 'test']) {
      final output = await invoke(
        function: function,
        input: {'refresh': true},
        respond: (_) => jsonResponse({'error': 'Unauthorized'}, 401),
      );
      expect(output.result['session'], isNull);
      expect(output.result.containsKey('session'), isTrue);
      if (function == 'authorization') {
        expect(output.result['authorized'], isFalse);
        expect(output.result['inputType'], 'cookie');
      } else {
        expect(output.result['ok'], isFalse);
        expect(output.result['errorKind'], 'invalid_key');
      }
    }
  });

  test('Set-Cookie chunk rotation replaces the auth cookie and preserves other cookies', () async {
    final output = await invoke(
      function: 'test',
      respond: (_) => http.Response(
        jsonEncode(_available),
        200,
        headers: {
          'content-type': 'application/json',
          'set-cookie':
              'sb-db-auth-token=; Path=/; Max-Age=0; '
              'Expires=Thu, 01 Jan 1970 00:00:00 GMT, '
              'sb-db-auth-token.0=fixture-rotated-part-0; Path=/; Secure; HttpOnly, '
              'sb-db-auth-token.1=fixture-rotated-part-1; Path=/; Secure; HttpOnly',
        },
      ),
    );
    expect(output.result['ok'], isTrue);
    final session = output.result['session'] as Map<Object?, Object?>;
    final cookie = session['cookie'] as String;
    expect(cookie, contains('sb-db-auth-token.0=fixture-rotated-part-0'));
    expect(cookie, contains('sb-db-auth-token.1=fixture-rotated-part-1'));
    expect(cookie, contains('cf_clearance=fixture-clearance'));
    expect(cookie, isNot(contains('sb-db-auth-token=fixture-session')));
    expect(cookie, isNot(contains('HttpOnly')));
    expect(cookie, isNot(contains('Path=/')));
  });
}
