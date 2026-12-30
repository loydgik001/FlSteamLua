import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/game_entry.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/content_sources/content_import_service.dart';
import 'package:fl_steam_lua/features/content_sources/content_models.dart';
import 'package:fl_steam_lua/features/dlc_management/dlc_attachment.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:fl_steam_lua/features/steam_protocol/manifest/depot_manifest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _Library extends LibraryService {
  _Library({
    required super.paths,
    required super.settings,
    required this.steam,
    required this.lua,
    super.uriOpener,
    super.validationDelay,
    super.processSnapshotReader,
  });
  final String steam;
  final String lua;
  int scans = 0;
  int luaRefreshes = 0;
  final luaRefreshIds = <Set<int>>[];
  List<GameEntry> entries = [];
  Future<void> Function()? onScan;
  Future<void> Function()? onLuaRefresh;

  @override
  List<GameEntry> get games => List.unmodifiable(entries);

  @override
  Future<({String steam, String lua})> contentDirectories() async =>
      (steam: steam, lua: lua);

  @override
  Future<void> scan({TaskContext? context}) async {
    scans++;
    await onScan?.call();
  }

  @override
  Future<void> refreshLuaApps(Iterable<int> appIds) async {
    luaRefreshes++;
    luaRefreshIds.add(appIds.toSet());
    await onLuaRefresh?.call();
  }
}

