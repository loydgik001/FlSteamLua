import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/kernel/kernel_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late Directory steam;
  late AppPaths paths;
  late SettingsStore settings;
  late KernelService service;

  KernelService createService({KernelFileWriter? writer}) => KernelService(
    paths: paths,
    settings: settings,
    isSteamRunning: () async => false,
    fileWriter: writer,
    client: MockClient((_) async => http.Response('[]', 200)),
  );

  Future<KernelPackage> package(String version) async {
    final archive = Archive()
      ..addFile(ArchiveFile.string('OpenSteamTool.dll', 'core-$version'))
      ..addFile(ArchiveFile.string('dwmapi.dll', 'dwm-$version'))
      ..addFile(ArchiveFile.string('version.dll.disabled', 'version-$version'));
    final file = File(p.join(temp.path, '$version.zip'));
    await file.writeAsBytes(ZipEncoder().encode(archive));
    return service.importLocal(file.path);
  }

  Future<void> snapshot(
    String id,
    DateTime date, {
    bool protected = false,
  }) async {
    final directory = Directory(p.join(service.backupDirectory, id));
    await directory.create(recursive: true);
    await File(p.join(directory.path, 'snapshot.json')).writeAsString(
      jsonEncode({
        'id': id,
        'createdAt': date.toIso8601String(),
        'reason': 'Fixture snapshot',
        'files': <String>[],
        'activeId': null,
        'protectedFromCleanup': protected,
      }),
    );
  }

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kernel-retention-');
    steam = await Directory(p.join(temp.path, 'Steam')).create();
    await File(p.join(steam.path, 'steam.exe')).writeAsString('fixture');
    paths = AppPaths(p.join(temp.path, 'app'));
    await paths.initialize();
    settings = SettingsStore(paths);
    await settings.set('steamPath', steam.path);
    service = createService();
    await service.loadLocal();
  });

  tearDown(() async {
    service.dispose();
    settings.dispose();
    await temp.delete(recursive: true);
  });

  test(
    'successful operations retain only the latest ten snapshots by default',
    () async {
      final installed = await service.switchTo(await package('initial'));
      expect(installed.success, isTrue);
      expect(service.backupRetentionCount, 10);
      final first = installed.backupId!;
      for (var index = 0; index < 11; index++) {
        await service.setEnabled(index.isOdd);
      }
      expect(service.backups, hasLength(10));
      expect(
        service.backups.every((backup) => !backup.protectedFromCleanup),
        isTrue,
      );
      expect(
        await Directory(p.join(service.backupDirectory, first)).exists(),
        isFalse,
      );
      expect(await Directory(service.backupDirectory).list().length, 10);
    },
  );

  test(
    'retention setting validates and persists without deleting until cleanup',
    () async {
      await snapshot('old', DateTime(2025));
      await snapshot('new', DateTime(2026));
      await service.setBackupRetentionCount(1);
      expect(
        await Directory(p.join(service.backupDirectory, 'old')).exists(),
        isTrue,
      );
      final saved = SettingsStore(paths);
      await saved.load();
      expect(saved.get<int>('kernelBackupRetentionCount', 0), 1);
      saved.dispose();
      await expectLater(service.setBackupRetentionCount(0), throwsRangeError);
      await expectLater(service.setBackupRetentionCount(101), throwsRangeError);
      expect(await service.pruneBackups(), 1);
      expect(service.backups.map((backup) => backup.id), ['new']);
      await settings.set('kernelBackupRetentionCount', -1);
      expect(service.backupRetentionCount, 10);
    },
  );

  test('cleanup preserves protected, residual and invalid directories and rejects unknown IDs', () async {
    await service.setBackupRetentionCount(1);
    await snapshot('old', DateTime(2024));
    await snapshot('protected', DateTime(2023), protected: true);
    await snapshot('new', DateTime(2025));
    final residual = Directory(p.join(service.backupDirectory, 'residual-1'));
    await residual.create();
    final residualFile = File(p.join(residual.path, 'game.bin'));
    await residualFile.writeAsString('keep residual');
    final invalid = Directory(p.join(service.backupDirectory, 'invalid'));
    await invalid.create();
    await File(p.join(invalid.path, 'snapshot.json')).writeAsString('{invalid');
    final outside = File(p.join(temp.path, 'outside.bin'));
    await outside.writeAsString('keep outside');
    expect(await service.pruneBackups(), 1);
    expect(service.backups.map((backup) => backup.id), ['new', 'protected']);
    expect(await residualFile.readAsString(), 'keep residual');
    expect(await invalid.exists(), isTrue);
    await expectLater(
      service.deleteBackup('../../outside.bin'),
      throwsArgumentError,
    );
    expect(await outside.readAsString(), 'keep outside');
    await service.deleteBackup('protected');
    expect(
      await Directory(p.join(service.backupDirectory, 'protected')).exists(),
      isFalse,
    );
    expect(service.backups.single.id, 'new');
  });

  test('failed install keeps all existing snapshots and protects its rollback after reload', () async {
    final initial = await package('old');
    await service.switchTo(initial);
    final replacement = await package('new');
    await service.setBackupRetentionCount(1);
    service.dispose();
    service = createService(
      writer: (_, _) async {
        throw const FileSystemException('Injected write failure');
      },
    );
    await service.loadLocal();
    final result = await service.switchTo(replacement);
    expect(result.success, isFalse);
    expect(result.rollbackSucceeded, isTrue);
    expect(service.backups, hasLength(2));
    final failed = service.backups.singleWhere(
      (backup) => backup.id == result.backupId,
    );
    expect(failed.protectedFromCleanup, isTrue);
    expect(
      await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
      'core-old',
    );
    service.dispose();
    service = createService();
    await service.loadLocal();
    expect(service.backups.first.protectedFromCleanup, isTrue);
    expect((await service.switchTo(replacement)).success, isTrue);
    expect(service.backups, hasLength(2));
    expect(service.backups.any((backup) => backup.id == failed.id), isTrue);
    expect(
      service.backups.where((backup) => !backup.protectedFromCleanup),
      hasLength(1),
    );
  });

  test(
    'cancelled installation preserves its rollback snapshot without pruning',
    () async {
      await service.switchTo(await package('old'));
      final replacement = await package('new');
      await service.setBackupRetentionCount(1);
      final progress = TaskProgress('cancelled-install', 'Fixture install');
      final context = TaskContext(progress, () {});
      service.dispose();
      service = createService(
        writer: (file, bytes) async {
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes);
          progress.cancellationRequested = true;
        },
      );
      await service.loadLocal();
      await expectLater(
        service.switchTo(replacement, context: context),
        throwsA(isA<TaskCancelled>()),
      );
      expect(service.backups, hasLength(2));
      expect(service.backups.first.protectedFromCleanup, isTrue);
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
        'core-old',
      );
    },
  );

  test('restore reads an old snapshot before pruning and retains its undo snapshot', () async {
    await File(p.join(steam.path, 'OpenSteamTool.dll'))
        .writeAsString('original');
    final first = await service.switchTo(await package('one'));
    await service.switchTo(await package('two'));
    await service.setBackupRetentionCount(1);
    final restored = await service.restore(first.backupId!);
    expect(restored.success, isTrue);
    expect(
      await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
      'original',
    );
    expect(service.backups.single.id, restored.backupId);
    expect((await service.restore(restored.backupId!)).success, isTrue);
    expect(
      await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
      'core-two',
    );
    expect(service.backups, hasLength(1));
    await service.setInjectionEntry(InjectionEntry.version);
    expect(service.backups, hasLength(1));
    final uninstallBackup = await service.uninstall();
    expect(service.backups.single.id, uninstallBackup);
    expect(service.backups.single.protectedFromCleanup, isFalse);
  });

  test('current operation backup survives retention even with future-dated old snapshots', () async {
    await service.setBackupRetentionCount(1);
    await snapshot('future', DateTime(2100));
    final result = await service.switchTo(await package('current'));
    expect(result.success, isTrue);
    expect(service.backups.single.id, result.backupId);
  });

  test('backup cleanup waits for the operation using rollback files', () async {
    final initial = await service.switchTo(await package('initial'));
    final replacement = await package('replacement');
    final entered = Completer<void>();
    final resume = Completer<void>();
    service.dispose();
    service = createService(
      writer: (file, bytes) async {
        if (!entered.isCompleted) {
          entered.complete();
          await resume.future;
        }
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes);
      },
    );
    await service.loadLocal();
    var installationCompleted = false;
    var cleanupOverlapped = false;
    final switching = service.switchTo(replacement).then((result) {
      installationCompleted = true;
      return result;
    });
    await entered.future;
    final pruning = service.pruneBackups().then((count) {
      cleanupOverlapped |= !installationCompleted;
      return count;
    });
    final deleting = service.deleteBackup(initial.backupId!).then((_) {
      cleanupOverlapped |= !installationCompleted;
    });
    try {
      expect(
        await Directory(p.join(service.backupDirectory, initial.backupId!))
            .exists(),
        isTrue,
      );
    } finally {
      resume.complete();
    }
    final result = await switching;
    expect(result.success, isTrue);
    expect(await pruning, 0);
    await deleting;
    expect(cleanupOverlapped, isFalse);
    expect(
      await Directory(p.join(service.backupDirectory, result.backupId!))
          .exists(),
      isTrue,
    );
    expect(
      await Directory(p.join(service.backupDirectory, initial.backupId!))
          .exists(),
      isFalse,
    );
  });

  test(
    'backup housekeeping failure does not roll back a successful install',
    () async {
      final replacement = await package('installed');
      service.dispose();
      var sabotage = true;
      late File sabotagedSnapshot;
      late List<int> snapshotBytes;
      service = createService(
        writer: (file, bytes) async {
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes);
          if (sabotage) {
            sabotage = false;
            final snapshotDirectory = await Directory(service.backupDirectory)
                .list()
                .where((entry) => entry is Directory)
                .single;
            final snapshot = File(
              p.join(snapshotDirectory.path, 'snapshot.json'),
            );
            sabotagedSnapshot = snapshot;
            snapshotBytes = await snapshot.readAsBytes();
            await snapshot.delete();
            await Directory(snapshot.path).create();
          }
        },
      );
      await service.loadLocal();
      final result = await service.switchTo(replacement);
      expect(result.success, isTrue);
      expect(service.activePackageId, replacement.id);
      expect(
        await File(p.join(steam.path, 'OpenSteamTool.dll')).readAsString(),
        'core-installed',
      );
      expect(service.warnings, isNotEmpty);
      await Directory(sabotagedSnapshot.path).delete();
      await sabotagedSnapshot.writeAsBytes(snapshotBytes, flush: true);
      await service.loadLocal();
      expect(service.backups.single.protectedFromCleanup, isTrue);
    },
  );
}
