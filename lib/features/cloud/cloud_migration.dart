import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../core/atomic_file.dart';
import '../../core/task_center.dart';
import '../../core/resource_coordinator.dart';
import 'cloud_models.dart';
import 'cloud_remote_data.dart';
import 'remote/remote_store.dart';

part 'cloud_migration_recovery.dart';

class CloudMigrationFile {
  const CloudMigrationFile({
    required this.path,
    required this.size,
    required this.sourceDigest,
    required this.destinationDigest,
  });
  final String path, sourceDigest;
  final String? destinationDigest;
  final int size;
  bool get identical => destinationDigest == sourceDigest;
  bool get conflict => destinationDigest != null && !identical;
  int get publishOrder => switch (p.posix.basename(path)) {
    'state.cloudredirect' || 'stats.json' => 4,
    'cn.cloudredirect' || 'cn.dat' => 3,
    'manifest.cloudredirect' || 'manifest.dat' => 2,
    'file_tokens.cloudredirect' ||
    'file_tokens.dat' ||
    'root_token.cloudredirect' ||
    'root_token.dat' ||
    'deleted.cloudredirect' ||
    'deleted.dat' => 1,
    _ => 0,
  };
  String get gamePath => path.split('/').take(2).join('/');
}

class CloudMigrationPlan {
  const CloudMigrationPlan({
    required this.source,
    required this.destination,
    required this.games,
    required this.files,
  });
  final CloudTarget source, destination;
  final List<CloudRemoteGame> games;
  final List<CloudMigrationFile> files;
  List<CloudMigrationFile> get conflicts =>
      files.where((file) => file.conflict).toList();
}

class CloudMigrationResult {
  final Set<String> copied = {}, skipped = {};
  final Map<String, String> failed = {};
  final List<String> backupPaths = [];
  bool get complete => failed.isEmpty;
}

/// Copies verified repository objects without switching the active provider.
/// Plans bind both configurations and the exact previewed file content.
class CloudMigration {
  CloudMigration({
    required this.storeFor,
    required this.targetFor,
    required this.backupRoot,
    this.resourcesFor,
    ResourceCoordinator? coordinator,
  }) : coordinator = coordinator ?? ResourceCoordinator.shared;
  final CloudStoreResolver storeFor;
  final CloudTargetResolver targetFor;
  final String backupRoot;
  final ResourceCoordinator coordinator;
  final Iterable<ResourceAccess> Function(
    CloudTarget,
    Iterable<CloudRemoteGame>,
    bool,
  )?
  resourcesFor;

  List<ResourceAccess> _resources(
    CloudTarget target,
    Iterable<CloudRemoteGame> games, {
    required bool write,
  }) => [
    for (final game in games)
      if (write)
        ResourceAccess.write(
          ResourceScope.named('cloud-remote', [
            target.fingerprint,
            game.accountId,
            '${game.appId}',
          ]),
        )
      else
        ResourceAccess.read(
          ResourceScope.named('cloud-remote', [
            target.fingerprint,
            game.accountId,
            '${game.appId}',
          ]),
        ),
    ...?resourcesFor?.call(target, games, write),
  ];

  Future<List<CloudRemoteGame>> games(
    String storageId, {
    TaskContext? context,
  }) async {
    final store = await storeFor(storageId);
    final result = <CloudRemoteGame>[];
    for (final account in await store.list('')) {
      context?.checkCancelled();
      if (!account.isDirectory || !RegExp(r'^[0-9]+$').hasMatch(account.path)) {
        continue;
      }
      for (final app in await store.list(account.path)) {
        context?.checkCancelled();
        final id = int.tryParse(remoteName(app.path));
        if (!app.isDirectory || id == null || id < 0) continue;
        if (app.path != '${account.path}/$id') {
          throw const FormatException('Invalid remote game path');
        }
        result.add(CloudRemoteGame(account.path, id));
      }
    }
    return result..sort((a, b) => a.path.compareTo(b.path));
  }

