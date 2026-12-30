import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

const _maximumBatchRecords = 2000;
const _maximumDatabaseBytes = 128 * 1024 * 1024;

class ScriptDatabaseContext {
  const ScriptDatabaseContext({
    required this.path,
    required this.keyHex,
    required this.sourceId,
    this.updatedAt,
    this.decode,
  });

  final String path;
  final String keyHex;
  final String sourceId;
  final DateTime? updatedAt;
  final Object? Function(Object?)? decode;
  bool get writable => updatedAt != null;

  ScriptDatabaseSession open() => ScriptDatabaseSession._(this);
}

class ScriptDatabaseState {
  const ScriptDatabaseState({
    required this.updatedAt,
    required this.revision,
    required this.statistics,
  });

  final DateTime updatedAt;
  final int revision;
  final Map<String, dynamic> statistics;
}

class ScriptDatabaseCollectionInfo {
  const ScriptDatabaseCollectionInfo({
    required this.name,
    required this.recordCount,
    required this.valueBytes,
  });

  final String name;
  final int recordCount;

  /// UTF-8 bytes of record JSON values, excluding keys and database overhead.
  final int valueBytes;
}

class ScriptDatabaseInspection {
  ScriptDatabaseInspection({
    required this.state,
    required Iterable<ScriptDatabaseCollectionInfo> collections,
  }) : collections = List.unmodifiable(collections);

  final ScriptDatabaseState? state;
  final List<ScriptDatabaseCollectionInfo> collections;
}

ScriptDatabaseInspection readScriptDatabaseInspection(
  ScriptDatabaseContext context,
) {
  final database = _openDatabase(context.path, context.keyHex, readOnly: true);
  try {
    database.execute('BEGIN');
    final states = database.select(
      'SELECT * FROM content_source_state WHERE source_id = ?',
      [context.sourceId],
    );
    final collections = database.select(
      '''
      SELECT fields.field_name AS name,
             count(records.item_key) AS record_count,
             coalesce(sum(length(cast(records.value_json AS BLOB))), 0) AS value_bytes
      FROM content_fields fields
      LEFT JOIN content_records records
        ON records.source_id = fields.source_id
       AND records.collection = fields.field_name
      WHERE fields.source_id = ? AND fields.kind = 1
      GROUP BY fields.field_name
      ORDER BY fields.field_name
      ''',
      [context.sourceId],
    );
    return ScriptDatabaseInspection(
      state: states.isEmpty ? null : _state(states.single),
      collections: [
        for (final row in collections)
          ScriptDatabaseCollectionInfo(
            name: row['name'] as String,
            recordCount: row['record_count'] as int,
            valueBytes: row['value_bytes'] as int,
          ),
      ],
    );
  } finally {
    try {
      if (!database.autocommit) database.execute('ROLLBACK');
    } finally {
      database.close();
    }
  }
}

void initializeScriptDatabase(String path, String keyHex) {
  _openDatabase(path, keyHex).close();
}

Map<String, ScriptDatabaseState> readScriptDatabaseStates(
  String path,
  String keyHex,
) {
  final database = _openDatabase(path, keyHex);
  try {
    return {
      for (final row in database.select('SELECT * FROM content_source_state'))
        row['source_id'] as String: _state(row),
    };
  } finally {
    database.close();
  }
}

void removeScriptDatabaseSource(ScriptDatabaseContext context) {
  final database = _openDatabase(context.path, context.keyHex);
  try {
    database.execute('BEGIN IMMEDIATE');
    for (final table in [
      'content_records',
      'content_fields',
      'content_source_state',
    ]) {
      database.execute('DELETE FROM $table WHERE source_id = ?', [
        context.sourceId,
      ]);
    }
    database.execute('COMMIT');
  } finally {
    database.close();
  }
}

class ScriptDatabaseSession {
  ScriptDatabaseSession._(this.context)
    : _database = _openDatabase(context.path, context.keyHex) {
    try {
      if (context.writable) {
        _database.execute('''
          CREATE TEMP TABLE candidate_records (
            collection TEXT NOT NULL,
            item_key TEXT NOT NULL,
            value_json TEXT NOT NULL,
            PRIMARY KEY (collection, item_key)
          ) WITHOUT ROWID;
        ''');
      }
      _database.execute('BEGIN');
      if (context.writable) {
        _baseRevision = _currentRevision();
      }
    } catch (_) {
      _database.close();
      rethrow;
    }
  }

