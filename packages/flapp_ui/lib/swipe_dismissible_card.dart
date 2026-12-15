import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// A card that stretches with a horizontal drag, springs back or leaves
/// the viewport before its space closes.
class SwipeDismissibleCard extends StatefulWidget {
  const SwipeDismissibleCard({
    super.key,
    required this.canDismiss,
    required this.onDismissed,
    required this.child,
  });

  final bool canDismiss;
  final VoidCallback onDismissed;
  final Widget child;

  @override
  State<SwipeDismissibleCard> createState() => _SwipeDismissibleCardState();
}

class _SwipeDismissibleCardState extends State<SwipeDismissibleCard>
    with TickerProviderStateMixin {
  static final _positionSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 250,
    ratio: .58,
  );
  static final _stretchSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 300,
    ratio: .45,
  );
  late final _position = AnimationController.unbounded(vsync: this);
  late final _stretch = AnimationController.unbounded(vsync: this);
  late final _collapse = AnimationController(
    vsync: this,
    duration: midDuration,
  );
  bool _dragging = false;
  bool _dismissing = false;
  double _width = 0;

  @override
  void dispose() {
    _position.dispose();
    _stretch.dispose();
    _collapse.dispose();
    super.dispose();
  }

  void _start(DragStartDetails details) {
    _dragging = true;
    _position.stop();
    _stretch.stop();
  }

  void _update(DragUpdateDetails details) {
    _position.value += details.delta.dx;
    _stretch.value = math.min(_position.value.abs() / _width, .8) * .08;
  }

  void _end(DragEndDetails details) {
    _dragging = false;
    final velocity = details.primaryVelocity ?? 0;
    final distance = _position.value;
    final flick =
        distance.abs() > 32 &&
        velocity.abs() > 900 &&
        velocity.sign == distance.sign;
    if (widget.canDismiss && (distance.abs() > _width * .35 || flick)) {
      unawaited(_dismiss(distance.sign));
    } else {
      _rebound(velocity);
    }
  }

  void _cancel() {
    _dragging = false;
    _rebound(0);
  }

  void _rebound(double velocity) {
    if (context.disableAnimations) {
      _position.value = 0;
      _stretch.value = 0;
      return;
    }
    _position
        .animateWith(
          SpringSimulation(_positionSpring, _position.value, 0, velocity),
        )
        .whenCompleteOrCancel(() {
          if (mounted && !_dragging && !_dismissing) _position.value = 0;
        });
    _stretch
        .animateWith(SpringSimulation(_stretchSpring, _stretch.value, 0, 0))
        .whenCompleteOrCancel(() {
          if (mounted && !_dragging && !_dismissing) _stretch.value = 0;
        });
  }

  Future<void> _dismiss(double direction) async {
    setState(() => _dismissing = true);
    if (context.disableAnimations) {
      widget.onDismissed();
      return;
    }
    final target = direction * (MediaQuery.sizeOf(context).width + _width);
    try {
      await _position
          .animateTo(target, duration: midDuration, curve: Curves.easeInCubic)
          .orCancel;
      await _collapse.forward().orCancel;
      if (mounted) widget.onDismissed();
    } on TickerCanceled {
      // A task changing its state or leaving the list releases this card.
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _width = constraints.maxWidth;
      return AnimatedBuilder(
        animation: Listenable.merge([_position, _stretch, _collapse]),
        child: widget.child,
        builder: (context, card) {
          final stretch = 1 + _stretch.value;
          return Align(
            alignment: Alignment.topCenter,
            heightFactor: 1 - Curves.easeOutCubic.transform(_collapse.value),
            child: GestureDetector(
              onHorizontalDragStart: _dismissing ? null : _start,
              onHorizontalDragUpdate: _dismissing ? null : _update,
              onHorizontalDragEnd: _dismissing ? null : _end,
              onHorizontalDragCancel: _dismissing ? null : _cancel,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..translateByDouble(_position.value, 0, 0, 1)
                  ..scaleByDouble(stretch, 1 / stretch, 1, 1),
                child: card,
              ),
            ),
          );
        },
      );
    },
  );
}
