import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'app_log_service.dart';
import 'log_entry.dart';

class LogReadIssue {
  const LogReadIssue({
    required this.source,
    required this.path,
    required this.error,
  });

  final LogSource source;
  final String path;
  final String error;
}

/// A bounded view of application records and the native producers' actual files.
class LogService extends ChangeNotifier {
  LogService({
    required this.application,
    required this.kernelRoot,
    required this.steamRoot,
  }) {
    application.addListener(_applicationChanged);
    _appendApplication();
    _lastIssueFingerprint = _issueFingerprint(issues);
  }

  static const maxEntries = 2000;
  static const maxReadBytes = 512 * 1024;
  static const _modules = [
    'ipc',
    'netpacket',
    'manifest',
    'keyvalue',
    'decryptionkey',
    'misc',
    'achievement',
    'pics',
    'onlinefix',
    'richpresence',
    'package',
    'steamui',
    'pipe',
    'platform',
  ];

  final AppLogService application;
  final String Function() kernelRoot;
  final String Function() steamRoot;
  final List<LogEntry> _entries = [];
  final Map<String, _LogCursor> _cursors = {};
  Set<String> _seenApplication = {};
  int _applicationRevision = -1;
  int _applicationEntriesRevision = -1;
  int _entriesRevision = 0;
  List<LogEntry>? _entriesView;
  List<LogReadIssue> _issues = [];
  String _lastIssueFingerprint = '';
  Timer? _timer;
  Future<void>? _refreshing;
  bool _foreground = true;
  bool _pollingRequested = false;
  bool _loading = false;
  bool _hasCompletedRefresh = false;
  bool _disposed = false;
  int _viewGeneration = 0;

  /// Immutable snapshot, reused until the underlying records change.
  List<LogEntry> get entries => _entriesView ??= List.unmodifiable(_entries);
  int get entriesRevision => _entriesRevision;
  List<LogReadIssue> get issues => List.unmodifiable([
    ..._issues,
    if (application.persistenceError case final error?)
      _issue(
        LogSource.application,
        application.paths.file('logs/application.jsonl'),
        error,
      ),
  ]);
  bool get loading => _loading;

  bool _appendApplication() {
    var changed = false;
    if (_applicationRevision != application.snapshotRevision) {
      changed = _removeEntriesWhere(
        (entry) => entry.source == LogSource.application,
      );
      _seenApplication.clear();
      _applicationRevision = application.snapshotRevision;
      final records = application.entries;
      changed =
          _append(records.where((record) => _seenApplication.add(record.id))) ||
          changed;
    } else {
      final records = application.entriesSince(_applicationEntriesRevision);
      if (records == null) {
        // The bounded journal rolled over while this consumer was behind.
        // Reconcile once from the current snapshot, then return to delta reads.
        final snapshot = application.entries;
        final currentIds = snapshot.map((record) => record.id).toSet();
        changed =
            _removeEntriesWhere(
              (entry) =>
                  entry.source == LogSource.application &&
                  !currentIds.contains(entry.id),
            ) ||
            changed;
        _seenApplication = currentIds;
        final displayedIds = {
          for (final entry in _entries)
            if (entry.source == LogSource.application) entry.id,
        };
        changed =
            _append(
              snapshot.where((record) => !displayedIds.contains(record.id)),
            ) ||
            changed;
      } else {
        changed = _append(
          records.where((record) => _seenApplication.add(record.id)),
        );
      }
    }
    _applicationEntriesRevision = application.entriesRevision;
    return changed;
  }

  void _applicationChanged() {
    if (_disposed) return;
    final entriesChanged = _appendApplication();
    final issuesChanged = _refreshIssueFingerprint();
    if (entriesChanged || issuesChanged) notifyListeners();
  }

  bool _append(Iterable<LogEntry> records) {
    final incoming = records.toList(growable: false);
    if (incoming.isEmpty) return false;
    _entries.addAll(incoming);
    _trimEntries();
    _invalidateEntriesView();
    return true;
  }

  bool _removeEntriesWhere(bool Function(LogEntry entry) test) {
    final removed = _entries.where(test).toList(growable: false);
    if (removed.isEmpty) return false;
    _entries.removeWhere(test);
    for (final entry in removed) {
      if (entry.source == LogSource.application) {
        _seenApplication.remove(entry.id);
      }
    }
    _invalidateEntriesView();
    return true;
  }

