import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_source_registry.dart';
import 'package:fl_steam_lua/features/manifests/manifest_models.dart';
import 'package:fl_steam_lua/features/steam_protocol/manifest/depot_manifest.dart';
import 'package:fl_steam_lua/features/tools/manifest_monitor.dart';
import 'package:fl_steam_lua/features/tools/manifest_monitor_downloads.dart';
import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

const _request = ManifestRequest(440, 441, '18446744073709551615');

class _Registry extends ChangeNotifier implements ContentSourceRegistry {
  _Registry(this.settings) {
    settings.addListener(notifyListeners);
  }

  @override
  final SettingsStore settings;
  final definitions = <ContentSourceDefinition>[];
  ContentSourcePayload payload = const ContentSourcePayload();
  Object? error;
  int calls = 0;
  String? requestedSource;
  int? requestedApp;
  Set<ContentCapability>? requested;
  ({int depotId, String manifestId})? target;
  List<ManifestPin>? pins;

  @override
  List<ContentSourceDefinition> get sources => List.unmodifiable(definitions);

  @override
  Future<ContentSourcePayload> fetch(
    String sourceId,
    int appId, {
    required Set<ContentCapability> requestedCapabilities,
    ({int depotId, String manifestId})? manifestRequest,
    List<ManifestPin> manifestPins = const [],
    Set<int> dlcIds = const {},
    bool pinManifests = false,
    bool refreshMetadata = true,
    TaskContext? task,
  }) async {
    calls++;
    requestedSource = sourceId;
    requestedApp = appId;
    requested = requestedCapabilities;
    target = manifestRequest;
    pins = manifestPins;
    if (error case final value?) throw value;
    return payload;
  }

