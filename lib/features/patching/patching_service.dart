// Dart adaptation of Fluent-Steam-Lua patch installation behavior.
// Original: Copyright (c) 2024 SteamLuaManager, zlib; modified for FlSteamLua.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/game_entry.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../library/kv1.dart';
import 'offline_patch_backup.dart'
    show PatchDirectoryLock, OfflinePatchBackupException;
import 'online_fix_config.dart';
import 'v38_config.dart';

part 'temporary_goldberg_patch.dart';

const managedPatchManifestFileName = '.flsteamlua-patches.json';

bool supportsPatchArchive(String path, {String? password}) {
  final lower = path.toLowerCase();
  if (RegExp(r'(?:\.part\d+\.rar$|\.\d{3}$|\.z\d+$|\.r\d+$)').hasMatch(lower)) {
    return false;
  }
  if (lower.endsWith('.zip') ||
      lower.endsWith('.tar') ||
      lower.endsWith('.tar.gz') ||
      lower.endsWith('.tgz')) {
    return true;
  }
  return Platform.isWindows &&
      (lower.endsWith('.7z') || lower.endsWith('.rar'));
}

class PatchTarget {
  const PatchTarget({
    required this.appId,
    required this.directory,
    required this.gameVersion,
    this.manifestPath,
  });
  final int appId;
  final String directory, gameVersion;
  final String? manifestPath;
}

class PatchArchivePreview {
  const PatchArchivePreview({
    required this.replacedFiles,
    required this.addedFiles,
    required this.conflictFiles,
    required this.totalBytes,
    this.removedFiles = const [],
    this.restoredFiles = const [],
    this.reappliedFiles = const [],
    this.preservedFiles = const [],
    this.affectedInstallations = const [],
  });
  final List<String> replacedFiles,
      addedFiles,
      conflictFiles,
      removedFiles,
      restoredFiles,
      reappliedFiles,
      preservedFiles;
  final List<ManagedPatchInstallation> affectedInstallations;
  final int totalBytes;
  int get fileCount => replacedFiles.length + addedFiles.length;
}

class ManagedPatchInstallation {
  const ManagedPatchInstallation({
    required this.id,
    required this.downloadId,
    required this.archivePath,
    required this.archiveSha256,
    required this.kind,
    required this.gameVersion,
    required this.installedAt,
    required this.files,
    this.buildId,
    this.label,
    this.archiveRoot,
  });
  final String id, downloadId, archivePath, archiveSha256, kind, gameVersion;
  final String? buildId, label, archiveRoot;
  final DateTime installedAt;
  final List<String> files;
}

class PatchExecutableFile {
  const PatchExecutableFile({
    required this.path,
    required this.currentSize,
    required this.patchSize,
    required this.preserved,
  });
  final String path;
  final int? currentSize;
  final int patchSize;
  final bool preserved;
}

enum PatchManagedFileState {
  patched,
  original,
  modified,
  missing,
  preserved,
  overridden,
}

enum PatchFileAction { restore, reapply }

class PatchManagedFile {
  const PatchManagedFile({
    required this.path,
    required this.state,
    required this.canRestore,
    required this.canReapply,
  });
  final String path;
  final PatchManagedFileState state;
  final bool canRestore, canReapply;
}

class PatchFilesSnapshot {
  PatchFilesSnapshot._(
    this.target,
    this.installation,
    this.files,
    this._manifest,
    this._manifestDigest,
    this._before,
  );
  final PatchTarget target;
  final ManagedPatchInstallation installation;
  final List<PatchManagedFile> files;
  final _Manifest _manifest;
  final String? _manifestDigest;
  final Map<String, _FileState> _before;
}

class PatchFileChangePlan {
  PatchFileChangePlan._(this.target, this.paths, this.action, this._operation);
  final PatchTarget target;
  final List<String> paths;
  final PatchFileAction action;
  final _Operation _operation;

  List<String> get preservedFiles => List.unmodifiable(_operation.preserved);
}

class PatchInstallPlan {
  PatchInstallPlan._(
    this.target,
    this.preview,
    this.kind,
    this.buildId,
    this.archiveRoot,
    this.label,
    this.isNoOp,
    this._operation,
    this._installation,
    this._payload,
    this._originals,
    this._archivePath,
    this._archiveDigest,
    this.executableFiles,
    this._sourceFiles,
    this._sourceDigests,
    this.destinationRoot,
  );
  final PatchTarget target;
  final PatchArchivePreview preview;
  final String kind;
  final String? buildId, archiveRoot, label;
  final String? destinationRoot;
  final bool isNoOp;
  final _Operation _operation;
  final _Installation _installation;
  final Map<String, Uint8List> _payload, _originals;
  final String? _archivePath, _archiveDigest;
  final List<PatchExecutableFile> executableFiles;
  final Map<String, Uint8List> _sourceFiles;
  final Map<String, String> _sourceDigests;

  bool get canWriteV38Identity {
    final users = _payload.keys.where(isV38UserConfigurationPath).toList();
    return kind == 'v38' &&
        users.isNotEmpty &&
        users.every(
          (path) =>
              _operation.next.owner(path)?.id == _installation.id &&
              (!isNoOp ||
                  _operation.before[path]?.digest ==
                      _installation.deployed[path]?.digest) &&
              !preview.preservedFiles.any((file) => _identity(file) == path),
        );
  }
}

class PatchConfiguration {
  PatchConfiguration._(
    this.target,
    this.installationId,
    Map<String, String> files,
    this._manifest,
    this._manifestDigest,
    this._before,
  ) : files = Map.unmodifiable(files);

  final PatchTarget target;
  final String installationId;
  final Map<String, String> files;
  final _Manifest _manifest;
  final String? _manifestDigest;
  final Map<String, _FileState> _before;
}

class PatchUninstallPlan {
  PatchUninstallPlan._(
    this.target,
    this.installation,
    this.restoredFiles,
    this.removedFiles,
    this.reappliedFiles,
    this.preservedFiles,
    this.versionChanged,
    this._operation,
  );
  final PatchTarget target;
  final ManagedPatchInstallation installation;
  final List<String> restoredFiles,
      removedFiles,
      reappliedFiles,
      preservedFiles;
  final bool versionChanged;
  final _Operation _operation;
}

class PatchInstallResult {
  const PatchInstallResult({
    required this.installation,
    required this.backedUpFiles,
    required this.addedFiles,
    this.preservedFiles = 0,
    this.writtenFiles = 0,
    this.isNoOp = false,
    this.cleanupPending = false,
  });
  final ManagedPatchInstallation installation;
  final int backedUpFiles, addedFiles, preservedFiles, writtenFiles;
  final bool isNoOp, cleanupPending;
}

class PatchUninstallResult {
  const PatchUninstallResult({
    required this.restoredFiles,
    required this.removedFiles,
    required this.reappliedFiles,
    required this.staleBackups,
    this.preservedFiles = 0,
    this.versionChanged = false,
    this.cleanupPending = false,
  });
  final int restoredFiles,
      removedFiles,
      reappliedFiles,
      staleBackups,
      preservedFiles;
  final bool versionChanged, cleanupPending;
  bool get backupInvalidated => versionChanged || staleBackups > 0;
}

class PatchVersionChangedException implements Exception {
  const PatchVersionChangedException();
  @override
  String toString() =>
      'The patch Build does not match the game, or installed patches belong to a previous Build.';
}

class PatchPlanChangedException implements Exception {
  const PatchPlanChangedException();
  @override
  String toString() =>
      'The game, package, or installation records changed after preview. Prepare a new preview.';
}

class PatchRecoveryRequiredException implements Exception {
  const PatchRecoveryRequiredException();
  @override
  String toString() => 'An interrupted patch operation needs recovery.';
}

typedef PatchFileWriter = Future<void> Function(
  File destination,
  List<int> bytes,
);

enum PatchTransactionPhase { beforeCommit, afterCommit, beforeCleanup }

typedef PatchTransactionHook = Future<void> Function(
  PatchTransactionPhase phase,
);