  void _trimEntries() {
    if (_entries.length <= maxEntries) return;
    final counts = List.filled(LogSource.values.length, 0);
    for (final entry in _entries) {
      counts[entry.source.index]++;
    }
    // Native history arrives in file order and can predate live application
    // events. Compute each source's excess before compacting the list once.
    final removals = List.filled(counts.length, 0);
    for (var total = _entries.length; total > maxEntries; total--) {
      var largest = 0;
      for (var i = 1; i < counts.length; i++) {
        if (counts[i] > counts[largest]) largest = i;
      }
      counts[largest]--;
      removals[largest]++;
    }
    _entries.removeWhere((entry) {
      final index = entry.source.index;
      if (removals[index] == 0) return false;
      removals[index]--;
      if (entry.source == LogSource.application) {
        _seenApplication.remove(entry.id);
      }
      return true;
    });
  }

  void _invalidateEntriesView() {
    _entriesView = null;
    _entriesRevision++;
  }

  bool _refreshIssueFingerprint() {
    final fingerprint = _issueFingerprint(issues);
    if (fingerprint == _lastIssueFingerprint) return false;
    _lastIssueFingerprint = fingerprint;
    return true;
  }

  String _issueFingerprint(List<LogReadIssue> values) => values
      .map((issue) => '${issue.source.name}:${issue.path}:${issue.error}')
      .join('\n');

  void start() {
    if (_disposed) return;
    _pollingRequested = true;
    if (!_foreground || _timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(refresh());
    });
    unawaited(refresh());
  }

  void setForeground(bool value) {
    if (_disposed || _foreground == value) return;
    _foreground = value;
    if (!value) {
      _timer?.cancel();
      _timer = null;
    } else if (_pollingRequested) {
      start();
    }
  }

  void stop() {
    _pollingRequested = false;
    _timer?.cancel();
    _timer = null;
  }

  Future<void> refresh() {
    if (_disposed) return Future.value();
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
  }

  Future<void> _refresh() async {
    final generation = _viewGeneration;
    final showInitialLoading = _entries.isEmpty && !_hasCompletedRefresh;
    _loading = true;
    if (showInitialLoading && !_disposed) notifyListeners();
    var entriesChanged = false;
    final failures = <LogReadIssue>[];
    try {
      final targets = await _targets(failures);
      for (final target in targets) {
        if (_disposed) break;
        try {
          final cursor = _cursors.putIfAbsent(target.id, _LogCursor.new);
          if (cursor._path != null && cursor._path != target.path) {
            entriesChanged =
                _removeEntriesWhere(
                  (entry) =>
                      entry.source == target.source &&
                      entry.filePath == cursor._path,
                ) ||
                entriesChanged;
          }
          final records = await cursor.read(target);
          if (!_disposed && generation == _viewGeneration) {
            entriesChanged = _mergeNative(records) || entriesChanged;
          } else {
            cursor.discardPending();
          }
        } catch (error) {
          failures.add(_issue(target.source, target.path, error));
        }
      }
      final active = targets.map((target) => target.id).toSet();
      _cursors.removeWhere((id, _) => !active.contains(id));
    } catch (error) {
      failures.add(_issue(LogSource.kernel, '', error));
    } finally {
      _loading = false;
      _hasCompletedRefresh = true;
      if (!_disposed) {
        _issues = failures;
        final issuesChanged = _refreshIssueFingerprint();
        if (showInitialLoading || entriesChanged || issuesChanged) {
          notifyListeners();
        }
      }
    }
  }

  bool _mergeNative(List<LogEntry> records) {
    if (records.isEmpty) return false;
    final positions = {
      for (var index = 0; index < _entries.length; index++)
        _entries[index].id: index,
    };
    var changed = false;
    for (final record in records) {
      final position = positions[record.id];
      if (position == null) {
        positions[record.id] = _entries.length;
        _entries.add(record);
        changed = true;
      } else {
        final previous = _entries[position];
        if (!_sameEntry(previous, record)) {
          _entries[position] = record;
          changed = true;
        }
      }
    }
    final previousLength = _entries.length;
    _trimEntries();
    changed = changed || previousLength != _entries.length;
    if (changed) _invalidateEntriesView();
    return changed;
  }

  bool _sameEntry(LogEntry left, LogEntry right) =>
      left.id == right.id &&
      left.source == right.source &&
      left.time == right.time &&
      left.level == right.level &&
      left.module == right.module &&
      left.message == right.message &&
      left.filePath == right.filePath &&
      left.line == right.line;

  Future<List<_LogTarget>> _targets(List<LogReadIssue> failures) async {
    final configuredKernel = kernelRoot();
    final configuredSteam = steamRoot();
    final kernel = configuredKernel.isEmpty
        ? configuredSteam
        : configuredKernel;
    if (kernel.isEmpty) return [];
    final root = p.normalize(p.absolute(kernel));
    final steam = configuredSteam.isEmpty
        ? root
        : p.normalize(p.absolute(configuredSteam));
    var runtimeRoot = root;
    if (!p.equals(root, steam)) {
      final transactions = Directory(p.join(root, '.launcher-runtime'));
      try {
        if (await transactions.exists()) {
          await for (final entity in transactions.list(followLinks: false)) {
            if (entity is Directory &&
                await File(p.join(entity.path, 'runtime.ready')).exists()) {
              runtimeRoot = steam;
              break;
            }
          }
        }
      } catch (error) {
        failures.add(_issue(LogSource.kernel, transactions.path, error));
      }
    }
    // Main follows the loaded DLL. Module logs follow the Steam-side config.
    // The dedicated launcher copies the runtime files home when Steam exits.
    return [
      _LogTarget(
        LogSource.kernel,
        'main',
        p.join(root, 'opensteamtool', 'main.log'),
      ),
      for (final module in _modules)
        _LogTarget(
          LogSource.kernel,
          module,
          p.join(runtimeRoot, 'opensteamtool', '$module.log'),
        ),
      _LogTarget(LogSource.kernel, 'launcher', p.join(root, 'launcher.log')),
      _LogTarget(
        LogSource.cloud,
        'cloud',
        p.join(runtimeRoot, 'cloud_redirect.log'),
      ),
    ];
  }

  /// Clears this view only; subsequent polls continue after consumed bytes.
  void clearView() {
    _viewGeneration++;
    _entries.clear();
    _invalidateEntriesView();
    _issues = [];
    _seenApplication = application.entries.map((record) => record.id).toSet();
    for (final cursor in _cursors.values) {
      cursor.discardPending();
    }
    _applicationEntriesRevision = application.entriesRevision;
    _refreshIssueFingerprint();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _viewGeneration++;
    stop();
    application.removeListener(_applicationChanged);
    super.dispose();
  }
}