  final ScriptDatabaseContext context;
  final Database _database;
  final Map<String, bool> _replacements = {};
  final Map<String, int> _collectionBytes = {};
  final Map<String, String> _rootValues = {};
  int _stagedBytes = 0;
  bool _replaceRoot = false;
  bool _closed = false;
  int _baseRevision = 0;

  ScriptDatabaseState? get state {
    final rows = _database.select(
      'SELECT * FROM content_source_state WHERE source_id = ?',
      [context.sourceId],
    );
    return rows.isEmpty ? null : _state(rows.single);
  }

  Object? invoke(String operation, Map<String, dynamic> arguments) {
    if (_closed) throw StateError('Content database is closed');
    if (operation == 'snapshot') return snapshot();
    final collection = _name(arguments['collection'], 'collection');
    if (const {'get', 'getMany', 'all'}.contains(operation)) {
      final fields = _database.select(
        'SELECT kind FROM content_fields WHERE source_id = ? AND field_name = ?',
        [context.sourceId, collection],
      );
      if (fields.isNotEmpty && fields.single['kind'] != 1) {
        throw const FormatException('Database collection must contain records');
      }
    }
    switch (operation) {
      case 'get':
        final key = _name(arguments['key'], 'key');
        final rows = _database.select(
          'SELECT value_json FROM content_records '
          'WHERE source_id = ? AND collection = ? AND item_key = ?',
          [context.sourceId, collection, key],
        );
        return {
          'found': rows.isNotEmpty,
          'value': rows.isEmpty
              ? null
              : jsonDecode(rows.single['value_json'] as String),
        };
      case 'getMany':
        final raw = arguments['keys'];
        if (raw is! List) throw const FormatException('Invalid database keys');
        final keys = raw.map((key) => _name(key, 'key')).toSet().toList();
        final result = <String, Object?>{};
        for (
          var offset = 0;
          offset < keys.length;
          offset += _maximumBatchRecords
        ) {
          final batch = keys.sublist(
            offset,
            (offset + _maximumBatchRecords).clamp(0, keys.length),
          );
          final placeholders = List.filled(batch.length, '?').join(',');
          _appendRows(
            result,
            _database.select(
              'SELECT item_key, value_json FROM content_records '
              'WHERE source_id = ? AND collection = ? '
              'AND item_key IN ($placeholders)',
              [context.sourceId, collection, ...batch],
            ),
          );
        }
        return result;
      case 'all':
        final result = <String, Object?>{};
        _appendRows(
          result,
          _database.select(
            'SELECT item_key, value_json FROM content_records '
            'WHERE source_id = ? AND collection = ?',
            [context.sourceId, collection],
          ),
        );
        return result;
      case 'count':
        return _database.select(
          'SELECT count(*) AS total FROM content_records '
          'WHERE source_id = ? AND collection = ?',
          [context.sourceId, collection],
        ).single['total'];
      case 'replaceBegin':
        _beginReplace(collection);
        return null;
      case 'replaceBatch':
        final records = arguments['records'];
        if (records is! Map<String, dynamic> ||
            records.length > _maximumBatchRecords) {
          throw const FormatException('Invalid database replacement batch');
        }
        _appendReplacement(collection, records);
        return null;
      case 'replaceEnd':
        return _endReplace(collection);
      default:
        throw const FormatException('Unknown database operation');
    }
  }

  Map<String, Object?> snapshot() {
    final result = <String, Object?>{};
    for (final row in _database.select(
      'SELECT field_name, kind, value_json FROM content_fields WHERE source_id = ?',
      [context.sourceId],
    )) {
      result[row['field_name'] as String] = row['kind'] == 1
          ? <String, Object?>{}
          : jsonDecode(row['value_json'] as String);
    }
    for (final row in _database.select(
      'SELECT collection, item_key, value_json FROM content_records WHERE source_id = ?',
      [context.sourceId],
    )) {
      (result[row['collection']] as Map<String, Object?>)[row['item_key']
          as String] = jsonDecode(
        row['value_json'] as String,
      );
    }
    return result;
  }