class PatchingService extends ChangeNotifier {
  PatchingService({
    required this.paths,
    required this.settings,
    PatchFileWriter? fileWriter,
    this.transactionHook,
  }) : _write = fileWriter ?? _writeFile;
  final AppPaths paths;
  final SettingsStore settings;
  final PatchFileWriter _write;
  final PatchTransactionHook? transactionHook;
  bool isOperating(PatchTarget target) =>
      PatchDirectoryLock.held(target.directory);
  static int _sequence = 0;
  static String _newId() =>
      '${DateTime.now().toUtc().microsecondsSinceEpoch}-${_sequence++}';
  static Future<void> _writeFile(File destination, List<int> bytes) async {
    await destination.parent.create(recursive: true);
    final temporary = File('${destination.path}.flsteamlua-${_newId()}.tmp');
    try {
      await temporary.writeAsBytes(bytes, flush: true);
      await temporary.rename(destination.path);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  Future<PatchTarget> resolveTarget(GameEntry game) async {
    if (game.installPath == null) throw StateError('The game is not installed');
    final root = await _existingGameRoot(game.installPath!);
    final roots = <String>{
      ?game.libraryPath,
      if (settings.steamPath.trim().isNotEmpty) settings.steamPath,
      p.dirname(p.dirname(root)),
    };
    for (final library in roots) {
      final file = File(
        p.join(library, 'steamapps', 'appmanifest_${game.appId}.acf'),
      );
      if (!await file.exists()) continue;
      return PatchTarget(
        appId: game.appId,
        directory: root,
        gameVersion: await _readBuild(file.path, game.appId),
        manifestPath: file.path,
      );
    }
    throw StateError('The installed game Build is unavailable');
  }

  static Future<String> _readBuild(String path, int appId) async {
    final values = Kv1.parse(await File(path).readAsString());
    final state = values.entries
        .where((e) => e.key.toLowerCase() == 'appstate')
        .firstOrNull
        ?.value;
    if (state is! Map) {
      throw const FormatException('Invalid Steam app manifest');
    }
    final normalized = {
      for (final e in state.entries)
        e.key.toString().toLowerCase(): e.value.toString().trim(),
    };
    if (normalized['appid'] != '$appId' ||
        (normalized['buildid'] ?? '').isEmpty) {
      throw const FormatException(
        'Steam app manifest identity or Build is missing',
      );
    }
    return normalized['buildid']!;
  }

  Future<PatchInstallPlan> prepareArchive(
    PatchTarget target,
    String archivePath, {
    required String downloadId,
    required String archiveSha256,
    required String kind,
    String? buildId,
    String? password,
    String? archiveRoot,
    String? label,
  }) async {
    var selectedRoot =
        archiveRoot == null || archiveRoot.isEmpty || archiveRoot == '.'
        ? null
        : validateArchivePath(archiveRoot);
    final payload = await _readPreparedArchive(
      archivePath,
      expectedSha256: archiveSha256.toLowerCase(),
      password: password,
      archiveRoot: selectedRoot,
    );
    var files = payload.files;
    var digests = payload.digests;
    final manifest = await _readManifest(target.directory, appId: target.appId);
    final previousAdditions = {
      if (manifest != null)
        for (final installation in manifest.installations)
          if (installation.downloadId == downloadId)
            for (final path in installation.deployed.keys)
              if (manifest.originals[path]!.digest == null) path,
    };
    final placement = await _matchGameFiles(
      target.directory,
      files.keys,
      previousAdditions,
    );
    if (placement.sourceRoot.isNotEmpty &&
        files.keys.every(
          (path) =>
              p.isWithin(_identity(placement.sourceRoot), _identity(path)),
        )) {
      selectedRoot = p.join(selectedRoot ?? '', placement.sourceRoot);
    }
    final destinationRoot = placement.destinationRoot.isEmpty
        ? null
        : placement.destinationRoot;
    files = {
      for (final entry in files.entries) placement.map(entry.key): entry.value,
    };
    digests = {
      for (final entry in payload.files.entries)
        _identity(placement.map(entry.key)): digests[_identity(entry.key)]!,
    };
    return _prepare(
      target,
      files,
      downloadId: downloadId,
      contentDigest: archiveSha256.toLowerCase(),
      fileDigests: digests,
      kind: kind,
      buildId: buildId,
      label: label,
      archivePath: p.absolute(archivePath),
      archiveRoot: selectedRoot,
      destinationRoot: destinationRoot,
    );
  }

  Future<PatchInstallPlan> prepareFiles(
    PatchTarget target,
    Map<String, Uint8List> files, {
    required String downloadId,
    required String kind,
    String? buildId,
    String? label,
  }) async {
    final normalized = _normalizeFiles(files, copyContent: true);
    final prepared = await Isolate.run(
      () => (
        contentDigest: _filesDigest(normalized),
        digests: {
          for (final entry in normalized.entries)
            _identity(entry.key): _hash(entry.value),
        },
      ),
    );
    return _prepare(
      target,
      normalized,
      downloadId: downloadId,
      contentDigest: prepared.contentDigest,
      fileDigests: prepared.digests,
      kind: kind,
      buildId: buildId,
      label: label,
    );
  }

  Future<PatchInstallPlan> selectExecutables(
    PatchInstallPlan plan,
    Set<String> preservedExecutables,
  ) async {
    await _checkPlan(plan.target, plan._operation);
    final executables = plan.executableFiles
        .map((e) => _identity(e.path))
        .toSet();
    final selected = preservedExecutables.map(_identity).toSet();
    if (!executables.containsAll(selected)) {
      throw const FormatException(
        'Selection contains a file outside the executable list',
      );
    }
    final selectedPlan = await _prepare(
      plan.target,
      plan._sourceFiles,
      downloadId: plan._installation.downloadId,
      contentDigest: plan._installation.archiveSha256,
      fileDigests: plan._sourceDigests,
      kind: plan.kind,
      buildId: plan.buildId,
      label: plan.label,
      archivePath: plan._archivePath,
      archiveRoot: plan.archiveRoot,
      destinationRoot: plan.destinationRoot,
      preservedExecutables: selected,
    );
    await _checkPlan(plan.target, plan._operation);
    return selectedPlan;
  }

  Future<PatchInstallPlan> _prepare(
    PatchTarget target,
    Map<String, Uint8List> raw, {
    required String downloadId,
    required String contentDigest,
    required String kind,
    Map<String, String>? fileDigests,
    String? buildId,
    String? label,
    String? archivePath,
    String? archiveRoot,
    String? destinationRoot,
    Set<String>? preservedExecutables,
  }) async {
    await _validateTarget(target);
    await _requireRecovered(target.directory);
    if (downloadId.isEmpty || kind.isEmpty) {
      throw const FormatException('Patch resource identity is required');
    }
    if (buildId != null &&
        buildId.isNotEmpty &&
        buildId != target.gameVersion) {
      throw const PatchVersionChangedException();
    }
    final files = _normalizeFiles(raw, copyContent: fileDigests == null);
    final digests =
        fileDigests ??
        await Isolate.run<Map<String, String>>(
          () => {
            for (final entry in files.entries)
              _identity(entry.key): _hash(entry.value),
          },
        );
    final payload = {for (final e in files.entries) _identity(e.key): e.value};
    final snapshot = await _readManifestSnapshot(
      target.directory,
      appId: target.appId,
    );
    final previous = snapshot.$1 ?? _Manifest(target.appId);
    final operation = _Operation(previous.copy(), snapshot.$2);
    final manifest = operation.next;
    if (manifest.installations.any(
      (e) => e.gameVersion != target.gameVersion,
    )) {
      throw const PatchVersionChangedException();
    }
    final old = manifest.installations
        .where((e) => e.downloadId == downloadId)
        .firstOrNull;
    final samePackage =
        old != null &&
        old.archiveSha256 == contentDigest &&
        old.archiveRoot == archiveRoot;
    final userPreserved = <String>{if (samePackage) ...old.preserved};
    if (preservedExecutables != null) {
      userPreserved.removeWhere(
        (path) => p.extension(path).toLowerCase() == '.exe',
      );
      userPreserved.addAll(preservedExecutables);
    }
    userPreserved.retainAll(payload.keys);
    final originals = <String, Uint8List>{};
    final snapshotId = _newId();
    final deployed = <String, _Deployed>{};
    final conflicts = <String>[];
    final affected = <_Installation>{};
    for (final e in files.entries) {
      final identity = _identity(e.key);
      final original = manifest.originals[identity];
      final display = original?.path ?? e.key;
      final state = await _fileState(target.directory, display);
      operation.before[identity] = state;
      final owners = manifest.installations.where(
        (item) => item.deployed.containsKey(identity),
      );
      if (owners.isNotEmpty) {
        conflicts.add(display);
        affected.addAll(owners);
      }
      final existing = samePackage ? old.deployed[identity] : null;
      if (existing != null) {
        deployed[identity] = existing;
        // Preserve edits made through the managed V38 editor on same-package repair.
        if (existing.digest != digests[identity]) {
          payload[identity] = await _readBackup(
            target.directory,
            existing.snapshot,
            existing.digest,
            operation.sources,
          );
        }
      } else {
        deployed[identity] = _Deployed(
          display,
          digests[identity]!,
          p.join(
            'deployments',
            snapshotId,
            '${_hash(utf8.encode(identity))}.bin',
          ),
        );
      }
      if (original == null) {
        final backupPath = '$display.bak';
        final backupState = await _fileState(target.directory, backupPath);
        operation.before[_identity(backupPath)] = backupState;
        final backup = state.digest == null && backupState.digest == null
            ? null
            : backupPath;
        manifest.originals[identity] = _Original(
          display,
          target.gameVersion,
          backupState.digest ?? state.digest,
          backup,
          adjacent: true,
        );
        if (backupState.digest != null) {
          operation.sources[p.join(target.directory, backupPath)] =
              backupState.digest!;
        } else if (backup != null) {
          originals[backup] = await _readVerifiedBytes(
            File(p.join(target.directory, display)),
            state.digest!,
            _PatchReadFailure.planChanged,
          );
        }
      }
    }
    final installation = _Installation(
      id: old?.id ?? _newId(),
      downloadId: downloadId,
      archivePath: archivePath ?? '',
      archiveSha256: contentDigest,
      kind: kind,
      gameVersion: target.gameVersion,
      installedAt: samePackage ? old.installedAt : DateTime.now().toUtc(),
      deployed: deployed,
      preserved: userPreserved,
      buildId: buildId,
      label: label,
      archiveRoot: archiveRoot,
    );
    if (old == null) {
      manifest.installations.add(installation);
    } else {
      manifest.installations[manifest.installations.indexOf(old)] =
          installation;
    }
    final removed = <String>{...?old?.deployed.keys}..removeAll(deployed.keys);
    for (final identity in removed) {
      operation.before[identity] = await _fileState(
        target.directory,
        manifest.originals[identity]!.path,
      );
    }
    await _changes(target, previous, operation, removed);
    final externalPreserved = <String>{};
    for (final entry in deployed.entries) {
      final key = entry.key;
      final display = entry.value.path;
      if (userPreserved.contains(key)) {
        operation.preserved.add(display);
        continue;
      }
      if (manifest.activeOwner(key)?.id != installation.id) continue;
      final current = operation.before[key]!.digest;
      if (current == entry.value.digest) continue;
      final original = manifest.originals[key]!;
      final oldOwner = previous.activeOwner(key);
      final known =
          !previous.originals.containsKey(key) ||
          current == null ||
          current == original.digest ||
          current == oldOwner?.deployed[key]?.digest;
      final explicitlyReapply =
          preservedExecutables != null &&
          p.extension(display).toLowerCase() == '.exe' &&
          !userPreserved.contains(key);
      if (!known && !explicitlyReapply) {
        operation.preserved.add(display);
        externalPreserved.add(key);
        continue;
      }
      operation.writes[display] = payload[key]!;
    }
    final executableFiles = <PatchExecutableFile>[];
    for (final entry in files.entries) {
      if (p.extension(entry.key).toLowerCase() != '.exe') continue;
      final key = _identity(entry.key);
      final state = operation.before[key]!;
      executableFiles.add(
        PatchExecutableFile(
          path: state.path,
          currentSize: state.digest == null
              ? null
              : await File(p.join(target.directory, state.path)).length(),
          patchSize: payload[key]!.length,
          preserved:
              userPreserved.contains(key) || externalPreserved.contains(key),
        ),
      );
    }
    executableFiles.sort((a, b) => a.path.compareTo(b.path));
    final isNoOp =
        samePackage &&
        operation.writes.isEmpty &&
        operation.deletes.isEmpty &&
        externalPreserved.isEmpty &&
        _sameFiles(old.deployed, payload, {
          for (final entry in deployed.entries) entry.key: entry.value.digest,
        }) &&
        old.preserved.length == userPreserved.length &&
        old.preserved.containsAll(userPreserved);
    _pruneOriginalRecords(manifest);
    return PatchInstallPlan._(
      target,
      PatchArchivePreview(
        replacedFiles: List.unmodifiable(
          operation.writes.keys
              .where(
                (path) => operation.before[_identity(path)]!.digest != null,
              )
              .toList()
            ..sort(),
        ),
        addedFiles: List.unmodifiable(
          operation.writes.keys
              .where(
                (path) => operation.before[_identity(path)]!.digest == null,
              )
              .toList()
            ..sort(),
        ),
        conflictFiles: List.unmodifiable(conflicts..sort()),
        totalBytes: files.values.fold(0, (sum, b) => sum + b.length),
        removedFiles: List.unmodifiable(operation.deletes.toList()..sort()),
        restoredFiles: List.unmodifiable(operation.restored),
        reappliedFiles: List.unmodifiable(operation.reapplied),
        preservedFiles: List.unmodifiable(operation.preserved..sort()),
        affectedInstallations: List.unmodifiable(
          affected.map((e) => e.toPublic()),
        ),
      ),
      kind,
      buildId,
      archiveRoot,
      label,
      isNoOp,
      operation,
      installation,
      payload,
      originals,
      archivePath,
      archivePath == null ? null : contentDigest,
      List.unmodifiable(executableFiles),
      files,
      digests,
      destinationRoot,
    );
  }

  Future<PatchInstallResult> executeInstall(
    PatchInstallPlan plan, {
    TaskContext? context,
    V38SteamIdentity? v38Identity,
  }) =>
      _coordinate(plan.target, () async {
        await _checkPlan(plan.target, plan._operation);
        if (plan._archivePath != null &&
            await _digest(File(plan._archivePath)) != plan._archiveDigest) {
          throw const PatchPlanChangedException();
        }
        var operation = plan._operation;
        var installation = plan._installation;
        var payload = plan._payload;
        var isNoOp = plan.isNoOp;
        if (v38Identity != null) {
          if (!plan.canWriteV38Identity) {
            throw StateError(
              'This patch has no writable V38 user configuration',
            );
          }
          operation =
              _Operation(operation.next.copy(), operation.manifestDigest)
                ..before.addAll(plan._operation.before)
                ..writes.addAll(plan._operation.writes)
                ..deletes.addAll(plan._operation.deletes)
                ..consumedBackups.addAll(plan._operation.consumedBackups)
                ..sources.addAll(plan._operation.sources)
                ..preserved.addAll(plan._operation.preserved);
          payload = Map.of(payload);
          final deployed = Map.of(installation.deployed);
          final snapshotId = _newId();
          for (final entry in payload.entries.toList()) {
            if (!isV38UserConfigurationPath(entry.key)) continue;
            final content = Uint8List.fromList(
              utf8.encode(
                writeV38Identity(
                  _decodeConfiguration(entry.value),
                  v38Identity,
                ),
              ),
            );
            final file = deployed[entry.key]!;
            final digest = _hash(content);
            if (digest == file.digest) continue;
            isNoOp = false;
            payload[entry.key] = content;
            deployed[entry.key] = _Deployed(
              file.path,
              digest,
              p.join(
                'deployments',
                snapshotId,
                '${_hash(utf8.encode(entry.key))}.bin',
              ),
            );
            if (operation.before[entry.key]!.digest != digest) {
              operation.writes[file.path] = content;
            } else {
              operation.writes.remove(file.path);
            }
          }
          installation = installation.withDeployed(deployed);
          operation.next.installations[operation.next.installations.indexWhere(
                (item) => item.id == installation.id,
              )] =
              installation;
        }
        if (isNoOp) {
          return PatchInstallResult(
            installation: plan._installation.toPublic(),
            backedUpFiles: 0,
            addedFiles: 0,
            isNoOp: true,
          );
        }
        final pending = await _commit(
          plan.target,
          operation,
          context: context,
          originalBackups: plan._originals,
          persist: () async {
            for (final e in installation.deployed.entries) {
              await _writeBackup(
                plan.target.directory,
                e.value.snapshot,
                payload[e.key]!,
              );
            }
          },
        );
        return PatchInstallResult(
          installation: installation.toPublic(),
          backedUpFiles: plan._originals.length,
          addedFiles: plan.preview.addedFiles.length,
          writtenFiles: operation.writes.length,
          preservedFiles: plan.preview.preservedFiles.length,
          cleanupPending: pending,
        );
      }).then((result) {
        notifyListeners();
        return result;
      });
  Future<PatchUninstallPlan> prepareUninstall(
    PatchTarget target,
    String installationId,
  ) async {
    await _validateTarget(target);
    await _requireRecovered(target.directory);
    final snapshot = await _readManifestSnapshot(
      target.directory,
      appId: target.appId,
    );
    final previous = snapshot.$1;
    if (previous == null) {
      throw StateError('No installed patch manifest was found');
    }
    final installation = previous.installations
        .where((e) => e.id == installationId)
        .firstOrNull;
    if (installation == null) throw StateError('Installed patch was not found');
    final next = previous.copy()
      ..installations.removeWhere((e) => e.id == installationId);
    final operation = _Operation(next, snapshot.$2);
    for (final e in installation.deployed.entries) {
      operation.before[e.key] = await _fileState(
        target.directory,
        e.value.path,
      );
    }
    await _changes(
      target,
      previous,
      operation,
      installation.deployed.keys.toSet(),
    );
    _pruneOriginalRecords(next);
    return PatchUninstallPlan._(
      target,
      installation.toPublic(),
      List.unmodifiable(operation.restored),
      List.unmodifiable(operation.deletes.toList()..sort()),
      List.unmodifiable(operation.reapplied),
      List.unmodifiable(operation.preserved),
      installation.gameVersion != target.gameVersion,
      operation,
    );
  }

  Future<PatchUninstallResult> executeUninstall(
    PatchUninstallPlan plan, {
    TaskContext? context,
  }) =>
      _coordinate(plan.target, () async {
        await _checkPlan(plan.target, plan._operation);
        final pending = await _commit(
          plan.target,
          plan._operation,
          context: context,
        );
        return PatchUninstallResult(
          restoredFiles: plan.restoredFiles.length,
          removedFiles: plan.removedFiles.length,
          reappliedFiles: plan.reappliedFiles.length,
          preservedFiles: plan.preservedFiles.length,
          staleBackups: plan.versionChanged ? plan.preservedFiles.length : 0,
          versionChanged: plan.versionChanged,
          cleanupPending: pending,
        );
      }).then((result) {
        notifyListeners();
        return result;
      });
  Future<void> _changes(
    PatchTarget target,
    _Manifest previous,
    _Operation op,
    Set<String> identities,
  ) async {
    for (final identity in identities) {
      final oldOwner = previous.activeOwner(identity);
      final newOwner = op.next.activeOwner(identity);
      final original =
          op.next.originals[identity] ?? previous.originals[identity]!;
      final display = original.path;
      final current = op.before[identity]!.digest;
      final oldDigest = oldOwner?.deployed[identity]?.digest ?? original.digest;
      if (current != oldDigest) {
        op.preserved.add(display);
        continue;
      }
      if (oldOwner?.id == newOwner?.id &&
          oldOwner?.deployed[identity]?.digest ==
              newOwner?.deployed[identity]?.digest) {
        continue;
      }
      final versionChanged =
          oldOwner != null && oldOwner.gameVersion != target.gameVersion;
      if (newOwner != null) {
        if (versionChanged) {
          op.preserved.add(display);
          continue;
        }
        final deployed = newOwner.deployed[identity]!;
        if (current == deployed.digest) continue;
        // New deployments are supplied by executeInstall from immutable plan bytes.
        if (previous.installations.any(
          (e) => e.deployed[identity]?.snapshot == deployed.snapshot,
        )) {
          op.writes[display] = await _readBackup(
            target.directory,
            deployed.snapshot,
            deployed.digest,
            op.sources,
          );
          op.reapplied.add(display);
        }
      } else if (original.digest == null) {
        if (current != null) op.deletes.add(display);
      } else if (versionChanged || original.gameVersion != target.gameVersion) {
        op.preserved.add(display);
      } else {
        final bytes = await _readOriginal(
          target.directory,
          original,
          op.sources,
        );
        if (bytes == null) {
          op.preserved.add(display);
          continue;
        }
        op.writes[display] = bytes;
        op.restored.add(display);
      }
    }
    for (final identity in identities) {
      final original = previous.originals[identity]!;
      if (!original.adjacent ||
          original.backup == null ||
          op.next.owner(identity) != null ||
          (!op.restored.contains(original.path) &&
              op.before[identity]!.digest != original.digest)) {
        continue;
      }
      final state = await _fileState(target.directory, original.backup!);
      if (state.digest == null) continue;
      if (state.digest != original.digest) {
        throw FileSystemException(
          'Original backup checksum mismatch',
          original.backup,
        );
      }
      op.before[_identity(state.path)] = state;
      op.consumedBackups.add(state.path);
    }
  }

  Future<List<ManagedPatchInstallation>> installedPatches(
    String gameDirectory, {
    int? appId,
  }) async {
    final root = await _existingGameRoot(gameDirectory);
    final manifest = await _readManifest(root, appId: appId);
    return [
      for (final e in manifest?.installations ?? <_Installation>[])
        e.toPublic(),
    ]..sort((a, b) => b.installedAt.compareTo(a.installedAt));
  }

  Future<PatchFilesSnapshot> inspectFiles(
    PatchTarget target,
    String installationId,
  ) async {
    await _validateTarget(target);
    await _requireRecovered(target.directory);
    final saved = await _readManifestSnapshot(
      target.directory,
      appId: target.appId,
    );
    final manifest = saved.$1;
    final installation = manifest?.installations
        .where((e) => e.id == installationId)
        .firstOrNull;
    if (manifest == null || installation == null) {
      throw StateError('Installed patch was not found');
    }
    final before = <String, _FileState>{};
    final files = <PatchManagedFile>[];
    for (final entry in installation.deployed.entries) {
      final key = entry.key;
      final state = await _fileState(target.directory, entry.value.path);
      before[key] = state;
      final top = manifest.owner(key)?.id == installationId;
      final original = manifest.originals[key]!;
      final preserved = installation.preserved.contains(key);
      final status = !top
          ? PatchManagedFileState.overridden
          : preserved
          ? PatchManagedFileState.preserved
          : state.digest == null
          ? PatchManagedFileState.missing
          : state.digest == entry.value.digest
          ? PatchManagedFileState.patched
          : state.digest == original.digest
          ? PatchManagedFileState.original
          : PatchManagedFileState.modified;
      final lower = _lowerOwner(manifest, installation, key)?.deployed[key];
      final restoreDigest = lower?.digest ?? original.digest;
      final originalAvailable =
          lower != null ||
          original.digest == null ||
          await _originalBackupFile(target.directory, original).exists();
      final versionMatches = installation.gameVersion == target.gameVersion;
      files.add(
        PatchManagedFile(
          path: state.path,
          state: status,
          canRestore:
              top &&
              versionMatches &&
              originalAvailable &&
              (state.digest != restoreDigest || !preserved),
          canReapply:
              top &&
              versionMatches &&
              (state.digest != entry.value.digest || preserved),
        ),
      );
    }
    files.sort((a, b) => a.path.compareTo(b.path));
    return PatchFilesSnapshot._(
      target,
      installation.toPublic(),
      List.unmodifiable(files),
      manifest,
      saved.$2,
      before,
    );
  }

  static _Installation? _lowerOwner(
    _Manifest manifest,
    _Installation installation,
    String key,
  ) => manifest.installations
      .takeWhile((e) => e.id != installation.id)
      .where((e) => e.deployed.containsKey(key) && !e.preserved.contains(key))
      .lastOrNull;

  Future<PatchFileChangePlan> prepareFileChange(
    PatchFilesSnapshot snapshot,
    Set<String> paths,
    PatchFileAction action,
  ) async {
    final selected = paths.map(_identity).toSet();
    final available = {
      for (final file in snapshot.files) _identity(file.path): file,
    };
    if (selected.isEmpty ||
        selected.any((key) => !available.containsKey(key))) {
      throw const FormatException('Select files belonging to this patch');
    }
    final next = snapshot._manifest.copy();
    final operation = _Operation(next, snapshot._manifestDigest)
      ..before.addAll(snapshot._before);
    await _checkPlan(snapshot.target, operation);
    final index = next.installations.indexWhere(
      (e) => e.id == snapshot.installation.id,
    );
    final installation = next.installations[index];
    if (installation.gameVersion != snapshot.target.gameVersion) {
      throw const PatchVersionChangedException();
    }
    final preserved = Set<String>.of(installation.preserved);
    final processed = <String>[];
    for (final key in selected) {
      final file = available[key]!;
      if (action == PatchFileAction.restore
          ? !file.canRestore
          : !file.canReapply) {
        if (action == PatchFileAction.restore &&
            file.state != PatchManagedFileState.overridden) {
          operation.preserved.add(file.path);
          continue;
        }
        throw StateError('The selected file action is unavailable');
      }
      final current = operation.before[key]!;
      if (action == PatchFileAction.reapply) {
        final deployed = installation.deployed[key]!;
        final bytes = await _readBackup(
          snapshot.target.directory,
          deployed.snapshot,
          deployed.digest,
          operation.sources,
        );
        if (current.digest != deployed.digest) {
          operation.writes[file.path] = bytes;
        }
        preserved.remove(key);
      } else {
        final lower = _lowerOwner(next, installation, key)?.deployed[key];
        final original = next.originals[key]!;
        final digest = lower?.digest ?? original.digest;
        if (digest == null) {
          if (current.digest != null) operation.deletes.add(file.path);
        } else {
          final bytes = lower == null
              ? await _readOriginal(
                  snapshot.target.directory,
                  original,
                  operation.sources,
                )
              : await _readBackup(
                  snapshot.target.directory,
                  lower.snapshot,
                  digest,
                  operation.sources,
                );
          if (bytes == null) {
            operation.preserved.add(file.path);
            continue;
          }
          if (current.digest != digest) operation.writes[file.path] = bytes;
        }
        preserved.add(key);
      }
      processed.add(file.path);
    }
    next.installations[index] = installation.withPreserved(preserved);
    return PatchFileChangePlan._(
      snapshot.target,
      List.unmodifiable(processed..sort()),
      action,
      operation,
    );
  }

  Future<bool> executeFileChange(
    PatchFileChangePlan plan, {
    TaskContext? context,
  }) => _coordinate(plan.target, () async {
    await _checkPlan(plan.target, plan._operation);
    if (plan.paths.isEmpty) return false;
    return _commit(plan.target, plan._operation, context: context);
  });

  Future<PatchConfiguration> loadV38Configuration(
    PatchTarget target,
    String installationId,
  ) => _loadConfiguration(
    target,
    installationId,
    kind: 'v38',
    matchesPath: isV38ConfigurationPath,
  );

  Future<PatchConfiguration> loadOnlineFixConfiguration(
    PatchTarget target,
    String installationId,
  ) async {
    final configuration = await _loadConfiguration(
      target,
      installationId,
      matchesPath: isOnlineFixConfigurationPath,
    );
    if (configuration.files.isEmpty) {
      throw StateError('The OnlineFix patch has no installed configuration');
    }
    return configuration;
  }

  Future<PatchConfiguration> _loadConfiguration(
    PatchTarget target,
    String installationId, {
    String? kind,
    required bool Function(String) matchesPath,
  }) async {
    await _validateTarget(target);
    await _requireRecovered(target.directory);
    final snapshot = await _readManifestSnapshot(
      target.directory,
      appId: target.appId,
    );
    final manifest = snapshot.$1;
    final installation = manifest?.installations
        .where(
          (item) =>
              item.id == installationId && (kind == null || item.kind == kind),
        )
        .firstOrNull;
    if (manifest == null || installation == null) {
      throw StateError('The patch is no longer installed');
    }
    if (installation.gameVersion != target.gameVersion) {
      throw const PatchVersionChangedException();
    }
    final files = <String, String>{};
    final before = <String, _FileState>{};
    for (final entry in installation.deployed.entries) {
      if (!matchesPath(entry.value.path)) continue;
      if (manifest.owner(entry.key)?.id != installationId) {
        throw StateError('Another patch currently owns this configuration');
      }
      final state = await _fileState(target.directory, entry.value.path);
      if (state.digest == null) {
        throw FileSystemException('Patch configuration is missing', state.path);
      }
      final bytes = await _readVerifiedBytes(
        File(p.join(target.directory, state.path)),
        state.digest!,
        _PatchReadFailure.planChanged,
      );
      files[state.path] = _decodeConfiguration(bytes);
      before[entry.key] = state;
    }
    return PatchConfiguration._(
      target,
      installationId,
      files,
      manifest,
      snapshot.$2,
      before,
    );
  }

  /// Returns whether transaction cleanup needs recovery before another write.
  Future<bool> saveV38Configuration(
    PatchConfiguration snapshot,
    Map<String, String> files, {
    TaskContext? context,
  }) => _saveConfiguration(snapshot, files, context: context);

  /// Returns whether transaction cleanup needs recovery before another write.
  Future<bool> saveOnlineFixConfiguration(
    PatchConfiguration snapshot,
    Map<String, String> files, {
    TaskContext? context,
  }) => _saveConfiguration(snapshot, files, context: context);

  Future<bool> _saveConfiguration(
    PatchConfiguration snapshot,
    Map<String, String> files, {
    TaskContext? context,
  }) => _coordinate(snapshot.target, () async {
    final next = snapshot._manifest.copy();
    final operation = _Operation(next, snapshot._manifestDigest)
      ..before.addAll(snapshot._before);
    final index = next.installations.indexWhere(
      (item) => item.id == snapshot.installationId,
    );
    final installation = next.installations[index];
    final deployed = Map.of(installation.deployed);
    final backups = <String, Uint8List>{};
    final snapshotId = _newId();
    for (final entry in files.entries) {
      if (!snapshot.files.containsKey(entry.key)) {
        throw const FormatException('Configuration file is not in this patch');
      }
      if (snapshot.files[entry.key] == entry.value) continue;
      final identity = _identity(entry.key);
      final bytes = Uint8List.fromList(utf8.encode(entry.value));
      final backup = p.join(
        'deployments',
        snapshotId,
        '${_hash(utf8.encode(identity))}.bin',
      );
      deployed[identity] = _Deployed(entry.key, _hash(bytes), backup);
      backups[backup] = bytes;
      operation.writes[entry.key] = bytes;
    }
    await _checkPlan(snapshot.target, operation);
    if (operation.writes.isEmpty) return false;
    next.installations[index] = installation.withDeployed(deployed);
    return _commit(
      snapshot.target,
      operation,
      context: context,
      persist: () async {
        for (final entry in backups.entries) {
          await _writeBackup(snapshot.target.directory, entry.key, entry.value);
        }
      },
    );
  });

  // Recovery is explicit and takes the same directory ownership as mutations.
  Future<void> recover(PatchTarget target) => _coordinate(target, () async {
    final folder = Directory(
      p.join(_backupBase(target.directory), 'transactions'),
    );
    if (await folder.exists()) {
      final transactions = await folder.list(followLinks: false).toList();
      for (final entity in transactions) {
        if (entity is! Directory) {
          throw const FormatException('Invalid patch transaction storage');
        }
        final journal = File(p.join(entity.path, 'transaction.json'));
        // No game writes precede a complete atomic journal.
        if (!await journal.exists()) {
          await entity.delete(recursive: true);
          continue;
        }
        final transaction = _Transaction.fromJson(
          jsonDecode(await journal.readAsString()),
        );
        final manifest = await _readManifest(
          target.directory,
          appId: target.appId,
        );
        final committed =
            manifest?.commitId == transaction.id ||
            await File(p.join(entity.path, 'committed')).exists();
        if (!committed) {
          await _rollback(target.directory, entity.path, transaction);
        }
        await entity.delete(recursive: true);
      }
    }
    final manifest = await _readManifest(target.directory, appId: target.appId);
    await _pruneBackups(target.directory, manifest ?? _Manifest(target.appId));
    if (manifest != null && manifest.installations.isEmpty) {
      await _manifestFile(target.directory).delete();
    }
  });
  Future<T> _coordinate<T>(
    PatchTarget target,
    Future<T> Function() operation,
  ) async {
    if (!PatchDirectoryLock.acquire(target.directory)) {
      throw StateError('Another patch operation is running for this game');
    }
    try {
      return await operation();
    } finally {
      PatchDirectoryLock.release(target.directory);
    }
  }

  Future<void> _validateTarget(PatchTarget target) async {
    if (target.appId <= 0 || target.gameVersion.isEmpty) {
      throw const FormatException(
        'A game identity and installed Build are required',
      );
    }
    await _existingGameRoot(target.directory);
    if (target.manifestPath != null &&
        await _readBuild(target.manifestPath!, target.appId) !=
            target.gameVersion) {
      throw const PatchPlanChangedException();
    }
  }

  Future<void> _requireRecovered(String root) async {
    final folder = Directory(p.join(_backupBase(root), 'transactions'));
    if (await folder.exists() &&
        !(await folder.list(followLinks: false).isEmpty)) {
      throw const PatchRecoveryRequiredException();
    }
  }

  Future<void> _checkPlan(PatchTarget target, _Operation op) async {
    await _validateTarget(target);
    await _requireRecovered(target.directory);
    if (await _manifestDigest(target.directory) != op.manifestDigest) {
      throw const PatchPlanChangedException();
    }
    for (final state in op.before.values) {
      if ((await _fileState(target.directory, state.path)).digest !=
          state.digest) {
        throw const PatchPlanChangedException();
      }
    }
    for (final e in op.sources.entries) {
      if (await _digest(File(e.key)) != e.value) {
        throw const PatchPlanChangedException();
      }
    }
  }

  Future<bool> _commit(
    PatchTarget target,
    _Operation op, {
    TaskContext? context,
    Future<void> Function()? persist,
    Map<String, Uint8List> originalBackups = const {},
  }) async {
    final root = target.directory;
    final id = _newId();
    final folder = Directory(p.join(_backupBase(root), 'transactions', id));
    final entries = <_Undo>[];
    final previousManifest = await _manifestFile(root).exists()
        ? await _manifestFile(root).readAsBytes()
        : null;
    var journalReady = false, committed = false;
    try {
      context?.checkCancelled();
      await folder.create(recursive: true);
      for (final relative in {
        ...op.writes.keys,
        ...op.deletes,
        ...op.consumedBackups,
      }) {
        final state = op.before[_identity(relative)]!;
        final undoPath = '${_hash(utf8.encode(_identity(relative)))}.bin';
        if (state.digest != null) {
          final bytes = await _readVerifiedBytes(
            File(p.join(root, relative)),
            state.digest!,
            _PatchReadFailure.planChanged,
          );
          await _writeFile(File(p.join(folder.path, undoPath)), bytes);
        }
        entries.add(
          _Undo(
            relative,
            state.digest,
            undoPath,
            consumedBackup: op.consumedBackups.contains(relative),
          ),
        );
      }
      final transaction = _Transaction(id, entries, previousManifest);
      await _writeFile(
        File(p.join(folder.path, 'transaction.json')),
        utf8.encode(jsonEncode(transaction.toJson())),
      );
      journalReady = true;
      await persist?.call();
      for (final entry in originalBackups.entries) {
        context?.checkCancelled();
        final file = File(p.join(root, entry.key));
        if ((await _fileState(root, entry.key)).digest != null) {
          throw const PatchPlanChangedException();
        }
        try {
          await file.create(exclusive: true);
        } on FileSystemException {
          if (await file.exists()) throw const PatchPlanChangedException();
          rethrow;
        }
        // A planned backup has no rollback ownership until creation succeeds.
        entries.add(
          _Undo(
            entry.key,
            null,
            '${_hash(utf8.encode(_identity(entry.key)))}.bin',
            createdBackupDigest: op
                .next
                .originals[_identity(p.withoutExtension(entry.key))]!
                .digest,
          ),
        );
        await _writeFile(
          File(p.join(folder.path, 'transaction.json')),
          utf8.encode(jsonEncode(transaction.toJson())),
        );
        await _writeFile(file, entry.value);
      }
      var done = 0;
      final total = op.writes.length + op.deletes.length;
      for (final e in op.writes.entries) {
        context?.checkCancelled();
        await _rejectLinks(root, e.key);
        await _write(File(p.join(root, e.key)), e.value);
        context?.reportProgress(
          '${++done}/$total: ${e.key}',
          total == 0 ? 1 : done / total,
        );
      }
      for (final relative in op.deletes) {
        context?.checkCancelled();
        await _rejectLinks(root, relative);
        await File(p.join(root, relative)).delete();
        context?.reportProgress('${++done}/$total: $relative', done / total);
      }
      for (final relative in op.consumedBackups) {
        context?.checkCancelled();
        if ((await _fileState(root, relative)).digest !=
            op.before[_identity(relative)]!.digest) {
          throw const PatchPlanChangedException();
        }
        await File(p.join(root, relative)).delete();
      }
      context?.checkCancelled();
      await transactionHook?.call(PatchTransactionPhase.beforeCommit);
      op.next.commitId = id;
      await _writeFile(
        _manifestFile(root),
        utf8.encode(
          const JsonEncoder.withIndent('  ').convert(op.next.toJson()),
        ),
      );
      committed = true;
      await transactionHook?.call(PatchTransactionPhase.afterCommit);
      await _writeFile(File(p.join(folder.path, 'committed')), const []);
      await transactionHook?.call(PatchTransactionPhase.beforeCleanup);
      await _pruneBackups(root, op.next);
      await folder.delete(recursive: true);
      if (op.next.installations.isEmpty) await _manifestFile(root).delete();
      return false;
    } catch (error, stack) {
      // Manifest replacement commits. Cleanup failure cannot undo success.
      if (committed) return true;
      if (journalReady) {
        try {
          await _rollback(
            root,
            folder.path,
            _Transaction(id, entries, previousManifest),
          );
        } catch (rollback) {
          throw FileSystemException(
            'Patch failed ($error); recovery failed ($rollback). Recovery: ${folder.path}',
          );
        }
      }
      if (await folder.exists()) await folder.delete(recursive: true);
      Error.throwWithStackTrace(error, stack);
    }
  }

  Future<void> _rollback(
    String root,
    String folder,
    _Transaction transaction,
  ) async {
    final bytes = <String, Uint8List>{};
    for (final e in transaction.entries) {
      await _rejectLinks(root, e.path);
      if (e.digest != null) {
        final file = File(p.join(folder, e.backup));
        bytes[e.path] = await _readVerifiedBytes(
          file,
          e.digest!,
          _PatchReadFailure.recoveryChecksum,
        );
      }
    }
    for (final e in transaction.entries.reversed) {
      if (e.digest != null) {
        if (e.consumedBackup) {
          final current = await _fileState(root, e.path);
          if (current.digest != null && current.digest != e.digest) continue;
        }
        await _writeFile(File(p.join(root, e.path)), bytes[e.path]!);
      } else {
        final file = File(p.join(root, e.path));
        if (await file.exists()) {
          if (e.createdBackupDigest != null) {
            final digest = await _digest(file);
            // An exclusive reservation is empty until its atomic content write.
            if (digest != e.createdBackupDigest && digest != _hash(const [])) {
              continue;
            }
          }
          await file.delete();
        }
      }
    }
    if (transaction.previousManifest == null) {
      final file = _manifestFile(root);
      if (await file.exists()) await file.delete();
    } else {
      await _writeFile(_manifestFile(root), transaction.previousManifest!);
    }
  }

  Future<void> _writeBackup(String root, String relative, Uint8List bytes) =>
      _writeFile(File(p.join(_backupBase(root), relative)), bytes);

  File _originalBackupFile(String root, _Original original) => File(
    p.join(original.adjacent ? root : _backupBase(root), original.backup!),
  );

  Future<Uint8List?> _readOriginal(
    String root,
    _Original original,
    Map<String, String> sources,
  ) async {
    final file = _originalBackupFile(root, original);
    if (!await file.exists()) return null;
    if (!original.adjacent) {
      return _readBackup(root, original.backup!, original.digest!, sources);
    }
    await _rejectLinks(root, original.backup!);
    final bytes = await _readVerifiedBytes(
      file,
      original.digest!,
      _PatchReadFailure.snapshotChecksum,
    );
    sources[file.path] = original.digest!;
    return bytes;
  }

  Future<Uint8List> _readBackup(
    String root,
    String relative,
    String digest,
    Map<String, String> sources,
  ) async {
    final file = File(p.join(_backupBase(root), validateArchivePath(relative)));
    final bytes = await _readVerifiedBytes(
      file,
      digest,
      _PatchReadFailure.snapshotChecksum,
    );
    sources[file.path] = digest;
    return bytes;
  }

  Future<void> _pruneBackups(String root, _Manifest manifest) async {
    final retained = <String>{
      for (final original in manifest.originals.values)
        if (original.backup != null) _identity(original.backup!),
      for (final install in manifest.installations)
        for (final file in install.deployed.values) _identity(file.snapshot),
    };
    for (final name in ['originals', 'deployments']) {
      final folder = Directory(p.join(_backupBase(root), name));
      if (!await folder.exists()) continue;
      await for (final entity in folder.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is Link) {
          throw const FormatException('Patch storage contains a link');
        }
        if (entity is File &&
            !retained.contains(
              _identity(p.relative(entity.path, from: _backupBase(root))),
            )) {
          await entity.delete();
        }
      }
    }
  }

  static void _pruneOriginalRecords(_Manifest manifest) =>
      manifest.originals.removeWhere((key, _) => manifest.owner(key) == null);
  String _backupBase(String root) => paths.file(
    p.join(
      'backups',
      'patches',
      _hash(utf8.encode(_identity(p.absolute(root)))).substring(0, 24),
    ),
  );
  File _manifestFile(String root) =>
      File(p.join(root, managedPatchManifestFileName));
  Future<String?> _manifestDigest(String root) async =>
      await _manifestFile(root).exists() ? _digest(_manifestFile(root)) : null;
  Future<_Manifest?> _readManifest(String root, {int? appId}) async =>
      (await _readManifestSnapshot(root, appId: appId)).$1;
  Future<(_Manifest?, String?)> _readManifestSnapshot(
    String root, {
    int? appId,
  }) async {
    await _rejectLinks(root, managedPatchManifestFileName);
    final file = _manifestFile(root);
    if (!await file.exists()) return (null, null);
    final bytes = await file.readAsBytes();
    final manifest = _Manifest.fromJson(jsonDecode(utf8.decode(bytes)));
    if (appId != null && manifest.appId != appId) {
      throw StateError('The installed patch belongs to another game');
    }
    return (manifest, _hash(bytes));
  }

  Future<String> _existingGameRoot(String raw) async {
    final root = p.normalize(p.absolute(raw));
    if (!await Directory(root).exists()) {
      throw FileSystemException('Game directory does not exist', root);
    }
    await _rejectLinks(root, managedPatchManifestFileName);
    return root;
  }

  static Future<_FileState> _fileState(String root, String relative) async {
    await _rejectLinks(root, relative);
    final type = await FileSystemEntity.type(
      p.join(root, relative),
      followLinks: false,
    );
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.file) {
      throw FileSystemException(
        'Patch destination is not a regular file',
        relative,
      );
    }
    return _FileState(
      relative,
      type == FileSystemEntityType.notFound
          ? null
          : await _digest(File(p.join(root, relative))),
    );
  }

