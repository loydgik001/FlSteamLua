import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/resource_coordinator.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import '../library/library_service.dart';
import '../steam_protocol/steam_protocol_service.dart';
import 'extraction/extraction_activity.dart';

List<int> parseLuaExtractionAppIds(String input) {
  final values = input.trim().split(RegExp(r'[\s,，;；]+'));
  final ids = <int>{};
  for (final value in values) {
    final id = int.tryParse(value);
    if (id == null || id <= 0 || id > 0xffffffff) {
      throw const FormatException('Invalid Steam AppID');
    }
    ids.add(id);
  }
  return ids.toList(growable: false);
}

class LuaExtractionOptions {
  const LuaExtractionOptions({
    this.includeDlc = true,
    this.downloadManifests = true,
    this.pinManifests = false,
    this.copyAchievements = true,
  });

  final bool includeDlc;
  final bool downloadManifests;
  final bool pinManifests;
  final bool copyAchievements;

  Map<String, bool> toJson() => {
    'includeDlc': includeDlc,
    'downloadManifests': downloadManifests,
    'pinManifests': pinManifests,
    'copyAchievements': copyAchievements,
  };

  factory LuaExtractionOptions.fromJson(Object? value) {
    if (value case {
      'includeDlc': final bool includeDlc,
      'downloadManifests': final bool downloadManifests,
      'pinManifests': final bool pinManifests,
      'copyAchievements': final bool copyAchievements,
    }) {
      return LuaExtractionOptions(
        includeDlc: includeDlc,
        downloadManifests: downloadManifests,
        pinManifests: pinManifests,
        copyAchievements: copyAchievements,
      );
    }
    throw const FormatException('Invalid Lua extraction options');
  }
}

class LuaExtractionRecord {
  const LuaExtractionRecord({
    required this.id,
    required this.appId,
    required this.appName,
    required this.accountName,
    required this.createdAt,
    required this.keyCount,
    required this.files,
    required this.warnings,
    required this.options,
  });

  final String id;
  final int appId;
  final String appName;
  final String accountName;
  final DateTime createdAt;
  final int keyCount;
  final List<String> files;
  final List<String> warnings;
  final LuaExtractionOptions options;
  String get luaFileName => '$appId.lua';
  int get manifestCount =>
      files.where((file) => file.endsWith('.manifest')).length;

  Map<String, Object> toJson() => {
    'id': id,
    'appId': appId,
    'appName': appName,
    'accountName': accountName,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'keyCount': keyCount,
    'files': files,
    'warnings': warnings,
    'options': options.toJson(),
  };

  factory LuaExtractionRecord.fromJson(Object? value) {
    if (value case {
      'id': final String id,
      'appId': final int appId,
      'appName': final String appName,
      'accountName': final String accountName,
      'createdAt': final String createdAt,
      'keyCount': final int keyCount,
      'files': final List<Object?> files,
      'warnings': final List<Object?> warnings,
      'options': final Object options,
    }) {
      final at = DateTime.tryParse(createdAt);
      if (!RegExp(r'^\d+-\d+$').hasMatch(id) ||
          appId <= 0 ||
          appId > 0xffffffff ||
          at == null ||
          keyCount < 0 ||
          accountName.isEmpty ||
          files.any((file) => file is! String || !_safeFileName(file)) ||
          files.toSet().length != files.length ||
          !files.contains('$appId.lua') ||
          warnings.any((warning) => warning is! String)) {
        throw const FormatException('Invalid Lua extraction history');
      }
      return LuaExtractionRecord(
        id: id,
        appId: appId,
        appName: appName,
        accountName: accountName,
        createdAt: at,
        keyCount: keyCount,
        files: List<String>.unmodifiable(files),
        warnings: List<String>.unmodifiable(warnings),
        options: LuaExtractionOptions.fromJson(options),
      );
    }
    throw const FormatException('Invalid Lua extraction history');
  }

  static bool _safeFileName(String name) =>
      name.isNotEmpty &&
      name != '.' &&
      name != '..' &&
      !RegExp(r'[<>:"/\\|?*\x00-\x1f]').hasMatch(name) &&
      !name.endsWith('.') &&
      !name.endsWith(' ');
}

class LuaExtractionService extends ChangeNotifier {
  LuaExtractionService({
    required this.paths,
    required this.settings,
    required this.tasks,
    required this.library,
    SteamProtocolService Function()? steamFactory,
  }) : _createSteam =
           steamFactory ??
           (() => SteamProtocolService(
             paths: paths,
             settings: settings,
             saveAsDefault: false,
           ));

