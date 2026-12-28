// Adapted from FlClash dc3f620159197a3bfeb99f6d70185266d314de42,
// lib/views/dashboard/widgets/live_status_deck.dart and live_status_card.dart.
// SPDX-License-Identifier: GPL-3.0-only
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

const _cardSize = Size(320, 300);
const _windowEdge = 16.0;
const _stackRise = 48.0;
const _dragExtent = 220.0;
const _flipDistance = 60.0;
const _flipVelocity = 700.0;
const _overscroll = 0.3;
const _settleDuration = Duration(milliseconds: 460);
const _settleCurve = Cubic(0.2, 0.9, 0.25, 1);
const _wheelInterval = Duration(milliseconds: 350);

typedef _Pose = ({
  double x,
  double y,
  double z,
  double tilt,
  double turn,
  double opacity,
});

typedef _Slot = ({_Pose pose, double depth});

// Positions -1 (swiped away) to 3, in the design's CSS frame: z points at the
// viewer and a positive tilt leans the top away.
const List<_Pose> _poses = [
  (x: 0, y: 110, z: 80, tilt: -14, turn: 0, opacity: 0),
  (x: 0, y: 0, z: 0, tilt: 0, turn: 0, opacity: 1),
  (x: -10, y: -44, z: -70, tilt: 14, turn: 8, opacity: 1),
  (x: 10, y: -92, z: -140, tilt: 24, turn: -8, opacity: 0.85),
  (x: 0, y: -120, z: -220, tilt: 32, turn: 0, opacity: 0),
];

_Pose _lerpPose(_Pose a, _Pose b, double t) {
  double mix(double from, double to) => from + (to - from) * t;
  return (
    x: mix(a.x, b.x),
    y: mix(a.y, b.y),
    z: mix(a.z, b.z),
    tilt: mix(a.tilt, b.tilt),
    turn: mix(a.turn, b.turn),
    opacity: mix(a.opacity, b.opacity),
  );
}

_Pose _faded(_Pose pose) => (
  x: pose.x,
  y: pose.y,
  z: pose.z,
  tilt: pose.tilt,
  turn: pose.turn,
  opacity: 0,
);

_Pose _poseAt(double position) {
  final t = position.clamp(-1.0, 3.0) + 1;
  final i = math.min(t.floor(), _poses.length - 2);
  return _lerpPose(_poses[i], _poses[i + 1], t - i);
}

_Slot _lerpSlot(_Slot a, _Slot b, double t) => (
  pose: _lerpPose(a.pose, b.pose, t),
  depth: a.depth + (b.depth - a.depth) * t,
);

/// A front card leaves as a swipe takes it; one behind fades in place.
_Slot _exitOf(_Slot slot) => slot.depth < 0.5
    ? (pose: _poseAt(-1), depth: -1)
    : (pose: _faded(slot.pose), depth: slot.depth);

bool _isFlat(_Pose pose) =>
    pose.x == 0 &&
    pose.y == 0 &&
    pose.z == 0 &&
    pose.tilt == 0 &&
    pose.turn == 0;

// A negative perspective entry keeps the CSS frame of [_poses].
Matrix4 _transformOf(_Pose pose) => _isFlat(pose)
    ? Matrix4.identity()
    : (Matrix4.identity()
        ..setEntry(3, 2, -0.001)
        ..multiply(Matrix4.translationValues(pose.x, pose.y, pose.z))
        ..rotateX(pose.tilt * math.pi / 180)
        ..rotateY(pose.turn * math.pi / 180));

Future<void> showLiveActivityDeck({
  required BuildContext context,
  required WidgetBuilder builder,
  ValueChanged<Route<void>>? onRouteCreated,
}) {
  final navigator = Navigator.of(context);
  final box = context.findRenderObject()! as RenderBox;
  final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
  final route = _LiveActivityRoute(
    anchor: box.localToGlobal(Offset.zero, ancestor: overlay) & box.size,
    builder: builder,
    barrierColor: context.colorScheme.alertScrim,
    barrierLabel: UiLocalizations.of(context).close,
    reduceMotion: context.disableAnimations,
  );
  onRouteCreated?.call(route);
  return navigator.push(route);
}