  static Map<String, Uint8List> _normalizeFiles(
    Map<String, Uint8List> raw, {
    bool copyContent = true,
  }) {
    if (raw.isEmpty) throw const FormatException('Patch contains no files');
    final files = <String, Uint8List>{};
    final identities = <String>{};
    for (final e in raw.entries) {
      final relative = validateArchivePath(e.key);
      final key = _identity(relative);
      if (key == _identity(managedPatchManifestFileName) ||
          key.endsWith('.bak') ||
          !identities.add(key)) {
        throw const FormatException('Duplicate or reserved patch path');
      }
      files[relative] = copyContent
          ? Uint8List.fromList(e.value).asUnmodifiableView()
          : e.value.asUnmodifiableView();
    }
    for (final name in identities) {
      var parent = p.dirname(name);
      while (parent != '.') {
        if (identities.contains(parent)) {
          throw const FormatException('Patch file conflicts with a directory');
        }
        parent = p.dirname(parent);
      }
    }
    return files;
  }

  static bool _sameFiles(
    Map<String, _Deployed> deployed,
    Map<String, Uint8List> files,
    Map<String, String>? fileDigests,
  ) =>
      deployed.length == files.length &&
      files.entries.every(
        (e) =>
            deployed[_identity(e.key)]?.digest ==
            (fileDigests?[_identity(e.key)] ?? _hash(e.value)),
      );
  static String _filesDigest(Map<String, Uint8List> files) {
    final entries = files.entries.toList()
      ..sort((a, b) => _identity(a.key).compareTo(_identity(b.key)));
    return _hash(
      utf8.encode(
        jsonEncode([
          for (final e in entries) [_identity(e.key), _hash(e.value)],
        ]),
      ),
    );
  }
}

