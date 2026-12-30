import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/script_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory directory;
  late String path;
  const key =
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
  final firstTime = DateTime.utc(2026, 12, 1);
  final secondTime = DateTime.utc(2026, 12, 2);

  ScriptDatabaseContext context(String source, {DateTime? updatedAt}) =>
      ScriptDatabaseContext(
        path: path,
        keyHex: key,
        sourceId: source,
        updatedAt: updatedAt,
      );

  Map<String, Object?> replace(
    ScriptDatabaseSession session,
    String collection,
    Map<String, dynamic> data,
  ) {
    session.invoke('replaceBegin', {'collection': collection});
    session.invoke('replaceBatch', {'collection': collection, 'records': data});
    return session.invoke('replaceEnd', {'collection': collection})
        as Map<String, Object?>;
  }

  void publish(String source, Map<String, dynamic> data) {
    final session = context(source, updatedAt: firstTime).open();
    try {
      session.finish({'data': data, 'statistics': <String, Object?>{}});
    } finally {
      session.close();
    }
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('script-database-');
    path = '${directory.path}/content.sqlite';
    initializeScriptDatabase(path, key);
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test(
    'inspection isolates committed statistics and includes empty collections',
    () {
      const secretKey = 'private-key-中文';
      const secretValue = 'private-value-中文🚀';
      publish('first', {
        'items': {'old': 'old'},
      });
      final writer = context('first', updatedAt: secondTime).open();
      try {
        writer.finish({
          'data': {
            'items': {secretKey: secretValue, 'other': '另一个值'},
            'empty': <String, dynamic>{},
            'label': 'Not a collection',
          },
          'statistics': {
            'items': {'total': 2},
          },
        });
      } finally {
        writer.close();
      }
      publish('second', {
        'items': {secretKey: 'Another source'},
        'empty': {'second-only': 'Another record'},
        'second-only': <String, dynamic>{},
      });

      final inspection = readScriptDatabaseInspection(context('first'));
      expect(inspection.state!.revision, 2);
      expect(inspection.state!.updatedAt, secondTime);
      expect(inspection.state!.statistics, {
        'items': {'total': 2},
      });
      expect(inspection.collections.map((collection) => collection.name), [
        'empty',
        'items',
      ]);
      final empty = inspection.collections.first;
      expect(empty.recordCount, 0);
      expect(empty.valueBytes, 0);
      final items = inspection.collections.last;
      expect(items.recordCount, 2);
      expect(
        items.valueBytes,
        utf8.encode(jsonEncode(secretValue)).length +
            utf8.encode(jsonEncode('另一个值')).length,
      );
      final visible = jsonEncode([
        for (final collection in inspection.collections)
          {
            'name': collection.name,
            'records': collection.recordCount,
            'valueBytes': collection.valueBytes,
          },
      ]);
      expect(visible, isNot(contains(secretKey)));
      expect(visible, isNot(contains(secretValue)));
      final second = readScriptDatabaseInspection(context('second'));
      expect(second.state!.revision, 1);
      expect(second.state!.updatedAt, firstTime);
      expect(
        second.collections
            .singleWhere((collection) => collection.name == 'empty')
            .recordCount,
        1,
      );

      final missing = '${directory.path}/missing.sqlite';
      expect(
        () => readScriptDatabaseInspection(
          ScriptDatabaseContext(path: missing, keyHex: key, sourceId: 'first'),
        ),
        throwsA(isA<SqliteException>()),
      );
      expect(File(missing).existsSync(), isFalse);
    },
  );

  test(
    'encrypted indexed reads preserve source isolation and opaque snapshots',
    () async {
      publish('first', {
        'items': {
          '10': '18446744073709551615',
          '11': null,
          '__proto__': {'safe': true},
        },
        'revision': 7,
        'labels': ['one', 'two'],
      });
      publish('second', {
        'items': {'10': 'different'},
      });
      final reader = context('first').open();
      try {
        expect(
          reader.invoke('getMany', {
            'collection': 'items',
            'keys': ['10', '99'],
          }),
          {'10': '18446744073709551615'},
        );
        expect(reader.invoke('get', {'collection': 'items', 'key': '11'}), {
          'found': true,
          'value': null,
        });
        expect(reader.invoke('get', {'collection': 'items', 'key': '99'}), {
          'found': false,
          'value': null,
        });
        expect(reader.snapshot(), {
          'items': {
            '10': '18446744073709551615',
            '11': null,
            '__proto__': {'safe': true},
          },
          'revision': 7,
          'labels': ['one', 'two'],
        });
        expect(() => replace(reader, 'items', {'10': 'bad'}), throwsStateError);
      } finally {
        reader.close();
      }
      final bytes = await File(path)
          .openRead(0, 16)
          .expand((chunk) => chunk)
          .toList();
      expect(String.fromCharCodes(bytes), isNot('SQLite format 3\u0000'));
      final plain = sqlite3.open(path);
      try {
        expect(
          () => plain.select('SELECT count(*) FROM sqlite_master'),
          throwsA(isA<SqliteException>()),
        );
      } finally {
        plain.close();
      }
      expect(
        () => ScriptDatabaseContext(
          path: path,
          keyHex: 'f' * 64,
          sourceId: 'first',
        ).open(),
        throwsFormatException,
      );
    },
  );

  test(
    'staged replacements and metadata publish atomically with stable readers',
    () {
      publish('source', {
        'items': {'10': 'old', '11': 'remove'},
      });
      final reader = context('source').open();
      final writer = context('source', updatedAt: secondTime).open();
      try {
        expect(reader.state!.updatedAt, firstTime);
        publish('unrelated', {
          'items': {'99': 'independent'},
        });
        final changes = replace(writer, 'items', {'10': 'new', '12': 'added'});
        expect(changes, {'total': 2, 'added': 1, 'removed': 1, 'changed': 1});
        expect(writer.invoke('get', {'collection': 'items', 'key': '10'}), {
          'found': true,
          'value': 'old',
        });
        expect(reader.invoke('get', {'collection': 'items', 'key': '10'}), {
          'found': true,
          'value': 'old',
        });
        writer.finish({
          'statistics': {'items': changes},
        });
        expect(reader.state!.updatedAt, firstTime);
        expect(reader.invoke('get', {'collection': 'items', 'key': '10'}), {
          'found': true,
          'value': 'old',
        });
      } finally {
        writer.close();
        reader.close();
      }
      final latest = context('source').open();
      try {
        expect(latest.invoke('all', {'collection': 'items'}), {
          '10': 'new',
          '12': 'added',
        });
        expect(latest.state!.updatedAt, secondTime);
        expect(latest.state!.revision, 2);
        expect(latest.state!.statistics['items'], {
          'total': 2,
          'added': 1,
          'removed': 1,
          'changed': 1,
        });
      } finally {
        latest.close();
      }
    },
  );

  test(
    'script failure and result validation retain committed data and metadata',
    () {
      publish('source', {
        'items': {'10': 'old'},
      });
      final failed = context('source', updatedAt: secondTime).open();
      try {
        replace(failed, 'items', {'10': 'uncommitted'});
        expect(failed.finish({'error': 'fixture failure'}), {
          'error': 'fixture failure',
        });
      } finally {
        failed.close();
        failed.close();
      }
      final invalid = ScriptDatabaseContext(
        path: path,
        keyHex: key,
        sourceId: 'source',
        updatedAt: secondTime,
        decode: (_) => throw const FormatException('fixture invalid result'),
      ).open();
      try {
        replace(invalid, 'items', {'10': 'also uncommitted'});
        expect(
          () => invalid.finish({'statistics': <String, Object?>{}}),
          throwsFormatException,
        );
      } finally {
        invalid.close();
      }
      final reader = context('source').open();
      try {
        expect(reader.invoke('get', {'collection': 'items', 'key': '10'}), {
          'found': true,
          'value': 'old',
        });
        expect(reader.state!.updatedAt, firstTime);
        expect(reader.state!.revision, 1);
      } finally {
        reader.close();
      }
    },
  );
}
