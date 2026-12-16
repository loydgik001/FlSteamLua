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

class TaskPanel extends StatelessWidget {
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
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: tasks,
    builder: (context, _) {
      final items = tasks.tasks;
      final hasFinished = items.any(
        (task) => task.status != TaskStatus.running,
      );
      final byId = {for (final (index, task) in items.indexed) task.id: index};
      final cards = SliverChildBuilderDelegate(
        (context, index) {
          final task = items[index];
          final card = _card(context, task);
          return Padding(
            key: ValueKey(task.id),
            padding: const EdgeInsets.only(bottom: 8),
            child: sidebar
                ? card
                : flapp.SwipeDismissibleCard(
                    key: ValueKey((task.id, task.status == TaskStatus.running)),
                    canDismiss: task.status != TaskStatus.running,
                    onDismissed: () => tasks.removeCompleted(task),
                    child: card,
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
                        icon: const ui.GlyphIcon(
                          flapp.AppGlyphs.close,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _card(BuildContext context, TaskProgress task) {
    final hasOutput =
        task.status == TaskStatus.succeeded && task.outputPath != null;
    final generation = task.details;
    final open = generation is GoldbergGenerationSession
        ? () => _openGeneration(context, generation)
        : onTaskPressed != null && (task.actionId != null || hasOutput)
        ? () {
            Navigator.of(context).pop();
            onTaskPressed!(task);
          }
        : null;
    return _TaskCard(
      task: task,
      onPressed: open,
      onRetry: task.canRetry ? () => _retry(context, task) : null,
      onCancel: () {
        tasks.cancel(task.id);
        onCancelTask?.call(task);
      },
    );
  }

  Future<void> _retry(BuildContext context, TaskProgress task) async {
    try {
      await tasks.retry(task.id);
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