class _PatchPlacement {
  const _PatchPlacement(this.sourceRoot, this.destinationRoot);
  final String sourceRoot, destinationRoot;

  String map(String path) {
    if (sourceRoot.isNotEmpty &&
        !p.isWithin(_identity(sourceRoot), _identity(path))) {
      return path;
    }
    return p.join(
      destinationRoot,
      sourceRoot.isEmpty ? path : p.relative(path, from: sourceRoot),
    );
  }
}

Future<_PatchPlacement> _matchGameFiles(
  String directory,
  Iterable<String> archivePaths,
  Set<String> previousAdditions,
) async {
  final paths = archivePaths.toList();
  var anchors = paths
      .where(
        (path) => {'.dll', '.exe'}.contains(p.extension(path).toLowerCase()),
      )
      .toList();
  final names = paths.map((path) => p.basename(path).toLowerCase()).toSet();
  final installed = <String, List<String>>{};
  await for (final entity in Directory(
    directory,
  ).list(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final name = p.basename(entity.path).toLowerCase();
    final relative = p.relative(entity.path, from: directory);
    if (names.contains(name) &&
        !previousAdditions.contains(_identity(relative))) {
      installed.putIfAbsent(name, () => []).add(relative);
    }
  }
  if (!anchors.any(
    (path) => installed.containsKey(p.basename(path).toLowerCase()),
  )) {
    anchors = paths
        .where((path) => installed.containsKey(p.basename(path).toLowerCase()))
        .toList();
  }
  if (anchors.isEmpty) return const _PatchPlacement('', '');
  final existing = installed.values
      .expand((paths) => paths)
      .map(_identity)
      .toSet();
  var common = p.split(p.dirname(anchors.first));
  if (common.singleOrNull == '.') common = [];
  for (final path in anchors.skip(1)) {
    final parts = p.split(p.dirname(path));
    var shared = 0;
    while (shared < common.length &&
        shared < parts.length &&
        common[shared].toLowerCase() == parts[shared].toLowerCase()) {
      shared++;
    }
    common = common.take(shared).toList();
  }
  final placements = <String, _PatchPlacement>{
    paths.map(_identity).join('\n'): const _PatchPlacement('', ''),
  };
  for (var depth = 0; depth <= common.length; depth++) {
    final sourceRoot = depth == 0 ? '' : p.joinAll(common.take(depth));
    for (final anchor in anchors) {
      final relative = sourceRoot.isEmpty
          ? anchor
          : p.relative(anchor, from: sourceRoot);
      final suffix = p
          .split(relative)
          .map((part) => part.toLowerCase())
          .toList();
      for (final destination
          in installed[p.basename(anchor).toLowerCase()] ?? const <String>[]) {
        final parts = p.split(destination);
        if (parts.length < suffix.length) continue;
        final prefixLength = parts.length - suffix.length;
        if (!List.generate(
          suffix.length,
          (i) => i,
        ).every((i) => parts[prefixLength + i].toLowerCase() == suffix[i])) {
          continue;
        }
        final destinationRoot = prefixLength == 0
            ? ''
            : p.joinAll(parts.take(prefixLength));
        final placement = _PatchPlacement(sourceRoot, destinationRoot);
        final mapped = paths
            .map((path) => _identity(placement.map(path)))
            .toList();
        final identities = mapped.toSet();
        if (identities.length != paths.length ||
            mapped.any((path) {
              var parent = p.dirname(path);
              while (parent != '.') {
                if (identities.contains(parent)) return true;
                parent = p.dirname(parent);
              }
              return false;
            })) {
          continue;
        }
        final identity = mapped.join('\n');
        placements.putIfAbsent(identity, () => placement);
      }
    }
  }
  var bestScore = 0;
  final best = <_PatchPlacement>[];
  for (final placement in placements.values) {
    final score = anchors
        .where((path) => existing.contains(_identity(placement.map(path))))
        .length;
    if (score > bestScore) {
      bestScore = score;
      best.clear();
    }
    if (score == bestScore) best.add(placement);
  }
  if (bestScore == 0 || best.length != 1) {
    return const _PatchPlacement('', '');
  }
  return best.single;
}

String _identity(String path) => p.normalize(path).toLowerCase();
String _decodeConfiguration(List<int> bytes) {
  final bom =
      bytes.length >= 3 &&
      bytes[0] == 0xef &&
      bytes[1] == 0xbb &&
      bytes[2] == 0xbf;
  return '${bom ? '\uFEFF' : ''}${utf8.decode(bytes)}';
}

String _hash(List<int> bytes) => sha256.convert(bytes).toString();
const _patchBackgroundWorkThreshold = 4 * 1024 * 1024;

Future<String> _digest(File file) async {
  if (await file.length() < _patchBackgroundWorkThreshold) {
    return _digestFile(file.path);
  }
  return Isolate.run(() => _digestFile(file.path));
}

Future<String> _digestFile(String path) async =>
    (await sha256.bind(File(path).openRead()).first).toString();

enum _PatchReadFailure { planChanged, recoveryChecksum, snapshotChecksum }

Future<Uint8List> _readVerifiedBytes(
  File file,
  String expectedDigest,
  _PatchReadFailure failure,
) async {
  final path = file.path;
  if (await file.length() < _patchBackgroundWorkThreshold) {
    return _readVerifiedBytesOnWorker(path, expectedDigest, failure);
  }
  return Isolate.run(
    () => _readVerifiedBytesOnWorker(path, expectedDigest, failure),
  );
}

Future<Uint8List> _readVerifiedBytesOnWorker(
  String path,
  String expectedDigest,
  _PatchReadFailure failure,
) async {
  final bytes = await File(path).readAsBytes();
  if (_hash(bytes) == expectedDigest) return bytes;
  switch (failure) {
    case _PatchReadFailure.planChanged:
      throw const PatchPlanChangedException();
    case _PatchReadFailure.recoveryChecksum:
      throw FileSystemException('Recovery checksum mismatch', path);
    case _PatchReadFailure.snapshotChecksum:
      throw FileSystemException('Patch snapshot checksum mismatch', path);
  }
}

class _FileState {
  const _FileState(this.path, this.digest);
  final String path;
  final String? digest;
}

class _Operation {
  _Operation(this.next, this.manifestDigest);
  final _Manifest next;
  final String? manifestDigest;
  final before = <String, _FileState>{};
  final writes = <String, Uint8List>{};
  final deletes = <String>{};
  final consumedBackups = <String>{};
  final sources = <String, String>{};
  final restored = <String>[], reapplied = <String>[], preserved = <String>[];
}

class _Original {
  const _Original(
    this.path,
    this.gameVersion,
    this.digest,
    this.backup, {
    this.adjacent = false,
  });
  final String path, gameVersion;
  final String? digest, backup;
  final bool adjacent;
  Map<String, Object?> toJson() => {
    'path': path,
    'gameVersion': gameVersion,
    'digest': digest,
    'backup': backup,
    'adjacent': adjacent,
  };
  factory _Original.fromJson(dynamic v) {
    if (v is! Map<String, dynamic> ||
        v['path'] is! String ||
        v['gameVersion'] is! String ||
        (v['adjacent'] != null && v['adjacent'] is! bool) ||
        (v['digest'] != null &&
            (v['digest'] is! String || v['backup'] is! String))) {
      throw const FormatException('Invalid original file record');
    }
    final path = validateArchivePath(v['path'] as String);
    final backup = v['backup'] == null
        ? null
        : validateArchivePath(v['backup'] as String);
    final adjacent = v['adjacent'] == true;
    if (adjacent && backup != null && backup != '$path.bak') {
      throw const FormatException('Invalid adjacent original backup');
    }
    return _Original(
      path,
      v['gameVersion'] as String,
      _validDigest(v['digest']),
      backup,
      adjacent: adjacent,
    );
  }
}

class _Deployed {
  const _Deployed(this.path, this.digest, this.snapshot);
  final String path, digest, snapshot;
  Map<String, Object?> toJson() => {
    'path': path,
    'digest': digest,
    'snapshot': snapshot,
  };
  factory _Deployed.fromJson(dynamic v) {
    if (v is! Map<String, dynamic> ||
        v['path'] is! String ||
        v['snapshot'] is! String ||
        v['digest'] == null) {
      throw const FormatException('Invalid deployment snapshot');
    }
    return _Deployed(
      validateArchivePath(v['path'] as String),
      _validDigest(v['digest'])!,
      validateArchivePath(v['snapshot'] as String),
    );
  }
}

class _Installation {
  const _Installation({
    required this.id,
    required this.downloadId,
    required this.archivePath,
    required this.archiveSha256,
    required this.kind,
    required this.gameVersion,
    required this.installedAt,
    required this.deployed,
    this.preserved = const {},
    this.buildId,
    this.label,
    this.archiveRoot,
  });
  final String id, downloadId, archivePath, archiveSha256, kind, gameVersion;
  final DateTime installedAt;
  final Map<String, _Deployed> deployed;
  final Set<String> preserved;
  final String? buildId, label, archiveRoot;
  _Installation withDeployed(Map<String, _Deployed> files) => _Installation(
    id: id,
    downloadId: downloadId,
    archivePath: archivePath,
    archiveSha256: archiveSha256,
    kind: kind,
    gameVersion: gameVersion,
    installedAt: installedAt,
    deployed: files,
    preserved: preserved,
    buildId: buildId,
    label: label,
    archiveRoot: archiveRoot,
  );
  _Installation withPreserved(Set<String> files) => _Installation(
    id: id,
    downloadId: downloadId,
    archivePath: archivePath,
    archiveSha256: archiveSha256,
    kind: kind,
    gameVersion: gameVersion,
    installedAt: installedAt,
    deployed: deployed,
    preserved: Set.unmodifiable(files),
    buildId: buildId,
    label: label,
    archiveRoot: archiveRoot,
  );
  ManagedPatchInstallation toPublic() => ManagedPatchInstallation(
    id: id,
    downloadId: downloadId,
    archivePath: archivePath,
    archiveSha256: archiveSha256,
    kind: kind,
    gameVersion: gameVersion,
    installedAt: installedAt,
    files: List.unmodifiable(deployed.values.map((e) => e.path)),
    buildId: buildId,
    label: label,
    archiveRoot: archiveRoot,
  );
  Map<String, Object?> toJson() => {
    'id': id,
    'downloadId': downloadId,
    'archivePath': archivePath,
    'archiveSha256': archiveSha256,
    'kind': kind,
    'gameVersion': gameVersion,
    'installedAt': installedAt.toIso8601String(),
    'deployed': {for (final e in deployed.entries) e.key: e.value.toJson()},
    'preserved': preserved.toList()..sort(),
    'buildId': buildId,
    'label': label,
    'archiveRoot': archiveRoot,
  };
  factory _Installation.fromJson(dynamic v) {
    if (v is! Map<String, dynamic> ||
        [
          'id',
          'downloadId',
          'archivePath',
          'kind',
          'gameVersion',
          'installedAt',
        ].any((k) => v[k] is! String) ||
        v['deployed'] is! Map<String, dynamic> ||
        v['archiveSha256'] == null ||
        DateTime.tryParse(v['installedAt'] as String) == null ||
        [
          'buildId',
          'label',
          'archiveRoot',
        ].any((k) => v[k] != null && v[k] is! String)) {
      throw const FormatException('Invalid patch installation');
    }
    final deployed = <String, _Deployed>{};
    for (final value in (v['deployed'] as Map<String, dynamic>).values) {
      final file = _Deployed.fromJson(value);
      if (deployed.containsKey(_identity(file.path))) {
        throw const FormatException('Duplicate deployed identity');
      }
      deployed[_identity(file.path)] = file;
    }
    final rawPreserved = v['preserved'];
    if (rawPreserved != null &&
        (rawPreserved is! List ||
            rawPreserved.any((value) => value is! String))) {
      throw const FormatException('Invalid preserved file selection');
    }
    final preserved = <String>{
      for (final value in (rawPreserved as List? ?? const []))
        _identity(validateArchivePath(value as String)),
    };
    if (preserved.any((key) => !deployed.containsKey(key))) {
      throw const FormatException('Preserved file is not in this patch');
    }
    return _Installation(
      id: v['id'] as String,
      downloadId: v['downloadId'] as String,
      archivePath: v['archivePath'] as String,
      archiveSha256: _validDigest(v['archiveSha256'])!,
      kind: v['kind'] as String,
      gameVersion: v['gameVersion'] as String,
      installedAt: DateTime.parse(v['installedAt'] as String),
      deployed: deployed,
      preserved: preserved,
      buildId: v['buildId'] as String?,
      label: v['label'] as String?,
      archiveRoot: v['archiveRoot'] as String?,
    );
  }
}

class _Manifest {
  _Manifest(
    this.appId, {
    this.commitId,
    Map<String, _Original>? originals,
    List<_Installation>? installations,
  }) : originals = originals ?? {},
       installations = installations ?? [];
  final int appId;
  String? commitId;
  final Map<String, _Original> originals;
  final List<_Installation> installations;
  _Installation? owner(String id) =>
      installations.where((e) => e.deployed.containsKey(id)).lastOrNull;
  _Installation? activeOwner(String id) => installations
      .where((e) => e.deployed.containsKey(id) && !e.preserved.contains(id))
      .lastOrNull;
  _Manifest copy() => _Manifest(
    appId,
    commitId: commitId,
    originals: Map.of(originals),
    installations: List.of(installations),
  );
  Map<String, Object?> toJson() => {
    'version': 4,
    'appId': appId,
    'commitId': commitId,
    'originals': {for (final e in originals.entries) e.key: e.value.toJson()},
    'installations': [for (final e in installations) e.toJson()],
  };
  factory _Manifest.fromJson(dynamic v) {
    if (v is! Map<String, dynamic> ||
        v['version'] != 4 ||
        v['appId'] is! int ||
        (v['appId'] as int) <= 0 ||
        v['originals'] is! Map<String, dynamic> ||
        v['installations'] is! List ||
        (v['commitId'] != null && v['commitId'] is! String)) {
      throw const FormatException('Invalid managed patch manifest');
    }
    final originals = <String, _Original>{};
    for (final value in (v['originals'] as Map<String, dynamic>).values) {
      final file = _Original.fromJson(value);
      if (originals.containsKey(_identity(file.path))) {
        throw const FormatException('Duplicate original identity');
      }
      originals[_identity(file.path)] = file;
    }
    final installs = [
      for (final value in v['installations'] as List<dynamic>)
        _Installation.fromJson(value),
    ];
    final ids = <String>{}, resources = <String>{};
    for (final item in installs) {
      if (!ids.add(item.id) ||
          !resources.add(item.downloadId) ||
          item.deployed.keys.any((key) => !originals.containsKey(key))) {
        throw const FormatException('Inconsistent installation records');
      }
    }
    return _Manifest(
      v['appId'] as int,
      commitId: v['commitId'] as String?,
      originals: originals,
      installations: installs,
    );
  }
}

class _Undo {
  const _Undo(
    this.path,
    this.digest,
    this.backup, {
    this.createdBackupDigest,
    this.consumedBackup = false,
  });
  final String path, backup;
  final String? digest, createdBackupDigest;
  final bool consumedBackup;
  Map<String, Object?> toJson() => {
    'path': path,
    'digest': digest,
    'backup': backup,
    if (createdBackupDigest != null) 'createdBackupDigest': createdBackupDigest,
    if (consumedBackup) 'consumedBackup': true,
  };
  factory _Undo.fromJson(dynamic v) {
    if (v is! Map<String, dynamic> ||
        v['path'] is! String ||
        v['backup'] is! String ||
        (v['consumedBackup'] != null && v['consumedBackup'] is! bool)) {
      throw const FormatException('Invalid recovery entry');
    }
    final createdBackupDigest = _validDigest(v['createdBackupDigest']);
    if (createdBackupDigest != null &&
        (v['digest'] != null || !(v['path'] as String).endsWith('.bak'))) {
      throw const FormatException('Invalid created backup recovery entry');
    }
    final consumedBackup = v['consumedBackup'] == true;
    if (consumedBackup &&
        (v['digest'] == null || !(v['path'] as String).endsWith('.bak'))) {
      throw const FormatException('Invalid consumed backup recovery entry');
    }
    return _Undo(
      validateArchivePath(v['path'] as String),
      _validDigest(v['digest']),
      validateArchivePath(v['backup'] as String),
      createdBackupDigest: createdBackupDigest,
      consumedBackup: consumedBackup,
    );
  }
}

class _Transaction {
  const _Transaction(this.id, this.entries, this.previousManifest);
  final String id;
  final List<_Undo> entries;
  final Uint8List? previousManifest;
  Map<String, Object?> toJson() => {
    'id': id,
    'entries': [for (final e in entries) e.toJson()],
    'previousManifest': previousManifest == null
        ? null
        : base64Encode(previousManifest!),
  };
  factory _Transaction.fromJson(dynamic v) {
    if (v is! Map<String, dynamic> ||
        v['id'] is! String ||
        v['entries'] is! List ||
        (v['previousManifest'] != null && v['previousManifest'] is! String)) {
      throw const FormatException('Invalid recovery journal');
    }
    return _Transaction(
      v['id'] as String,
      [for (final e in v['entries'] as List<dynamic>) _Undo.fromJson(e)],
      v['previousManifest'] == null
          ? null
          : base64Decode(v['previousManifest'] as String),
    );
  }
}

String? _validDigest(dynamic v) {
  if (v == null) return null;
  if (v is! String || !RegExp(r'^[a-f0-9]{64}$').hasMatch(v)) {
    throw const FormatException('Invalid SHA256 digest');
  }
  return v;
}

String validateArchivePath(String raw) {
  final name = raw.replaceAll('\\', '/');
  if (name.isEmpty ||
      name.startsWith('/') ||
      name.contains(':') ||
      name.contains('\u0000') ||
      name.split('/').any((part) => part == '..') ||
      p.windows.isAbsolute(name)) {
    throw FormatException('Unsafe archive path: $raw');
  }
  for (final segment
      in name.split('/').where((part) => part.isNotEmpty && part != '.')) {
    if (RegExp(r'[<>:"|?*\x00-\x1f]').hasMatch(segment) ||
        segment.endsWith('.') ||
        segment.endsWith(' ') ||
        RegExp(
          r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)',
          caseSensitive: false,
        ).hasMatch(segment)) {
      throw FormatException('Unsupported Windows archive path: $raw');
    }
  }
  final normalized = p.normalize(name);
  if (normalized == '.' || p.split(normalized).first == '..') {
    throw FormatException('Invalid archive path: $raw');
  }
  return normalized;
}