  Object? finish(Object? output) {
    final decoded = context.decode == null ? output : context.decode!(output);
    if (!context.writable || output is Map && output['error'] is String) {
      _database.execute('ROLLBACK');
      return decoded;
    }
    if (output is! Map || output['statistics'] is! Map) {
      throw const FormatException('Database update must return statistics');
    }
    if (output.containsKey('data')) {
      final data = output['data'];
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Database update must return object data');
      }
      _stageRoot(data);
    }
    if ((!_replaceRoot && _replacements.isEmpty) ||
        _replacements.values.any((finished) => !finished)) {
      throw const FormatException(
        'Database update has incomplete replacements',
      );
    }
    final statistics = jsonEncode(output['statistics']);
    if (utf8.encode(statistics).length > 64 * 1024) {
      throw const FormatException('Database statistics exceed the size limit');
    }
    // TEMP rows survive commit, so network work never holds the main write lock.
    _database.execute('COMMIT');
    _database.execute('BEGIN IMMEDIATE');
    if (_currentRevision() != _baseRevision) {
      throw StateError('Source data changed during the update');
    }
    if (_replaceRoot) {
      _database.execute('DELETE FROM content_records WHERE source_id = ?', [
        context.sourceId,
      ]);
      _database.execute('DELETE FROM content_fields WHERE source_id = ?', [
        context.sourceId,
      ]);
    }
    for (final collection in _replacements.keys) {
      _database.execute(
        'DELETE FROM content_records WHERE source_id = ? AND collection = ?',
        [context.sourceId, collection],
      );
      _database.execute(
        'INSERT INTO content_records '
        'SELECT ?, collection, item_key, value_json FROM candidate_records WHERE collection = ?',
        [context.sourceId, collection],
      );
      _database.execute(
        'INSERT INTO content_fields(source_id, field_name, kind, value_json) '
        'VALUES (?, ?, 1, NULL) ON CONFLICT(source_id, field_name) '
        'DO UPDATE SET kind = 1, value_json = NULL',
        [context.sourceId, collection],
      );
    }
    for (final entry in _rootValues.entries) {
      _database.execute(
        'INSERT INTO content_fields(source_id, field_name, kind, value_json) VALUES (?, ?, 0, ?)',
        [context.sourceId, entry.key, entry.value],
      );
    }
    _database.execute(
      'INSERT INTO content_source_state(source_id, revision, updated_at, statistics_json) '
      'VALUES (?, 1, ?, ?) ON CONFLICT(source_id) DO UPDATE SET '
      'revision = revision + 1, updated_at = excluded.updated_at, statistics_json = excluded.statistics_json',
      [context.sourceId, context.updatedAt!.microsecondsSinceEpoch, statistics],
    );
    _database.execute('COMMIT');
    return decoded;
  }

  void _stageRoot(Map<String, dynamic> data) {
    _requireWritable();
    _database.execute('DELETE FROM candidate_records');
    _replacements.clear();
    _collectionBytes.clear();
    _rootValues.clear();
    _stagedBytes = 0;
    _replaceRoot = true;
    for (final entry in data.entries) {
      final name = _name(entry.key, 'field');
      final value = entry.value;
      if (value is Map<String, dynamic>) {
        _beginReplace(name);
        final batch = <String, dynamic>{};
        for (final record in value.entries) {
          batch[record.key] = record.value;
          if (batch.length == _maximumBatchRecords) {
            _appendReplacement(name, batch);
            batch.clear();
          }
        }
        if (batch.isNotEmpty) _appendReplacement(name, batch);
        _endReplace(name);
      } else {
        final json = jsonEncode(value);
        _stagedBytes += utf8.encode(json).length;
        _checkSize();
        _rootValues[name] = json;
      }
    }
  }

  void _beginReplace(String collection) {
    _requireWritable();
    _database.execute('DELETE FROM candidate_records WHERE collection = ?', [
      collection,
    ]);
    _stagedBytes -= _collectionBytes.remove(collection) ?? 0;
    _replacements[collection] = false;
  }

  void _appendReplacement(String collection, Map<String, dynamic> records) {
    _requireWritable();
    if (_replacements[collection] != false) {
      throw const FormatException('Database replacement has not begun');
    }
    final insert = _database.prepare(
      'INSERT INTO candidate_records VALUES (?, ?, ?)',
    );
    try {
      for (final entry in records.entries) {
        final key = _name(entry.key, 'key');
        final json = jsonEncode(entry.value);
        final size = utf8.encode(json).length + utf8.encode(key).length;
        _stagedBytes += size;
        _collectionBytes[collection] =
            (_collectionBytes[collection] ?? 0) + size;
        _checkSize();
        insert.execute([collection, key, json]);
      }
    } finally {
      insert.close();
    }
  }

  Map<String, Object?> _endReplace(String collection) {
    _requireWritable();
    if (_replacements[collection] != false) {
      throw const FormatException('Database replacement has not begun');
    }
    final row = _database
        .select(
          '''
      SELECT
        count(*) AS total,
        coalesce(sum(previous.item_key IS NULL), 0) AS added,
        coalesce(sum(previous.item_key IS NOT NULL AND previous.value_json != candidate.value_json), 0) AS changed
      FROM candidate_records candidate
      LEFT JOIN content_records previous
        ON previous.source_id = ? AND previous.collection = candidate.collection
        AND previous.item_key = candidate.item_key
      WHERE candidate.collection = ?
    ''',
          [context.sourceId, collection],
        )
        .single;
    final removed = _database
        .select(
          '''
      SELECT count(*) AS total FROM content_records previous
      WHERE previous.source_id = ? AND previous.collection = ?
        AND NOT EXISTS (
          SELECT 1 FROM candidate_records candidate
          WHERE candidate.collection = previous.collection AND candidate.item_key = previous.item_key
        )
    ''',
          [context.sourceId, collection],
        )
        .single['total'];
    _replacements[collection] = true;
    return {
      'total': row['total'],
      'added': row['added'],
      'removed': removed,
      'changed': row['changed'],
    };
  }

  void _requireWritable() {
    if (!context.writable) {
      throw StateError('This database invocation is read-only');
    }
  }

  int _currentRevision() {
    final rows = _database.select(
      'SELECT revision FROM content_source_state WHERE source_id = ?',
      [context.sourceId],
    );
    return rows.isEmpty ? 0 : rows.single['revision'] as int;
  }

  void _checkSize() {
    if (_stagedBytes > _maximumDatabaseBytes) {
      throw const FormatException(
        'Subscription database exceeds the storage limit',
      );
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    try {
      if (!_database.autocommit) _database.execute('ROLLBACK');
    } finally {
      _database.close();
    }
  }
}

