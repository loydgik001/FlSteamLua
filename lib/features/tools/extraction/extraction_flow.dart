import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import 'extraction_activity.dart';

/// Shows a source being read, a file being assembled and a folder receiving it.
class ExtractionFlowHero extends StatefulWidget {
  const ExtractionFlowHero({
    super.key,
    required this.stage,
    required this.source,
    required this.sourceLabel,
    required this.destinationLabel,
    required this.stageLabel,
    required this.fileGlyph,
    this.paused = false,
  });

  final ExtractionStage stage;
  final Widget source;
  final String sourceLabel;
  final String destinationLabel;
  final String stageLabel;
  final Glyph fileGlyph;
  final bool paused;

  @override
  State<ExtractionFlowHero> createState() => _ExtractionFlowHeroState();
}

class _ExtractionFlowHeroState extends State<ExtractionFlowHero>
    with TickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  late final _phase = AnimationController.unbounded(
    vsync: this,
    value: widget.stage.index.toDouble(),
  );
  late final _repaint = Listenable.merge([_motion, _phase]);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(ExtractionFlowHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMotion(stageChanged: oldWidget.stage != widget.stage);
  }

  void _syncMotion({bool stageChanged = false}) {
    final target = widget.stage.index.toDouble();
    if (context.disableAnimations ||
        widget.paused ||
        !TickerMode.valuesOf(context).enabled) {
      _motion.stop();
      _phase.stop();
      _phase.value = target;
      if (context.disableAnimations) _motion.value = .35;
      return;
    }
    if (stageChanged || (!_phase.isAnimating && _phase.value != target)) {
      _phase.animateTo(
        target,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
    }
    if (!_motion.isAnimating) _motion.repeat();
  }

  @override
  void dispose() {
    _motion.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final labelHeight =
        AppTextStyle.caption1.leading *
        MediaQuery.textScalerOf(context).scale(AppTextStyle.caption1.size) /
        AppTextStyle.caption1.size;
    return RepaintBoundary(
      child: SizedBox(
        width: 264,
        height: math.max(164, 129 + labelHeight * 2),
        child: Column(
          children: [
            SizedBox(
              height: 104,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _ExtractionFlowPainter(
                        motion: _motion,
                        phase: _phase,
                        repaint: _repaint,
                        stage: widget.stage,
                        colors: colors,
                        fileGlyph: widget.fileGlyph,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    top: 36,
                    child: SizedBox.square(
                      dimension: 44,
                      child: Center(child: widget.source),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: labelHeight,
              child: Row(
                children: [
                  SizedBox(
                    width: 84,
                    child: _label(
                      widget.sourceLabel,
                      colors.onPrimaryContainer,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 88,
                    child: _label(
                      widget.destinationLabel,
                      colors.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 5,
              children: [
                for (final stage in ExtractionStage.values)
                  Container(
                    width: stage == widget.stage ? 18 : 5,
                    height: 5,
                    decoration: ShapeDecoration(
                      shape: AppShape.full,
                      color: colors.primary.withValues(
                        alpha: stage == widget.stage ? 1 : .2,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: _label(widget.stageLabel, colors.onPrimaryContainer),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String label, Color color) => Text(
    label,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: AppTextStyle.caption1.of(context).copyWith(color: color),
  );
}

class _ExtractionFlowPainter extends CustomPainter {
  _ExtractionFlowPainter({
    required this.motion,
    required this.phase,
    required Listenable repaint,
    required this.stage,
    required this.colors,
    required this.fileGlyph,
  }) : super(repaint: repaint);

  final Animation<double> motion;
  final Animation<double> phase;
  final ExtractionStage stage;
  final ColorScheme colors;
  final Glyph fileGlyph;

  static const _source = Offset(42, 58);
  static const _document = Offset(128, 58);
  static const _folder = Offset(220, 63);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 264, size.height / 104);
    final t = motion.value;
    final pulse = (math.sin(t * math.pi * 2) + 1) / 2;
    final writing = (phase.value - 3).clamp(0.0, 1.0);
    final collecting = (phase.value - 2).clamp(0.0, 1.0);
    final connected = phase.value.clamp(0.0, 1.0);

    final dotPaint = Paint();
    for (var i = 0; i < 15; i++) {
      final x = 78 + i * 8.0;
      final wave = (math.sin(t * math.pi * 2 - i * .45) + 1) / 2;
      final onRoute = stage == ExtractionStage.writing ? x >= 145 : x <= 116;
      dotPaint.color = colors.primary.withValues(
        alpha: connected * (onRoute ? .12 + .32 * wave : .1),
      );
      canvas.drawCircle(Offset(x, 64), 1.4 + wave * .5, dotPaint);
    }
    if (stage != ExtractionStage.waiting) {
      canvas.drawCircle(
        _source,
        28 + pulse * 5,
        Paint()..color = colors.primary.withValues(alpha: .08 + pulse * .04),
      );
    }
    canvas.drawCircle(_source, 25, Paint()..color = colors.primary);

    if (stage == ExtractionStage.reading) {
      for (var i = 0; i < 3; i++) {
        final tick = (t + i / 3) % 1;
        final angle = -.8 + tick * 1.6;
        final point = _source + Offset(math.cos(angle), math.sin(angle)) * 36;
        _paper(
          canvas,
          point,
          .22,
          angle * .25,
          opacity: math.sin(tick * math.pi),
        );
      }
    }

    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(220, 96),
        width: 58 - writing * pulse * 4,
        height: 7,
      ),
      Paint()..color = colors.primary.withValues(alpha: .1),
    );
    canvas.save();
    canvas.translate(0, -writing * pulse * 2);
    final back = Path()
      ..moveTo(191, 52)
      ..lineTo(191, 46)
      ..quadraticBezierTo(191, 41, 196, 41)
      ..lineTo(211, 41)
      ..lineTo(217, 47)
      ..lineTo(244, 47)
      ..quadraticBezierTo(249, 47, 249, 52)
      ..lineTo(249, 86)
      ..lineTo(191, 86)
      ..close();
    canvas.drawPath(
      back,
      Paint()..color = colors.primary.withValues(alpha: .45),
    );
    canvas.restore();
    final front = Path()
      ..moveTo(189 - writing * 2, 58 + writing * 3)
      ..quadraticBezierTo(188, 54, 194, 54 + writing * 3)
      ..lineTo(248, 54 + writing * 3)
      ..quadraticBezierTo(253, 54, 251 + writing * 2, 60)
      ..lineTo(247, 87)
      ..quadraticBezierTo(246, 91, 242, 91)
      ..lineTo(199, 91)
      ..quadraticBezierTo(195, 91, 194, 87)
      ..close();

    final bob = stage == ExtractionStage.waiting ? pulse * 2 : -pulse * 3;
    for (var i = 2; i >= 0; i--) {
      final spread = collecting * (i * 4);
      _paper(
        canvas,
        _document + Offset(spread, bob - spread),
        1 - i * .05,
        (i - 1) * .05 * collecting,
        opacity: i == 0 ? .4 + connected * .6 : collecting * .65,
        glyph: i == 0 && phase.value >= 2.5,
      );
    }

    if (stage == ExtractionStage.extracting ||
        stage == ExtractionStage.writing) {
      for (var i = 0; i < 2; i++) {
        final travel = (t + i * .5) % 1;
        final route = stage == ExtractionStage.writing;
        final from = route ? _document : _source + const Offset(16, 0);
        final to = route ? _folder + const Offset(0, -10) : _document;
        final eased = Curves.easeInOutCubic.transform(travel);
        final point = Offset(
          lerpDouble(from.dx, to.dx, eased)!,
          lerpDouble(from.dy, to.dy, eased)! -
              math.sin(travel * math.pi) * (route ? 32 : 20),
        );
        final opacity = math.sin(travel * math.pi);
        _paper(
          canvas,
          point,
          .45 + math.sin(travel * math.pi) * .18,
          math.sin(travel * math.pi * 2) * .2,
          opacity: opacity,
        );
        if (route && travel > .78) {
          final sparkle = (travel - .78) / .22;
          for (var ray = 0; ray < 4; ray++) {
            final angle = ray * math.pi / 2 - math.pi / 4;
            final direction = Offset(math.cos(angle), math.sin(angle));
            final center = _folder + const Offset(0, -26);
            canvas.drawLine(
              center + direction * (8 + sparkle * 6),
              center + direction * (11 + sparkle * 9),
              Paint()
                ..color = colors.primary.withValues(alpha: 1 - sparkle)
                ..strokeWidth = 1.5
                ..strokeCap = StrokeCap.round,
            );
          }
        }
      }
    }
    canvas.save();
    canvas.translate(0, -writing * pulse * 2);
    if (writing > .05) {
      for (var i = 0; i < 3; i++) {
        _paper(
          canvas,
          Offset(214 + i * 6.0, 61 - writing * (5 + i * 3)),
          .52,
          (i - 1) * .07,
          opacity: writing,
        );
      }
    }
    canvas.drawPath(
      front,
      Paint()..color = colors.primary.withValues(alpha: .88),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(209, 70 + writing * 2, 22, 3),
        const Radius.circular(1.5),
      ),
      Paint()..color = colors.onPrimary.withValues(alpha: .7),
    );
    canvas.restore();
    canvas.restore();
  }

  void _paper(
    Canvas canvas,
    Offset center,
    double scale,
    double angle, {
    double opacity = 1,
    bool glyph = false,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(scale);
    const rect = Rect.fromLTRB(-16, -22, 16, 22);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.shift(const Offset(0, 3)),
        const Radius.circular(AppCorner.xs),
      ),
      Paint()..color = colors.primary.withValues(alpha: .12 * opacity),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(AppCorner.xs)),
      Paint()..color = colors.surface.withValues(alpha: opacity),
    );
    final fold = Path()
      ..moveTo(7, -22)
      ..lineTo(16, -13)
      ..lineTo(7, -13)
      ..close();
    canvas.drawPath(
      fold,
      Paint()..color = colors.primary.withValues(alpha: opacity * .3),
    );
    if (glyph) {
      canvas.save();
      canvas.translate(-10, -7);
      GlyphPainter(
        glyph: fileGlyph,
        fill: 0,
        color: colors.primary.withValues(alpha: opacity),
      ).paint(canvas, const Size.square(20));
      canvas.restore();
    } else {
      final paint = Paint()
        ..color = colors.primary.withValues(alpha: opacity * .4)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(-8, 1), const Offset(6, 1), paint);
      canvas.drawLine(const Offset(-8, 7), const Offset(3, 7), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ExtractionFlowPainter oldDelegate) =>
      stage != oldDelegate.stage ||
      colors != oldDelegate.colors ||
      fileGlyph != oldDelegate.fileGlyph ||
      motion != oldDelegate.motion ||
      phase != oldDelegate.phase;
}
