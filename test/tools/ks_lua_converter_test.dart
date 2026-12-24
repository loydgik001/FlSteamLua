import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/manifests/manifest_script_runner.dart';
import 'package:fl_steam_lua/features/tools/conversion_inputs.dart';
import 'package:fl_steam_lua/features/tools/ks_lua_converter.dart';
import 'package:fl_steam_lua/features/tools/lua_vdf_converter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late String source;
  late Map<String, dynamic> vectors;

  setUpAll(() async {
    if (Platform.environment['FLUTTER_QJS_NEXT_LIBRARY'] == null) {
      for (final mode in ['Release', 'Debug', 'Profile']) {
        final file = File(
          'build/windows/x64/runner/$mode/flutter_qjs_next_plugin.dll',
        );
        if (file.existsSync()) {
          DynamicLibrary.open(file.absolute.path);
          break;
        }
      }
    }
    source = await File('assets/manifest_sources/keysteam.js').readAsString();
    vectors = jsonDecode(
      await File('test/content_sources/fixtures/keysteam_inner_vectors.json')
          .readAsString(),
    ) as Map<String, dynamic>;
  });
  setUp(
    () async => temp = await Directory.systemTemp.createTemp('ks-converter-'),
  );
  tearDown(() async => temp.delete(recursive: true));

  KsLuaConverter converter() =>
      KsLuaConverter(assetLoader: (_) async => source);

  Future<String> unwrapFixture(
    Map<Object?, Object?> vector, {
    String? downloadUrl,
  }) async {
    return await const QuickJsManifestRunner().invoke(
      script: '''$source
        test = async function(ctx) {
          return await ksContent(ctx, ksBytes(ctx.params.envelope), ctx.params.url);
        };
      ''',
      function: 'test',
      params: {
        'envelope': vector['envelopeBase64'],
        'url': downloadUrl ?? vectors['downloadUrl'],
      },
      request: (_) async =>
          throw StateError('No network in fixture conversion'),
      log: (_) => fail('No content logging in fixture conversion'),
    ) as String;
  }

  Future<File> write(String relative, String content) async {
    final file = File(p.join(temp.path, relative));
    await file.parent.create(recursive: true);
    return file.writeAsString(content, encoding: utf8);
  }

  test('local conversion uses the JS codec and preserves BOM, content and subfolders', () async {
    final mixed = vectors['mixed'] as Map<Object?, Object?>;
    final input = await write(
      'in/nested/fixture.ks',
      await unwrapFixture(mixed),
    );
    final output = p.join(temp.path, 'out');
    final results = await converter().convertFiles(
      await resolveConversionInputs(
        [p.join(temp.path, 'in')],
        extensions: {'.ks'},
      ),
      outputDirectory: output,
    );
    expect(results.single.succeeded, isTrue);
    expect(results.single.output, p.join(output, 'nested', 'fixture.lua'));
    expect(
      await File(results.single.output!).readAsBytes(),
      utf8.encode(mixed['expectedLua'] as String),
    );
    expect((await input.readAsString()).contains('shiki~'), isTrue);
  });

  group('shikii local conversion', () {
    late Map<String, dynamic> fixtures;

    setUpAll(() async {
      fixtures = jsonDecode(
        await File('test/content_sources/fixtures/keysteam_shikii_vectors.json')
            .readAsString(encoding: utf8),
      ) as Map<String, dynamic>;
    });

    Future<String> unwrap(Map<Object?, Object?> vector) =>
        unwrapFixture(vector, downloadUrl: fixtures['downloadUrl'] as String);

    test('converts mixed formats through the bundled JS codec', () async {
      final vector = fixtures['mixed'] as Map<Object?, Object?>;
      final content = await unwrap(vector);
      final input = await write('new.ks', content);
      final results = await converter().convertFiles([
        ConversionInput(path: input.path, relativePath: 'new.ks'),
      ], outputDirectory: p.join(temp.path, 'out'));

      expect(results.single.succeeded, isTrue);
      expect(
        await File(results.single.output!).readAsBytes(),
        utf8.encode(vector['expectedLua'] as String),
      );
      expect(await input.readAsBytes(), utf8.encode(content));
    });

    test(
      'invalid bindings and envelopes preserve source and old output',
      () async {
        final invalid = [
          ...fixtures['invalidBindings'] as List,
          ...fixtures['invalid'] as List,
        ];
        for (var index = 0; index < invalid.length; index++) {
          final vector = invalid[index] as Map<Object?, Object?>;
          final content = await unwrap(vector);
          final input = await write('bad-$index.ks', content);
          final output = await write('out/bad-$index.lua', 'existing Lua');
          final results = await converter().convertFiles(
            [ConversionInput(path: input.path, relativePath: 'bad-$index.ks')],
            outputDirectory: p.join(temp.path, 'out'),
            overwrite: true,
            deleteSource: true,
          );

          expect(
            results.single.succeeded,
            isFalse,
            reason: vector['name'] as String,
          );
          expect(
            results.single.output,
            isNull,
            reason: vector['name'] as String,
          );
          expect(
            results.single.errorCode,
            'invalid_content',
            reason: vector['name'] as String,
          );
          expect(await input.readAsBytes(), utf8.encode(content));
          expect(await output.readAsString(), 'existing Lua');
          final error = results.single.error ?? '';
          for (final prefix in ['shiki~', 'shikii~', 'shikiii~']) {
            expect(
              error,
              isNot(contains(prefix)),
              reason: vector['name'] as String,
            );
          }
          for (final secret in fixtures['syntheticSecrets'] as List) {
            expect(
              error,
              isNot(contains(secret as String)),
              reason: vector['name'] as String,
            );
          }
        }
      },
    );

    test(
      'preserves unknown prefix examples outside target parameters',
      () async {
        final vector = fixtures['nonParameters'] as Map<Object?, Object?>;
        final input = await write('examples.ks', await unwrap(vector));
        final results = await converter().convertFiles([
          ConversionInput(path: input.path, relativePath: 'examples.ks'),
        ], outputDirectory: p.join(temp.path, 'out'));

        expect(results.single.succeeded, isTrue);
        expect(
          await File(results.single.output!).readAsBytes(),
          utf8.encode(vector['expectedLua'] as String),
        );
      },
    );
  });

  test('GCM conversion preserves mixed protocols and publishes no failed partial result', () async {
    final fixtures = jsonDecode(
      await File(
        'test/content_sources/fixtures/keysteam_shiki_gcm_vectors.json',
      ).readAsString(encoding: utf8),
    ) as Map<String, dynamic>;
    final vector = fixtures['mixed'] as Map<Object?, Object?>;
    final content = await unwrapFixture(
      vector,
      downloadUrl: fixtures['downloadUrl'] as String,
    );
    final input = await write('gcm/mixed.ks', content);
    final outputDirectory = p.join(temp.path, 'out');
    final results = await converter().convertFiles([
      ConversionInput(path: input.path, relativePath: 'gcm/mixed.ks'),
    ], outputDirectory: outputDirectory);

    expect(results.single.succeeded, isTrue);
    expect(
      await File(results.single.output!).readAsBytes(),
      utf8.encode(vector['expectedLua'] as String),
    );
    expect(await input.readAsBytes(), utf8.encode(content));

    for (final (index, invalid) in (fixtures['invalid'] as List).indexed) {
      final failed = invalid as Map<Object?, Object?>;
      final failedContent = await unwrapFixture(
        failed,
        downloadUrl: fixtures['downloadUrl'] as String,
      );
      final failedInput = await write('bad-$index.ks', failedContent);
      final oldOutput = await write('out/bad-$index.lua', 'existing Lua');
      final failedResults = await converter().convertFiles(
        [
          ConversionInput(
            path: failedInput.path,
            relativePath: 'bad-$index.ks',
          ),
        ],
        outputDirectory: outputDirectory,
        overwrite: true,
        deleteSource: true,
      );

      expect(
        failedResults.single.errorCode,
        'invalid_content',
        reason: failed['name'] as String,
      );
      expect(failedResults.single.output, isNull);
      expect(await failedInput.readAsBytes(), utf8.encode(failedContent));
      expect(await oldOutput.readAsString(), 'existing Lua');
      final error = failedResults.single.error ?? '';
      expect(error, isNot(contains('shiki~')));
      for (final secret in fixtures['syntheticSecrets'] as List) {
        expect(error, isNot(contains(secret as String)));
      }
    }
  });

  test(
    'invalid local inputs fail per file and do not create partial output',
    () async {
      final invalid = await write(
        'bad.ks',
        await unwrapFixture(
          (vectors['tampered'] as List).first as Map<Object?, Object?>,
        ),
      );
      final comment = await write(
        'comment.ks',
        '-- addappid(10)\nlocal example = "addappid(1)"',
      );
      final binary = await write('binary.ks', 'KSL5\u0003\u0000addappid(1)');
      final valid = await write('valid.ks', 'addappid(42)\r\n');
      final results = await converter().convertFiles(
        await resolveConversionInputs(
          [invalid.path, comment.path, binary.path, valid.path],
          extensions: {'.ks'},
        ),
        outputDirectory: p.join(temp.path, 'out'),
      );
      expect(results.map((result) => result.succeeded), [
        false,
        false,
        false,
        true,
      ]);
      expect(
        results
            .take(3)
            .every((result) => result.errorCode == 'invalid_content'),
        isTrue,
      );
      expect(await File(p.join(temp.path, 'out', 'bad.lua')).exists(), isFalse);
      expect(
        await File(results.last.output!).readAsString(),
        'addappid(42)\r\n',
      );
      expect(results.first.error, isNot(contains('shiki~')));
    },
  );

  test(
    'defaults preserve an existing output and reject non-KS input',
    () async {
      final input = await write('fixture.ks', 'addappid(1)');
      final original = await write('fixture.lua', 'keep existing bytes');
      final results = await converter().convertFiles([
        ConversionInput(path: input.path, relativePath: 'fixture.ks'),
        ConversionInput(path: original.path, relativePath: 'fixture.lua'),
      ], outputDirectory: temp.path);
      expect(results.map((result) => result.errorCode), [
        'output_exists',
        'invalid_content',
      ]);
      expect(await original.readAsString(), 'keep existing bytes');
      expect(await input.exists(), isTrue);
    },
  );

  test(
    'forced overwrite publishes complete Lua before deleting the source KS',
    () async {
      final mixed = vectors['mixed'] as Map<Object?, Object?>;
      final input = await write('fixture.KS', await unwrapFixture(mixed));
      final previous = await write('out/fixture.lua', 'old Lua bytes');
      final results = await converter().convertFiles(
        [ConversionInput(path: input.path, relativePath: 'fixture.KS')],
        outputDirectory: p.join(temp.path, 'out'),
        overwrite: true,
        deleteSource: true,
      );
      expect(results.single.succeeded, isTrue);
      expect(results.single.output, p.normalize(previous.path));
      expect(
        await previous.readAsBytes(),
        utf8.encode(mixed['expectedLua'] as String),
      );
      expect(await input.exists(), isFalse);
      expect(
        (await previous.parent.list().toList()).map(
          (file) => p.basename(file.path),
        ),
        ['fixture.lua'],
      );
    },
  );

  test('authentication failure preserves old output and source despite both switches', () async {
    final content = await unwrapFixture(
      (vectors['tampered'] as List).first as Map<Object?, Object?>,
    );
    final input = await write('fixture.ks', content);
    final previous = await write('out/fixture.lua', 'old Lua bytes');
    final results = await converter().convertFiles(
      [ConversionInput(path: input.path, relativePath: 'fixture.ks')],
      outputDirectory: p.join(temp.path, 'out'),
      overwrite: true,
      deleteSource: true,
    );
    expect(results.single.errorCode, 'invalid_content');
    expect(results.single.output, isNull);
    expect(await previous.readAsString(), 'old Lua bytes');
    expect(await input.readAsString(), content);
  });

  test(
    'a failed publish keeps the source and cleans up the temporary file',
    () async {
      final input = await write('fixture.ks', 'addappid(1)');
      final targetDirectory = Directory(
        p.join(temp.path, 'out', 'fixture.lua'),
      );
      await targetDirectory.create(recursive: true);
      final sentinel = await write('out/fixture.lua/keep.txt', 'keep');
      final results = await converter().convertFiles(
        [ConversionInput(path: input.path, relativePath: 'fixture.ks')],
        outputDirectory: p.join(temp.path, 'out'),
        overwrite: true,
        deleteSource: true,
      );
      expect(results.single.succeeded, isFalse);
      expect(results.single.output, isNull);
      expect(await sentinel.readAsString(), 'keep');
      expect(await input.readAsString(), 'addappid(1)');
      expect(
        (await targetDirectory.parent.list().toList()).map(
          (file) => p.basename(file.path),
        ),
        ['fixture.lua'],
      );
    },
  );

  test('cancellation stops before processing the next input', () async {
    final first = await write('one.ks', 'addappid(1)');
    final second = await write('two.ks', 'addappid(2)');
    final progress = TaskProgress('fixture', 'fixture');
    final completed = <ConversionResult>[];
    final task = TaskContext(progress, () {
      if (progress.progress == 0.5) progress.cancellationRequested = true;
    });
    await expectLater(
      converter().convertFiles(
        await resolveConversionInputs(
          [first.path, second.path],
          extensions: {'.ks'},
        ),
        outputDirectory: p.join(temp.path, 'out'),
        task: task,
        deleteSource: true,
        onResult: completed.add,
      ),
      throwsA(isA<TaskCancelled>()),
    );
    expect(await File(p.join(temp.path, 'out', 'one.lua')).exists(), isTrue);
    expect(await File(p.join(temp.path, 'out', 'two.lua')).exists(), isFalse);
    expect(await first.exists(), isFalse);
    expect(await second.readAsString(), 'addappid(2)');
    expect(completed.map((result) => p.basename(result.source)), ['one.ks']);
  });

  test(
    'source deletion failure reports the completed output separately',
    () async {
      final input = await write('readonly.ks', 'addappid(1)');
      expect((await Process.run('attrib.exe', ['+R', input.path])).exitCode, 0);
      try {
        final results = await converter().convertFiles(
          [ConversionInput(path: input.path, relativePath: 'readonly.ks')],
          outputDirectory: p.join(temp.path, 'out'),
          deleteSource: true,
        );
        expect(results.single.errorCode, 'source_delete_failed');
        expect(results.single.output, p.join(temp.path, 'out', 'readonly.lua'));
        expect(
          await File(results.single.output!).readAsString(),
          'addappid(1)',
        );
        expect(await input.readAsString(), 'addappid(1)');
      } finally {
        await Process.run('attrib.exe', ['-R', input.path]);
      }
    },
    skip: !Platform.isWindows,
  );

  test(
    'Lua/VDF mixed folder conversion retains paths and reports collisions',
    () async {
      await write('in/nested/42.lua', 'addappid(42)\naddappid(43,1,"KEY")\n');
      final vdf = LuaVdfConverter().luaToVdf('addappid(51,1,"OTHER")\n', 50);
      await write('in/50.vdf', vdf);
      final output = p.join(temp.path, 'out');
      final inputs = await resolveConversionInputs(
        [p.join(temp.path, 'in')],
        extensions: {'.lua', '.vdf', '.acf'},
      );
      final completed = <ConversionResult>[];
      final results = await LuaVdfConverter().convertInputs(
        inputs,
        outputDirectory: output,
        onResult: completed.add,
      );
      expect(completed, results);
      expect(results.every((result) => result.succeeded), isTrue);
      expect(await File(p.join(output, 'nested', '42.vdf')).exists(), isTrue);
      expect(
        await File(p.join(output, '50.lua')).readAsString(),
        contains('addappid(51, 1, "OTHER")'),
      );
      final repeated = await LuaVdfConverter().convertInputs(
        inputs,
        outputDirectory: output,
      );
      expect(
        repeated.every((result) => result.errorCode == 'output_exists'),
        isTrue,
      );
    },
  );
}
