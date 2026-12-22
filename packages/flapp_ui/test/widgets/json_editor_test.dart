import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/feedback.dart';
import 'package:flapp_ui/form_row.dart';
import 'package:flapp_ui/json_editor.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

void main() {
  final texts = testLocalizationsFor('en');

  Future<void> mount(
    WidgetTester tester,
    Object? initial,
    ValueChanged<Object?> onChanged,
  ) async {
    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Object? value = initial;
    await tester.pumpWidget(
      ui.PrismApp(
        theme: ui.ThemeData(),
        locale: const Locale('en'),
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        debugShowCheckedModeBanner: false,
        builder: (context, child) => LayoutBuilder(
          builder: (context, constraints) => ui.ViewScope(
            size: constraints.biggest,
            isMobile: false,
            child: StatusManager(child: child!),
          ),
        ),
        home: TestPage(
          child: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: CommonJsonEditor(
                value: value,
                onChanged: (updated) {
                  setState(() => value = updated);
                  onChanged(updated);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Finder field(String key) => find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(TextFormField),
  );

  Future<void> openEdit(WidgetTester tester, String path) async {
    await tester.tap(find.byKey(ValueKey('json-edit:$path')));
    await tester.pumpAndSettle();
  }

  Future<void> selectType(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('json-field-type')),
        matching: find.byType(TextButton),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(TextButton, texts.save));
    await tester.pumpAndSettle();
  }

  testWidgets('separates rounded groups around nested JSON containers', (
    tester,
  ) async {
    await mount(tester, {
      'first': 'one',
      'second': 2,
      'nested': {'nestedFirst': 'three', 'nestedLast': 4},
      'last': 'five',
    }, (_) {});

    BorderRadius corners(String key) {
      final card = tester.widget<ui.Card>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(ui.Card),
        ),
      );
      return (card.shape! as RoundedSuperellipseBorder).borderRadius.resolve(
        TextDirection.ltr,
      );
    }

    const corner = Radius.circular(ui.AppCorner.listGroup);
    expect(corners('json-add:'), const BorderRadius.all(corner));
    expect(
      corners('json-value:/first'),
      const BorderRadius.vertical(top: corner),
    );
    expect(
      corners('json-value:/second'),
      const BorderRadius.vertical(bottom: corner),
    );
    expect(corners('json-add:/nested'), const BorderRadius.all(corner));
    expect(
      corners('json-value:/nested/nestedFirst'),
      const BorderRadius.vertical(top: corner),
    );
    expect(
      corners('json-value:/nested/nestedLast'),
      const BorderRadius.vertical(bottom: corner),
    );
    expect(corners('json-value:/last'), const BorderRadius.all(corner));

    final first = tester.getRect(
      find.byKey(const ValueKey('json-value:/first')),
    );
    final second = tester.getRect(
      find.byKey(const ValueKey('json-value:/second')),
    );
    final nestedAdd = tester.getRect(
      find.byKey(const ValueKey('json-add:/nested')),
    );
    final nestedFirst = tester.getRect(
      find.byKey(const ValueKey('json-value:/nested/nestedFirst')),
    );
    expect(first.left, second.left);
    expect(first.width, second.width);
    expect(nestedAdd.left, nestedFirst.left);
    expect(nestedAdd.width, nestedFirst.width);
    expect(nestedFirst.left, greaterThan(first.left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps an empty value caret centered and grows with its text', (
    tester,
  ) async {
    await mount(tester, <Object?>[], (_) {});
    await tester.tap(find.byKey(const ValueKey('json-add:')));
    await tester.pumpAndSettle();

    final valueField = find.byKey(const ValueKey('json-field-value:string'));
    final editableFinder = find.descendant(
      of: valueField,
      matching: find.byType(EditableText),
    );
    await tester.tap(editableFinder);
    await tester.pump();
    final editable = tester
        .state<EditableTextState>(editableFinder)
        .renderEditable;
    final row = find.ancestor(of: valueField, matching: find.byType(FormRow));
    final label = find.descendant(of: row, matching: find.text(texts.value));
    final caret = editable.getLocalRectForCaret(const TextPosition(offset: 0));
    expect(
      editable.localToGlobal(caret.center).dy,
      closeTo(tester.getCenter(label).dy, 2),
    );
    expect(editable.size.height, closeTo(editable.preferredLineHeight, 1));

    await tester.enterText(valueField, 'First line\nSecond line');
    await tester.pump();
    expect(editable.size.height, closeTo(editable.preferredLineHeight * 2, 1));
    await save(tester);
    expect(find.byKey(const ValueKey('json-entry-form')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edits strings and finite numbers while retaining unknown data', (
    tester,
  ) async {
    Object? result;
    final initial = <String, Object?>{
      'description': 'Before',
      'counter': 4,
      'future': <String, Object?>{
        'keep': [1, true, null],
      },
    };
    await mount(tester, initial, (value) => result = value);

    await openEdit(tester, '/description');
    expect(find.byKey(const ValueKey('json-field-type')), findsOneWidget);
    await tester.enterText(
      field('json-field-value:string'),
      'After\nWith "quotes" and \\slashes',
    );
    await save(tester);
    expect(result, {
      ...initial,
      'description': 'After\nWith "quotes" and \\slashes',
    });

    await openEdit(tester, '/counter');
    await tester.enterText(field('json-field-value:number'), 'NaN');
    await save(tester);
    expect(find.byKey(const ValueKey('json-entry-form')), findsOneWidget);
    expect((result! as Map<String, Object?>)['counter'], 4);
    await tester.enterText(field('json-field-value:number'), '-2.75');
    await save(tester);
    expect((result! as Map<String, Object?>)['counter'], -2.75);
    expect((result! as Map<String, Object?>)['future'], initial['future']);
    expect(initial['description'], 'Before');
    expect(initial['counter'], 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expands nested objects and toggles booleans without JSON text', (
    tester,
  ) async {
    Object? result;
    await mount(tester, {
      'outer': {
        'flags': {'enabled': false, 'unknown': 7},
      },
    }, (value) => result = value);
    final toggle = find.byKey(
      const ValueKey('json-boolean:/outer/flags/enabled'),
    );
    expect(toggle.hitTestable(), findsNothing);
    await tester.tap(find.text('flags'));
    await tester.pumpAndSettle();
    expect(toggle.hitTestable(), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(result, {
      'outer': {
        'flags': {'enabled': true, 'unknown': 7},
      },
    });
    expect(find.byType(TextFormField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adds typed object fields and blocks replacing another key', (
    tester,
  ) async {
    Object? result;
    await mount(tester, {'keep': 8}, (value) => result = value);
    await tester.tap(find.byKey(const ValueKey('json-add:')));
    await tester.pumpAndSettle();
    await tester.enterText(field('json-field-key'), 'keep');
    await selectType(tester, texts.jsonEditorBoolean);
    await tester.tap(find.byKey(const ValueKey('json-field-boolean')));
    await tester.pumpAndSettle();
    await save(tester);
    expect(result, isNull);
    expect(find.text(texts.jsonEditorDuplicateKey), findsOneWidget);
    await tester.enterText(field('json-field-key'), 'newFlag');
    await save(tester);
    expect(result, {'keep': 8, 'newFlag': true});

    await openEdit(tester, '/newFlag');
    await tester.enterText(field('json-field-key'), 'renamed');
    await save(tester);
    expect(result, {'keep': 8, 'renamed': true});
    await tester.tap(find.byKey(const ValueKey('json-delete:/renamed')));
    await tester.pumpAndSettle();
    expect(result, {'keep': 8});
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'adds array containers, edits nested fields, and deletes elements',
    (tester) async {
      Object? result;
      await mount(tester, <Object?>['original'], (value) => result = value);
      await tester.tap(find.byKey(const ValueKey('json-add:')));
      await tester.pumpAndSettle();
      expect(field('json-field-key'), findsNothing);
      await selectType(tester, texts.jsonEditorObject);
      await save(tester);
      expect(result, ['original', <String, Object?>{}]);

      await tester.tap(find.byKey(const ValueKey('json-add:/1')));
      await tester.pumpAndSettle();
      await tester.enterText(field('json-field-key'), 'nested');
      await tester.enterText(field('json-field-value:string'), 'value');
      await save(tester);
      expect(result, [
        'original',
        {'nested': 'value'},
      ]);
      await tester.tap(find.byKey(const ValueKey('json-delete:/0')));
      await tester.pumpAndSettle();
      expect(result, [
        {'nested': 'value'},
      ]);
      expect(find.byKey(const ValueKey('json-edit:/0/nested')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('changes null, primitive, and array types through selection', (
    tester,
  ) async {
    Object? result = 'unchanged';
    await mount(tester, {'optional': null}, (value) => result = value);
    await openEdit(tester, '/optional');
    await selectType(tester, texts.jsonEditorNumber);
    await tester.enterText(field('json-field-value:number'), '1e3');
    await save(tester);
    expect(result, {'optional': 1000});

    await openEdit(tester, '/optional');
    await selectType(tester, texts.jsonEditorArray);
    await save(tester);
    expect(result, {'optional': <Object?>[]});
    await tester.tap(find.byKey(const ValueKey('json-add:/optional')));
    await tester.pumpAndSettle();
    await selectType(tester, texts.jsonEditorNull);
    await save(tester);
    expect(result, {
      'optional': [null],
    });
    expect(tester.takeException(), isNull);
  });
}