  final AppPaths paths;
  final SettingsStore settings;
  final TaskCenter tasks;
  final LibraryService library;
  final SteamProtocolService Function() _createSteam;
  List<LuaExtractionRecord> _records = [];
  List<SteamLocalAccount> _accounts = [];
  Future<void> _queue = Future.value();
  Future<void>? _loading;
  String? _loadedRoot;
  bool _disposed = false;

  List<LuaExtractionRecord> get records => List.unmodifiable(_records);
  List<SteamLocalAccount> get accounts => List.unmodifiable(_accounts);
  List<String> get savedAccountNames => {
    ...settings.get<Map<String, dynamic>>('steamAccountSessions', {}).keys,
    if (settings.get<String>('steamAccountName', '') case final name
        when name.isNotEmpty)
      name,
  }.toList();
  String? get currentAccountName =>
      _accounts
          .where((account) => account.mostRecent)
          .firstOrNull
          ?.accountName ??
      (settings.get<String>('steamAccountName', '').isEmpty
          ? null
          : settings.get<String>('steamAccountName', ''));
  String get _outputRoot => paths.file(p.join('downloads', 'lua'));
  File get _historyFile =>
      File(paths.file(p.join('data', 'lua_extraction_history.json')));
  String directoryOf(LuaExtractionRecord record) =>
      p.join(_outputRoot, record.id);
  String luaFileOf(LuaExtractionRecord record) =>
      p.join(directoryOf(record), record.luaFileName);
  SteamProtocolService createLoginSession() => _createSteam();

  Future<void> refreshAccounts() async {
    _accounts = await library.listAccounts();
    _changed();
  }

  Future<void> load() async {
    if (_loadedRoot == paths.root) return;
    if (_loading != null) return _loading!;
    _loading = _readHistory();
    try {
      await _loading;
    } finally {
      _loading = null;
    }
  }

  Future<void> _readHistory() async {
    final file = _historyFile;
    if (await file.exists()) {
      final json = jsonDecode(await file.readAsString(encoding: utf8));
      if (json is! List) {
        throw const FormatException('Invalid Lua extraction history');
      }
      final records = json.map(LuaExtractionRecord.fromJson).toList();
      if (records.map((record) => record.id).toSet().length != records.length) {
        throw const FormatException('Duplicate Lua extraction history IDs');
      }
      _records = records;
    } else {
      _records = [];
    }
    _loadedRoot = paths.root;
    _changed();
  }

  int submit(
    List<int> appIds, {
    String? accountName,
    LuaExtractionOptions options = const LuaExtractionOptions(),
  }) {
    final selected = accountName ?? currentAccountName;
    final texts = localizationsFor(settings.language);
    if (selected == null) throw StateError(texts.steamLoginRequired);
    var accepted = 0;
    for (final appId in appIds) {
      final activity = ExtractionActivity(ExtractionContent.lua);
      final previousCount = tasks.tasks.length;
      final future = tasks.run<void>(
        texts.extractingLua('$appId'),
        (task) => _enqueue(task, appId, selected, options, activity),
        appId: appId,
        activity: activity,
        retryable: true,
      );
      unawaited(
        future.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      );
      accepted += tasks.tasks.length - previousCount;
    }
    if (accepted == 0) throw const TaskExclusiveException();
    return accepted;
  }

