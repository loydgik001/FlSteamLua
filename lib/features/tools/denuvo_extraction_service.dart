import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/game_entry.dart';
import '../../core/resource_coordinator.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import '../achievements/achievement_models.dart';
import '../library/library_service.dart';
import '../patching/cw_authorization.dart';
import '../patching/ticket_authorization.dart';
import 'extraction/extraction_activity.dart';

enum TicketExportFormat { text, cw }

class DenuvoExtractionRecord {
  const DenuvoExtractionRecord({
    required this.id,
    required this.appId,
    required this.gameName,
    required this.steamId,
    required this.createdAt,
    required this.format,
    required this.cwExportedAt,
  });
  final String id;
  final int appId;
  final String gameName;
  final String steamId;
  final DateTime createdAt;
  final TicketExportFormat format;
  final DateTime? cwExportedAt;
  DateTime get expiresAt => createdAt.add(AuthorizationTicket.eticketValidity);
  String get fileName =>
      '$appId.${format == TicketExportFormat.cw ? 'cw' : 'txt'}';
  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);

  DenuvoExtractionRecord exportedCwAt(DateTime at) => DenuvoExtractionRecord(
    id: id,
    appId: appId,
    gameName: gameName,
    steamId: steamId,
    createdAt: createdAt,
    format: format,
    cwExportedAt: at,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'appId': appId,
    'gameName': gameName,
    'steamId': steamId,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'format': format.name,
    'cwExportedAt': cwExportedAt?.toUtc().toIso8601String(),
  };

  factory DenuvoExtractionRecord.fromJson(Object? json) {
    if (json case {
      'id': final String id,
      'appId': final int appId,
      'gameName': final String gameName,
      'steamId': final String steamId,
      'createdAt': final String createdAt,
      'format': final String format,
      'cwExportedAt': final Object? cwExportedAt,
    }) {
      final date = DateTime.tryParse(createdAt);
      final owner = BigInt.tryParse(steamId);
      final exported = cwExportedAt is String
          ? DateTime.tryParse(cwExportedAt)
          : null;
      final fileFormat = TicketExportFormat.values
          .where((value) => value.name == format)
          .firstOrNull;
      if (!RegExp(r'^\d+-\d+$').hasMatch(id) ||
          appId <= 0 ||
          appId > 0xffffffff ||
          date == null ||
          !date.isUtc ||
          date.millisecond != 0 ||
          date.microsecond != 0 ||
          owner == null ||
          owner <= BigInt.zero ||
          owner.bitLength > 64 ||
          fileFormat == null ||
          fileFormat == TicketExportFormat.cw && exported == null ||
          cwExportedAt != null &&
              (exported == null ||
                  !exported.isUtc ||
                  exported.millisecond != 0 ||
                  exported.microsecond != 0)) {
        throw const FormatException('Invalid ticket extraction history');
      }
      return DenuvoExtractionRecord(
        id: id,
        appId: appId,
        gameName: gameName,
        steamId: steamId,
        createdAt: date,
        format: fileFormat,
        cwExportedAt: exported,
      );
    }
    throw const FormatException('Invalid ticket extraction history');
  }
}

typedef DenuvoTicketExtractor = Future<SteamTickets> Function({
  required int appId,
  required String steamPath,
});

