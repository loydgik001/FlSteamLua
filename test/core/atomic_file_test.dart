import 'dart:convert';
import 'dart:io';

import 'package:fl_steam_lua/core/atomic_file.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('flsteamlua-atomic-');
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  Future<List<File>> temporaryFiles() async => root
      .list(recursive: true, followLinks: false)
      .where((entity) => entity is File && entity.path.endsWith('.tmp'))
      .cast<File>()
      .toList();

  test('writes bytes through a sibling and replaces existing data', () async {
    final file = File(p.join(root.path, 'nested', 'data.bin'));

    await writeBytesAtomic(file, [1, 2, 3]);
    expect(await file.readAsBytes(), [1, 2, 3]);

    await writeBytesAtomic(file, [4, 5]);
    expect(await file.readAsBytes(), [4, 5]);
    expect(await temporaryFiles(), isEmpty);
  });

  test('encodes strings and JSON atomically', () async {
    final text = File(p.join(root.path, 'text.txt'));
    final json = File(p.join(root.path, 'data.json'));

    await writeStringAtomic(text, '中文\n');
    expect(await text.readAsString(encoding: utf8), '中文\n');

    await writeJsonAtomic(json, {
      'name': '中文',
      'value': 2,
    }, encoder: const JsonEncoder.withIndent('  '));
    final content = await json.readAsString(encoding: utf8);
    expect(content, contains('\n'));
    expect(jsonDecode(content), {'name': '中文', 'value': 2});
    expect(await temporaryFiles(), isEmpty);
  });

  test('failed replacement removes its temporary file', () async {
    final target = Directory(p.join(root.path, 'target'));
    await target.create();

    await expectLater(
      writeBytesAtomic(File(target.path), [1, 2, 3]),
      throwsA(isA<FileSystemException>()),
    );

    expect(await target.exists(), isTrue);
    expect(await temporaryFiles(), isEmpty);
  });

  test('validator can stop replacement before commit', () async {
    final file = File(p.join(root.path, 'validated.txt'));
    await file.writeAsString('before');
    var checks = 0;

    await expectLater(
      writeBytesAtomic(
        file,
        [1, 2, 3],
        validateTarget: (_) async {
          checks++;
          if (checks == 2) throw StateError('changed before commit');
        },
      ),
      throwsStateError,
    );

    expect(checks, 2);
    expect(await file.readAsString(), 'before');
    expect(await temporaryFiles(), isEmpty);
  });
}
