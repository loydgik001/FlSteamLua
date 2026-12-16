import 'dart:async';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/live_activities.dart';
import 'package:fl_steam_lua/app/presentation/task_activity.dart';
import 'package:fl_steam_lua/app/task_activity_registry.dart';
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/core/task_center.dart';
import 'package:fl_steam_lua/features/tasks/progress_task_activity.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_ui/icons/icons.dart' as icons;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../helpers/prism_test_app.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('window_manager');

  setUp(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      return switch (call.method) {
        'isAlwaysOnTop' || 'isMaximized' || 'isFullScreen' => false,
        _ => null,
      };
    });
  });
  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  List<ComponentActivity> components() => [
    for (final (id, title, glyph) in [
      ('kernel', 'Kernel', flapp.AppGlyphs.memory),
      ('cloud', 'Cloud plugin', flapp.AppGlyphs.cloudSync),
      ('steam', 'Steam', flapp.AppGlyphs.devices),
    ])
      ComponentActivity(
        id: id,
        title: title,
        description: 'Enabled',
        tooltip: title,
        color: const Color(0xff008800),
        actionLabel: 'Open',
        onAction: null,
        glyph: glyph,
      ),
  ];

  Finder card(String id) => find.byWidgetPredicate(
    (widget) => widget is flapp.LiveActivityCard && widget.key == ValueKey(id),
  );

  bool front(WidgetTester tester, String id) => !tester
      .widget<ExcludeFocus>(
        find.byWidgetPredicate(
          (widget) => widget is ExcludeFocus && widget.key == ValueKey(id),
        ),
      )
      .excluding;

  const capsule = ValueKey('live-activity-capsule');

  testWidgets(
    'expanded tasks keep their slots and the capsule follows the newest overflow',
    (tester) async {
      final tasks = TaskCenter();
      addTearDown(tasks.dispose);
      TaskProgress? cancelled;
      await tester.pumpWidget(
        TestApp(
          theme: appui
              .buildAppTheme(modalBackdropBlur: true)
              .copyWith(platform: TargetPlatform.windows),
          home: TestPage(
            child: Column(
              children: [
                appui.WindowHeader(
                  actions: const [SizedBox(width: 32)],
                  leading: LiveActivityBar(
                    registry: applicationTaskActivities,
                    components: components(),
                    expandedCount: 4,
                    tasks: tasks,
                    onCancelTask: (task) => cancelled = task,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final first = tasks.begin(
        'Game download',
        activity: ProgressTaskActivity.download,
      );
      first.reportProgress('Downloading game', .1);
      await tester.pump();
      expect(find.byKey(ValueKey('expanded-${first.task.id}')), findsOneWidget);

      final second = tasks.begin(
        'Plugin download',
        activity: ProgressTaskActivity.download,
      );
      second.reportProgress('Downloading plugin', .2);
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(capsule),
          matching: find.text('Plugin download'),
        ),
        findsOneWidget,
      );
      final third = tasks.begin(
        'Kernel update',
        activity: ProgressTaskActivity.update,
      );
      third.reportProgress('Updating kernel', .3);
      final ordinary = tasks.begin('Page query');
      tasks.complete(ordinary);
      await tester.pump();
      expect(find.byKey(ValueKey('expanded-${first.task.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('expanded-${second.task.id}')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(capsule),
          matching: find.text('Kernel update'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(capsule));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byType(flapp.LiveActivityDeck), findsOneWidget);
      expect(find.byType(flapp.ModalBackdrop), findsOneWidget);
      expect(front(tester, third.task.id), isTrue);
      expect(
        tester
            .widget<flapp.LiveActivityDeck>(find.byType(flapp.LiveActivityDeck))
            .cards,
        hasLength(6),
      );
      expect(find.text('Page query'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 100));
      final fourth = tasks.begin(
        'Cloud backup',
        activity: ProgressTaskActivity.backup,
      );
      fourth.reportProgress('Backing up files', .4);
      await tester.pumpAndSettle();
      expect(front(tester, second.task.id), isTrue);

      tasks.complete(first);
      await tester.pumpAndSettle();
      expect(front(tester, second.task.id), isTrue);
      expect(
        find.byKey(ValueKey('expanded-${second.task.id}')),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: card(second.task.id),
          matching: find.widgetWithText(ui.FilledButton, 'Cancel'),
        ),
      );
      await tester.pumpAndSettle();
      expect(cancelled, same(second.task));
      expect(second.isCancelled, isTrue);
      tasks.cancelManual(second);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<flapp.LiveActivityDeck>(find.byType(flapp.LiveActivityDeck))
            .cards
            .map((card) => card.key),
        isNot(contains(ValueKey(second.task.id))),
      );
      expect(tasks.tasks, contains(second.task));
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  testWidgets(
    'a registered business activity updates its hero without changing the task framework',
    (tester) async {
      final tasks = TaskCenter();
      addTearDown(tasks.dispose);
      final registry = TaskActivityRegistry([
        ...applicationTaskActivities.presenters,
        const _BusinessActivityPresenter(),
      ]);
      TaskProgress? cancelled;
      await tester.pumpWidget(
        TestApp(
          theme: appui.buildAppTheme().copyWith(
            platform: TargetPlatform.windows,
          ),
          home: TestPage(
            child: Column(
              children: [
                appui.WindowHeader(
                  actions: const [SizedBox(width: 32)],
                  leading: LiveActivityBar(
                    registry: registry,
                    components: components(),
                    expandedCount: 0,
                    tasks: tasks,
                    onCancelTask: (task) => cancelled = task,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final download = tasks.begin(
        'Background download',
        activity: ProgressTaskActivity.download,
      );
      download.reportProgress('Downloading fixture', .25);
      final activity = _BusinessActivity();
      final business = tasks.begin('Business export', activity: activity);
      business.report('Reading fixture');
      await tester.pump();
      await tester.tap(find.byKey(capsule));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      final hero = find.byKey(const ValueKey('business-activity-hero'));
      final originalHero = tester.element(hero);
      final originalCard = tester.getRect(card(business.task.id));
      expect(
        find.text('Business hero: Reading source').hitTestable(),
        findsOneWidget,
      );
      expect(
        tester
            .widget<flapp.LiveActivityDeck>(find.byType(flapp.LiveActivityDeck))
            .cards,
        hasLength(5),
      );

      activity.step = 'Writing folder';
      business.report('Saving fixture', .75);
      await tester.pump();
      expect(find.text('Business hero: Reading source'), findsNothing);
      expect(
        find.text('Business hero: Writing folder').hitTestable(),
        findsOneWidget,
      );
      expect(find.text('Saving fixture').hitTestable(), findsOneWidget);
      expect(tester.element(hero), same(originalHero));
      expect(tester.getRect(card(business.task.id)), originalCard);

      await tester.tap(
        find
            .descendant(
              of: card(business.task.id),
              matching: find.widgetWithText(ui.FilledButton, 'Cancel'),
            )
            .hitTestable(),
      );
      await tester.pump();
      expect(cancelled, same(business.task));
      expect(business.isCancelled, isTrue);
      expect(business.task.status, TaskStatus.running);
      expect(
        tester.widget<flapp.LiveActivityCard>(card(business.task.id)).onAction,
        isNull,
      );

      tasks.cancelManual(business);
      await tester.pumpAndSettle();
      expect(card(business.task.id), findsNothing);
      expect(tasks.activities, [download.task]);
      expect(business.task.status, TaskStatus.cancelled);
      expect(tasks.tasks, contains(business.task));
      expect(
        find
            .descendant(
              of: card(download.task.id),
              matching: find.text('Background download'),
            )
            .hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      tasks.complete(download);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
  );

  testWidgets(
    'the title bar fits a small window and closes its deck when removed',
    (tester) async {
      tester.view.physicalSize = const Size(420, 560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final visible = ValueNotifier(true);
      final count = ValueNotifier(0);
      final tasks = TaskCenter();
      addTearDown(visible.dispose);
      addTearDown(count.dispose);
      addTearDown(tasks.dispose);
      await tester.pumpWidget(
        TestApp(
          textScale: 1.5,
          theme: appui.buildAppTheme().copyWith(
            platform: TargetPlatform.windows,
          ),
          home: TestPage(
            child: Column(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: visible,
                  builder: (context, show, _) => show
                      ? ValueListenableBuilder<int>(
                          valueListenable: count,
                          builder: (context, value, _) => appui.WindowHeader(
                            actions: const [SizedBox(width: 32)],
                            leading: LiveActivityBar(
                              registry: applicationTaskActivities,
                              components: components(),
                              expandedCount: value,
                              tasks: tasks,
                            ),
                          ),
                        )
                      : const SizedBox(height: 32),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('caption-kernel-status-icon')),
        findsNothing,
      );
      final task = tasks.begin(
        'Kernel update',
        activity: ProgressTaskActivity.update,
      );
      task.reportProgress('Downloading', .6);
      count.value = 8;
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(capsule));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byType(flapp.LiveActivityDeck), findsOneWidget);
      expect(front(tester, task.task.id), isTrue);
      visible.value = false;
      await tester.pump();
      task.reportProgress('Downloading', .9);
      await tester.pumpAndSettle();
      expect(find.byType(flapp.LiveActivityDeck), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  test('only marked running work enters activities and retries rejoin in start order', () async {
    final tasks = TaskCenter();
    addTearDown(tasks.dispose);
    final pageTask = tasks.begin('Query');
    final download = tasks.begin(
      'Download',
      activity: ProgressTaskActivity.download,
    );
    var attempts = 0;
    final gate = Completer<void>();
    await expectLater(
      tasks.run(
        'Update',
        (context) async {
          if (++attempts == 1) throw StateError('Interrupted');
          await gate.future;
        },
        activity: ProgressTaskActivity.update,
        retryable: true,
      ),
      throwsStateError,
    );
    expect(tasks.activities, [download.task]);
    final update = tasks.tasks.first;
    final retry = tasks.retry(update.id);
    expect(tasks.activities, [download.task, update]);
    tasks.complete(pageTask);
    tasks.cancelManual(download);
    expect(tasks.activities, [update]);
    gate.complete();
    await retry;
    expect(tasks.activities, isEmpty);
    expect(tasks.tasks, containsAll([pageTask.task, download.task, update]));
  });
}

class _BusinessActivity implements TaskActivity {
  String step = 'Reading source';
}

class _BusinessActivityPresenter
    extends TaskActivityPresenter<_BusinessActivity> {
  const _BusinessActivityPresenter();

  @override
  icons.Glyph glyph(_BusinessActivity activity) => flapp.AppGlyphs.code;

  @override
  Widget hero(
    BuildContext context,
    TaskProgress task,
    _BusinessActivity activity,
  ) => Text(
    'Business hero: ${activity.step}',
    key: const ValueKey('business-activity-hero'),
  );
}