Future<void> _rejectLinks(String root, String relative) async {
  var current = root;
  if (await FileSystemEntity.type(root, followLinks: false) ==
      FileSystemEntityType.link) {
    throw FileSystemException(
      'Game directory must not be a symbolic link',
      root,
    );
  }
  for (final segment in p.split(relative)) {
    current = p.join(current, segment);
    if (await FileSystemEntity.type(current, followLinks: false) ==
        FileSystemEntityType.link) {
      throw FileSystemException(
        'Patch destination contains a symbolic link',
        current,
      );
    }
  }
}

Future<Map<String, Uint8List>> readArchiveFiles(
  String archivePath, {
  String? password,
  String? archiveRoot,
}) async {
  await _validateArchiveFile(archivePath);
  return Isolate.run(
    () => _readArchiveFilesOnWorker(archivePath, password, archiveRoot),
  );
}

Future<({Map<String, Uint8List> files, Map<String, String> digests})>
_readPreparedArchive(
  String archivePath, {
  required String expectedSha256,
  String? password,
  String? archiveRoot,
}) async {
  await _validateArchiveFile(archivePath);
  return Isolate.run(() async {
    final raw = await _readArchiveFilesOnWorker(
      archivePath,
      password,
      archiveRoot,
      expectedSha256: expectedSha256,
    );
    final files = PatchingService._normalizeFiles(raw, copyContent: false);
    final digests = {
      for (final entry in files.entries)
        _identity(entry.key): _hash(entry.value),
    };
    return (files: files, digests: digests);
  });
}