String _name(Object? value, String field) {
  if (value is! String ||
      value.isEmpty ||
      value.length > 256 ||
      value.contains('\u0000')) {
    throw FormatException('Invalid database $field');
  }
  return value;
}

void _appendRows(Map<String, Object?> result, ResultSet rows) {
  for (final row in rows) {
    result[row['item_key'] as String] = jsonDecode(row['value_json'] as String);
  }
}

ScriptDatabaseState _state(Row row) {
  final statistics = jsonDecode(row['statistics_json'] as String);
  if (statistics is! Map<String, dynamic>) {
    throw const FormatException('Invalid content database statistics');
  }
  return ScriptDatabaseState(
    updatedAt: DateTime.fromMicrosecondsSinceEpoch(
      row['updated_at'] as int,
      isUtc: true,
    ),
    revision: row['revision'] as int,
    statistics: statistics,
  );
}

Database _openDatabase(String path, String keyHex, {bool readOnly = false}) {
  if (!readOnly) File(path).parent.createSync(recursive: true);
  final database = sqlite3.open(
    path,
    mode: readOnly ? OpenMode.readOnly : OpenMode.readWriteCreate,
  );
  try {
    final cipher = database.select('PRAGMA cipher_version');
    if (cipher.isEmpty || cipher.single.values.single is! String) {
      throw const FormatException('Encrypted SQLite is unavailable');
    }
    database.execute('PRAGMA key = "x\'$keyHex\'"');
    database.execute(
      'PRAGMA busy_timeout = 5000; PRAGMA temp_store = MEMORY; PRAGMA cache_size = -8192',
    );
    final version =
        database.select('PRAGMA user_version').single.values.single as int;
    if (version == 0 && !readOnly) {
      database.select('PRAGMA journal_mode = WAL');
      database.execute('''
        BEGIN IMMEDIATE;
        CREATE TABLE content_records (
          source_id TEXT NOT NULL,
          collection TEXT NOT NULL,
          item_key TEXT NOT NULL,
          value_json TEXT NOT NULL,
          PRIMARY KEY (source_id, collection, item_key)
        ) WITHOUT ROWID;
        CREATE TABLE content_fields (
          source_id TEXT NOT NULL,
          field_name TEXT NOT NULL,
          kind INTEGER NOT NULL,
          value_json TEXT,
          PRIMARY KEY (source_id, field_name)
        ) WITHOUT ROWID;
        CREATE TABLE content_source_state (
          source_id TEXT NOT NULL PRIMARY KEY,
          revision INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          statistics_json TEXT NOT NULL
        ) WITHOUT ROWID;
        PRAGMA user_version = 1;
        COMMIT;
      ''');
    } else if (version != 1) {
      throw const FormatException('Unsupported content database version');
    }
    return database;
  } catch (error) {
    database.close();
    if (error is FormatException) rethrow;
    throw const FormatException(
      'Could not open the protected content database',
    );
  }
}