  Future<CloudMigrationPlan> preview(
    String sourceId,
    String destinationId,
    List<CloudRemoteGame> games, {
    TaskContext? context,
  }) async {
    final sourceTarget = await targetFor(sourceId),
        destinationTarget = await targetFor(destinationId);
    return coordinator.run(
      [
        ..._resources(sourceTarget, games, write: false),
        ..._resources(destinationTarget, games, write: false),
      ],
      () => _preview(sourceTarget, destinationTarget, games, context: context),
    );
  }

  Future<CloudMigrationPlan> _preview(
    CloudTarget sourceTarget,
    CloudTarget destinationTarget,
    List<CloudRemoteGame> games, {
    TaskContext? context,
  }) async {
    final sourceId = sourceTarget.storageId,
        destinationId = destinationTarget.storageId;
    if (!(await targetFor(sourceId)).matches(sourceTarget) ||
        !(await targetFor(destinationId)).matches(destinationTarget)) {
      throw const FormatException(
        'Storage configuration changed during preview',
      );
    }
    if (sourceTarget.provider == destinationTarget.provider &&
        sourceTarget.fingerprint == destinationTarget.fingerprint) {
      throw const FormatException(
        'Source and destination refer to the same storage',
      );
    }
    final source = await storeFor(sourceId),
        destination = await storeFor(destinationId);
    final files = <CloudMigrationFile>[];
    for (final game in games) {
      final originals = await cloudRemoteInventory(
        source,
        game.path,
        context: context,
      );
      final existing = {
        for (final entry in await cloudRemoteInventory(
          destination,
          game.path,
          context: context,
        ))
          entry.path: entry,
      };
      for (final entry in originals) {
        context?.checkCancelled();
        final bytes = await source.read(entry.path);
        if (bytes.length != entry.size) {
          throw const FormatException(
            'Source changed during migration preview',
          );
        }
        final digest = await cloudBytesDigest(bytes);
        final destinationDigest = existing.containsKey(entry.path)
            ? await cloudBytesDigest(await destination.read(entry.path))
            : null;
        files.add(
          CloudMigrationFile(
            path: entry.path,
            size: bytes.length,
            sourceDigest: digest,
            destinationDigest: destinationDigest,
          ),
        );
      }
    }
    return CloudMigrationPlan(
      source: sourceTarget,
      destination: destinationTarget,
      games: List.unmodifiable(games),
      files: files..sort((a, b) => a.path.compareTo(b.path)),
    );
  }

  Future<CloudMigrationResult> copy(
    CloudMigrationPlan plan, {
    required bool overwriteConflicts,
    TaskContext? context,
    CloudMigrationResult? previous,
    Set<String>? onlyPaths,
    String progressLabel = '',
  }) => coordinator.run(
    [
      ..._resources(plan.source, plan.games, write: false),
      ..._resources(plan.destination, plan.games, write: true),
    ],
    () => _copy(
      plan,
      overwriteConflicts: overwriteConflicts,
      context: context,
      previous: previous,
      onlyPaths: onlyPaths,
      progressLabel: progressLabel,
    ),
  );

