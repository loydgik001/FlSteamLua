import 'package:fl_steam_lua/app/presentation/license_page.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/prism_ui.dart';

import '../helpers/prism_test_app.dart';

void main() {
  setUpAll(() {
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks([
        'aaa-test-package',
      ], 'Copyright 2024 Example Authors.\n\nLicensed under MIT.');
      yield LicenseEntryWithLineBreaks([
        'aaa-test-package',
      ], 'Copyright 2025 Example Authors.\n\nLicensed under Apache-2.0.');
      yield LicenseEntryWithLineBreaks(
        ['aab-large-package'],
        [
          'Copyright 2026 Large Package.',
          for (var index = 0; index < 600; index++)
            'Paragraph $index ${'license text ' * 8}',
        ].join('\n\n'),
      );
    });
  });

  Future<void> render(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('zh'),
        builder: (_, child) => flapp.StatusManager(child: child!),
        home: const AppLicensePage(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('license catalog opens collapsed package notices', (
    tester,
  ) async {
    await render(tester);
    final row = find.byKey(const ValueKey('license-package:aaa-test-package'));
    expect(row, findsOneWidget);
    expect(find.text('2 份许可声明'), findsOneWidget);

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('aaa-test-package'), findsOneWidget);
    expect(find.text('2 份许可声明'), findsOneWidget);
    final sections = tester.widgetList<flapp.CollapsibleSection>(
      find.byType(flapp.CollapsibleSection),
    );
    expect(sections, hasLength(2));
    expect(sections.every((section) => !section.initiallyExpanded), isTrue);
  });

  testWidgets('large license notice uses lazy paragraphs', (tester) async {
    await render(tester);
    final row = find.byKey(const ValueKey('license-package:aab-large-package'));
    expect(row, findsOneWidget);
    expect(find.text('1 份许可声明'), findsOneWidget);

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('aab-large-package'), findsOneWidget);
    expect(find.byType(SelectionArea), findsOneWidget);
    expect(find.textContaining('Paragraph 0 '), findsOneWidget);
  });
}
