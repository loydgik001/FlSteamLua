import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../../core/atomic_file.dart';
import '../../core/resource_coordinator.dart';
import '../../core/task_center.dart';
import '../dlc_management/dlc_attachment.dart';
import '../library/library_service.dart';
import 'content_models.dart';
import 'dlc_attachment_validation.dart';

export '../dlc_management/dlc_attachment.dart' show DlcAttachmentPlan;
export 'dlc_attachment_validation.dart' show DlcAttachmentValidationException;

typedef ContentFileWriter = Future<void> Function(File file, List<int> bytes);

class ContentImportEntry {
  const ContentImportEntry({
    required this.path,
    required this.artifact,
    required this.exists,
    this.originalHash,
    this.isIdentical = false,
  });
  final String path;
  final ContentArtifact artifact;
  final bool exists;
  final String? originalHash;
  final bool isIdentical;
}

class ContentImportPreview {
  const ContentImportPreview({
    required this.bundle,
    required this.entries,
    this.dlcPlan = const DlcAttachmentPlan.empty(appId: 0, sourceId: ''),
  });
  final ContentBundle bundle;
  final List<ContentImportEntry> entries;
  final DlcAttachmentPlan dlcPlan;
  bool get hasConflicts =>
      entries.any((entry) => entry.exists && !entry.isIdentical);
}

class ContentImportResult {
  const ContentImportResult({
    required this.written,
    required this.skipped,
    required this.backups,
    required this.wroteLua,
    this.cleanupWarnings = const [],
    this.validationOutcome = const LuaValidationResult(
      LuaValidationStatus.notNeeded,
    ),
  });
  final List<String> written;
  final List<String> skipped;
  final Map<String, String> backups;
  final bool wroteLua;
  final List<String> cleanupWarnings;
  final LuaValidationResult validationOutcome;
  bool get succeeded => written.isNotEmpty;
}

class ContentImportException implements Exception {
  const ContentImportException(
    this.cause,
    this.rollbackErrors,
    this.backups, {
    this.cleanupErrors = const {},
  });
  final Object cause;
  final Map<String, String> rollbackErrors;
  final Map<String, String> backups;
  final Map<String, String> cleanupErrors;
  @override
  String toString() =>
      (rollbackErrors.isEmpty
          ? 'Content import failed; original files were restored: $cause'
          : 'Content import failed: $cause\nFiles requiring recovery: $rollbackErrors\nBackups: $backups') +
      (cleanupErrors.isEmpty
          ? ''
          : '\nTemporary files requiring cleanup: $cleanupErrors');
}

class ContentImportService {
  ContentImportService({required this.library, ContentFileWriter? fileWriter})
    : _write =
          fileWriter ??
          ((file, bytes) =>
              writeBytesAtomic(file, bytes, validateTarget: _checkTarget));
  final LibraryService library;
  final ContentFileWriter _write;

  Future<ContentImportPreview> preview(
    ContentBundle bundle, {
    DlcAttachmentPlan dlcPlan = const DlcAttachmentPlan.empty(
      appId: 0,
      sourceId: '',
    ),
  }) async {
    if (bundle.lua == null) {
      throw const FormatException('Lua is required to add a game');
    }
    validateDlcAttachmentContent(
      appId: bundle.appId,
      luaBytes: bundle.lua!.bytes,
      plan: dlcPlan,
    );
    final roots = await library.contentDirectories();
    final existingGame = library.games
        .where((game) => game.appId == bundle.appId && game.hasLua)
        .firstOrNull;
    final entries = <ContentImportEntry>[];
    for (final artifact in [bundle.lua!, ...bundle.manifestFiles]) {
      final directory = identical(artifact, bundle.lua)
          ? roots.lua
          : p.join(roots.steam, 'depotcache');
      final name = identical(artifact, bundle.lua)
          ? '${bundle.appId}.lua'
          : artifact.filename;
      if (name != p.basename(name) ||
          name.contains('\\') ||
          name.contains('/') ||
          name.contains(':')) {
        throw const FormatException('Content target must be a filename');
      }
      final file = File(
        p.normalize(
          p.absolute(
            identical(artifact, bundle.lua) && existingGame != null
                ? existingGame.luaPath!
                : p.join(directory, name),
          ),
        ),
      );
      await _checkTarget(file);
      final exists = await file.exists();
      final bytes = exists ? await file.readAsBytes() : null;
      final originalHash = bytes == null
          ? null
          : sha256.convert(bytes).toString();
      entries.add(
        ContentImportEntry(
          path: file.path,
          artifact: artifact,
          exists: exists,
          originalHash: originalHash,
          isIdentical:
              originalHash != null &&
              originalHash == sha256.convert(artifact.bytes).toString(),
        ),
      );
    }
    return ContentImportPreview(
      bundle: bundle,
      entries: List.unmodifiable(entries),
      dlcPlan: dlcPlan,
    );
  }