LogReadIssue _issue(LogSource source, String path, Object error) =>
    LogReadIssue(
      source: source,
      path: path,
      error: sanitizeLogMessage('$error'),
    );

class _LogTarget {
  const _LogTarget(this.source, this.module, this.path);

  final LogSource source;
  final String module;
  final String path;
  String get id => '${source.name}:$module';
}

class _LogCursor {
  String? _path;
  int _offset = 0;
  int _line = 0;
  int _generation = 0;
  bool _knownLines = true;
  bool _skipPartial = false;
  List<int> _pending = [];
  List<int> _prefix = [];
  List<int> _anchor = [];
  DateTime? _modified;
  LogEntry? _lastRecord;
  StringBuffer _lastRaw = StringBuffer();
  int _lastRawLength = 0;
  bool _lastRecordDirty = false;
  bool _skipContinuation = false;

  void discardPending() {
    if (_pending.isNotEmpty) _skipPartial = true;
    _pending = [];
    _lastRecord = null;
    _lastRaw = StringBuffer();
    _lastRawLength = 0;
    _lastRecordDirty = false;
    _skipContinuation = true;
  }

  Future<List<LogEntry>> read(_LogTarget target) async {
    final file = File(target.path);
    final stat = await file.stat();
    if (stat.type == FileSystemEntityType.notFound) {
      _path = null;
      return [];
    }
    if (stat.type != FileSystemEntityType.file) {
      throw FileSystemException('Log path is not a regular file', target.path);
    }
    final handle = await file.open();
    try {
      final size = await handle.length();
      var reset = _path != target.path || size < _offset;
      if (!reset && _offset > 0) {
        await handle.setPosition(0);
        final prefix = await handle.read(_prefix.length);
        await handle.setPosition(_offset - _anchor.length);
        final anchor = await handle.read(_anchor.length);
        reset = !listEquals(prefix, _prefix) || !listEquals(anchor, _anchor);
        // A same-size replacement also needs recognition when its edges match.
        if (_path == target.path &&
            size == _offset &&
            _modified != null &&
            stat.modified != _modified) {
          reset = true;
        }
      }
      if (reset) {
        _generation++;
        _offset = math.max(0, size - LogService.maxReadBytes);
        _knownLines = _offset == 0;
        _line = 0;
        _pending = [];
        _skipPartial = _offset != 0;
        await handle.setPosition(0);
        _prefix = await handle.read(math.min(64, size));
        _anchor = [];
        _lastRecord = null;
        _lastRaw = StringBuffer();
        _lastRawLength = 0;
        _lastRecordDirty = false;
        _skipContinuation = !_knownLines;
      }
      _path = target.path;
      final start = _offset;
      await handle.setPosition(start);
      final bytes = await handle.read(
        math.min(LogService.maxReadBytes, size - start),
      );
      _offset += bytes.length;
      _modified = stat.modified;
      await handle.setPosition(math.max(0, _offset - 64));
      _anchor = await handle.read(math.min(64, _offset));

      final data = [..._pending, ...bytes];
      final records = <String, LogEntry>{};
      var beginning = 0;
      var nextYieldAt = 32 * 1024;
      for (var index = 0; index < data.length; index++) {
        if (index >= nextYieldAt) {
          await Future<void>.delayed(Duration.zero);
          nextYieldAt += 32 * 1024;
        }
        if (data[index] != 10) continue;
        final lineOffset = start - _pending.length + beginning;
        if (_knownLines) _line++;
        if (_skipPartial) {
          _skipPartial = false;
        } else {
          final end = index > beginning && data[index - 1] == 13
              ? index - 1
              : index;
          final text = utf8.decode(
            data.sublist(beginning, end),
            allowMalformed: true,
          );
          if (text.isNotEmpty) {
            final clean = text.replaceFirst(RegExp(r'^\uFEFF'), '');
            final continuation =
                target.module != 'launcher' &&
                !_nativeTime.hasMatch(clean) &&
                !clean.startsWith('===');
            if (!continuation) _skipContinuation = false;
            if (!_skipContinuation) {
              final previous = _lastRecord;
              if (continuation && previous != null) {
                // Native protobuf and exception messages can span physical lines.
                // Sanitize the whole record, including any continuation payload.
                _appendContinuation(clean);
                _lastRecordDirty = true;
              } else {
                _flushLastRecord(target, records);
                _lastRaw = StringBuffer()..write(clean);
                _lastRawLength = clean.length;
                _lastRecordDirty = false;
                _lastRecord = _parseNative(
                  target,
                  clean,
                  '${target.path}:$_generation:$lineOffset',
                  _knownLines ? _line : 0,
                );
              }
              records[_lastRecord!.id] = _lastRecord!;
            }
          }
        }
        beginning = index + 1;
      }
      _flushLastRecord(target, records);
      _pending = data.sublist(beginning);
      if (_skipPartial || _pending.length > LogService.maxReadBytes) {
        _skipPartial = true;
        _pending = [];
      }
      return records.values.toList();
    } finally {
      await handle.close();
    }
  }

