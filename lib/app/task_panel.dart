import 'dart:async';

import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:flutter/widgets.dart';

import 'package:prism_ui/prism_ui.dart';

import '../core/task_center.dart';
import '../features/patching/goldberg_generation_session.dart';
import '../features/patching/goldberg_generation_sheet.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

Future<void> showTaskPanel({
  required BuildContext context,
  required TaskCenter tasks,
  ValueChanged<TaskProgress>? onTaskPressed,
  ValueChanged<TaskProgress>? onCancelTask,
  bool sidebar = false,
}) {
  final panel = TaskPanel(
    tasks: tasks,
    sidebar: sidebar,
    onTaskPressed: onTaskPressed,
    onCancelTask: onCancelTask,
  );
  if (sidebar) {
    return ui.showModalSideSheet<void>(context: context, builder: (_) => panel);
  }
  return ui.showFloatingDialog<void>(context: context, child: panel);
}

class TaskPanel extends StatefulWidget {
  const TaskPanel({
    super.key,
    required this.tasks,
    this.sidebar = false,
    this.onTaskPressed,
    this.onCancelTask,
  });

  final TaskCenter tasks;
  final bool sidebar;
  final void Function(TaskProgress task)? onTaskPressed;
  final void Function(TaskProgress task)? onCancelTask;

  @override
  State<TaskPanel> createState() => _TaskPanelState();
}

class _TaskPanelState extends State<TaskPanel> with TickerProviderStateMixin {
  static const _dismissStagger = Duration(milliseconds: 45);

  late final _transitions = ui.EntryTransitions<String>(
    vsync: this,
    onLeft: _handleTaskLeft,
  );
  final _pendingLeaves = <String, Timer>{};
  late List<TaskProgress> _items;

  @override
  void initState() {
    super.initState();
    _items = widget.tasks.tasks;
    widget.tasks.addListener(_tasksChanged);
  }

