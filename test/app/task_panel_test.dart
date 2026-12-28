import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';

import 'dart:async';
import 'dart:ui' show ImageByteFormat;

import 'package:fl_steam_lua/app/task_panel.dart';
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/patching/goldberg_game_info_service.dart';
import 'package:fl_steam_lua/features/patching/goldberg_generation_session.dart';
import 'package:fl_steam_lua/features/patching/goldberg_generation_sheet.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerScrollEvent;
import 'package:flutter/rendering.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/prism_test_app.dart';

void main() {
  for (final sidebar in [false, true]) {
    testWidgets(
      'task layout sidebar=$sidebar cancels and opens completed output',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(760, 560);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final tasks = TaskCenter();
        addTearDown(tasks.dispose);
        final running = tasks.begin('Active transfer', actionId: 'transfer-1');
        running.reportProgress('Receiving files', .25);
        final output = tasks.begin('Ready download');
        output.setOutputPath(r'C:\Downloads\ready.zip');
        tasks.complete(output);
        TaskProgress? opened;
        TaskProgress? cancelled;
        await tester.pumpWidget(
          TestApp(
            textScale: 1.5,
            theme: appui.buildAppTheme(modalBackdropBlur: true),
            home: Builder(
              builder: (context) => TestPage(
                child: TextButton(
                  onPressed: () => showTaskPanel(
                    context: context,
                    tasks: tasks,
                    sidebar: sidebar,
                    onTaskPressed: (task) => opened = task,
                    onCancelTask: (task) => cancelled = task,
                  ),
                  child: const Text('open tasks'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open tasks'));
        await tester.pumpAndSettle();
        expect(
          find.byType(ui.SideSheet),
          sidebar ? findsOneWidget : findsNothing,
        );
        expect(find.byType(flapp.ModalBackdrop), findsOneWidget);
        final cancel = find.descendant(
          of: find.byKey(ValueKey(running.task.id)),
          matching: find.byWidgetPredicate(
            (widget) => widget is ui.IconButton && widget.tooltip == 'Cancel',
          ),
        );
        await tester.tap(cancel);
        await tester.pumpAndSettle();
        expect(cancelled, same(running.task));
        expect(running.isCancelled, isTrue);
        expect(tasks.runningCount, 1);
        expect(tester.widget<ui.IconButton>(cancel).onPressed, isNull);
        await tester.tap(find.text('Ready download'));
        await tester.pumpAndSettle();
        expect(opened, same(output.task));
        expect(find.byType(TaskPanel), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'the last expanded task survives insertion and clears with completed tasks',
    (tester) async {
      final tasks = TaskCenter();
      addTearDown(tasks.dispose);
      final oldest = tasks.begin('Oldest transfer', actionId: 'oldest');
      final logs = List.generate(30, (index) => 'Transferred file $index');
      for (final log in logs) {
        oldest.log(log);
      }
      tasks.complete(oldest);
      for (var index = 0; index < 15; index++) {
        tasks.complete(tasks.begin('Transfer $index', actionId: '$index'));
      }
      await tester.pumpWidget(
        TestApp(
          home: Builder(
            builder: (context) => TestPage(
              child: TextButton(
                onPressed: () => showTaskPanel(context: context, tasks: tasks),
                child: const Text('open tasks'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open tasks'));
      await tester.pumpAndSettle();
      final list = find.descendant(
        of: find.byType(TaskPanel),
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(list.first).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      final originalExtent = position.maxScrollExtent;
      final card = find.byKey(ValueKey(oldest.task.id));
      await tester.tap(
        find.descendant(of: card, matching: find.text('Show logs')),
      );
      await tester.pumpAndSettle();
      expect(position.maxScrollExtent, greaterThan(originalExtent));
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      final logText = find.text(logs.join('\n'));
      expect(logText, findsOneWidget);
      final logViewport = find.byKey(ValueKey('task-logs-${oldest.task.id}'));
      expect(
        tester.getBottomRight(logViewport).dy,
        lessThanOrEqualTo(tester.getBottomRight(list.first).dy),
      );
      final latest = tasks.begin('Latest transfer');
      latest.reportProgress('Receiving files', .5);
      await tester.pumpAndSettle();
      expect(logText, findsOneWidget);
      tasks.clearCompleted();
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(find.text('Latest transfer'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final sidebar in [false, true]) {
    testWidgets('clear completed tasks animate out with sidebar=$sidebar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 650);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tasks = TaskCenter();
      addTearDown(tasks.dispose);
      final oldest = tasks.begin('Oldest completed task');
      tasks.complete(oldest);
      final newest = tasks.begin('Newest completed task');
      tasks.complete(newest);
      final running = tasks.begin('Current transfer')
        ..reportProgress('Receiving files', .25);

      await tester.pumpWidget(
        TestApp(
          home: Builder(
            builder: (context) => TestPage(
              child: TextButton(
                onPressed: () => showTaskPanel(
                  context: context,
                  tasks: tasks,
                  sidebar: sidebar,
                ),
                child: const Text('open tasks'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open tasks'));
      await tester.pumpAndSettle();

      final oldestCard = find.byKey(ValueKey(oldest.task.id));
      final newestCard = find.byKey(ValueKey(newest.task.id));
      final fullHeight = tester.getSize(oldestCard).height;
      tasks.clearCompleted();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      final oldestSlide = tester.widget<SlideTransition>(
        find.descendant(of: oldestCard, matching: find.byType(SlideTransition)),
      );
      final newestSlide = tester.widget<SlideTransition>(
        find.descendant(of: newestCard, matching: find.byType(SlideTransition)),
      );
      expect(oldestSlide.position.value.dx, greaterThan(0));
      expect(newestSlide.position.value.dx, closeTo(0, .001));
      expect(tester.getSize(newestCard).height, closeTo(fullHeight, .01));

      await tester.pump(const Duration(milliseconds: 45));
      await tester.pump(const Duration(milliseconds: 105));
      expect(oldestCard, findsOneWidget);
      expect(newestCard, findsOneWidget);
      expect(tester.getSize(oldestCard).height, lessThan(fullHeight));
      final slide = tester.widget<SlideTransition>(
        find.descendant(of: newestCard, matching: find.byType(SlideTransition)),
      );
      expect(slide.position.value.dx, greaterThan(0));
      expect(find.text('Current transfer'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(oldestCard, findsNothing);
      expect(newestCard, findsNothing);
      expect(find.text('Current transfer'), findsOneWidget);
      expect(tasks.tasks, contains(running.task));
      expect(tester.takeException(), isNull);
    });
  }

  for (final sidebar in [false, true]) {
    testWidgets(
      'expanded logs cap their height and scroll independently with sidebar=$sidebar',
      (tester) async {
        tester.view.physicalSize = const Size(1100, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final tasks = TaskCenter();
        addTearDown(tasks.dispose);
        final short = tasks.begin('Short task')..log('A short log');
        tasks.complete(short);
        final long = tasks.begin('Long task');
        for (var index = 0; index < 120; index++) {
          long.log('Transferred file $index');
        }
        tasks.complete(long);
        await tester.pumpWidget(
          TestApp(
            home: Builder(
              builder: (context) => TestPage(
                child: TextButton(
                  onPressed: () => showTaskPanel(
                    context: context,
                    tasks: tasks,
                    sidebar: sidebar,
                  ),
                  child: const Text('open tasks'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open tasks'));
        await tester.pumpAndSettle();
        final outer = tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: find.byType(TaskPanel),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            )
            .position;
        for (final task in [short, long]) {
          final card = find.byKey(ValueKey(task.task.id));
          await tester.tap(
            find.descendant(of: card, matching: find.text('Show logs')),
          );
          await tester.pumpAndSettle();
        }
        final shortViewport = find.byKey(
          ValueKey('task-logs-${short.task.id}'),
        );
        final viewport = find.byKey(ValueKey('task-logs-${long.task.id}'));
        final inner = tester
            .state<ScrollableState>(
              find.descendant(of: viewport, matching: find.byType(Scrollable)),
            )
            .position;
        expect(tester.getSize(shortViewport).height, lessThan(400));
        expect(tester.getSize(viewport).height, closeTo(400, .01));
        expect(inner.maxScrollExtent, greaterThan(0));
        final outerOffset = outer.pixels;
        await tester.sendEventToBinding(
          PointerScrollEvent(
            position: tester.getCenter(viewport),
            scrollDelta: const Offset(0, 160),
          ),
        );
        await tester.pumpAndSettle();
        expect(inner.pixels, greaterThan(0));
        expect(outer.pixels, closeTo(outerOffset, .01));
        tester.view.physicalSize = const Size(1100, 600);
        await tester.pumpAndSettle();
        expect(tester.getSize(viewport).height, closeTo(300, .01));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'stacked tasks swipe away completed records in either direction',
    (tester) async {
      final tasks = TaskCenter();
      addTearDown(tasks.dispose);
      final finished = [
        tasks.begin('Success'),
        tasks.begin('Failure'),
        tasks.begin('Cancelled'),
      ];
      tasks.complete(finished[0]);
      tasks.fail(finished[1], StateError('Interrupted'));
      tasks.cancelManual(finished[2]);
      final running = tasks.begin('Active download')
        ..reportProgress('Downloading', .25);
      await tester.pumpWidget(
        TestApp(
          home: Builder(
            builder: (context) => TestPage(
              child: TextButton(
                onPressed: () => showTaskPanel(context: context, tasks: tasks),
                child: const Text('open tasks'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open tasks'));
      await tester.pumpAndSettle();
      for (final (index, task) in finished.indexed) {
        await tester.drag(
          find.byKey(ValueKey(task.task.id)),
          Offset(index.isEven ? 320 : -320, 0),
        );
        await tester.pumpAndSettle();
        expect(tasks.tasks, isNot(contains(task.task)));
        expect(tasks.tasks, contains(running.task));
      }
      expect(tasks.runningCount, 1);
      expect(running.isCancelled, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('swiped task cards paint beyond their resting bounds', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 650);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final tasks = TaskCenter();
    addTearDown(tasks.dispose);
    final task = tasks.begin('Finished transfer');
    tasks.complete(task);
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      TestApp(
        theme: appui.buildAppTheme(seedColor: const Color(0xff0000ff)),
        home: RepaintBoundary(
          key: boundaryKey,
          child: ColoredBox(
            color: const Color(0xff000000),
            child: TaskPanel(tasks: tasks),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final item = find.byKey(ValueKey(task.task.id));
    final card = find
        .descendant(of: item, matching: find.byType(ui.Card))
        .first;
    final before = tester.getRect(card);
    final gesture = await tester.startGesture(tester.getCenter(card));
    await gesture.moveBy(const Offset(24, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();

    final brightPixels = await tester.runAsync(() async {
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      try {
        final bytes = (await image.toByteData(
          format: ImageByteFormat.rawRgba,
        ))!;
        var count = 0;
        for (
          var y = before.top.ceil() + 8;
          y < before.bottom.floor() - 12;
          y++
        ) {
          for (var x = before.right.ceil() + 4; x < 896; x++) {
            final offset = (y * image.width + x) * 4;
            if (bytes.getUint8(offset) > 220 &&
                bytes.getUint8(offset + 1) > 220 &&
                bytes.getUint8(offset + 2) > 220) {
              count++;
            }
          }
        }
        return count;
      } finally {
        image.dispose();
      }
    });
    expect(brightPixels, greaterThan(50));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrolled task cards do not paint above the top fade', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 650);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final tasks = TaskCenter();
    addTearDown(tasks.dispose);
    for (var index = 0; index < 10; index++) {
      tasks.complete(tasks.begin('Finished task $index'));
    }
    final task = tasks.begin('Scrolled task');
    for (var index = 0; index < 80; index++) {
      task.log('Log line $index');
    }
    tasks.complete(task);
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      TestApp(
        theme: appui.buildAppTheme(seedColor: const Color(0xff0000ff)),
        home: RepaintBoundary(
          key: boundaryKey,
          child: ColoredBox(
            color: const Color(0xff000000),
            child: TaskPanel(tasks: tasks),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show logs'));
    await tester.pumpAndSettle();
    final list = find
        .descendant(
          of: find.byType(TaskPanel),
          matching: find.byType(Scrollable),
        )
        .first;
    tester.state<ScrollableState>(list).position.jumpTo(240);
    await tester.pumpAndSettle();

    final pixelCounts = await tester.runAsync(() async {
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      try {
        final bytes = (await image.toByteData(
          format: ImageByteFormat.rawRgba,
        ))!;
        int brightPixels(int top, int bottom) {
          var count = 0;
          for (var y = top; y < bottom; y++) {
            for (var x = 430; x < 600; x++) {
              final offset = (y * image.width + x) * 4;
              if (bytes.getUint8(offset) > 220 &&
                  bytes.getUint8(offset + 1) > 220 &&
                  bytes.getUint8(offset + 2) > 220) {
                count++;
              }
            }
          }
          return count;
        }

        return (
          aboveFade: brightPixels(0, 20),
          belowFade: brightPixels(80, 110),
        );
      } finally {
        image.dispose();
      }
    });
    expect(pixelCounts!.aboveFade, 0);
    expect(pixelCounts.belowFade, greaterThan(50));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'running tasks rebound after a swipe and cancel only from their card',
    (tester) async {
      final tasks = TaskCenter();
      addTearDown(tasks.dispose);
      final running = tasks.begin('Active download')
        ..reportProgress('Downloading', .25);
      var cancellations = 0;
      await tester.pumpWidget(
        TestApp(
          home: Builder(
            builder: (context) => TestPage(
              child: TextButton(
                onPressed: () => showTaskPanel(
                  context: context,
                  tasks: tasks,
                  onCancelTask: (_) => cancellations++,
                ),
                child: const Text('open tasks'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open tasks'));
      await tester.pumpAndSettle();
      final item = find.byKey(ValueKey(running.task.id));
      final card = find
          .descendant(of: item, matching: find.byType(ui.Card))
          .first;
      final before = tester.getRect(card);
      for (final distance in [220.0, -220.0]) {
        final gesture = await tester.startGesture(tester.getCenter(card));
        await gesture.moveBy(const Offset(24, 0));
        await tester.pump();
        await gesture.moveBy(Offset(distance, 0));
        await tester.pump();
        expect(tester.getRect(card).left, isNot(before.left));
        await gesture.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 240));
        expect((tester.getRect(card).left - before.left).sign, -distance.sign);
        expect(tester.getRect(card).width, lessThan(before.width));
        await tester.pumpAndSettle();
        expect(tester.getRect(card), before);
        expect(tasks.tasks, contains(running.task));
        expect(running.isCancelled, isFalse);
        expect(cancellations, 0);
      }
      final cancel = find.descendant(
        of: item,
        matching: find.byWidgetPredicate(
          (widget) => widget is ui.IconButton && widget.tooltip == 'Cancel',
        ),
      );
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(running.isCancelled, isTrue);
      expect(cancellations, 1);
      expect(tester.takeException(), isNull);
    },
  );

  for (final taskCount in [0, 20]) {
    testWidgets(
      'desktop backdrop closes a stacked task center with $taskCount tasks',
      (tester) async {
        final tasks = TaskCenter();
        addTearDown(tasks.dispose);
        for (var index = 0; index < taskCount; index++) {
          tasks.complete(tasks.begin('Task $index'));
        }
        await tester.pumpWidget(
          TestApp(
            theme: appui
                .buildAppTheme(modalBackdropBlur: true)
                .copyWith(platform: TargetPlatform.windows),
            home: Builder(
              builder: (context) => TestPage(
                child: TextButton(
                  onPressed: () =>
                      showTaskPanel(context: context, tasks: tasks),
                  child: const Text('open tasks'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open tasks'));
        await tester.pumpAndSettle();
        await tester.tapAt(
          const Offset(80, 240),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(find.byType(TaskPanel), findsNothing);
        expect(tasks.tasks, hasLength(taskCount));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('the modal blur setting updates an open task center', (
    tester,
  ) async {
    final tasks = TaskCenter();
    final blur = ValueNotifier(true);
    addTearDown(tasks.dispose);
    addTearDown(blur.dispose);
    tasks.complete(tasks.begin('Finished download'));
    await tester.pumpWidget(
      ValueListenableBuilder<bool>(
        valueListenable: blur,
        builder: (context, value, _) => TestApp(
          theme: appui.buildAppTheme(modalBackdropBlur: value),
          home: Builder(
            builder: (context) => TestPage(
              child: TextButton(
                onPressed: () => showTaskPanel(context: context, tasks: tasks),
                child: const Text('open tasks'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open tasks'));
    await tester.pumpAndSettle();
    expect(find.byType(flapp.ModalBackdrop), findsOneWidget);
    blur.value = false;
    await tester.pumpAndSettle();
    expect(find.byType(flapp.ModalBackdrop), findsNothing);
    expect(find.byType(TaskPanel), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.byType(TaskPanel), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the task stack opens the front card and reveals its last task', (
    tester,
  ) async {
    final tasks = TaskCenter();
    addTearDown(tasks.dispose);
    for (var i = 0; i < 20; i++) {
      final task = tasks.begin('Transfer $i', actionId: '$i');
      tasks.complete(task, message: 'Complete');
    }
    TaskProgress? opened;
    await tester.pumpWidget(
      TestApp(
        home: Builder(
          builder: (context) => TestPage(
            child: Center(
              child: TextButton(
                onPressed: () => showTaskPanel(
                  context: context,
                  tasks: tasks,
                  onTaskPressed: (task) => opened = task,
                ),
                child: const Text('open tasks'),
              ),
            ),
          ),
        ),
      ),
    );

    Future<void> open() async {
      await tester.tap(find.text('open tasks'));
      await tester.pumpAndSettle();
      expect(find.byType(ui.SideSheet), findsNothing);
    }

    await open();
    final list = find.descendant(
      of: find.byType(TaskPanel),
      matching: find.byType(Scrollable),
    );
    final viewport = tester.getRect(list);
    final cards = find.descendant(
      of: find.byType(TaskPanel),
      matching: find.byType(ui.Card),
    );
    Rect bounds(Finder card) =>
        Rect.fromPoints(tester.getTopLeft(card), tester.getBottomRight(card));
    final width = bounds(cards.first).width;
    var index = 0;
    while (bounds(cards.at(index)).bottom <= bounds(cards.at(index + 1)).top) {
      index++;
    }
    final front = bounds(cards.at(index));
    final back = bounds(cards.at(index + 1));
    expect(back.width, lessThan(front.width));
    final overlap = front.intersect(back);
    expect(overlap.height, greaterThan(0));
    await tester.tapAt(overlap.center);
    await tester.pumpAndSettle();
    expect(opened, same(tasks.tasks[index]));

    await open();
    final position = tester.state<ScrollableState>(list).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    final last = bounds(cards.last);
    expect(last.bottom, lessThanOrEqualTo(viewport.bottom));
    expect(last.width, closeTo(width, .01));
    await tester.tap(find.text('Transfer 0'));
    await tester.pumpAndSettle();
    expect(opened, same(tasks.tasks.last));
    await open();
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.byType(TaskPanel), findsNothing);
  });

  for (final interrupted in [TaskStatus.failed, TaskStatus.cancelled]) {
    testWidgets('interrupted $interrupted download retries in the same card', (
      tester,
    ) async {
      final tasks = TaskCenter();
      addTearDown(tasks.dispose);
      final resumed = Completer<void>();
      var attempts = 0;
      var opened = 0;
      await expectLater(
        tasks.run('Steam client fixture', (task) async {
          attempts++;
          task.setOutputPath(r'C:\Downloads\steam-client\fixture');
          task.reportProgress('Download fixture', .42);
          if (attempts == 1) {
            if (interrupted == TaskStatus.cancelled) {
              throw const TaskCancelled();
            }
            throw StateError('Interrupted fixture');
          }
          await resumed.future;
        }, retryable: true),
        throwsA(
          interrupted == TaskStatus.cancelled
              ? isA<TaskCancelled>()
              : isA<StateError>(),
        ),
      );
      final original = tasks.tasks.single;
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme(seedColor: const Color(0xff0000ff)),
          home: TaskPanel(tasks: tasks, onTaskPressed: (_) => opened++),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('42%'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Retry'), findsNothing);
      expect(attempts, 2);
      expect(opened, 0);
      expect(tasks.tasks.single, same(original));
      expect(original.status, TaskStatus.running);
      expect(find.text('42%'), findsOneWidget);
      resumed.complete();
      await tester.pumpAndSettle();
      expect(original.status, TaskStatus.succeeded);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('ordinary failed tasks do not offer retry', (tester) async {
    final tasks = TaskCenter();
    addTearDown(tasks.dispose);
    final task = tasks.begin('Ordinary fixture');
    tasks.fail(task, StateError('Fixture failed'));
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        home: TaskPanel(tasks: tasks),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('completed task shows its full result summary', (tester) async {
    final tasks = TaskCenter();
    addTearDown(tasks.dispose);
    const summary =
        'Fixture source\n'
        'Depot keys: 300 total, 12 added, 5 removed, 3 changed\n'
        'App tokens: 80 total, 7 added, 2 removed, 1 changed\n'
        'Skipped invalid entries: 0 depot keys, 13 app tokens';
    await tasks.run('Update fixture', (task) async {
      task.setResultSummary(summary);
      task.report('Update complete', 1);
    });
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(seedColor: const Color(0xff0000ff)),
        home: TaskPanel(tasks: tasks),
      ),
    );
    await tester.pumpAndSettle();
    final text = tester.widget<Text>(find.text(summary));
    expect(text.maxLines, isNull);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    expect(find.text('Update complete'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'generation task reopens running progress and the retained completed report',
    (tester) async {
      final tasks = TaskCenter();
      addTearDown(tasks.dispose);
      final gate = Completer<GoldbergGenerationReport>();
      var calls = 0;
      final session = GoldbergGenerationSession.start(
        tasks: tasks,
        title: 'Generate fixture',
        appId: 440,
        generate: (context) {
          calls++;
          context.reportProgress('Fetching definitions', .35);
          return gate.future;
        },
      );
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme(seedColor: const Color(0xff0000ff)),
          home: Builder(
            builder: (context) => TestPage(
              child: TextButton(
                onPressed: () => showTaskPanel(context: context, tasks: tasks),
                child: const Text('open tasks'),
              ),
            ),
          ),
        ),
      );

      Future<void> openGeneration() async {
        await tester.tap(find.text('open tasks'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Generate fixture'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump(const Duration(milliseconds: 400));
      }

      await openGeneration();
      final sheet = tester.widget<GoldbergGenerationSheet>(
        find.byType(GoldbergGenerationSheet),
      );
      expect(sheet.result, same(session.result));
      expect(sheet.task, same(session.task));
      expect(find.text('Fetching definitions'), findsOneWidget);
      expect(find.text('35%'), findsOneWidget);
      final sheetContext = tester.element(find.byType(GoldbergGenerationSheet));
      Navigator.of(sheetContext).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tasks.runningCount, 1);
      expect(session.task.cancellationRequested, isFalse);
      gate.complete(
        const GoldbergGenerationReport(
          GoldbergGameInfoResult(
            files: {},
            assets: {},
            parts: [
              GoldbergInfoPart(
                GoldbergInfoKind.application,
                GoldbergInfoStatus.complete,
                1,
              ),
            ],
          ),
          1,
        ),
      );
      await session.result;
      await tester.pumpAndSettle();
      await openGeneration();
      await tester.pumpAndSettle();
      final reopened = tester.widget<GoldbergGenerationSheet>(
        find.byType(GoldbergGenerationSheet),
      );
      expect(reopened.result, same(session.result));
      expect(reopened.task, same(session.task));
      expect(
        find.byKey(const ValueKey('goldberg-generation-application')),
        findsOneWidget,
      );
      final row = find.byKey(const ValueKey('goldberg-generation-application'));
      final bounds = tester.getRect(row);
      for (final label in ['1 entries', 'Retrieved']) {
        final text = find.descendant(of: row, matching: find.text(label));
        expect(text, findsOneWidget);
        final textBounds = tester.getRect(text);
        expect(bounds.contains(textBounds.topLeft), isTrue);
        expect(bounds.contains(textBounds.bottomRight), isTrue);
        expect(
          tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
          isFalse,
        );
      }
      expect(tasks.tasks, hasLength(1));
      expect(calls, 1);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('LAN task opens its session from the task panel', (tester) async {
    final tasks = TaskCenter();
    tasks.begin('Transfer fixture', actionId: 'session-1');
    TaskProgress? opened;
    await tester.pumpWidget(
      TestApp(
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: appui.buildAppTheme(seedColor: const Color(0xff0000ff)),
        home: Builder(
          builder: (context) => TestPage(
            child: Center(
              child: TextButton(
                onPressed: () => showTaskPanel(
                  context: context,
                  tasks: tasks,
                  onTaskPressed: (task) => opened = task,
                ),
                child: const Text('open tasks'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open tasks'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Transfer fixture'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(opened?.actionId, 'session-1');
    tasks.dispose();
  });

  testWidgets(
    'completed download keeps a full progress bar and opens its output',
    (tester) async {
      final tasks = TaskCenter();
      final context = tasks.begin('Download fixture');
      context.setOutputPath(r'C:\Downloads\fixture.zip');
      tasks.complete(context);
      TaskProgress? opened;
      await tester.pumpWidget(
        TestApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          theme: appui.buildAppTheme(seedColor: const Color(0xff0000ff)),
          home: Builder(
            builder: (context) => TestPage(
              child: Center(
                child: TextButton(
                  onPressed: () => showTaskPanel(
                    context: context,
                    tasks: tasks,
                    onTaskPressed: (task) => opened = task,
                  ),
                  child: const Text('open tasks'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open tasks'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final progress = tester.widget<ui.LinearProgressIndicator>(
        find.byKey(ValueKey('task-progress-${context.task.id}')),
      );
      expect(progress.value, 1);
      expect(find.text('100%'), findsOneWidget);
      await tester.tap(find.text('Download fixture'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(opened?.outputPath, r'C:\Downloads\fixture.zip');
      tasks.dispose();
    },
  );
}
