import 'dart:ui' as ui show Image;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' show commonDuration;

/// Moves the visible items of a lazy viewport when its group changes.
/// The viewport still owns scrolling, sizing and the destination layout.
/// Disable the delegate's automatic repaint boundaries and semantic indexes
/// so they sit inside the moving child and follow its hit-test transform.
class ItemReflow<T> extends StatefulWidget {
  const ItemReflow({
    super.key,
    required this.group,
    required this.items,
    required this.idOf,
    required this.itemBuilder,
    required this.builder,
  });

  final Object? group;
  final List<T> items;
  final Object Function(T) idOf;
  final IndexedWidgetBuilder itemBuilder;
  final Widget Function(
    IndexedWidgetBuilder buildItem,
    ChildIndexGetter indexOf,
  )
  builder;

  @override
  State<ItemReflow<T>> createState() => _ItemReflowState<T>();
}

typedef _Frame = ({Rect rect, double opacity});
final _presenceScale = Tween<double>(begin: .92, end: 1);

class _ItemReflowState<T> extends State<ItemReflow<T>>
    with SingleTickerProviderStateMixin {
  final _slots = <_RenderSlot>{};
  final _from = <Object, _Frame>{};
  _Exits? _exits;
  Map<Object, int>? _indexes;

  Map<Object, int> get _itemIndexes => _indexes ??= {
    for (final (index, item) in widget.items.indexed) widget.idOf(item): index,
  };
  late final _progress =
      AnimationController(vsync: this, duration: commonDuration, value: 1)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            setState(_clear);
          }
        });

  static const _enter = Interval(.52, 1, curve: Curves.easeOut);
  static const _reveal = Interval(.18, 1, curve: Curves.easeOut);

  void _clear() {
    _exits?.dispose();
    _exits = null;
    _from.clear();
  }

  @override
  void didUpdateWidget(ItemReflow<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.items, oldWidget.items)) _indexes = null;
    if (widget.group == oldWidget.group) return;

    final viewport = context.findRenderObject()! as RenderBox;
    final previous = _exits?.takeVisible() ?? <Object, _Snapshot>{};
    _from.clear();
    for (final slot in _slots) {
      if (slot.snapshotIn(viewport) case final snapshot?) {
        previous[slot.id]?.dispose();
        previous[slot.id] = snapshot;
      }
    }
    for (final MapEntry(key: id, value: snapshot) in previous.entries) {
      if (_itemIndexes.containsKey(id)) _from[id] = snapshot.frame;
    }
    _exits = _Exits(
      previous,
      _slots,
      viewport,
      MediaQuery.devicePixelRatioOf(context),
      _progress,
    );
    _progress.forward(from: 0);
  }

  @override
  void dispose() {
    _progress.dispose();
    _clear();
    super.dispose();
  }

  Widget _item(BuildContext context, int index) {
    final id = widget.idOf(widget.items[index]);
    final start = _from[id];
    final opacity = _progress.isCompleted || start?.opacity == 1
        ? kAlwaysCompleteAnimation
        : _progress
              .drive(CurveTween(curve: _from.isEmpty ? _reveal : _enter))
              .drive(Tween(begin: start?.opacity ?? 0, end: 1.0));
    final slot = _Slot(
      id: id,
      slots: _slots,
      opacity: opacity,
      child: widget.itemBuilder(context, index),
    );
    return _MoveFrom(
      key: ValueKey(id),
      viewport: this.context,
      start: start?.rect.topLeft,
      progress: _progress,
      child: IndexedSemantics(
        index: index,
        child: AnimatedBuilder(
          animation: opacity,
          builder: (context, child) {
            final hidden = opacity.value < .5;
            return ExcludeFocus(
              excluding: hidden,
              child: ExcludeSemantics(
                excluding: hidden,
                child: IgnorePointer(ignoring: hidden, child: child),
              ),
            );
          },
          child: FadeTransition(
            opacity: opacity,
            child: ScaleTransition(
              scale: opacity.drive(_presenceScale),
              child: slot,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewport = widget.builder(
      _item,
      (key) => key is ValueKey<Object> ? _itemIndexes[key.value] : null,
    );
    return ClipRect(
      child: CustomPaint(painter: _exits, child: viewport),
    );
  }
}

class _Snapshot {
  _Snapshot(this.frame, OffsetLayer layer) : _layer = LayerHandle(layer);

  _Frame frame;
  final LayerHandle<OffsetLayer> _layer;
  ui.Image? _image;

  void paint(Canvas canvas, double remaining, double pixelRatio) {
    final rect = frame.rect;
    final image = _image ??= _layer.layer!.toImageSync(
      Offset.zero & rect.size,
      pixelRatio: pixelRatio,
    );
    _layer.layer = null;
    final opacity = frame.opacity * remaining;
    final scale = _presenceScale.transform(opacity);
    paintImage(
      canvas: canvas,
      rect: Rect.fromCenter(
        center: rect.center,
        width: rect.width * scale,
        height: rect.height * scale,
      ),
      image: image,
      fit: BoxFit.fill,
      opacity: opacity,
    );
  }

  void dispose() {
    _layer.layer = null;
    _image?.dispose();
  }
}

class _Exits extends CustomPainter {
  _Exits(
    this.snapshots,
    this.slots,
    this.viewport,
    this.pixelRatio,
    this.progress,
  ) : super(repaint: progress);

  final Map<Object, _Snapshot> snapshots;
  final Set<_RenderSlot> slots;
  final RenderBox viewport;
  final double pixelRatio;
  final Animation<double> progress;
  bool _pendingLayout = true;

  static const _fade = Interval(0, .46, curve: Curves.easeOut);
  double get _remaining => 1 - _fade.transform(progress.value);

  Map<Object, _Snapshot> takeVisible() {
    final remaining = _remaining;
    if (remaining == 0) dispose();
    for (final snapshot in snapshots.values) {
      final frame = snapshot.frame;
      snapshot.frame = (rect: frame.rect, opacity: frame.opacity * remaining);
    }
    return snapshots;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // The new sliver layout determines which games still have a visible slot.
    // An item can stay in the group but move thousands of rows off screen.
    if (_pendingLayout) {
      _pendingLayout = false;
      for (final slot in slots) {
        if (slot.rectIn(viewport) != null) snapshots.remove(slot.id)?.dispose();
      }
    }
    final remaining = _remaining;
    if (remaining == 0) return;
    for (final snapshot in snapshots.values) {
      snapshot.paint(canvas, remaining, pixelRatio);
    }
  }

  @override
  bool shouldRepaint(_Exits oldDelegate) => true;

  void dispose() {
    for (final snapshot in snapshots.values) {
      snapshot.dispose();
    }
    snapshots.clear();
  }
}

class _Slot extends SingleChildRenderObjectWidget {
  const _Slot({
    required this.id,
    required this.slots,
    required this.opacity,
    required super.child,
  });

  final Object id;
  final Set<_RenderSlot> slots;
  final Animation<double> opacity;

  @override
  _RenderSlot createRenderObject(BuildContext context) =>
      _RenderSlot(id, slots, opacity);

  @override
  void updateRenderObject(BuildContext context, _RenderSlot renderObject) {
    renderObject.opacity = opacity;
  }
}

class _RenderSlot extends RenderRepaintBoundary {
  _RenderSlot(this.id, this.slots, this.opacity);

  final Object id;
  final Set<_RenderSlot> slots;
  Animation<double> opacity;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    slots.add(this);
  }

  @override
  void detach() {
    slots.remove(this);
    super.detach();
  }

  Rect? rectIn(RenderBox viewport) {
    if (!hasSize) return null;
    final center = localToGlobal(size.center(Offset.zero), ancestor: viewport);
    final rect = Rect.fromCenter(
      center: center,
      width: size.width,
      height: size.height,
    );
    return rect.overlaps(Offset.zero & viewport.size) ? rect : null;
  }

  _Snapshot? snapshotIn(RenderBox viewport) {
    if (opacity.value == 0) return null;
    final rect = rectIn(viewport);
    final painted = layer;
    if (rect == null || painted is! OffsetLayer) return null;
    return _Snapshot((rect: rect, opacity: opacity.value), painted);
  }
}

class _MoveFrom extends SingleChildRenderObjectWidget {
  const _MoveFrom({
    required super.key,
    required this.viewport,
    required this.start,
    required this.progress,
    required super.child,
  });

  final BuildContext viewport;
  final Offset? start;
  final Animation<double> progress;

  @override
  _RenderMoveFrom createRenderObject(BuildContext context) =>
      _RenderMoveFrom(viewport, progress)..start = start;

  @override
  void updateRenderObject(BuildContext context, _RenderMoveFrom renderObject) {
    renderObject.start = start;
  }
}

class _RenderMoveFrom extends RenderFractionalTranslation {
  _RenderMoveFrom(this.viewport, this.progress)
    : super(translation: Offset.zero);

  final BuildContext viewport;
  final Animation<double> progress;
  Offset? _start;
  Offset _delta = Offset.zero;

  set start(Offset? value) {
    if (value == null && _start == null && _delta == Offset.zero) return;
    _start = value;
    _delta = Offset.zero;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  void _tick() {
    if (_delta == Offset.zero) return;
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    progress.addListener(_tick);
  }

  @override
  void detach() {
    progress.removeListener(_tick);
    super.detach();
  }

  @override
  Offset get translation =>
      _delta * (1 - Curves.easeInOutCubic.transform(progress.value));

  @override
  void paint(PaintingContext context, Offset offset) {
    // Only after sliver layout do we know the final slot and clamped scroll offset.
    if (_start case final start?) {
      final target = localToGlobal(
        Offset.zero,
        ancestor: viewport.findRenderObject(),
      );
      final shift = start - target;
      _delta = Offset(shift.dx / size.width, shift.dy / size.height);
      _start = null;
    }
    super.paint(context, offset);
  }
}