class _LiveActivityRoute extends PopupRoute<void>
    with AlertMotionRouteMixin<void> {
  _LiveActivityRoute({
    required this.anchor,
    required this.builder,
    required this.barrierColor,
    required this.barrierLabel,
    required this.reduceMotion,
  });

  final Rect anchor;
  final WidgetBuilder builder;
  final bool reduceMotion;

  @override
  final Color barrierColor;
  @override
  final String barrierLabel;
  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : super.transitionDuration;

  Rect _placement(Size size) {
    final available = Size(
      math.max(0, size.width - 2 * _windowEdge),
      math.max(0, size.height - _windowEdge - _stackRise),
    );
    final card = applyBoxFit(
      BoxFit.scaleDown,
      _cardSize,
      available,
    ).destination;
    final x = (anchor.center.dx - card.width / 2).clamp(
      _windowEdge,
      math.max(_windowEdge, size.width - card.width - _windowEdge),
    );
    final y = math.min(
      anchor.bottom + 8 + _stackRise,
      size.height - card.height - _windowEdge,
    );
    return Offset(x.toDouble(), y) & card;
  }

  @override
  AlertScaleOrigin get scaleOrigin => (context, size) {
    final center = _placement(size).center;
    return Alignment(
      center.dx / size.width * 2 - 1,
      center.dy / size.height * 2 - 1,
    );
  };

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            rect: _placement(constraints.biggest),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox.fromSize(
                size: _cardSize,
                child: Builder(builder: builder),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LiveActivityCard extends StatelessWidget {
  const LiveActivityCard({
    required ValueKey<String> key,
    required this.hero,
    required this.tint,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
    this.fillHero = false,
    this.primaryAction,
  }) : super(key: key);
  final Widget hero;
  final bool fillHero;
  final ({String label, VoidCallback onPressed})? primaryAction;
  final Color tint;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final neutral = SurfaceLevel.floatingOf(colors).next.colorOf(colors);
    const inset = 8.0;
    final shape = AppShape.all(AppCorner.alert - inset);
    Widget action(
      String label,
      VoidCallback? onPressed, {
      bool primary = false,
    }) => Expanded(
      child: FilledButton(
        onPressed: onPressed,
        style: ButtonStyle.from(
          backgroundColor: primary ? colors.primary : neutral,
          foregroundColor: primary ? colors.onPrimary : colors.onSurface,
          padding: primaryAction == null
              ? null
              : const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size.fromHeight(44),
          tapTargetSize: TapTargetSize.shrinkWrap,
          shape: AppShape.full,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(inset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: ShapeDecoration(color: tint, shape: shape),
              child: fillHero
                  ? ClipPath(
                      clipper: ShapeBorderClipper(shape: shape),
                      child: hero,
                    )
                  : Center(
                      child: FittedBox(fit: BoxFit.scaleDown, child: hero),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.headline.of(context),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(
                        color: colors.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                const SizedBox(height: 16),
                Row(
                  spacing: 8,
                  children: [
                    if (primaryAction case final open?)
                      action(open.label, open.onPressed, primary: true),
                    action(actionLabel, onAction),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

typedef _Placed = ({LiveActivityCard card, _Slot slot, bool leaving});

/// A vertical swipe or the mouse wheel cycles the deck. A running transfer's
/// progress changes the card in place while its key determines its position.
class LiveActivityDeck extends StatefulWidget {
  const LiveActivityDeck({
    super.key,
    required this.cards,
    required this.initialKey,
    required this.positionLabel,
  });

  final List<LiveActivityCard> cards;
  final ValueKey<String> initialKey;
  final String Function(int position, int count) positionLabel;

  @override
  State<LiveActivityDeck> createState() => _LiveActivityDeckState();
}

class _LiveActivityDeckState extends State<LiveActivityDeck>
    with TickerProviderStateMixin {
  late final _position = AnimationController.unbounded(vsync: this);
  late final _reflow = AnimationController(
    vsync: this,
    duration: _settleDuration,
  )..addStatusListener(_onReflowStatus);
  late final Animation<double> _reflowProgress = _reflow.drive(
    CurveTween(curve: _settleCurve),
  );
  List<LiveActivityCard> _cards = const [];
  Key? _shownKey;
  int _target = 0;
  double _dragOrigin = 0;
  double _dragDistance = 0;
  bool _dragging = false;
  Duration? _lastWheel;
  Map<Key?, _Slot>? _reflowFrom;
  List<({LiveActivityCard card, _Slot from})> _leaving = const [];

  bool get _cycles => _cards.length > 1;
  int _indexOf(int target) => target % _cards.length;

  @override
  void initState() {
    super.initState();
    _cards = widget.cards;
    _select(widget.initialKey);
  }

  @override
  void didUpdateWidget(LiveActivityDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_sameKeys(_cards, widget.cards)) {
      _cards = widget.cards;
      return;
    }
    if (!context.disableAnimations) _startReflow(widget.cards);
    _cards = widget.cards;
    _select(_shownKey);
  }

  void _select(Key? key) {
    final kept = _cards.indexWhere((card) => card.key == key);
    final previousTarget = _target;
    final dragged = _position.value - previousTarget;
    _target = kept < 0 ? _indexOf(_target) : kept;
    _shownKey = _cards[_target].key;
    _position.value = _target + (_dragging ? dragged : 0.0);
    if (_dragging) _dragOrigin += _target - previousTarget;
  }

  @override
  void dispose() {
    _position.dispose();
    _reflow.dispose();
    super.dispose();
  }

  static bool _sameKeys(List<LiveActivityCard> a, List<LiveActivityCard> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].key != b[i].key) return false;
    }
    return true;
  }

  /// Moves every card on from where it is drawn now, the ones that go too.
  void _startReflow(List<LiveActivityCard> next) {
    final drawn = _layout();
    final keys = {for (final status in next) status.key};
    _reflowFrom = {for (final it in drawn) it.card.key: it.slot};
    _leaving = [
      for (final it in drawn)
        if (!keys.contains(it.card.key) && it.slot.depth < 3)
          (card: it.card, from: it.slot),
    ];
    _reflow.forward(from: 0);
  }

  void _onReflowStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    setState(() {
      _reflowFrom = null;
      _leaving = const [];
    });
  }

  List<_Placed> _layout() {
    final from = _reflowFrom;
    final t = _reflowProgress.value;
    final position = _position.value;
    _Slot slotAt(int index) {
      final slot = _slotOf(index - position);
      if (from == null) return slot;
      final start =
          from[_cards[index].key] ??
          (pose: _faded(slot.pose), depth: slot.depth);
      return _lerpSlot(start, slot, t);
    }

    return [
      for (var i = 0; i < _cards.length; i++)
        (card: _cards[i], slot: slotAt(i), leaving: false),
      for (final (:card, from: start) in _leaving)
        (card: card, slot: _lerpSlot(start, _exitOf(start), t), leaving: true),
    ];
  }

  void _settle(int index) {
    final target = _cycles ? index : 0;
    setState(() {
      _target = target;
      _shownKey = _cards[_indexOf(target)].key;
    });
    if (context.disableAnimations) {
      _position.value = target.toDouble();
      return;
    }
    _position.animateTo(
      target.toDouble(),
      duration: _settleDuration,
      curve: _settleCurve,
    );
  }

  void _step(int delta) => _settle(_target + delta);

  double _resist(double value) => _cycles ? value : value * _overscroll;

  void _onDragStart(DragStartDetails details) {
    _position.stop();
    _dragging = true;
    _dragOrigin = _target.toDouble();
    _dragDistance = 0;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_dragging) return;
    _dragDistance += details.delta.dy;
    _position.value = _resist(_dragOrigin + _dragDistance / _dragExtent);
  }

  void _onDragEnd(DragEndDetails details) {
    if (!_dragging) return;
    _dragging = false;
    final velocity = details.primaryVelocity ?? 0;
    var target = _dragOrigin.round();
    if (_dragDistance > _flipDistance || velocity > _flipVelocity) {
      target += 1;
    } else if (_dragDistance < -_flipDistance || velocity < -_flipVelocity) {
      target -= 1;
    }
    _settle(target);
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (event) {
      final scroll = event as PointerScrollEvent;
      final last = _lastWheel;
      if (last != null && scroll.timeStamp - last < _wheelInterval) return;
      if (scroll.scrollDelta.dy.abs() < 1) return;
      _lastWheel = scroll.timeStamp;
      _step(scroll.scrollDelta.dy > 0 ? 1 : -1);
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      _ => 0,
    };
    if (direction == 0) return KeyEventResult.ignored;
    _step(direction);
    return KeyEventResult.handled;
  }

  /// Where a card [offset] places from the front sits in the stack. Once the
  /// deck cycles, the card that passes the front leaves forward over the
  /// first half of the step and over the second drops in from one layer
  /// behind the rear, fading in as it settles there.
  _Slot _slotOf(double offset) {
    final count = _cards.length;
    if (!_cycles) return (pose: _poseAt(offset), depth: offset);
    var wrapped = offset % count;
    if (wrapped > count - 1) wrapped -= count;
    if (wrapped >= 0) return (pose: _poseAt(wrapped), depth: wrapped);
    final passed = -wrapped;
    if (passed <= 0.5) {
      final forward = -passed * 2;
      return (pose: _poseAt(forward), depth: forward);
    }
    final arrived = passed * 2 - 1;
    final depth = count - arrived;
    final pose = _poseAt(depth);
    return (pose: _lerpPose(_faded(pose), pose, arrived), depth: depth);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colorScheme;
    final fill = SurfaceLevel.floatingOf(colors).colorOf(colors);
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Semantics(
        container: true,
        value: widget.positionLabel(_indexOf(_target) + 1, _cards.length),
        child: Listener(
          onPointerSignal: _onPointerSignal,
          child: GestureDetector(
            onVerticalDragStart: _onDragStart,
            onVerticalDragUpdate: _onDragUpdate,
            onVerticalDragEnd: _onDragEnd,
            onVerticalDragCancel: () => _onDragEnd(DragEndDetails()),
            child: AnimatedBuilder(
              animation: Listenable.merge([_position, _reflow]),
              builder: (context, _) {
                final placed =
                    _layout()
                        .where((it) => it.slot.depth > -1 && it.slot.depth < 3)
                        .toList()
                      ..sort((a, b) => b.slot.depth.compareTo(a.slot.depth));
                return Stack(
                  clipBehavior: Clip.none,
                  fit: StackFit.expand,
                  children: [
                    for (final (:card, :slot, :leaving) in placed)
                      _placeCard(
                        card: card,
                        pose: slot.pose,
                        front: !leaving && slot.depth.abs() < .5,
                        fill: fill,
                        shadows: slot.depth < .5
                            ? _frontShadows(colors)
                            : _backShadows(colors),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeCard({
    required LiveActivityCard card,
    required _Pose pose,
    required bool front,
    required Color fill,
    required List<BoxShadow> shadows,
  }) {
    return ExcludeFocus(
      key: card.key,
      excluding: !front,
      child: ExcludeSemantics(
        excluding: !front,
        child: IgnorePointer(
          ignoring: !front,
          child: Opacity(
            opacity: pose.opacity.clamp(0, 1),
            child: Transform(
              alignment: Alignment.center,
              transform: _transformOf(pose),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: fill,
                  shape: AppShape.all(AppCorner.alert),
                  shadows: shadows,
                ),
                child: TickerMode(
                  enabled: front,
                  child: RepaintBoundary(child: card),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

List<BoxShadow> _frontShadows(ColorScheme colorScheme) => [
  BoxShadow(
    color: colorScheme.shadow.withValues(alpha: 0.16),
    blurRadius: 40,
    offset: const Offset(0, 16),
  ),
  BoxShadow(
    color: colorScheme.shadow.withValues(alpha: 0.06),
    blurRadius: 6,
    offset: const Offset(0, 2),
  ),
];

List<BoxShadow> _backShadows(ColorScheme colorScheme) => [
  BoxShadow(
    color: colorScheme.shadow.withValues(alpha: 0.08),
    blurRadius: 18,
    offset: const Offset(0, 6),
  ),
];