void main() {
  late Directory directory;
  late _Library library;
  late SettingsStore settings;
  late ContentImportService importer;
  late List<Uri> validationRequests;
  Future<bool> Function(Uri uri)? onValidation;

  ContentBundle bundle({
    int appId = 440,
    bool withManifest = true,
    String lua = 'addappid(440)\n',
  }) => ContentBundle(
    appId: appId,
    lua: ContentArtifact(
      filename: '$appId.lua',
      bytes: utf8.encode(lua),
      capability: ContentCapability.lua,
      sourceId: 'subscription:test',
    ),
    manifestFiles: [
      if (withManifest)
        ContentArtifact(
          filename: '441_123.manifest',
          bytes: DepotManifest(
            depotId: 441,
            manifestGid: BigInt.from(123),
            files: [],
          ).toBytes(),
          capability: ContentCapability.manifestFiles,
          sourceId: 'script:test',
          depotId: 441,
          manifestId: '123',
        ),
    ],
  );

  Future<File> write(String path, String value) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    return file.writeAsString(value);
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('content-import-');
    final paths = AppPaths(p.join(directory.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    validationRequests = [];
    onValidation = null;
    library = _Library(
      paths: paths,
      settings: settings,
      steam: p.join(directory.path, 'Steam'),
      lua: p.join(directory.path, 'Lua'),
      uriOpener: (uri) async {
        validationRequests.add(uri);
        return await onValidation?.call(uri) ?? true;
      },
      validationDelay: (_) async {},
      processSnapshotReader: () async => [],
    );
    importer = ContentImportService(library: library);
  });

  tearDown(() async {
    library.dispose();
    settings.dispose();
    await directory.delete(recursive: true);
  });

  test('preview is read-only and successful commit writes targets then reconciles its AppID once', () async {
    final preview = await importer.preview(bundle());
    expect(preview.entries, hasLength(2));
    expect(preview.hasConflicts, isFalse);
    expect(await File(p.join(library.lua, '440.lua')).exists(), isFalse);
    expect(library.scans, 0);
    expect(validationRequests, isEmpty);

    final result = await importer.commit(preview);
    expect(result.written, hasLength(2));
    expect(result.skipped, isEmpty);
    expect(result.wroteLua, isTrue);
    expect(
      await File(p.join(library.lua, '440.lua')).readAsString(),
      contains('addappid(440)'),
    );
    expect(
      DepotManifest.parse(
        await File(p.join(library.steam, 'depotcache', '441_123.manifest'))
            .readAsBytes(),
      ).depotId,
      441,
    );
    expect(library.scans, 0);
    expect(library.luaRefreshIds, [
      {440},
    ]);
  });

  test('conflict without overwrite skips the entire bundle', () async {
    final previous = await write(p.join(library.lua, '440.lua'), 'old Lua');
    final content = bundle();
    final manifest = File(
      p.join(library.steam, 'depotcache', '441_123.manifest'),
    );
    await manifest.parent.create(recursive: true);
    await manifest.writeAsBytes(content.manifestFiles.single.bytes);
    final preview = await importer.preview(content);
    expect(preview.hasConflicts, isTrue);
    expect(preview.entries.last.isIdentical, isTrue);
    final result = await importer.commit(preview);
    expect(result.written, isEmpty);
    expect(result.wroteLua, isFalse);
    expect(result.skipped, hasLength(2));
    expect(await previous.readAsString(), 'old Lua');
    expect(await manifest.readAsBytes(), content.manifestFiles.single.bytes);
    expect(library.scans, 0);
  });

  test('a pure Lua transaction reconciles only its AppID', () async {
    final preview = await importer.preview(bundle(withManifest: false));

    final result = await importer.commit(preview);

    expect(result.written, [p.join(library.lua, '440.lua')]);
    expect(result.wroteLua, isTrue);
    expect(library.luaRefreshIds, [
      {440},
    ]);
    expect(library.scans, 0);
    final identical = await importer.preview(bundle(withManifest: false));
    await importer.commit(identical);
    expect(library.luaRefreshes, 1);
  });

  test(
    'preview requires literal selected DLC IDs and matching depot keys',
    () async {
      final key = 'a' * 64;
      final plan = DlcAttachmentPlan(
        appId: 440,
        sourceId: 'database:test',
        entries: [
          LuaDlcEntry(appId: 501, depotKeys: {502: key}),
        ],
        requiredDepotKeys: {
          501: {502: key},
        },
      );
      for (final scenario in [
        (lua: 'addappid(440)\naddappid(502, 1, "$key")\n', depots: <int>[]),
        (lua: 'addappid(440)\naddappid(501)\naddappid(502)\n', depots: [502]),
        (
          lua:
              'addappid(440)\naddappid(501)\naddappid(502, 1, "${'b' * 64}")\n',
          depots: [502],
        ),
      ]) {
        await expectLater(
          importer.preview(
            bundle(withManifest: false, lua: scenario.lua),
            dlcPlan: plan,
          ),
          throwsA(
            isA<DlcAttachmentValidationException>()
                .having((error) => error.missingDlcIds, 'DLC IDs', [501])
                .having(
                  (error) => error.missingDepotIds,
                  'Depot IDs',
                  scenario.depots,
                )
                .having(
                  (error) => error.toString(),
                  'safe error',
                  isNot(contains(key)),
                ),
          ),
        );
      }
      expect(await File(p.join(library.lua, '440.lua')).exists(), isFalse);
      expect(library.luaRefreshes, 0);
    },
  );

  test('complete DLC plans accept flag zero and optional tokens', () async {
    final key = 'a' * 64;
    final plan = DlcAttachmentPlan(
      appId: 440,
      sourceId: 'database:test',
      entries: [
        LuaDlcEntry(appId: 501, depotKeys: {502: key}, token: '9'),
      ],
      requiredDepotKeys: {
        501: {502: key},
      },
    );
    final lua =
        'addappid(440)\naddappid(501)\naddtoken(501)\naddappid(502, 0, "${key.toUpperCase()}")\n';
    final preview = await importer.preview(
      bundle(withManifest: false, lua: lua),
      dlcPlan: plan,
    );
    expect(preview.dlcPlan, same(plan));
    final result = await importer.commit(preview);
    expect(result.wroteLua, isTrue);
    expect(await File(p.join(library.lua, '440.lua')).readAsString(), lua);
  });

  test(
    'commit validates the actual entry rather than the preview bundle',
    () async {
      final key = 'a' * 64;
      final plan = DlcAttachmentPlan(
        appId: 440,
        sourceId: 'database:test',
        entries: [
          LuaDlcEntry(appId: 501, depotKeys: {502: key}),
        ],
        requiredDepotKeys: {
          501: {502: key},
        },
      );
      final prepared = await importer.preview(
        bundle(
          withManifest: false,
          lua: 'addappid(440)\naddappid(501)\naddappid(502, 1, "$key")\n',
        ),
        dlcPlan: plan,
      );
      final original = prepared.entries.single;
      final changed = ContentImportPreview(
        bundle: prepared.bundle,
        dlcPlan: prepared.dlcPlan,
        entries: [
          ContentImportEntry(
            path: original.path,
            artifact: bundle(withManifest: false).lua!,
            exists: original.exists,
            originalHash: original.originalHash,
          ),
        ],
      );
      await expectLater(
        importer.commit(changed),
        throwsA(isA<DlcAttachmentValidationException>()),
      );
      expect(await File(original.path).exists(), isFalse);
      expect(library.luaRefreshes, 0);
      expect(
        await directory
            .list(recursive: true)
            .where((entry) => entry.path.endsWith('.content-stage'))
            .toList(),
        isEmpty,
      );
    },
  );

  test(
    'independent games commit through one importer while another write is held',
    () async {
      final gate = Completer<void>();
      final bothStarted = Completer<void>();
      final writes = <String>[];
      importer = ContentImportService(
        library: library,
        fileWriter: (file, bytes) async {
          writes.add(file.path);
          if (writes.length == 2) bothStarted.complete();
          await gate.future;
          await file.writeAsBytes(bytes, flush: true);
        },
      );
      final firstPreview = await importer.preview(bundle(withManifest: false));
      final otherPreview = await importer.preview(
        bundle(appId: 550, withManifest: false, lua: 'addappid(550)\n'),
      );
      final first = importer.commit(firstPreview);
      final other = importer.commit(otherPreview);
      await bothStarted.future;
      expect(writes.toSet(), {
        p.join(library.lua, '440.lua'),
        p.join(library.lua, '550.lua'),
      });
      expect(gate.isCompleted, isFalse);
      gate.complete();
      final results = await Future.wait([first, other]);
      expect(results.every((result) => result.wroteLua), isTrue);
      expect(
        library.luaRefreshIds,
        unorderedEquals([
          {440},
          {550},
        ]),
      );
      expect(library.scans, 0);
    },
  );

  test('a conflicting import waits and revalidates the preview after the first commit', () async {
    final gate = Completer<void>();
    final started = Completer<void>();
    var writes = 0;
    importer = ContentImportService(
      library: library,
      fileWriter: (file, bytes) async {
        writes++;
        started.complete();
        await gate.future;
        await file.writeAsBytes(bytes, flush: true);
      },
    );
    final firstPreview = await importer.preview(bundle(withManifest: false));
    final laterPreview = await importer.preview(
      bundle(withManifest: false, lua: 'addappid(440)\n-- later\n'),
    );
    final first = importer.commit(firstPreview);
    await started.future;
    final later = importer.commit(laterPreview, overwrite: true);
    final rejected = expectLater(later, throwsA(isA<ContentImportException>()));
    expect(writes, 1);
    gate.complete();
    await first;
    await rejected;
    expect(writes, 1);
    expect(
      await File(p.join(library.lua, '440.lua')).readAsString(),
      'addappid(440)\n',
    );
    expect(library.luaRefreshIds, [
      {440},
    ]);
  });

  test(
    'identical shared depot cache is skipped while Lua is imported',
    () async {
      final content = bundle();
      final manifest = File(
        p.join(library.steam, 'depotcache', '441_123.manifest'),
      );
      await manifest.parent.create(recursive: true);
      await manifest.writeAsBytes(content.manifestFiles.single.bytes);

      final preview = await importer.preview(content);
      expect(preview.hasConflicts, isFalse);
      expect(preview.entries.map((entry) => entry.isIdentical), [false, true]);

      final result = await importer.commit(preview);
      expect(result.written, [p.join(library.lua, '440.lua')]);
      expect(result.skipped, [manifest.path]);
      expect(result.backups, isEmpty);
      expect(result.wroteLua, isTrue);
      expect(library.scans, 0);
      expect(library.luaRefreshIds, [
        {440},
      ]);
      expect(validationRequests, isEmpty);
      expect(await manifest.readAsBytes(), content.manifestFiles.single.bytes);
    },
  );

  test(
    'fully identical bundle skips writes, scan and Steam validation',
    () async {
      final content = bundle();
      final lua = File(p.join(library.lua, '440.lua'));
      final manifest = File(
        p.join(library.steam, 'depotcache', '441_123.manifest'),
      );
      await lua.parent.create(recursive: true);
      await manifest.parent.create(recursive: true);
      await lua.writeAsBytes(content.lua!.bytes);
      await manifest.writeAsBytes(content.manifestFiles.single.bytes);

      final preview = await importer.preview(content);
      expect(preview.hasConflicts, isFalse);
      expect(preview.entries.every((entry) => entry.isIdentical), isTrue);

      final result = await importer.commit(preview);
      expect(result.written, isEmpty);
      expect(result.skipped, [lua.path, manifest.path]);
      expect(result.wroteLua, isFalse);
      expect(result.validationOutcome.status, LuaValidationStatus.notNeeded);
      expect(library.scans, 0);
      expect(validationRequests, isEmpty);
    },
  );

  test('changed identical cache target after preview is rejected', () async {
    final content = bundle();
    final manifest = File(
      p.join(library.steam, 'depotcache', '441_123.manifest'),
    );
    await manifest.parent.create(recursive: true);
    await manifest.writeAsBytes(content.manifestFiles.single.bytes);
    final preview = await importer.preview(content);
    expect(preview.entries.last.isIdentical, isTrue);

    await manifest.writeAsString('external replacement after preview');
    await expectLater(
      importer.commit(preview),
      throwsA(isA<ContentImportException>()),
    );
    expect(await manifest.readAsString(), 'external replacement after preview');
    expect(await File(p.join(library.lua, '440.lua')).exists(), isFalse);
    expect(library.scans, 0);
    expect(validationRequests, isEmpty);
  });

  test('overwrite retains a backup of each previous target', () async {
    final oldLua = await write(p.join(library.lua, '440.lua'), 'old Lua');
    final oldManifest = await write(
      p.join(library.steam, 'depotcache', '441_123.manifest'),
      'old manifest',
    );
    final result = await importer.commit(
      await importer.preview(bundle()),
      overwrite: true,
    );
    expect(result.backups.keys, containsAll([oldLua.path, oldManifest.path]));
    final recoverable = await library.fileRecovery.backups(appId: 440);
    expect(
      recoverable.map((entry) => entry.targetPath),
      containsAll([oldLua.path, oldManifest.path]),
    );
    expect(recoverable.every((entry) => entry.digest != null), isTrue);
    expect(await File(result.backups[oldLua.path]!).readAsString(), 'old Lua');
    expect(
      await File(result.backups[oldManifest.path]!).readAsString(),
      'old manifest',
    );
    expect(result.wroteLua, isTrue);
    expect(library.scans, 0);
    expect(library.luaRefreshIds, [
      {440},
    ]);
  });

  test(
    'failure during the second write restores previously replaced targets',
    () async {
      final oldLua = await write(p.join(library.lua, '440.lua'), 'old Lua');
      final oldManifest = await write(
        p.join(library.steam, 'depotcache', '441_123.manifest'),
        'old manifest',
      );
      var writes = 0;
      importer = ContentImportService(
        library: library,
        fileWriter: (file, bytes) async {
          writes++;
          if (writes == 2) {
            throw const FileSystemException('simulated second write failure');
          }
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes, flush: true);
        },
      );
      await expectLater(
        importer.commit(await importer.preview(bundle()), overwrite: true),
        throwsA(isA<Exception>()),
      );
      expect(await oldLua.readAsString(), 'old Lua');
      expect(await oldManifest.readAsString(), 'old manifest');
      expect(library.scans, 0);
      expect(validationRequests, isEmpty);
    },
  );

  test('cancelled preparation creates no target files', () async {
    final progress = TaskProgress('cancelled', 'Import')
      ..cancellationRequested = true;
    final task = TaskContext(progress, () {});
    await expectLater(
      importer.commit(await importer.preview(bundle()), task: task),
      throwsA(isA<TaskCancelled>()),
    );
    expect(await File(p.join(library.lua, '440.lua')).exists(), isFalse);
    expect(
      await File(p.join(library.steam, 'depotcache', '441_123.manifest'))
          .exists(),
      isFalse,
    );
    expect(library.scans, 0);
  });

  test(
    'changed target after preview is preserved and requires a new preview',
    () async {
      final target = await write(
        p.join(library.lua, '440.lua'),
        'before preview',
      );
      final preview = await importer.preview(bundle());
      await target.writeAsString('external edit after preview');
      await expectLater(
        importer.commit(preview, overwrite: true),
        throwsA(isA<Exception>()),
      );
      expect(await target.readAsString(), 'external edit after preview');
      expect(
        await File(p.join(library.steam, 'depotcache', '441_123.manifest'))
            .exists(),
        isFalse,
      );
      expect(library.scans, 0);
    },
  );

  test(
    'failure after creating a new target removes the incomplete import',
    () async {
      var writes = 0;
      importer = ContentImportService(
        library: library,
        fileWriter: (file, bytes) async {
          writes++;
          await file.writeAsBytes(bytes.take(4).toList(), flush: true);
          if (writes == 2) throw const FileSystemException('partial write');
          await file.writeAsBytes(bytes, flush: true);
        },
      );
      await expectLater(
        importer.commit(await importer.preview(bundle())),
        throwsA(isA<Exception>()),
      );
      expect(await File(p.join(library.lua, '440.lua')).exists(), isFalse);
      expect(
        await File(p.join(library.steam, 'depotcache', '441_123.manifest'))
            .exists(),
        isFalse,
      );
      expect(library.scans, 0);
    },
  );

  test(
    'cancellation after committing starts waits for a complete transaction',
    () async {
      final oldLua = await write(
        p.join(library.lua, '440.lua'),
        'addappid(440)\nsetManifestid(441, "123")\n',
      );
      library.entries = [
        GameEntry(
          appId: 440,
          name: 'Installed game',
          luaPath: oldLua.path,
          isInstalled: true,
        ),
      ];
      final progress = TaskProgress('during-commit', 'Import');
      final task = TaskContext(progress, () {});
      var writes = 0;
      importer = ContentImportService(
        library: library,
        fileWriter: (file, bytes) async {
          await file.writeAsBytes(bytes, flush: true);
          writes++;
          if (writes == 1) progress.cancellationRequested = true;
        },
      );
      final result = await importer.commit(
        await importer.preview(
          bundle(lua: 'addappid(440)\nsetManifestid(441, "456")\n'),
        ),
        overwrite: true,
        task: task,
      );
      expect(result.written, hasLength(2));
      expect(result.wroteLua, isTrue);
      expect(library.scans, 0);
      expect(library.luaRefreshIds, [
        {440},
      ]);
      expect(result.validationOutcome.status, LuaValidationStatus.notNeeded);
      expect(validationRequests, isEmpty);
    },
  );

  test(
    'replacing disabled nested Lua preserves its path and disabled state',
    () async {
      final disabledPath = p.join(
        library.lua,
        'Disable',
        'collection',
        '440.lua',
      );
      final previous = await write(
        disabledPath,
        'addappid(440)\nsetManifestid(441, "123")\n',
      );
      library.entries = [
        GameEntry(
          appId: 440,
          name: 'Disabled game',
          luaPath: disabledPath,
          luaEnabled: false,
          isInstalled: true,
        ),
      ];

      const updatedLua = 'addappid(440)\nsetManifestid(441, "456")\n';
      final preview = await importer.preview(
        bundle(withManifest: false, lua: updatedLua),
      );
      expect(preview.entries.single.path, disabledPath);
      expect(preview.hasConflicts, isTrue);
      final result = await importer.commit(preview, overwrite: true);

      expect(result.written, [disabledPath]);
      expect(await previous.readAsString(), updatedLua);
      expect(await File(p.join(library.lua, '440.lua')).exists(), isFalse);
      expect(library.games.single.luaPath, disabledPath);
      expect(library.games.single.luaEnabled, isFalse);
      expect(library.scans, 0);
      expect(library.luaRefreshIds, [
        {440},
      ]);
      expect(result.validationOutcome.status, LuaValidationStatus.notNeeded);
      expect(validationRequests, isEmpty);
    },
  );

  test(
    'a local refresh failure rolls files back and restores catalogue state',
    () async {
      const originalLua = 'addappid(440)\nsetManifestid(441, "123")\n';
      const updatedLua = 'addappid(440)\nsetManifestid(441, "456")\n';
      final oldLua = await write(p.join(library.lua, '440.lua'), originalLua);
      library.entries = [
        GameEntry(
          appId: 440,
          name: 'Original game',
          luaPath: oldLua.path,
          isInstalled: true,
        ),
      ];
      var storedGame = await oldLua.readAsString();
      final observed = <String>[];
      library.onLuaRefresh = () async {
        storedGame = await oldLua.readAsString();
        observed.add(storedGame);
        library.entries = [
          GameEntry(
            appId: 440,
            name: storedGame,
            luaPath: oldLua.path,
            isInstalled: true,
          ),
        ];
        if (library.luaRefreshes == 1) {
          throw const FileSystemException(
            'refresh failed after catalogue update',
          );
        }
      };

      await expectLater(
        importer.commit(
          await importer.preview(bundle(withManifest: false, lua: updatedLua)),
          overwrite: true,
        ),
        throwsA(isA<ContentImportException>()),
      );

      expect(observed, [updatedLua, originalLua]);
      expect(await oldLua.readAsString(), originalLua);
      expect(storedGame, originalLua);
      expect(library.games.single.name, originalLua);
      expect(library.luaRefreshes, 2);
      expect(library.luaRefreshIds, [
        {440},
        {440},
      ]);
      expect(library.scans, 0);
      expect(validationRequests, isEmpty);
    },
  );

  test('changed manifest requests Steam validation only after all files and local reconciliation commit', () async {
    final oldLua = await write(
      p.join(library.lua, '440.lua'),
      'addappid(440)\nsetManifestid(441, "123")\n',
    );
    library.entries = [
      GameEntry(
        appId: 440,
        name: 'Installed game',
        luaPath: oldLua.path,
        isInstalled: true,
      ),
    ];
    const updatedLua = 'addappid(440)\nsetManifestid(441, "456")\n';
    onValidation = (uri) async {
      expect(uri.toString(), 'steam://validate/440');
      expect(library.scans, 0);
      expect(library.luaRefreshIds, [
        {440},
      ]);
      expect(await oldLua.readAsString(), updatedLua);
      expect(
        await File(p.join(library.steam, 'depotcache', '441_123.manifest'))
            .exists(),
        isTrue,
      );
      expect(
        await directory
            .list(recursive: true)
            .where((entry) => entry.path.endsWith('.content-stage'))
            .toList(),
        isEmpty,
      );
      return true;
    };

    final result = await importer.commit(
      await importer.preview(bundle(lua: updatedLua)),
      overwrite: true,
    );

    expect(result.succeeded, isTrue);
    expect(result.validationOutcome.status, LuaValidationStatus.requested);
    expect(validationRequests, [Uri.parse('steam://validate/440')]);
  });

  for (final failByThrowing in [false, true]) {
    test(
      'validation ${failByThrowing ? 'exception' : 'rejection'} keeps the successful import',
      () async {
        final oldLua = await write(
          p.join(library.lua, '440.lua'),
          'addappid(440)\nsetManifestid(441, "123")\n',
        );
        library.entries = [
          GameEntry(
            appId: 440,
            name: 'Installed game',
            luaPath: oldLua.path,
            isInstalled: true,
          ),
        ];
        onValidation = (_) async {
          if (failByThrowing) throw StateError('Steam URI unavailable');
          return false;
        };
        const updatedLua = 'addappid(440)\nsetManifestid(441, "456")\n';

        final result = await importer.commit(
          await importer.preview(bundle(lua: updatedLua)),
          overwrite: true,
        );

        expect(result.succeeded, isTrue);
        expect(result.written, hasLength(2));
        expect(result.validationOutcome.status, LuaValidationStatus.failed);
        expect(result.validationOutcome.error, isNotNull);
        expect(await oldLua.readAsString(), updatedLua);
        expect(library.scans, 0);
        expect(library.luaRefreshIds, [
          {440},
        ]);
        expect(validationRequests, hasLength(1));
        expect(
          await File(result.backups[oldLua.path]!).readAsString(),
          'addappid(440)\nsetManifestid(441, "123")\n',
        );
      },
    );
  }

  test('same manifest with changed Lua formatting does not validate', () async {
    final oldLua = await write(
      p.join(library.lua, '440.lua'),
      'addappid(440)\nsetManifestid(441, "123")\n',
    );
    library.entries = [
      GameEntry(
        appId: 440,
        name: 'Installed game',
        luaPath: oldLua.path,
        isInstalled: true,
      ),
    ];
    final result = await importer.commit(
      await importer.preview(
        bundle(lua: 'addappid(440) -- edited\nsetManifestid(441, \'123\')\n'),
      ),
      overwrite: true,
    );

    expect(result.succeeded, isTrue);
    expect(result.validationOutcome.status, LuaValidationStatus.notNeeded);
    expect(validationRequests, isEmpty);
  });

  test('changed manifest for an uninstalled game does not validate', () async {
    final oldLua = await write(
      p.join(library.lua, '440.lua'),
      'addappid(440)\nsetManifestid(441, "123")\n',
    );
    library.entries = [
      GameEntry(appId: 440, name: 'Not installed', luaPath: oldLua.path),
    ];
    final result = await importer.commit(
      await importer.preview(
        bundle(lua: 'addappid(440)\nsetManifestid(441, "456")\n'),
      ),
      overwrite: true,
    );

    expect(result.succeeded, isTrue);
    expect(result.validationOutcome.status, LuaValidationStatus.notNeeded);
    expect(validationRequests, isEmpty);
  });
}