  Future<CloudMigrationResult> _copy(
    CloudMigrationPlan plan, {
    required bool overwriteConflicts,
    TaskContext? context,
    CloudMigrationResult? previous,
    Set<String>? onlyPaths,
    String progressLabel = '',
  }) async {
    if (!(await targetFor(plan.source.storageId)).matches(plan.source) ||
        !(await targetFor(plan.destination.storageId))
            .matches(plan.destination)) {
      throw const FormatException(
        'Storage configuration changed after preview',
      );
    }
    final selected =
        plan.files
            .where((file) => onlyPaths == null || onlyPaths.contains(file.path))
            .toList()
          ..sort((a, b) {
            final order = a.publishOrder.compareTo(b.publishOrder);
            return order == 0 ? a.path.compareTo(b.path) : order;
          });
    if (!overwriteConflicts && selected.any((file) => file.conflict)) {
      throw const FormatException(
        'Review and approve conflicting files before copying',
      );
    }
    final source = await storeFor(plan.source.storageId),
        destination = await storeFor(plan.destination.storageId);
    final result = previous ?? CloudMigrationResult();
    final destinationFiles = <String>{};
    for (final game in plan.games) {
      destinationFiles.addAll(
        (await cloudRemoteInventory(
          destination,
          game.path,
          context: context,
        )).map((entry) => entry.path),
      );
    }
    // Back up all existing conflicts before the first replacement. A reused
    // result retains the original conflict backup across failed-item retries.
    try {
      final conflicts = selected
          .where((file) => file.conflict && !result.copied.contains(file.path))
          .toList();
      if (conflicts.isNotEmpty) {
        final root = await Directory(backupRoot).create(recursive: true);
        final directory = await root.createTemp('migration-');
        final records = <Map<String, dynamic>>[];
        for (final file in conflicts) {
          context?.checkCancelled();
          final bytes = await destination.read(file.path);
          if (await cloudBytesDigest(bytes) != file.destinationDigest) {
            throw const FormatException('Destination changed after preview');
          }
          final name = '${records.length}.bin';
          final backup = File(p.join(directory.path, name));
          await writeBytesAtomic(backup, bytes);
          if (await cloudBytesDigest(await backup.readAsBytes()) !=
              file.destinationDigest) {
            throw const FormatException('Conflict backup verification failed');
          }
          records.add({
            'path': file.path,
            'file': name,
            'sha256': file.destinationDigest,
          });
        }
        await writeBytesAtomic(
          File(p.join(directory.path, 'manifest.json')),
          utf8.encode(
            jsonEncode({
              'version': 1,
              'operation': 'migration-conflicts',
              'createdAt': DateTime.now().toUtc().toIso8601String(),
              'target': plan.destination.toJson(),
              'files': records,
            }),
          ),
        );
        result.backupPaths.add(directory.path);
        context?.setOutputPath(directory.path);
      }
      for (var i = 0; i < selected.length; i++) {
        context?.checkCancelled();
        final file = selected[i];
        if (result.copied.contains(file.path) ||
            result.skipped.contains(file.path)) {
          continue;
        }
        context?.reportProgress(
          file.path,
          selected.isEmpty ? 1 : i / selected.length,
        );
        result.failed.remove(file.path);
        if (file.publishOrder > 0 &&
            plan.files.any(
              (dependency) =>
                  dependency.gamePath == file.gamePath &&
                  dependency.publishOrder < file.publishOrder &&
                  !result.copied.contains(dependency.path) &&
                  !result.skipped.contains(dependency.path),
            )) {
          result.failed[file.path] =
              'Earlier files failed; metadata has not been published';
          continue;
        }
        Uint8List? originalBytes;
        var writeStarted = false;
        try {
          final bytes = await source.read(file.path);
          if (await cloudBytesDigest(bytes) != file.sourceDigest) {
            throw const FormatException('Source changed after preview');
          }
          final present = destinationFiles.contains(file.path);
          originalBytes = present ? await destination.read(file.path) : null;
          final currentDigest = originalBytes == null
              ? null
              : await cloudBytesDigest(originalBytes);
          if (currentDigest == file.sourceDigest) {
            result.skipped.add(file.path);
            continue;
          }
          if (currentDigest != file.destinationDigest) {
            throw const FormatException('Destination changed after preview');
          }
          context?.checkCancelled();
          writeStarted = true;
          await destination.write(file.path, bytes);
          if (await cloudBytesDigest(await destination.read(file.path)) !=
              file.sourceDigest) {
            throw const FormatException('Copied file verification failed');
          }
          result.copied.add(file.path);
        } on TaskCancelled {
          rethrow;
        } catch (error) {
          result.failed[file.path] = '$error';
          if (writeStarted) {
            try {
              if (originalBytes == null) {
                await destination.delete(file.path);
              } else {
                await destination.write(file.path, originalBytes);
                if (await cloudBytesDigest(await destination.read(file.path)) !=
                    file.destinationDigest) {
                  throw const FormatException(
                    'Destination rollback verification failed',
                  );
                }
              }
            } catch (rollbackError) {
              result.failed[file.path] = '$error; $rollbackError';
            }
          }
        }
      }
    } on TaskCancelled {
      for (final file in selected) {
        if (!result.copied.contains(file.path) &&
            !result.skipped.contains(file.path)) {
          result.failed.putIfAbsent(
            file.path,
            () => 'Migration cancelled before completion',
          );
        }
      }
      rethrow;
    }
    context?.reportProgress(progressLabel, 1);
    return result;
  }
}
