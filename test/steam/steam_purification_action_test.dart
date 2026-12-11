import 'dart:io';

import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/steam/steam_purification_action.dart';
import 'package:fl_steam_lua/features/steam/steam_purification_service.dart';
import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../helpers/prism_test_app.dart';

class _Purification extends SteamPurificationService {
  _Purification(AppServices services)
    : super(
        kernel: services.kernel,
        cloud: services.cloud,
        library: services.library,
      );

  int starts = 0;

  @override
  Future<SteamPurificationResult> run({TaskContext? context}) async {
    starts++;
    throw StateError('Canceled confirmation must not start purification');
  }

  void showRunning() {
    busy = true;
    message = 'Fixture cleanup stage';
    notifyListeners();
  }
}

class _Services extends AppServices {
  _Services(super.paths) {
    _fixture = _Purification(this);
  }

  _Purification? _fixture;
  _Purification get fixture => _fixture!;

  @override
  SteamPurificationService get steamPurification =>
      _fixture ?? super.steamPurification;

  @override
  void dispose() {
    super.steamPurification.dispose();
    super.dispose();
  }
}

void main() {
  testWidgets(
    'cancel keeps files untouched and both entries share busy state',
    (tester) async {
      late Directory directory;
      late _Services services;
      await tester.runAsync(() async {
        final root = await Directory(
          p.join(
            Directory.current.path,
            '.temp',
            'steam-purification',
            'action-tests',
          ),
        ).create(recursive: true);
        directory = await root.createTemp();
        services = _Services(AppPaths(p.join(directory.path, 'app')));
        await services.paths.initialize();
        await services.applicationLog.close();
        await services.settings.set(
          'steamPath',
          p.join(directory.path, 'Steam'),
        );
      });
      tester.view.physicalSize = const Size(1100, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final texts = localizationsFor('en');
      Finder row(String key) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(ui.DecorationListItem),
      );
      try {
        await tester.pumpWidget(
          TestApp(
            home: TestPage(
              child: Column(
                children: [
                  ui.generateSection(
                    items: [
                      SteamPurificationRow(
                        key: const ValueKey('client-entry'),
                        services: services,
                      ),
                      SteamPurificationRow(
                        key: const ValueKey('setup-entry'),
                        services: services,
                        actionBuilder: (context, onPressed, busy) => ui.Card(
                          onPressed: onPressed,
                          child: Text(context.l10n.steamPurificationStart),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(row('client-entry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(ui.AlertDialog), findsOneWidget);
        expect(services.fixture.starts, 0);
        expect(services.tasks.tasks, isEmpty);
        await tester.tap(find.text(texts.cancel));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(services.fixture.starts, 0);
        expect(services.tasks.tasks, isEmpty);
        expect(
          tester.widget<ui.DecorationListItem>(row('client-entry')).onPressed,
          isNotNull,
        );
        services.fixture.showRunning();
        await tester.pump();
        expect(
          tester.widget<ui.DecorationListItem>(row('client-entry')).onPressed,
          isNull,
        );
        expect(
          tester
              .widget<ui.Card>(
                find.descendant(
                  of: find.byKey(const ValueKey('setup-entry')),
                  matching: find.byType(ui.Card),
                ),
              )
              .onPressed,
          isNull,
        );
        expect(find.text(services.fixture.message), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await services.shutdown();
          services.dispose();
          await directory.delete(recursive: true);
        });
      }
    },
  );
}