class DenuvoExtractionService extends ChangeNotifier {
  DenuvoExtractionService({
    required this.paths,
    required this.settings,
    required this.tasks,
    required this.library,
    required this.extractTickets,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AppPaths paths;
  final SettingsStore settings;
  final TaskCenter tasks;
  final LibraryService library;
  final DenuvoTicketExtractor extractTickets;
  final DateTime Function() _now;
  List<DenuvoExtractionRecord> _records = [];
  Future<void>? _loading;
  String? _loadedRoot;
  Future<void> _queue = Future.value();
  bool _disposed = false;
  List<DenuvoExtractionRecord> get records => List.unmodifiable(_records);
  DateTime get now => _now().toUtc();
  String get _root => paths.file(p.join('downloads', 'denuvo'));
  File get _history =>
      File(paths.file(p.join('data', 'denuvo_extraction_history.json')));
  String directoryOf(DenuvoExtractionRecord record) => p.join(_root, record.id);

  Future<void> load() async {
    if (_loadedRoot == paths.root) return;
    if (_loading != null) return _loading!;
    _loading = _load();
    try {
      await _loading;
    } finally {
      _loading = null;
    }
  }

  Future<void> _load() async {
    final file = _history;
    if (await file.exists()) {
      final json = jsonDecode(await file.readAsString(encoding: utf8));
      if (json is! List) {
        throw const FormatException('Invalid ticket extraction history');
      }
      final records = json.map(DenuvoExtractionRecord.fromJson).toList();
      if (records.map((record) => record.id).toSet().length != records.length) {
        throw const FormatException('Duplicate ticket extraction history IDs');
      }
      _records = records;
    } else {
      _records = [];
    }
    _loadedRoot = paths.root;
    _changed();
  }

  void submit(
    int appId, {
    GameEntry? game,
    TicketExportFormat format = TicketExportFormat.text,
  }) {
    final texts = localizationsFor(settings.language);
    final steamPath = settings.steamPath;
    if (steamPath.isEmpty) throw StateError(texts.selectTheSteamFolderFirst);
    final name = game?.name ?? 'AppID $appId';
    final previousCount = tasks.tasks.length;
    final activity = ExtractionActivity(ExtractionContent.tickets);
    final result = tasks.run<void>(
      texts.denuvoExtractionTask(name),
      (task) => _enqueue(task, appId, name, steamPath, format, activity),
      appId: appId,
      activity: activity,
      retryable: true,
    );
    unawaited(result.then<void>((_) {}, onError: (Object _, StackTrace _) {}));
    if (tasks.tasks.length == previousCount) {
      throw const TaskExclusiveException();
    }
  }

  Future<void> _enqueue(
    TaskContext task,
    int appId,
    String name,
    String steamPath,
    TicketExportFormat format,
    ExtractionActivity activity,
  ) async {
    final previous = _queue;
    final release = Completer<void>();
    _queue = release.future;
    final texts = localizationsFor(settings.language);
    activity.report(
      task,
      ExtractionStage.waiting,
      texts.denuvoExtractionWaiting(name),
    );
    try {
      await previous;
      task.checkCancelled();
      await load();
      activity.report(
        task,
        ExtractionStage.reading,
        texts.denuvoExtractionReading(name),
      );
      final raw = await extractTickets(appId: appId, steamPath: steamPath);
      task.checkCancelled();
      final createdAt = DateTime.fromMillisecondsSinceEpoch(
        now.millisecondsSinceEpoch ~/ 1000 * 1000,
        isUtc: true,
      );
      activity.report(
        task,
        ExtractionStage.extracting,
        texts.extractionStageExtracting,
      );
      final ticket = AuthorizationTicket.fromPayload(
        appId: appId,
        appTicket: base64Decode(raw.appTicketBase64),
        eTicket: base64Decode(raw.encryptedTicketBase64),
      );
      if (raw.appId != appId || raw.steamId != ticket.steamId.toString()) {
        throw const FormatException(
          'Extracted tickets do not match the requested app and Steam account',
        );
      }
      final record = DenuvoExtractionRecord(
        id: task.task.id,
        appId: appId,
        gameName: name,
        steamId: raw.steamId,
        createdAt: createdAt,
        format: format,
        cwExportedAt: format == TicketExportFormat.cw ? createdAt : null,
      );
      final directory = Directory(directoryOf(record));
      var recorded = false;
      try {
        activity.report(
          task,
          ExtractionStage.writing,
          texts.denuvoExtractionSaving,
        );
        await directory.create(recursive: true);
        await File(p.join(directory.path, record.fileName))
            .writeAsBytes(_encode(ticket, format, createdAt), flush: true);
        task.checkCancelled();
        await ResourceCoordinator.shared.run(
          [ResourceAccess.write(ResourceScope.file(_history.path))],
          () async {
            final records = [record, ..._records];
            await _write(records);
            _records = records;
            _changed();
          },
        );
        recorded = true;
        task.setOutputPath(directory.path);
        task.setResultSummary(texts.denuvoExtractionSaved(name));
        task.report(texts.denuvoExtractionSaved(name), 1);
        task.log(texts.denuvoExtractionValidityNotice);
      } finally {
        if (!recorded) await _deleteDirectory(directory.path, _root);
      }
    } finally {
      release.complete();
    }
  }

  List<int> _encode(
    AuthorizationTicket ticket,
    TicketExportFormat format,
    DateTime at,
  ) => switch (format) {
    TicketExportFormat.text => utf8.encode(ticket.exportText()),
    TicketExportFormat.cw => CwAuthorizationFile.encode(ticket, createdAt: at),
  };

  Future<AuthorizationTicket> readTicket(DenuvoExtractionRecord record) =>
      ResourceCoordinator.shared.run([
        ResourceAccess.read(ResourceScope.file(directoryOf(record))),
      ], () => _readTicket(record));

  Future<AuthorizationTicket> _readTicket(DenuvoExtractionRecord record) async {
    final directory = directoryOf(record);
    final latestCwExport =
        record.cwExportedAt != null &&
        (record.format == TicketExportFormat.text ||
            record.cwExportedAt != record.createdAt);
    final path = latestCwExport
        ? p.join(
            directory,
            'exports',
            '${record.cwExportedAt!.millisecondsSinceEpoch}',
            '${record.appId}.cw',
          )
        : p.join(directory, record.fileName);
    return _readFile(
      record,
      path,
      hasCwMetadata: latestCwExport || record.format == TicketExportFormat.cw,
    );
  }

  Future<AuthorizationTicket> _readOriginal(DenuvoExtractionRecord record) =>
      _readFile(
        record,
        p.join(directoryOf(record), record.fileName),
        hasCwMetadata: record.format == TicketExportFormat.cw,
      );

  Future<AuthorizationTicket> _readFile(
    DenuvoExtractionRecord record,
    String path, {
    required bool hasCwMetadata,
  }) async {
    final directory = directoryOf(record);
    if (await FileSystemEntity.type(directory, followLinks: false) !=
            FileSystemEntityType.directory ||
        await FileSystemEntity.type(path, followLinks: false) !=
            FileSystemEntityType.file) {
      throw const FormatException(
        'Ticket extraction file is missing or is not a regular file',
      );
    }
    final file = File(path);
    if (await file.length() > 2 * 1024 * 1024) {
      throw const FormatException('Ticket file exceeds 2 MiB');
    }
    final ticket = parseAuthorizationTicketFile(path, await file.readAsBytes());
    if (ticket.appId != record.appId ||
        ticket.steamId.toString() != record.steamId ||
        ticket.createdAt != (hasCwMetadata ? record.createdAt : null) ||
        ticket.expiresAt != (hasCwMetadata ? record.expiresAt : null)) {
      throw const FormatException(
        'Ticket file no longer matches the extraction record',
      );
    }
    if (hasCwMetadata) return ticket;
    return AuthorizationTicket(
      appId: ticket.appId,
      steamId: ticket.steamId,
      appTicket: ticket.appTicket,
      eTicket: ticket.eTicket,
      createdAt: record.createdAt,
      expiresAt: record.expiresAt,
    );
  }

  Future<File> exportFile(
    DenuvoExtractionRecord record,
    TicketExportFormat format,
  ) => ResourceCoordinator.shared.run(
    [
      ResourceAccess.write(ResourceScope.file(directoryOf(record))),
      ResourceAccess.write(ResourceScope.file(_history.path)),
    ],
    () async {
      final ticket = await _readOriginal(record);
      final exportedAt = DateTime.fromMillisecondsSinceEpoch(
        now.millisecondsSinceEpoch ~/ 1000 * 1000,
        isUtc: true,
      );
      final extension = format == TicketExportFormat.cw ? 'cw' : 'txt';
      final file = File(
        p.join(
          directoryOf(record),
          'exports',
          '${exportedAt.millisecondsSinceEpoch}',
          '${record.appId}.$extension',
        ),
      );
      await file.parent.create(recursive: true);
      await file.writeAsBytes(
        _encode(ticket, format, record.createdAt),
        flush: true,
      );
      if (format == TicketExportFormat.cw) {
        final updated = record.exportedCwAt(exportedAt);
        final records = _records
            .map((record) => record.id == updated.id ? updated : record)
            .toList();
        await _write(records);
        _records = records;
        _changed();
      }
      return file;
    },
  );

  Future<void> delete(Iterable<DenuvoExtractionRecord> records) async {
    await load();
    final selected = records.toList();
    await ResourceCoordinator.shared.run(
      [
        ResourceAccess.write(ResourceScope.file(_history.path)),
        for (final record in selected)
          ResourceAccess.write(ResourceScope.file(directoryOf(record))),
      ],
      () async {
        for (final record in selected) {
          await _deleteDirectory(directoryOf(record), _root);
        }
        final ids = selected.map((record) => record.id).toSet();
        final remaining = _records
            .where((record) => !ids.contains(record.id))
            .toList();
        await _write(remaining);
        _records = remaining;
        _changed();
      },
    );
  }

  Future<void> _deleteDirectory(String path, String root) async {
    if (!p.isWithin(root, path)) {
      throw const FormatException('Invalid extraction directory');
    }
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return;
    if (type != FileSystemEntityType.directory) {
      throw const FormatException('Invalid extraction directory');
    }
    await Directory(path).delete(recursive: true);
  }

  Future<void> _write(List<DenuvoExtractionRecord> records) async {
    final file = _history;
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    try {
      await temporary.writeAsString(
        jsonEncode(records.map((record) => record.toJson()).toList()),
        encoding: utf8,
        flush: true,
      );
      await temporary.rename(file.path);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
