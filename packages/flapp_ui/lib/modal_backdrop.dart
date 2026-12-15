import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

/// Blurs only the page beneath the barrier as the modal opens and closes.
class ModalBackdrop extends StatelessWidget {
  const ModalBackdrop({
    super.key,
    required this.animation,
    required this.child,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, barrier) {
      final sigma = 24 * animation.value.clamp(0.0, 1.0);
      return ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: barrier,
        ),
      );
    },
  );
}
