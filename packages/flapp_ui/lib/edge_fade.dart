import 'package:flutter/widgets.dart';

enum FadeEdgeSide { top, bottom, both, right }

/// Fades the edge of its child into the underlying surface.
class FadeEdge extends StatelessWidget {
  static const double defaultExtent = 24;

  const FadeEdge({
    super.key,
    required this.child,
    this.extent = defaultExtent,
    this.side = FadeEdgeSide.top,
  });

  final Widget child;
  final double extent;
  final FadeEdgeSide side;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        final horizontal = side == FadeEdgeSide.right;
        final length = horizontal ? bounds.width : bounds.height;
        final fraction = length <= 0
            ? 0.0
            : (extent / length).clamp(
                0.0,
                side == FadeEdgeSide.both ? 0.5 : 1.0,
              );
        if (fraction <= 0) {
          return const LinearGradient(
            colors: [Color(0xffffffff), Color(0xffffffff)],
          ).createShader(bounds);
        }
        return LinearGradient(
          begin: horizontal ? Alignment.centerLeft : Alignment.topCenter,
          end: horizontal ? Alignment.centerRight : Alignment.bottomCenter,
          colors: switch (side) {
            FadeEdgeSide.top => const [Color(0x00ffffff), Color(0xffffffff)],
            FadeEdgeSide.bottom ||
            FadeEdgeSide.right => const [Color(0xffffffff), Color(0x00ffffff)],
            FadeEdgeSide.both => const [
              Color(0x00ffffff),
              Color(0xffffffff),
              Color(0xffffffff),
              Color(0x00ffffff),
            ],
          },
          stops: switch (side) {
            FadeEdgeSide.top => [0, fraction],
            FadeEdgeSide.bottom || FadeEdgeSide.right => [1 - fraction, 1],
            FadeEdgeSide.both => [0, fraction, 1 - fraction, 1],
          },
        ).createShader(bounds);
      },
      child: child,
    );
  }
}