  Future<ContentImportResult> commit(
    ContentImportPreview preview, {
    bool overwrite = false,
    TaskContext? task,
  }) async {
    String? beforeLua;
    String? afterLua;
    final result = await library.withLuaResources(
      [preview.bundle.appId],
      () async {
        final staged = <String, File>{};
        final backups = <String, String>{};
        final attempted = <String>[];
        final cleanupErrors = <String, String>{};
        final cleanupWarnings = <String>[];
        var refreshAttempted = false;
        Future<void> refreshLibrary() =>
            library.refreshLuaApps([preview.bundle.appId]);
        final transaction = '${DateTime.now().microsecondsSinceEpoch}';
        final skipped = <String>[];
        final changedEntries = <ContentImportEntry>[];
        final originalBytesByPath = <String, List<int>?>{};
        try {
          task?.checkCancelled();
          final dlcLuaEntry = preview.dlcPlan.selectedAppIds.isEmpty
              ? null
              : preview.entries.first;
          if (dlcLuaEntry != null) {
            validateDlcAttachmentContent(
              appId: preview.bundle.appId,
              luaBytes: dlcLuaEntry.artifact.bytes,
              plan: preview.dlcPlan,
            );
          }
          for (final entry in preview.entries) {
            task?.checkCancelled();
            final file = File(entry.path);
            await _checkTarget(file);
            final exists = await file.exists();
            final originalBytes = exists ? await file.readAsBytes() : null;
            final hash = originalBytes != null
                ? sha256.convert(originalBytes).toString()
                : null;
            if (exists != entry.exists || hash != entry.originalHash) {
              throw FileSystemException(
                'Content target changed after preview; prepare again',
                file.path,
              );
            }
            originalBytesByPath[entry.path] = originalBytes;
            if (entry.isIdentical) {
              skipped.add(entry.path);
            } else {
              changedEntries.add(entry);
            }
          }
          if (preview.hasConflicts && !overwrite) {
            return ContentImportResult(
              written: const [],
              skipped: preview.entries.map((entry) => entry.path).toList(),
              backups: const {},
              wroteLua: false,
            );
          }
          for (final entry in changedEntries) {
            task?.checkCancelled();
            final file = File(entry.path);
            final originalBytes = originalBytesByPath[entry.path];
            if (identical(entry.artifact, preview.bundle.lua)) {
              beforeLua = originalBytes == null
                  ? null
                  : utf8.decode(originalBytes);
              afterLua = utf8.decode(entry.artifact.bytes);
            }
            await file.parent.create(recursive: true);
            final temporary = File('${file.path}.$transaction.content-stage');
            staged[entry.path] = temporary;
            await temporary.writeAsBytes(entry.artifact.bytes, flush: true);
            if (entry.exists) {
              final backup = File(
                library.paths.file(
                  p.join(
                    'backups',
                    'content-imports',
                    transaction,
                    '${backups.length}-${p.basename(file.path)}',
                  ),
                ),
              );
              await backup.parent.create(recursive: true);
              await file.copy(backup.path);
              await library.fileRecovery.register(
                backupPath: backup.path,
                targetPath: file.path,
                operation: 'contentImport',
                appId: preview.bundle.appId,
              );
              backups[file.path] = backup.path;
            }
          }
          List<int>? validatedDlcLuaBytes;
          if (dlcLuaEntry != null) {
            final luaStage = staged[dlcLuaEntry.path];
            validatedDlcLuaBytes = luaStage == null
                ? originalBytesByPath[dlcLuaEntry.path]!
                : await luaStage.readAsBytes();
            validateDlcAttachmentContent(
              appId: preview.bundle.appId,
              luaBytes: validatedDlcLuaBytes,
              plan: preview.dlcPlan,
            );
            if (luaStage != null) {
              afterLua = utf8.decode(validatedDlcLuaBytes);
            }
          }
          task?.checkCancelled();
          // Cancellation after this point must wait for a complete commit or rollback.
          for (final entry in changedEntries) {
            attempted.add(entry.path);
            await _write(
              File(entry.path),
              identical(entry, dlcLuaEntry)
                  ? validatedDlcLuaBytes!
                  : await staged[entry.path]!.readAsBytes(),
            );
          }
          if (attempted.isNotEmpty) {
            refreshAttempted = true;
            await refreshLibrary();
          }
        } catch (error) {
          final rollbackErrors = <String, String>{};
          for (final path in attempted.reversed) {
            try {
              final backup = backups[path];
              if (backup == null) {
                final created = File(path);
                if (await created.exists()) await created.delete();
              } else {
                await writeBytesAtomic(
                  File(path),
                  await File(backup).readAsBytes(),
                  validateTarget: _checkTarget,
                );
              }
            } catch (rollbackError) {
              rollbackErrors[path] = '$rollbackError';
            }
          }
          if (refreshAttempted) {
            try {
              await refreshLibrary();
            } catch (refreshError) {
              rollbackErrors['library refresh'] = '$refreshError';
            }
          }
          if (attempted.isEmpty &&
              (error is TaskCancelled ||
                  error is DlcAttachmentValidationException)) {
            rethrow;
          }
          throw ContentImportException(
            error,
            rollbackErrors,
            backups,
            cleanupErrors: cleanupErrors,
          );
        } finally {
          for (final file in staged.values) {
            try {
              if (await file.exists()) await file.delete();
            } catch (error) {
              cleanupErrors[file.path] = '$error';
              cleanupWarnings.add('${file.path}: $error');
              task?.report(
                'Temporary file requires cleanup: ${file.path}: $error',
              );
            }
          }
        }
        // Steam validation is a follow-up request after the import transaction.
        // A failed request must not roll back files that were already committed.
        final wroteLua = changedEntries.any(
          (entry) =>
              identical(entry.artifact, preview.bundle.lua) &&
              attempted.contains(entry.path),
        );
        return ContentImportResult(
          written: List.unmodifiable(attempted),
          skipped: List.unmodifiable(skipped),
          backups: Map.unmodifiable(backups),
          wroteLua: wroteLua,
          cleanupWarnings: cleanupWarnings,
        );
      },
      resources: [
        for (final entry in preview.entries)
          ResourceAccess.write(ResourceScope.file(entry.path)),
      ],
    );
    final validationOutcome = result.wroteLua
        ? await library.requestValidationAfterLuaChange(
            preview.bundle.appId,
            beforeLua,
            afterLua!,
            task: task,
          )
        : const LuaValidationResult(LuaValidationStatus.notNeeded);
    return ContentImportResult(
      written: result.written,
      skipped: result.skipped,
      backups: result.backups,
      wroteLua: result.wroteLua,
      cleanupWarnings: result.cleanupWarnings,
      validationOutcome: validationOutcome,
    );
  }

  static Future<void> _checkTarget(File file) async {
    var path = file.path;
    while (true) {
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type == FileSystemEntityType.link) {
        throw FileSystemException(
          'Content target contains a symbolic link',
          path,
        );
      }
      if (path == file.path &&
          type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.file) {
        throw FileSystemException('Content target is not a file', path);
      }
      final parent = p.dirname(path);
      if (parent == path) break;
      path = parent;
    }
  }
}
