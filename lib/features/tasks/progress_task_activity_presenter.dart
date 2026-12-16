// Adapted from FlClash dc3f620159197a3bfeb99f6d70185266d314de42,
// lib/views/dashboard/widgets/live_status_builtin.dart and lib/ui/percent_ring.dart.
// SPDX-License-Identifier: GPL-3.0-only
import 'dart:math' as math;

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../app/presentation/task_activity.dart';
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import 'progress_task_activity.dart';

class ProgressTaskActivityPresenter
    extends TaskActivityPresenter<ProgressTaskActivity> {
  const ProgressTaskActivityPresenter();

  @override
  Glyph glyph(ProgressTaskActivity activity) => switch (activity) {
    ProgressTaskActivity.download => flapp.AppGlyphs.cloudDownload,
    ProgressTaskActivity.update => flapp.AppGlyphs.refresh,
    ProgressTaskActivity.transfer => flapp.AppGlyphs.swap,
    ProgressTaskActivity.backup => flapp.AppGlyphs.cloudSync,
  };

  @override
  Widget hero(
    BuildContext context,
    TaskProgress task,
    ProgressTaskActivity activity,
  ) {
    final colors = context.colorScheme;
    final value = task.progress;
    return SizedBox.square(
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
                        context.l10n.activityProgress(
                          (value.clamp(0, 1) * 100).floor(),
                        ),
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
                        glyph(activity),
                        color: colors.onPrimaryContainer,
                        size: 18,
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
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