  Future<void> _enqueue(
    TaskContext task,
    int appId,
    String accountName,
    LuaExtractionOptions options,
    ExtractionActivity activity,
  ) async {
    final previous = _queue;
    final release = Completer<void>();
    _queue = release.future;
    final texts = localizationsFor(settings.language);
    activity.report(
      task,
      ExtractionStage.waiting,
      texts.luaExtractionWaiting('$appId'),
    );
    try {
      await previous;
      task.checkCancelled();
      await load();
      final steam = _createSteam();
      final directory = Directory(p.join(_outputRoot, task.task.id));
      var recorded = false;
      try {
        activity.report(
          task,
          ExtractionStage.connecting,
          texts.luaExtractionUsingAccount(accountName),
        );
        if (!await steam.restoreLocalSession(
          accountName: accountName,
          task: task,
        )) {
          if (!steam.hasSessionFor(accountName)) {
            throw StateError(texts.luaExtractionSignInRequired(accountName));
          }
          await steam.restoreSession(accountName: accountName);
        }
        task.checkCancelled();
        final result = await steam.extractApp(
          appId,
          directory.path,
          task: task,
          onPhase: activity.updateSteamPhase,
          includeDlc: options.includeDlc,
          downloadManifests: options.downloadManifests,
          pinManifests: options.pinManifests,
          copyAchievements: options.copyAchievements,
        );
        task.checkCancelled();
        final files = await directory
            .list(followLinks: false)
            .where((file) => file is File)
            .map((file) => p.basename(file.path))
            .toList();
        files.sort();
        final record = LuaExtractionRecord(
          id: task.task.id,
          appId: appId,
          appName: result.appName,
          accountName: accountName,
          createdAt: DateTime.now(),
          keyCount: result.keyCount,
          files: List.unmodifiable(files),
          warnings: List.unmodifiable(result.warnings),
          options: options,
        );
        activity.report(
          task,
          ExtractionStage.writing,
          texts.extractionStageWriting,
        );
        await _store(record);
        recorded = true;
        final summary = result.warnings.isEmpty
            ? texts.luaExtractionComplete(
                '${result.keyCount}',
                '${result.manifests.length}',
              )
            : texts.luaExtractionCompletedWithWarnings(
                '${result.keyCount}',
                '${result.manifests.length}',
                result.warnings.length,
              );
        task.setOutputPath(directory.path);
        task.setResultSummary(summary);
        task.report(summary, 1);
        task.log(summary);
      } finally {
        await steam.close();
        steam.dispose();
        if (!recorded) await _removeDirectory(directory.path);
      }
    } finally {
      release.complete();
    }
  }

  Future<void> _store(LuaExtractionRecord record) =>
      ResourceCoordinator.shared.run(
        [ResourceAccess.write(ResourceScope.file(_historyFile.path))],
        () async {
          final records = [record, ..._records];
          await _writeHistory(records);
          _records = records;
          _changed();
        },
      );

  Future<void> _writeHistory(List<LuaExtractionRecord> records) async {
    final file = _historyFile;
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

  Future<void> delete(Iterable<LuaExtractionRecord> selected) async {
    await load();
    final records = selected.toList();
    await ResourceCoordinator.shared.run(
      [
        ResourceAccess.write(ResourceScope.file(_historyFile.path)),
        for (final record in records)
          ResourceAccess.write(ResourceScope.file(directoryOf(record))),
        for (final record in records)
          ResourceAccess.write(ResourceScope.file(_zipPath(record))),
      ],
      () async {
        for (final record in records) {
          await _removeDirectory(directoryOf(record));
          final zip = File(_zipPath(record));
          if (await zip.exists()) await zip.delete();
        }
        final ids = records.map((record) => record.id).toSet();
        final remaining = _records
            .where((record) => !ids.contains(record.id))
            .toList();
        await _writeHistory(remaining);
        _records = remaining;
        _changed();
      },
    );
  }

  Future<void> _removeDirectory(String path) async {
    if (!p.isWithin(_outputRoot, path)) {
      throw const FormatException('Invalid Lua extraction directory');
    }
    final type = await FileSystemEntity.type(path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return;
    if (type != FileSystemEntityType.directory) {
      throw const FormatException('Invalid Lua extraction directory');
    }
    await Directory(path).delete(recursive: true);
  }

  String _zipPath(LuaExtractionRecord record) =>
      paths.file(p.join('cache', 'lua-extraction-share', '${record.id}.zip'));

  Future<File> createZip(LuaExtractionRecord record) =>
      ResourceCoordinator.shared.run(
        [
          ResourceAccess.read(ResourceScope.file(directoryOf(record))),
          ResourceAccess.write(ResourceScope.file(_zipPath(record))),
        ],
        () async {
          final directory = directoryOf(record);
          final output = _zipPath(record);
          final files = record.files;
          if (await FileSystemEntity.type(directory, followLinks: false) !=
              FileSystemEntityType.directory) {
            throw FileSystemException(
              'Extraction directory is missing or not a regular directory',
              directory,
            );
          }
          for (final name in files) {
            final type = await FileSystemEntity.type(
              p.join(directory, name),
              followLinks: false,
            );
            if (type != FileSystemEntityType.file) {
              throw FileSystemException(
                'Extraction file is missing or not a regular file',
                name,
              );
            }
          }
          await _writeExtractionZip(directory, output, files);
          return File(output);
        },
      );

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

Future<void> _writeExtractionZip(
  String directory,
  String output,
  List<String> files,
) => Isolate.run(() async {
  final file = File(output);
  file.parent.createSync(recursive: true);
  final encoder = ZipFileEncoder()..create(output);
  try {
    for (final name in files) {
      await encoder.addFile(File(p.join(directory, name)), name);
    }
  } finally {
    await encoder.close();
  }
});
