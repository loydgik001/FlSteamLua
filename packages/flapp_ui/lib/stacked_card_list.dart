import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A vertical list whose last visible cards recede behind the ones above.
class StackedCardList extends ListView {
  const StackedCardList({
    super.key,
    super.padding,
    super.clipBehavior,
    required this.fadeExtent,
    required super.childrenDelegate,
  }) : super.custom(hitTestBehavior: HitTestBehavior.deferToChild);

  final double fadeExtent;

  @override
  Widget buildChildLayout(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? super.buildChildLayout(context)
      : _StackedSliverList(delegate: childrenDelegate, fadeExtent: fadeExtent);
}

class _StackedSliverList extends SliverList {
  const _StackedSliverList({required super.delegate, required this.fadeExtent});

  final double fadeExtent;

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      _RenderStackedSliverList(
        fadeExtent,
        childManager: context as SliverMultiBoxAdaptorElement,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderStackedSliverList renderObject,
  ) {
    renderObject.fadeExtent = fadeExtent;
  }
}

/// Layout keeps its full scroll extent, including an expanded card's contents.
/// Paint and picking use the same projection, in opposite orders.
class _RenderStackedSliverList extends RenderSliverList {
  _RenderStackedSliverList(this._fadeExtent, {required super.childManager});

  double _fadeExtent;

  set fadeExtent(double value) {
    if (_fadeExtent == value) return;
    _fadeExtent = value;
    markNeedsPaint();
  }

  static const _stackHeight = 72.0;
  static const _reach = _stackHeight * 3;

  ({double top, double scale, double opacity}) _placement(RenderBox child) {
    final top = childMainAxisPosition(child);
    final viewport = constraints.remainingPaintExtent;
    final remaining =
        geometry!.scrollExtent - constraints.scrollOffset - viewport;
    final start = viewport - remaining.clamp(0.0, _stackHeight);
    // A long card should scroll naturally once its header clears the stack.
    final header = math.min(child.size.height, 120.0);
    final distance = top + header - start;
    if (distance <= 0) return (top: top, scale: 1.0, opacity: 1.0);
    final depth = (distance / _reach).clamp(0.0, 1.0);
    final scale = 1 - .15 * depth;
    final t = 1 - depth;
    final bottom = start + _stackHeight * (1 - t * t * t);
    return (
      top: bottom - header * scale,
      scale: scale,
      opacity: (t * 3).clamp(0.0, 1.0),
    );
  }

  Matrix4 _transform(double top, double scale) => Matrix4.translationValues(
    constraints.crossAxisExtent * (1 - scale) / 2,
    top,
    0,
  )..scaleByDouble(scale, scale, 1, 1);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (!paintsChild(child)) {
      transform.setZero();
      return;
    }
    final place = _placement(child);
    transform.multiply(_transform(place.top, place.scale));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (var card = lastChild; card != null; card = childBefore(card)) {
      final child = card;
      final place = _placement(child);
      if (place.top + child.size.height * place.scale <= 0) break;
      if (place.opacity == 0) continue;
      if (place.scale == 1) {
        final cardOffset = offset.translate(0, place.top);
        // Only soften a departing card once its center enters the fade.
        final leading =
            constraints.viewportMainAxisExtent -
            constraints.remainingPaintExtent;
        final center = leading + place.top + child.size.height / 2;
        if (center < _fadeExtent) {
          final sigma = 3 * (1 - center / _fadeExtent).clamp(0.0, 1.0);
          context.pushLayer(
            ImageFilterLayer(
              imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            ),
            (context, offset) => context.paintChild(child, offset),
            cardOffset,
          );
        } else {
          context.paintChild(child, cardOffset);
        }
        continue;
      }
      context.pushTransform(
        needsCompositing,
        offset,
        _transform(place.top, place.scale),
        (context, offset) {
          if (place.opacity == 1) {
            context.paintChild(child, offset);
          } else {
            context.pushOpacity(
              offset,
              (255 * place.opacity).round(),
              (context, offset) => context.paintChild(child, offset),
            );
          }
        },
      );
    }
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final place = _placement(child);
      if (place.opacity > 0 &&
          place.top < constraints.remainingPaintExtent &&
          place.top + child.size.height * place.scale > 0) {
        visitor(child);
      }
    }
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) {
    final boxes = BoxHitTestResult.wrap(result);
    for (var card = firstChild; card != null; card = childAfter(card)) {
      final child = card;
      final place = _placement(child);
      if (place.opacity == 0 ||
          mainAxisPosition < place.top ||
          mainAxisPosition >= place.top + child.size.height * place.scale) {
        continue;
      }
      final hit = boxes.addWithPaintTransform(
        transform: _transform(place.top, place.scale),
        position: Offset(crossAxisPosition, mainAxisPosition),
        hitTest: (result, position) =>
            child.hitTest(result, position: position),
      );
      if (hit) return true;
    }
    return false;
  }
}
