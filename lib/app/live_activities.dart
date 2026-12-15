// Adapted from FlClash dc3f620159197a3bfeb99f6d70185266d314de42,
// lib/views/dashboard/widgets/live_status_builtin.dart and lib/ui/percent_ring.dart.
// SPDX-License-Identifier: GPL-3.0-only
import 'dart:async';
import 'dart:math' as math;

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/task_center.dart';
import '../l10n/localization.dart';
import 'presentation/steam_logo.dart';

class ComponentActivity {
  const ComponentActivity({
    required this.id,
    required this.title,
    required this.description,
    required this.tooltip,
    required this.color,
    required this.actionLabel,
    required this.onAction,
    this.glyph,
  });

  final String id, title, description, tooltip, actionLabel;
  final Color color;
  final Glyph? glyph;
  final VoidCallback? onAction;

  Widget icon(double size, {Key? key}) => glyph == null
      ? SteamLogo(key: key, color: color, size: size)
      : GlyphIcon(glyph!, key: key, color: color, size: size);

  Widget indicator() => Tooltip(
    message: tooltip,
    child: PressRegion(
      key: ValueKey('caption-$id-status'),
      shape: AppShape.circle,
      overlay: PressRegion.hoverOverlay,
      onTap: onAction,
      child: SizedBox.square(
        dimension: 26,
        child: Center(
          child: icon(16, key: ValueKey('caption-$id-status-icon')),
        ),
      ),
    ),
  );

  flapp.LiveActivityCard card(BuildContext context) => flapp.LiveActivityCard(
    key: ValueKey(id),
    title: title,
    body: description,
    tint: color.withValues(alpha: .1),
    hero: icon(64),
    actionLabel: actionLabel,
    onAction: onAction == null
        ? null
        : () {
            Navigator.of(context).pop();
            onAction!();
          },
  );
}

class LiveActivityBar extends StatefulWidget {
  const LiveActivityBar({
    super.key,
    required this.components,
    required this.expandedCount,
    this.tasks,
    this.onCancelTask,
  });

  final List<ComponentActivity> components;
  final int expandedCount;
  final TaskCenter? tasks;
  final ValueChanged<TaskProgress>? onCancelTask;

  @override
  State<LiveActivityBar> createState() => _LiveActivityBarState();
}

class _LiveActivityBarState extends State<LiveActivityBar> {
  // The deck lives on a separate route; refresh its component snapshots after
  // the header rebuilds, never during the navigator's build phase.
  late final _components = ValueNotifier(widget.components);
  Route<void>? _liveRoute;
  NavigatorState? _deckNavigator;

