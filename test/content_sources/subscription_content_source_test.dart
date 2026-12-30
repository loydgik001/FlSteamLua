import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/script_database.dart';
import 'package:fl_steam_lua/features/content_sources/adapters/database_content_source.dart';
import 'package:fl_steam_lua/features/key_cache/key_cache_service.dart';
import 'package:fl_steam_lua/features/steam_protocol/app_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late String subscriptionScript;
  late KeyCacheSubscription source;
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
    subscriptionScript = await File(
      'assets/content_source_templates/key_subscription.js',
    ).readAsString(encoding: utf8);
  });
  late Directory directory;
  late AppPaths paths;
  late SettingsStore settings;
  late KeyCacheService service;
  late DatabaseContentSourceAdapter adapter;
  final metadataTokens = <String?>[];
  var downloads = 0;

  String key(String character) => List.filled(64, character).join();

  Future<void> writeCache(String character, String token) async {
    final keyFile = File(paths.file('data/key-cache-db-key.dpapi'));
    final String keyHex;
    if (await keyFile.exists()) {
      keyHex =
          (jsonDecode(await keyFile.readAsString(encoding: utf8)) as Map)['key']
              as String;
    } else {
      keyHex =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      await keyFile.parent.create(recursive: true);
      await keyFile.writeAsString(jsonEncode({'key': keyHex}), encoding: utf8);
    }
    final path = paths.file('cache/key-subscriptions/content.sqlite');
    if (!await File(path).exists()) initializeScriptDatabase(path, keyHex);
    final session = ScriptDatabaseContext(
      path: path,
      keyHex: keyHex,
      sourceId: source.id,
      updatedAt: DateTime.utc(2026, 12, 1),
    ).open();
    const changes = {
      'total': 1,
      'added': 0,
      'removed': 0,
      'changed': 0,
      'skipped': 0,
    };
    try {
      session.finish({
        'data': {
          'depotKeys': {'11': key(character)},
          'appTokens': {'10': token},
        },
        'statistics': {'depotKeys': changes, 'appTokens': changes},
      });
    } finally {
      session.close();
    }
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('subscription-fetch-');
    paths = AppPaths(directory.path);
    settings = SettingsStore(paths);
    source = KeyCacheSubscription(
      id: 'fixture',
      name: 'Fixture source',
      script: subscriptionScript,
      values: const {
        'depotKeysUrl': 'https://fixtures.invalid/depotkeys.json',
        'tokenKeysUrl': 'https://fixtures.invalid/appaccesstokens.json',
      },
    );
    metadataTokens.clear();
    downloads = 0;
    service = KeyCacheService(
      paths: paths,
      settings: settings,
      assetLoader: (path) => File(path).readAsString(encoding: utf8),
      protect: (value) => value,
      unprotect: (value) => value,
      metadataLoader: (appId, token) async {
        metadataTokens.add(token);
        return SteamAppInfo.fromData(appId, {
          'common': {'name': 'Fixture game'},
          'depots': {'11': <String, Object?>{}},
        });
      },
      httpClient: MockClient((request) async {
        downloads++;
        return http.Response(
          request.url.path.endsWith('depotkeys.json')
              ? jsonEncode({'11': key('b')})
              : jsonEncode({'10': '111'}),
          200,
        );
      }),
    );
    adapter = DatabaseContentSourceAdapter(service);
    await service.upsert(source);
  });

  tearDown(() async {
    await service.shutdown();
    service.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  test('fetches use committed data and see the next database commit', () async {
    await writeCache('b', '111');
    final first = await adapter.fetch(source.id, 10);
    expect(utf8.decode(first.artifacts.single.bytes), contains(key('b')));
    expect(
      utf8.decode(first.artifacts.single.bytes),
      contains('addtoken(10, "111")'),
    );

    final warm = await adapter.fetch(source.id, 10);
    expect(utf8.decode(warm.artifacts.single.bytes), contains(key('b')));

    await writeCache('c', '222');
    final second = await adapter.fetch(source.id, 10);
    expect(utf8.decode(second.artifacts.single.bytes), contains(key('c')));
    expect(
      utf8.decode(second.artifacts.single.bytes),
      contains('addtoken(10, "222")'),
    );
    expect(metadataTokens, ['111', '111', '222']);
    expect(downloads, 0);
  });

  test('offline fetch uses the database and only persisted metadata', () async {
    await writeCache('b', '111');
    final metadata = File(
      paths.file('cache/key-subscriptions/fixture/apps/10.json'),
    );
    await metadata.parent.create(recursive: true);
    await metadata.writeAsString(
      jsonEncode({
        'common': {'name': 'Offline fixture'},
        'depots': {'11': <String, Object?>{}},
      }),
    );

    final payload = await adapter.fetch(source.id, 10, refreshMetadata: false);
    expect(utf8.decode(payload.artifacts.single.bytes), contains(key('b')));
    expect(metadataTokens, isEmpty);
    expect(downloads, 0);
  });

  test(
    'an uncached fetch uses the committed update without reloading it',
    () async {
      final payload = await adapter.fetch(source.id, 10);
      expect(await service.hasDatabase(source.id), isTrue);
      expect(metadataTokens, ['111']);
      expect(utf8.decode(payload.artifacts.single.bytes), contains(key('b')));
      expect(
        utf8.decode(payload.artifacts.single.bytes),
        contains('addtoken(10, "111")'),
      );
      expect(downloads, 2);
    },
  );
}
