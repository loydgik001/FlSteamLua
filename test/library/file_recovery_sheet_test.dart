import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:io';

import 'package:fl_steam_lua/core/app_paths.dart';
import 'package:fl_steam_lua/core/settings_store.dart';
import 'package:fl_steam_lua/core/steam_process_actions.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/library/file_recovery.dart';
import 'package:fl_steam_lua/features/library/file_recovery_sheet.dart';
import 'package:fl_steam_lua/features/library/library_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../helpers/prism_test_app.dart';

class _Library extends LibraryService {
  _Library({required super.paths, required super.settings, required this.lua});
  final String lua;
  int restores = 0;

  @override
  Future<List<String>> fileRecoveryRoots(String fileName) async => [lua];

  @override
  SteamProcessActions get processActions => SteamProcessActions(
    isRunning: () async => false,
    start: () async {},
    stop: () async {},
    restart: () async {},
  );

  @override
  Future<void> restoreContentBackup(
    FileRecoveryPreview preview, {
    TaskContext? context,
  }) async {
    await fileRecovery.restore(preview, allowedRoots: [lua], context: context);
    restores++;
  }
}

void main() {
  for (final legacy in [false, true]) {
    testWidgets(
      'file recovery previews and confirms actual restoration, legacy=$legacy',
      (tester) async {
        late Directory temp;
        late SettingsStore settings;
        late _Library library;
        late File target;
        File? backupSource;
        final tasks = TaskCenter();
        await tester.runAsync(() async {
          temp = await Directory.systemTemp.createTemp('file-recovery-ui-');
          final paths = AppPaths(p.join(temp.path, 'app'));
          final lua = await Directory(p.join(temp.path, 'lua')).create();
          settings = SettingsStore(paths);
          library = _Library(paths: paths, settings: settings, lua: lua.path);
          target = await File(p.join(lua.path, '440.lua'))
              .writeAsString('original');
          if (legacy) {
            final backup = File(paths.file('backups/lua/440.lua.123.bak'));
            await backup.parent.create(recursive: true);
            await backup.writeAsString('original');
          } else {
            final captured = await library.fileRecovery.capture(
              target,
              operation: 'luaEdit',
            );
            backupSource = File(captured!);
          }
          await target.writeAsString('current');
        });
        await tester.binding.setSurfaceSize(const Size(1200, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final texts = localizationsFor('en');
        Future<void> waitFor(bool Function() ready) async {
          final deadline = DateTime.now().add(const Duration(seconds: 5));
          while (!ready() && DateTime.now().isBefore(deadline)) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(
            ready(),
            isTrue,
            reason: 'Recovery UI did not finish its pending operation',
          );
          await tester.pump(const Duration(milliseconds: 400));
        }

        try {
          await tester.pumpWidget(
            TestApp(
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: appLocalizationsDelegates,
              theme: appui.buildAppTheme(),
              builder: (_, child) => flapp.StatusManager(
                topOffset: ui.pageToolbarHeight,
                child: child!,
              ),
              home: TestPage(
                child: Builder(
                  builder: (context) => ui.TonalButton(
                    label: 'History',
                    onPressed: () => showFileRecoverySheet(
                      context: context,
                      library: library,
                      tasks: tasks,
                      appId: 440,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('History'));
          await waitFor(() => find.text('440.lua').evaluate().isNotEmpty);
          if (!legacy) {
            await tester.runAsync(() => backupSource!.writeAsString('damaged'));
          }
          await tester.tap(find.text('440.lua'));
          final restore = find.byKey(const ValueKey('restore-content-backup'));
          await waitFor(() {
            final targetRow = find.byKey(
              const ValueKey('file-recovery-target'),
            );
            return targetRow.evaluate().isNotEmpty &&
                tester.widget<ui.DecorationListItem>(targetRow).onPressed !=
                    null;
          });
          if (!legacy) {
            final errorState = find.byKey(
              const ValueKey('file-recovery-preview-error'),
            );
            expect(errorState, findsOneWidget);
            expect(
              tester.widget<flapp.SideSheetHeaderButton>(restore).onPressed,
              isNull,
            );
            expect(find.text(texts.fileOperationFailedHint), findsOneWidget);
            await tester.runAsync(
              () => backupSource!.writeAsString('original'),
            );
            await tester.tap(find.text(texts.retry));
            await waitFor(
              () =>
                  tester
                      .widget<flapp.SideSheetHeaderButton>(restore)
                      .onPressed !=
                  null,
            );
            expect(errorState, findsNothing);

            final invalidTarget = Directory(
              p.join(p.dirname(target.path), 'Disable', '440.lua'),
            );
            await tester.runAsync(() => invalidTarget.create(recursive: true));
            final targetRow = find.byKey(
              const ValueKey('file-recovery-target'),
            );
            await tester.tap(targetRow);
            await tester.pumpAndSettle();
            await tester.tap(find.text(invalidTarget.path));
            await waitFor(
              () => find
                  .text(texts.fileOperationFailedHint)
                  .evaluate()
                  .isNotEmpty,
            );
            expect(
              find.descendant(of: targetRow, matching: find.text(target.path)),
              findsOneWidget,
            );
            expect(errorState, findsNothing);
            await tester.drag(
              find.text(texts.fileOperationFailedHint),
              const Offset(500, 0),
            );
            await tester.pumpAndSettle();
          }
          if (legacy) {
            expect(
              tester.widget<flapp.SideSheetHeaderButton>(restore).onPressed,
              isNull,
            );
            await tester.tap(
              find.byKey(const ValueKey('file-recovery-target')),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text(target.path).last);
            await waitFor(
              () =>
                  tester
                      .widget<flapp.SideSheetHeaderButton>(restore)
                      .onPressed !=
                  null,
            );
          }
          expect(
            tester.widget<flapp.SideSheetHeaderButton>(restore).onPressed,
            isNotNull,
          );
          await tester.tap(restore);
          await tester.pumpAndSettle();
          expect(find.byType(ui.AlertDialog), findsOneWidget);
          expect(await tester.runAsync(target.readAsString), 'current');
          await tester.tap(find.text(texts.cancel));
          await tester.pumpAndSettle();
          expect(library.restores, 0);
          expect(tasks.tasks, isEmpty);

          await tester.tap(restore);
          await tester.pumpAndSettle();
          await tester.tap(find.text(texts.confirm));
          await waitFor(
            () =>
                library.restores == 1 &&
                tasks.tasks.single.status == TaskStatus.succeeded,
          );
          expect(library.restores, 1);
          expect(tasks.tasks.single.status, TaskStatus.succeeded);
          expect(await tester.runAsync(target.readAsString), 'original');
          expect(find.text(texts.fileRecoveryTitle), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          library.dispose();
          settings.dispose();
          tasks.dispose();
          await tester.runAsync(() => temp.delete(recursive: true));
        }
      },
    );
  }
}