  @override
  void didUpdateWidget(LiveActivityBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _components.value = widget.components;
    });
  }

  @override
  void dispose() {
    final route = _liveRoute;
    if (route == null) {
      _components.dispose();
    } else {
      final navigator = _deckNavigator!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted && route.isActive) navigator.removeRoute(route);
      });
    }
    super.dispose();
  }

  void _open(BuildContext anchor, String id) {
    if (_liveRoute != null) return;
    final components = _components;
    final tasks = widget.tasks;
    final onCancelTask = widget.onCancelTask;
    _deckNavigator = Navigator.of(anchor);
    unawaited(
      flapp
          .showLiveActivityDeck(
            context: anchor,
            onRouteCreated: (route) => _liveRoute = route,
            builder: (context) => ListenableBuilder(
              listenable: Listenable.merge([components, tasks]),
              builder: (context, _) => flapp.LiveActivityDeck(
                initialKey: ValueKey(id),
                positionLabel: context.l10n.liveActivityPosition,
                cards: [
                  for (final task
                      in tasks?.activities.toList().reversed ??
                          const <TaskProgress>[])
                    _taskCard(context, task, tasks!, onCancelTask),
                  for (final component in components.value)
                    component.card(context),
                ],
              ),
            ),
          )
          .whenComplete(() {
            if (mounted) {
              _liveRoute = null;
              _deckNavigator = null;
            } else {
              components.dispose();
            }
          }),
    );
  }

  static flapp.LiveActivityCard _taskCard(
    BuildContext context,
    TaskProgress task,
    TaskCenter tasks,
    ValueChanged<TaskProgress>? onCancelTask,
  ) {
    final colors = context.colorScheme;
    final texts = context.l10n;
    final cancelling = task.cancellationRequested;
    final value = task.progress;
    return flapp.LiveActivityCard(
      key: ValueKey(task.id),
      title: task.title,
      body: cancelling
          ? texts.cancelling
          : task.message.isEmpty
          ? texts.running3
          : task.message,
      tint: colors.primaryContainer,
      hero: SizedBox.square(
        dimension: 132,
        child: CustomPaint(
          painter: _PercentRingPainter(
            value: value ?? 0,
            on: colors.primary,
            off: colors.primary.withValues(alpha: .22),
          ),
          child: Center(
            child: value == null
                ? ActivityIndicator(size: 32, color: colors.primary)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _percent(context, value),
                          style: AppTextStyle.title1
                              .of(context, emphasized: true)
                              .copyWith(
                                color: colors.onPrimaryContainer,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                        GlyphIcon(
                          _glyph(task),
                          color: colors.onPrimaryContainer,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
      actionLabel: cancelling ? texts.cancelling : texts.cancel,
      onAction: cancelling
          ? null
          : () {
              tasks.cancel(task.id);
              onCancelTask?.call(task);
            },
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('caption-component-status'),
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: ListenableBuilder(
      listenable: Listenable.merge([widget.tasks]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final components = widget.components;
          final running =
              widget.tasks?.activities.toList() ?? const <TaskProgress>[];
          final room = constraints.maxWidth - 40;
          final permanentCount = math.min(
            math.min(widget.expandedCount, components.length),
            math.max(0, (room / 34).floor()),
          );
          final slots = math.min(
            widget.expandedCount - permanentCount,
            math.max(0, ((room - permanentCount * 34) / 80).floor()),
          );
          final latest = running.length > slots ? running.last : null;
          final hidden = components.length - permanentCount;
          final initial =
              latest?.id ??
              (hidden > 0
                  ? components[permanentCount].id
                  : running.lastOrNull?.id ?? components.first.id);
          return Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              for (final component in components.take(permanentCount))
                component.indicator(),
              for (final task in running.take(slots))
                _ActivityPill(
                  key: ValueKey('expanded-${task.id}'),
                  task: task,
                  compact: true,
                  onOpen: (anchor) => _open(anchor, task.id),
                ),
              Flexible(
                child: _ActivityPill(
                  key: const ValueKey('live-activity-capsule'),
                  task: latest,
                  hiddenComponents: hidden,
                  onOpen: (anchor) => _open(anchor, initial),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

String _percent(BuildContext context, double value) =>
    context.l10n.activityProgress((value.clamp(0, 1) * 100).floor());

Glyph _glyph(TaskProgress task) => switch (task.activity!) {
  TaskActivity.download => flapp.AppGlyphs.cloudDownload,
  TaskActivity.update => flapp.AppGlyphs.refresh,
  TaskActivity.transfer => flapp.AppGlyphs.swap,
  TaskActivity.backup => flapp.AppGlyphs.cloudSync,
};

class _ActivityPill extends StatelessWidget {
  const _ActivityPill({
    super.key,
    required this.task,
    required this.onOpen,
    this.compact = false,
    this.hiddenComponents = 0,
  });

  final TaskProgress? task;
  final ValueChanged<BuildContext> onOpen;
  final bool compact;
  final int hiddenComponents;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final task = this.task;
    final label = context.l10n.liveActivities;
    final progress = task?.progress;
    final foreground = task == null
        ? colors.onSurfaceVariant
        : compact
        ? colors.primary
        : colors.onPrimary;
    final background = task == null
        ? context.raisedSurfaceLevel.colorOf(colors)
        : compact
        ? colors.primaryContainer
        : colors.primary;
    final amount = progress == null ? null : _percent(context, progress);
    final summary = [
      label,
      if (task != null) task.title,
      ?amount,
      if (task != null && task.message.isNotEmpty) task.message,
    ].join(' · ');
    return Tooltip(
      message: summary,
      child: PressRegion(
        shape: AppShape.full,
        overlay: PressRegion.hoverOverlay,
        onTap: () => onOpen(context),
        child: DecoratedBox(
          decoration: ShapeDecoration(shape: AppShape.full, color: background),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: compact ? 72 : 208,
              minHeight: 24,
              maxHeight: 24,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: MediaQuery.withNoTextScaling(
                child: DefaultTextStyle(
                  style: AppTextStyle.caption1
                      .of(context, emphasized: true)
                      .copyWith(
                        color: foreground,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: LayoutBuilder(
                    builder: (context, constraints) => Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        if (progress != null)
                          CustomPaint(
                            size: const Size.square(16),
                            painter: _RingPainter(
                              value: progress,
                              color: foreground,
                            ),
                          )
                        else
                          GlyphIcon(
                            task == null
                                ? flapp.AppGlyphs.layers
                                : _glyph(task),
                            size: 16,
                            color: foreground,
                          ),
                        if (task != null &&
                            !compact &&
                            constraints.maxWidth >= 108)
                          Flexible(child: Text(task.title)),
                        if (amount != null && constraints.maxWidth >= 54)
                          SizedBox(
                            width: 34,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(amount),
                            ),
                          )
                        else if (task == null &&
                            hiddenComponents > 0 &&
                            constraints.maxWidth >= 32)
                          Text('$hiddenComponents'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.14;
    final rect = (Offset.zero & size).deflate(stroke / 2 + 1);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.3);
    canvas.drawOval(rect, paint);
    if (value > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * value.clamp(0, 1),
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color;
}

class _PercentRingPainter extends CustomPainter {
  const _PercentRingPainter({
    required this.value,
    required this.on,
    required this.off,
  });

  static const _count = 60;

  final double value;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final scale = size.shortestSide / 132;
    final outer = size.shortestSide / 2 - 4 * scale;
    final lit = (value.clamp(0.0, 1.0) * _count).round();
    final paint = Paint()
      ..strokeWidth = 2.4 * scale
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < _count; i++) {
      final angle = i / _count * math.pi * 2 - math.pi / 2;
      final inner = outer - (i % 5 == 0 ? 13 : 8) * scale;
      final direction = Offset(math.cos(angle), math.sin(angle));
      paint.color = i < lit ? on : off;
      canvas.drawLine(
        center + direction * outer,
        center + direction * inner,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PercentRingPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.on != on ||
      oldDelegate.off != off;
}