  @override
  void dispose() {
    settings.removeListener(notifyListeners);
    super.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory temp;
  late SettingsStore settings;
  late _Registry registry;
  late TaskCenter tasks;
  late ManifestCdnDownloader cdn;
  late ManifestMonitorDownloads downloads;
  late int cdnRequests;

  List<int> manifestBytes({
    int depot = 441,
    String gid = '18446744073709551615',
  }) => DepotManifest(
    depotId: depot,
    manifestGid: BigInt.parse(gid),
    files: [],
  ).toBytes();

  ContentArtifact manifest({
    int depot = 441,
    String gid = '18446744073709551615',
  }) => ContentArtifact(
    filename: '${depot}_$gid.manifest',
    bytes: manifestBytes(depot: depot, gid: gid),
    capability: ContentCapability.manifestFiles,
    sourceId: 'script:fixture',
  );

  ContentSourceDefinition source(
    String id, {
    bool enabled = true,
    bool configured = true,
    Set<ContentCapability> capabilities = const {
      ContentCapability.manifestFiles,
    },
  }) => ContentSourceDefinition(
    id: id,
    name: id,
    kind: ContentSourceKind.query,
    capabilities: capabilities,
    enabled: enabled,
    configurationComplete: configured,
  );

  Future<File> download() => tasks.run(
    'Fixture manifest download',
    (task) => downloads.download(temp.path, _request, task),
  );

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('manifest-monitor-source-');
    settings = SettingsStore(AppPaths(p.join(temp.path, 'app')));
    await settings.set('language', 'en');
    registry = _Registry(settings)..definitions.add(source('script:fixture'));
    tasks = TaskCenter();
    cdnRequests = 0;
    cdn = ManifestCdnDownloader(
      localizations: () => localizationsFor('en'),
      cdnHost: 'cdn.fixture.test',
      resolveCode: ({required appId, required depotId, required gid}) async {
        expect((appId, depotId, gid), (440, 441, '18446744073709551615'));
        return '1234';
      },
      client: MockClient((request) async {
        cdnRequests++;
        expect(
          request.url.path,
          '/depot/441/manifest/18446744073709551615/5/1234',
        );
        return http.Response.bytes(manifestBytes(), 200);
      }),
    );
    downloads = ManifestMonitorDownloads(
      registry: registry,
      settings: settings,
      cdn: cdn,
    );
  });

  tearDown(() async {
    downloads.dispose();
    cdn.dispose();
    registry.dispose();
    tasks.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });

  test('default keeps the existing code and CDN download', () async {
    expect(downloads.sourceId, isNull);
    expect(downloads.selectedSource, isNull);
    final output = await download();
    expect(cdnRequests, 1);
    expect(registry.calls, 0);
    expect(await output.readAsBytes(), manifestBytes());
    expect(p.basename(output.path), '441_18446744073709551615.manifest');
  });

  test(
    'source choice persists and relays one registry settings notification',
    () async {
      registry.definitions.addAll([
        source('script:disabled', enabled: false),
        source('script:lua', capabilities: {ContentCapability.lua}),
        source('script:unauthorized', configured: false),
      ]);
      expect(downloads.sources.map((item) => item.id), [
        'script:fixture',
        'script:unauthorized',
      ]);
      var notifications = 0;
      downloads.addListener(() => notifications++);
      await downloads.selectSource('script:fixture');
      expect(notifications, 1);
      expect(downloads.selectedSource?.id, 'script:fixture');
      final loaded = SettingsStore(settings.paths);
      addTearDown(loaded.dispose);
      await loaded.load();
      expect(
        loaded.get<String?>('manifestMonitorSourceId', null),
        'script:fixture',
      );
      await downloads.selectSource('script:fixture');
      expect(notifications, 1);
      await downloads.selectSource(null);
      expect(notifications, 2);
      expect(downloads.sourceId, isNull);
      await expectLater(
        downloads.selectSource('script:disabled'),
        throwsArgumentError,
      );
    },
  );

  test(
    'content source receives the exact target through both runtime forms',
    () async {
      registry.payload = ContentSourcePayload(artifacts: [manifest()]);
      await downloads.selectSource('script:fixture');
      final output = await download();
      expect(registry.calls, 1);
      expect(registry.requestedSource, 'script:fixture');
      expect(registry.requestedApp, 440);
      expect(registry.requested, {ContentCapability.manifestFiles});
      expect(registry.target, (
        depotId: 441,
        manifestId: '18446744073709551615',
      ));
      expect(registry.pins!.single.depotId, 441);
      expect(registry.pins!.single.manifestId, '18446744073709551615');
      expect(cdnRequests, 0);
      expect(await output.readAsBytes(), manifestBytes());
      expect(tasks.tasks.single.outputPath, output.path);
      expect(await File('${output.path}.flsteamlua.tmp').exists(), isFalse);
    },
  );

  test(
    'archive chooses only the exact target among other depots and versions',
    () async {
      final artifacts = [
        manifest(gid: '9007199254740993'),
        manifest(depot: 442),
        manifest(),
      ];
      final archive = Archive();
      for (final artifact in artifacts) {
        archive.addFile(
          ArchiveFile(
            'nested/${artifact.filename}',
            artifact.bytes.length,
            artifact.bytes,
          ),
        );
      }
      registry.payload = ContentSourcePayload(
        artifacts: [
          ContentArtifact(
            filename: '440.zip',
            bytes: ZipEncoder().encode(archive),
            capability: ContentCapability.manifestFiles,
            sourceId: 'script:fixture',
          ),
        ],
      );
      await downloads.selectSource('script:fixture');
      final output = await download();
      expect(await output.readAsBytes(), manifestBytes());
      expect(
        (await Directory(
          p.join(temp.path, 'depotcache'),
        ).list().toList()).map((file) => p.basename(file.path)),
        ['441_18446744073709551615.manifest'],
      );
      expect(cdnRequests, 0);
    },
  );

  test('missing target fails without output or a CDN fallback', () async {
    registry.payload = ContentSourcePayload(
      artifacts: [manifest(gid: '9007199254740993')],
    );
    await downloads.selectSource('script:fixture');
    await expectLater(
      download(),
      throwsA(
        isA<ManifestSourceException>().having(
          (error) => error.kind,
          'kind',
          'not_found',
        ),
      ),
    );
    expect(cdnRequests, 0);
    expect(await Directory(p.join(temp.path, 'depotcache')).exists(), isFalse);
  });

  test(
    'mismatched or corrupt target never overwrites an existing file',
    () async {
      await downloads.selectSource('script:fixture');
      final existing = File(
        p.join(temp.path, 'depotcache', '441_18446744073709551615.manifest'),
      );
      await existing.parent.create();
      await existing.writeAsString('original fixture');
      for (final bytes in [
        manifestBytes(depot: 442),
        '<html>error</html>'.codeUnits,
      ]) {
        registry.payload = ContentSourcePayload(
          artifacts: [
            ContentArtifact(
              filename: p.basename(existing.path),
              bytes: bytes,
              capability: ContentCapability.manifestFiles,
            ),
          ],
        );
        await expectLater(download(), throwsFormatException);
        expect(await existing.readAsString(), 'original fixture');
        expect(await File('${existing.path}.flsteamlua.tmp').exists(), isFalse);
      }
      expect(cdnRequests, 0);
    },
  );

  test(
    'source failure or unavailable selection never falls back to the CDN',
    () async {
      await downloads.selectSource('script:fixture');
      registry.error = const ManifestSourceException(
        'invalid_key',
        'Fixture authorization expired',
      );
      await expectLater(
        download(),
        throwsA(
          isA<ManifestSourceException>().having(
            (error) => error.kind,
            'kind',
            'invalid_key',
          ),
        ),
      );
      registry.definitions[0] = source('script:fixture', configured: false);
      await expectLater(
        download(),
        throwsA(
          isA<ManifestSourceException>().having(
            (error) => error.kind,
            'kind',
            'missing_key',
          ),
        ),
      );
      registry.definitions.clear();
      await expectLater(
        download(),
        throwsA(
          isA<ManifestSourceException>().having(
            (error) => error.kind,
            'kind',
            'not_configured',
          ),
        ),
      );
      expect(registry.calls, 1);
      expect(cdnRequests, 0);
      expect(
        await Directory(p.join(temp.path, 'depotcache')).exists(),
        isFalse,
      );
    },
  );
}