Future<void> _validateArchiveFile(String archivePath) async {
  final file = File(archivePath);
  if (!await file.exists()) {
    throw FileSystemException('Archive does not exist', archivePath);
  }
  if (await file.length() > 1024 * 1024 * 1024) {
    throw const FormatException('Archive exceeds 1 GiB limit');
  }
}

Future<Map<String, Uint8List>> _readArchiveFilesOnWorker(
  String archivePath,
  String? password,
  String? archiveRoot, {
  String? expectedSha256,
}) async {
  final file = File(archivePath);
  if ({'.7z', '.rar'}.contains(p.extension(archivePath).toLowerCase())) {
    if (expectedSha256 != null &&
        await _digestFile(file.path) != expectedSha256) {
      throw const FormatException('Patch archive changed after download');
    }
    return _mapArchiveRoot(
      await _readWithSevenZip(archivePath, password),
      archiveRoot,
    );
  }
  final bytes = await file.readAsBytes();
  if (expectedSha256 != null &&
      sha256.convert(bytes).toString() != expectedSha256) {
    throw const FormatException('Patch archive changed after download');
  }
  return _mapArchiveRoot(
    _decodeArchive(archivePath, bytes, password),
    archiveRoot,
  );
}

Map<String, Uint8List> _decodeArchive(
  String path,
  Uint8List bytes,
  String? password,
) {
  final lower = path.toLowerCase();
  final Archive archive;
  if (lower.endsWith('.zip')) {
    archive = ZipDecoder().decodeBytes(bytes, verify: true, password: password);
  } else if (lower.endsWith('.tar.gz') || lower.endsWith('.tgz')) {
    archive = TarDecoder().decodeBytes(
      GZipDecoder().decodeBytes(bytes, verify: true),
      verify: true,
    );
  } else if (lower.endsWith('.tar')) {
    archive = TarDecoder().decodeBytes(bytes, verify: true);
  } else {
    throw const FormatException(
      'Supported patch archives: zip, rar, 7z, tar, tar.gz',
    );
  }
  final files = <String, Uint8List>{};
  final names = <String>{};
  var total = 0;
  for (final entry in archive) {
    if (entry.isSymbolicLink) {
      throw const FormatException('Archive links are not supported');
    }
    if (!entry.isFile) continue;
    final name = validateArchivePath(entry.name);
    if (!names.add(name.toLowerCase())) {
      throw FormatException('Duplicate archive path: $name');
    }
    total += entry.size;
    if (total > 2 * 1024 * 1024 * 1024 || files.length >= 20000) {
      throw const FormatException('Archive extraction limit exceeded');
    }
    files[name] = entry.content;
  }
  return files;
}