  void _appendContinuation(String text) {
    if (_lastRawLength >= LogService.maxReadBytes) return;
    final remaining = LogService.maxReadBytes - _lastRawLength;
    final appendedLength = text.length + 1;
    if (appendedLength <= remaining) {
      _lastRaw.write('\n');
      _lastRaw.write(text);
      _lastRawLength += appendedLength;
      return;
    }

    _lastRaw.write('\n');
    final textLength = remaining - 1;
    if (textLength > 0) _lastRaw.write(text.substring(0, textLength));
    _lastRaw.write('\n[truncated]');
    _lastRawLength = LogService.maxReadBytes;
  }

  void _flushLastRecord(_LogTarget target, Map<String, LogEntry> records) {
    final previous = _lastRecord;
    if (!_lastRecordDirty || previous == null) return;
    final updated = _parseNative(
      target,
      _lastRaw.toString(),
      previous.id,
      previous.line,
    );
    _lastRecord = updated;
    _lastRecordDirty = false;
    records[updated.id] = updated;
  }
}

final _nativeTime = RegExp(
  r'^\[(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}(?:\.\d+)?|\d{2}:\d{2}:\d{2})\]\s*',
);
final _nativeLevel = RegExp(
  r'^\[(trace|debug|info|warn|warning|error|err|critical|fatal)\]\s*',
  caseSensitive: false,
);
final _cloudModule = RegExp(r'^\[([^\]\r\n]+)\]');

LogEntry _parseNative(_LogTarget target, String raw, String id, int line) {
  var message = raw;
  var time = '';
  var level = LogLevel.unknown;
  var module = target.module;
  final timestamp = _nativeTime.firstMatch(message);
  if (timestamp != null) {
    time = timestamp.group(1)!;
    message = message.substring(timestamp.end);
  }
  final severity = _nativeLevel.firstMatch(message);
  if (severity != null) {
    level = switch (severity.group(1)!.toLowerCase()) {
      'trace' => LogLevel.trace,
      'debug' => LogLevel.debug,
      'info' => LogLevel.info,
      'warn' || 'warning' => LogLevel.warning,
      _ => LogLevel.error,
    };
    message = message.substring(severity.end);
  }
  if (target.source == LogSource.cloud) {
    module = _cloudModule.firstMatch(message)?.group(1) ?? 'cloud';
  }
  return LogEntry(
    id: id,
    source: target.source,
    time: time,
    level: level,
    module: sanitizeLogMessage(module),
    message: sanitizeLogMessage(message),
    filePath: target.path,
    line: line,
  );
}