  @override
  void didUpdateWidget(covariant TaskPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tasks == widget.tasks) return;
    oldWidget.tasks.removeListener(_tasksChanged);
    widget.tasks.addListener(_tasksChanged);
    _items = _syncItems();
  }

  @override
  void dispose() {
    widget.tasks.removeListener(_tasksChanged);
    for (final timer in _pendingLeaves.values) {
      timer.cancel();
    }
    _pendingLeaves.clear();
    _transitions.dispose();
    super.dispose();
  }

  List<TaskProgress> _syncItems() {
    final next = widget.tasks.tasks;
    final nextIds = {for (final task in next) task.id};
    final currentIds = {for (final task in _items) task.id};
    final duration = context.motionDuration(ui.commonDuration);
    for (final task in next) {
      if (!currentIds.contains(task.id)) {
        _transitions.enter(task.id, duration);
      }
    }
    final removed = [
      for (final task in _items)
        if (!nextIds.contains(task.id) &&
            !_transitions.isLeaving(task.id) &&
            !_pendingLeaves.containsKey(task.id))
          task,
    ];
    final delay = duration == Duration.zero ? Duration.zero : _dismissStagger;
    for (final (index, task) in removed.reversed.indexed) {
      _scheduleLeave(task.id, delay * index, duration);
    }
    return ui.keepLeaving(_items, next, (task) => task.id);
  }

  void _scheduleLeave(String id, Duration delay, Duration duration) {
    if (delay == Duration.zero) {
      if (!widget.tasks.tasks.any((task) => task.id == id)) {
        _transitions.leave(id, duration);
      }
      return;
    }
    _pendingLeaves[id] = Timer(delay, () {
      _pendingLeaves.remove(id);
      if (!mounted) return;
      if (!widget.tasks.tasks.any((task) => task.id == id)) {
        _transitions.leave(id, duration);
      }
      setState(() {});
    });
  }

  void _tasksChanged() {
    final items = _syncItems();
    setState(() => _items = items);
  }

  void _handleTaskLeft(String id) {
    if (!mounted || widget.tasks.tasks.any((task) => task.id == id)) return;
    _pendingLeaves.remove(id)?.cancel();
    setState(() {
      _items = [
        for (final task in _items)
          if (task.id != id) task,
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final tasks = widget.tasks;
    final sidebar = widget.sidebar;
    final hasFinished = tasks.tasks.any(
      (task) => task.status != TaskStatus.running,
    );
    final byId = {for (final (index, task) in items.indexed) task.id: index};
    final cards = SliverChildBuilderDelegate(
      (context, index) {
        final task = items[index];
        final card = _card(context, task);
        final entry = _TaskEntryTransition(
          animation: _transitions.animationOf(task.id),
          leaving:
              _transitions.isLeaving(task.id) ||
              _pendingLeaves.containsKey(task.id),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: card,
          ),
        );
        return KeyedSubtree(
          key: ValueKey(task.id),
          child: sidebar
              ? entry
              : flapp.SwipeDismissibleCard(
                  key: ValueKey((task.id, task.status == TaskStatus.running)),
                  canDismiss: task.status != TaskStatus.running,
                  onDismissed: () => tasks.removeCompleted(task),
                  child: entry,
                ),
        );
      },
      childCount: items.length,
      findChildIndexCallback: (key) => byId[(key as ValueKey<String>).value],
    );
    final empty = ui.NullStatus(
      label: context.l10n.allClear,
      description: context.l10n.downloadsImportsAndBackupsWillAppearHere,
      illustration: flapp.AppIllustration.data,
    );
    if (sidebar) {
      final padding = EdgeInsets.fromLTRB(
        16,
        flapp.SideSheetScaffold.headerHeight + 16,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      );
      return flapp.SideSheetScaffold(
        title: context.l10n.tasks,
        actions: [
          flapp.SideSheetHeaderButton(
            tooltip: context.l10n.clearCompleted,
            onPressed: hasFinished ? tasks.clearCompleted : null,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.clearAll, size: 24),
          ),
        ],
        body: Padding(
          padding: items.isEmpty ? padding : EdgeInsets.zero,
          child: ui.NullStatusSwitcher(
            isEmpty: items.isEmpty,
            nullStatus: empty,
            child: ListView.custom(padding: padding, childrenDelegate: cards),
          ),
        ),
      );
    }

    const fade = 56.0;
    return SizedBox.expand(
      child: Stack(
        alignment: AlignmentDirectional.topEnd,
        children: [
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 76, 16, 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 440,
                  maxHeight: 320,
                ),
                child: ui.Surface(
                  color: context.surfaceLevel.colorOf(context.colorScheme),
                  shape: ui.AppShape.xl,
                  child: empty,
                ),
              ),
            )
          else
            Positioned.fill(
              top: 20,
              child: ClipRect(
                child: flapp.FadeEdge(
                  extent: fade,
                  child: Align(
                    alignment: AlignmentDirectional.topEnd,
                    child: SizedBox(
                      width: 472,
                      child: ui.ScrollbarMetricsScope.sheet(
                        child: flapp.StackedCardList(
                          clipBehavior: Clip.none,
                          fadeExtent: fade,
                          padding: const EdgeInsets.fromLTRB(16, fade, 16, 12),
                          childrenDelegate: cards,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 8),
            child: ui.Surface(
              shape: ui.AppShape.full,
              color: context.surfaceLevel.colorOf(context.colorScheme),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 18, end: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        context.l10n.tasks,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ui.AppTextStyle.headline.of(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ui.IconButton(
                      tooltip: context.l10n.clearCompleted,
                      onPressed: hasFinished ? tasks.clearCompleted : null,
                      icon: const ui.GlyphIcon(
                        flapp.AppGlyphs.clearAll,
                        size: 22,
                      ),
                    ),
                    ui.IconButton(
                      tooltip: context.l10n.close,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const ui.GlyphIcon(flapp.AppGlyphs.close, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, TaskProgress task) {
    final hasOutput =
        task.status == TaskStatus.succeeded && task.outputPath != null;
    final generation = task.details;
    final open = generation is GoldbergGenerationSession
        ? () => _openGeneration(context, generation)
        : widget.onTaskPressed != null && (task.actionId != null || hasOutput)
        ? () {
            Navigator.of(context).pop();
            widget.onTaskPressed!(task);
          }
        : null;
    return _TaskCard(
      task: task,
      onPressed: open,
      onRetry: task.canRetry ? () => _retry(context, task) : null,
      onCancel: () {
        widget.tasks.cancel(task.id);
        widget.onCancelTask?.call(task);
      },
    );
  }

  Future<void> _retry(BuildContext context, TaskProgress task) async {
    try {
      await widget.tasks.retry(task.id);
    } catch (error) {
      if (context.mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _openGeneration(
    BuildContext context,
    GoldbergGenerationSession session,
  ) async {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    navigator.pop();
    await route.completed;
    if (!navigator.mounted) return;
    await ui.showModalSideSheet<void>(
      context: navigator.context,
      builder: (_) => GoldbergGenerationSheet(
        result: session.result,
        tasks: session.tasks,
        task: session.task,
      ),
    );
  }
}

class _TaskEntryTransition extends StatelessWidget {
  const _TaskEntryTransition({
    required this.animation,
    required this.leaving,
    required this.child,
  });

  final Animation<double>? animation;
  final bool leaving;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final transition = animation ?? kAlwaysCompleteAnimation;
    final size = transition.drive(CurveTween(curve: Curves.easeInOutCubic));
    final position = transition.drive(
      Tween<Offset>(
        begin: const Offset(1.05, 0),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeInCubic)),
    );
    return IgnorePointer(
      ignoring: leaving,
      child: SlideTransition(
        position: position,
        child: SizeTransition(
          sizeFactor: size,
          alignment: Alignment.topCenter,
          child: child,
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  static const _maxLogHeightFraction = .5;

  const _TaskCard({
    required this.task,
    required this.onCancel,
    this.onPressed,
    this.onRetry,
  });

  final TaskProgress task;
  final VoidCallback? onPressed;
  final VoidCallback onCancel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final running = task.status == TaskStatus.running;
    final progress = task.progress?.clamp(0.0, 1.0);
    final showProgress = running || task.outputPath != null;
    final percent = showProgress && progress != null
        ? (progress * 100).round()
        : null;
    final resultSummary = task.status == TaskStatus.succeeded
        ? task.resultSummary
        : null;
    final detail =
        resultSummary ??
        (task.status == TaskStatus.succeeded && task.outputPath != null
            ? task.outputPath!
            : (task.error == null
                      ? null
                      : appui.appErrorText(context, task.error!)) ??
                  (task.cancellationRequested && running
                      ? context.l10n.cancelling
                      : task.message));
    final color = switch (task.status) {
      TaskStatus.failed => context.colorScheme.error,
      TaskStatus.succeeded => context.colorScheme.primary,
      _ => context.colorScheme.onSurfaceVariant,
    };
    final trailing = switch (task.status) {
      TaskStatus.running => ui.IconButton(
        onPressed: task.cancellationRequested ? null : onCancel,
        tooltip: context.l10n.cancel,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.close, size: 18),
      ),
      _ when onRetry != null => ui.TonalButton(
        key: ValueKey('task-retry-${task.id}'),
        size: ui.TonalButtonSize.compact,
        label: context.l10n.retry,
        onPressed: onRetry,
      ),
      _ when onPressed != null => Tooltip(
        message: task.details is GoldbergGenerationSession
            ? context.l10n.details
            : context.l10n.downloadFolder,
        child: ui.GlyphIcon(
          task.details is GoldbergGenerationSession
              ? flapp.AppGlyphs.chevronForward
              : flapp.AppGlyphs.openExternal,
          size: 18,
        ),
      ),
      _ => null,
    };
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: ui.AppShape.lg,
        shadows: [
          BoxShadow(
            color: context.colorScheme.shadow.withValues(alpha: .12),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ui.Card(
        fill: ui.SurfaceLevel.floatingOf(context.colorScheme)
            .colorOf(context.colorScheme),
        shape: ui.AppShape.lg,
        inert: onPressed == null,
        onPressed: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ui.ListRow(
                padding: EdgeInsets.zero,
                minVerticalPadding: 0,
                horizontalTitleGap: 10,
                leading: ui.GlyphIcon(
                  switch (task.status) {
                    TaskStatus.succeeded => flapp.AppGlyphs.checkCircle,
                    TaskStatus.failed => flapp.AppGlyphs.error,
                    TaskStatus.cancelled => flapp.AppGlyphs.block,
                    TaskStatus.running => flapp.AppGlyphs.cloudDownload,
                  },
                  size: 20,
                  color: color,
                ),
                title: Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ui.AppTextStyle.subheadline.of(
                    context,
                    emphasized: true,
                  ),
                ),
                trailing: trailing,
                subtitle: detail.isEmpty && percent == null
                    ? null
                    : Row(
                        children: [
                          Expanded(
                            child: Text(
                              detail,
                              maxLines: resultSummary == null ? 2 : null,
                              overflow: resultSummary == null
                                  ? TextOverflow.ellipsis
                                  : null,
                              style: ui.AppTextStyle.caption1
                                  .of(context)
                                  .copyWith(
                                    color: task.status == TaskStatus.failed
                                        ? color
                                        : context.colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          ),
                          if (percent != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              '$percent%',
                              style: ui.AppTextStyle.caption1
                                  .of(context, emphasized: true)
                                  .copyWith(color: context.colorScheme.primary),
                            ),
                          ],
                        ],
                      ),
              ),
              if (showProgress) ...[
                const SizedBox(height: 8),
                ui.LinearProgressIndicator(
                  key: ValueKey('task-progress-${task.id}'),
                  value: progress,
                ),
              ],
              if (task.logs.isNotEmpty || task.error != null)
                flapp.CollapsibleSection(
                  label: context.l10n.showLogs,
                  itemCount: 1,
                  showCount: false,
                  initiallyExpanded: false,
                  headerStyle: ui.AppTextStyle.caption1.of(
                    context,
                    emphasized: true,
                  ),
                  itemBuilder: (context, _) => SizedBox(
                    width: double.infinity,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: context.raisedSurfaceLevel.colorOf(
                            context.colorScheme,
                          ),
                          shape: ui.AppShape.md,
                        ),
                        child: ConstrainedBox(
                          key: ValueKey('task-logs-${task.id}'),
                          constraints: BoxConstraints(
                            maxHeight:
                                MediaQuery.sizeOf(context).height *
                                _maxLogHeightFraction,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: ui.Scrollbar(
                              controller: null,
                              thumbVisibility: true,
                              child: SingleChildScrollView(
                                primary: true,
                                child: SelectionArea(
                                  child: Text(
                                    [
                                      ...task.logs,
                                      if (task.error != null) '${task.error}',
                                    ].join('\n'),
                                    style: ui.AppTextStyle.caption1
                                        .of(context)
                                        .copyWith(
                                          fontFamily: 'Consolas',
                                          height: 1.5,
                                          color: context
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