Map<String, Uint8List> _mapArchiveRoot(
  Map<String, Uint8List> files,
  String? archiveRoot,
) {
  if (archiveRoot == null || archiveRoot.isEmpty || archiveRoot == '.') {
    return files;
  }
  final root = validateArchivePath(archiveRoot);
  final prefix = '${root.toLowerCase()}${p.separator}';
  final mapped = <String, Uint8List>{};
  for (final entry in files.entries) {
    if (entry.key.toLowerCase().startsWith(prefix)) {
      mapped[entry.key.substring(root.length + 1)] = entry.value;
    }
  }
  if (mapped.isEmpty) {
    throw const FormatException('Selected archive root contains no files');
  }
  return mapped;
}

Future<String> _sevenZipExecutable() async {
  final bundled = File(
    p.join(
      p.dirname(Platform.resolvedExecutable),
      'data',
      'tools',
      '7zip',
      '7z.exe',
    ),
  );
  if (await bundled.exists()) return bundled.path;
  if (!const bool.fromEnvironment('dart.vm.product')) {
    final development = File(
      p.join(
        Directory.current.path,
        'native',
        'patch_archive',
        'third_party',
        '7zip',
        '7z.exe',
      ),
    );
    if (await development.exists()) return development.path;
  }
  throw FileSystemException('Bundled 7-Zip decoder is missing', bundled.path);
}

