import 'dart:async';
import 'dart:io';

import 'package:fl_steam_lua/app/app_services.dart';
import 'package:fl_steam_lua/app/kernel_setup_sheet.dart';
import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/kernel/kernel_setup_service.dart';
import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../helpers/prism_test_app.dart';

class _FailingBackend implements KernelSetupBackend {
  @override
  Future<KernelSetupSnapshot> inspect() async {
    throw const FormatException('Fixture plugin inspection failed');
  }

  @override
  Future<void> perform(KernelSetupStep step, {TaskContext? context}) async {
    throw StateError('Setup must not run');
  }
}

class _ObservedSetup extends KernelSetupService {
  _ObservedSetup() : super.withBackend(_FailingBackend());

  final refreshCompleted = Completer<void>();

  @override
  Future<void> refresh() async {
    try {
      await super.refresh();
    } finally {
      refreshCompleted.complete();
    }
  }
}

class _SheetServices extends AppServices {
  _SheetServices(super.paths) {
    super.kernelSetup.dispose();
  }

  @override
  _ObservedSetup get kernelSetup => _setup;
  late final _setup = _ObservedSetup();
}

void main() {
  testWidgets(
    'valid Steam directory remains available after component inspection fails',
    (tester) async {
      late Directory directory;
      late Directory steam;
      late _SheetServices services;
      await tester.runAsync(() async {
        final root = await Directory(
          p.join(Directory.current.path, '.temp', 'kernel-setup-sheet-test'),
        ).create(recursive: true);
        directory = await root.createTemp();
        services = _SheetServices(AppPaths(p.join(directory.path, 'app')));
        await services.paths.initialize();
        steam = await Directory(p.join(directory.path, 'Steam')).create();
        await File(p.join(steam.path, 'steam.exe')).writeAsString('fixture');
        await services.settings.set('steamPath', steam.path);
      });
      tester.view.physicalSize = const Size(1000, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            TestApp(
              builder: (_, child) => flapp.StatusManager(child: child!),
              home: KernelSetupSheet(services: services),
            ),
          );
          await services.kernelSetup.refreshCompleted.future.timeout(
            const Duration(seconds: 10),
          );
        });
        await tester.pump();

        final steamEntry = find.byKey(const ValueKey('kernel-setup-steam'));
        expect(find.text(localizationsFor('en').setupSteam), findsOneWidget);
        expect(
          tester
              .widget<ui.Card>(
                find.descendant(of: steamEntry, matching: find.byType(ui.Card)),
              )
              .onPressed,
          isNotNull,
        );
        final all = find.byKey(const ValueKey('kernel-setup-all'));
        expect(tester.widget<ui.TonalButton>(all).onPressed, isNotNull);
        final hint = find.ancestor(of: all, matching: find.byType(ui.Tooltip));
        expect(tester.widget<ui.Tooltip>(hint).message, isEmpty);
        final refresh = find.byWidgetPredicate(
          (widget) =>
              widget is flapp.SideSheetHeaderButton &&
              widget.tooltip == localizationsFor('en').refresh,
        );
        expect(
          tester.widget<flapp.SideSheetHeaderButton>(refresh).onPressed,
          isNotNull,
        );
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await services.shutdown();
          await services.applicationLog.close();
          services.dispose();
          await directory.delete(recursive: true);
        });
      }
    },
  );
}