Future<Map<String, Uint8List>> _readWithSevenZip(
  String archivePath,
  String? password,
) async {
  final executable = await _sevenZipExecutable();
  final options = ['-sccUTF-8', '-p${password ?? '-'}'];
  final listing = await _runSevenZip(executable, [
    'l',
    '-slt',
    '-ba',
    ...options,
    '--',
    p.absolute(archivePath),
  ], const Duration(seconds: 30));
  if (listing.$1 != 0) {
    throw FormatException('Cannot read patch archive: ${listing.$3}');
  }
  final entries = <Map<String, String>>[];
  var entry = <String, String>{};
  for (final line in const LineSplitter().convert(listing.$2)) {
    if (line.isEmpty) {
      if (entry.isNotEmpty) entries.add(entry);
      entry = {};
      continue;
    }
    final separator = line.indexOf(' = ');
    if (separator < 0) {
      throw const FormatException('Invalid archive entry metadata');
    }
    final key = line.substring(0, separator);
    if (entry.containsKey(key)) {
      throw const FormatException('Duplicate archive entry metadata');
    }
    entry[key] = line.substring(separator + 3);
  }
  if (entry.isNotEmpty) entries.add(entry);
  if (entries.length > 20000) {
    throw const FormatException('Archive contains too many entries');
  }
  final normalizedNames = <String>{};
  var declaredBytes = 0;
  for (final entry in entries) {
    final path = entry['Path'];
    if (path == null) throw const FormatException('Archive entry path missing');
    final normalized = validateArchivePath(path);
    if (entry['Split Before'] == '+' || entry['Split After'] == '+') {
      throw const FormatException('Multipart patch archives are not supported');
    }
    final attributes = entry['Attributes'] ?? '';
    final mode = entry['Mode'] ?? '';
    if ((entry['Symbolic Link'] ?? '').isNotEmpty ||
        (entry['Hard Link'] ?? '').isNotEmpty ||
        RegExp(r'(?:^| )[lbcp]r').hasMatch(attributes) ||
        (mode.isNotEmpty && !mode.startsWith('-') && !mode.startsWith('d'))) {
      throw const FormatException(
        'Archive links or special files are not supported',
      );
    }
    final directory = entry['Folder'] == '+' || attributes.startsWith('D');
    if (directory) continue;
    if (!normalizedNames.add(normalized.toLowerCase())) {
      throw FormatException('Duplicate archive path: $path');
    }
    final size = int.tryParse(entry['Size'] ?? '');
    if (size == null || size < 0) {
      throw const FormatException('Archive entry size missing');
    }
    declaredBytes += size;
    if (declaredBytes > 2 * 1024 * 1024 * 1024) {
      throw const FormatException('Archive extraction limit exceeded');
    }
  }
  final temp = await Directory.systemTemp.createTemp('flsteamlua-patch-');
  try {
    final extraction = await _runSevenZip(executable, [
      'x',
      '-y',
      '-bd',
      '-bso0',
      ...options,
      '-o${temp.path}',
      '--',
      p.absolute(archivePath),
    ], const Duration(minutes: 3));
    if (extraction.$1 != 0) {
      throw FormatException('Archive extraction failed: ${extraction.$3}');
    }
    final result = <String, Uint8List>{};
    var total = 0;
    await for (final entity in temp.list(recursive: true, followLinks: false)) {
      if (entity is Link) throw const FormatException('Archive contains links');
      if (entity is! File) continue;
      final relative = validateArchivePath(
        p.relative(entity.path, from: temp.path),
      );
      if (!normalizedNames.contains(relative.toLowerCase())) {
        throw const FormatException('Extracted archive entries changed');
      }
      total += await entity.length();
      if (total > 2 * 1024 * 1024 * 1024 || result.length >= 20000) {
        throw const FormatException('Archive extraction limit exceeded');
      }
      result[relative] = await entity.readAsBytes();
    }
    if (result.length != normalizedNames.length) {
      throw const FormatException('Archive extraction was incomplete');
    }
    return result;
  } finally {
    await temp.delete(recursive: true);
  }
}

Future<(int, String, String)> _runSevenZip(
  String executable,
  List<String> arguments,
  Duration timeout,
) async {
  final process = await Process.start(executable, arguments);
  await process.stdin.close();
  final output = process.stdout.transform(utf8.decoder).join();
  final error = process.stderr.transform(utf8.decoder).join();
  try {
    final exit = await process.exitCode.timeout(timeout);
    return (exit, await output, await error);
  } catch (_) {
    process.kill();
    await process.exitCode;
    await output;
    await error;
    rethrow;
  }
}
