// Adapted from FlClash dc3f620159197a3bfeb99f6d70185266d314de42,
// lib/views/proxies/group_tabs.dart. Uses page filters and editable groups.
// SPDX-License-Identifier: GPL-3.0-only
import 'dart:math';

import 'package:flapp_ui/flapp_ui.dart' show AppGlyphs;
import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../l10n/localization.dart';

const _stripInset = 16.0;
const _tabSpacing = 8.0;
const _tabPadding = 16.0;

class GroupTabs extends StatefulWidget implements PreferredSizeWidget {
  const GroupTabs({
    super.key,
    required this.names,
    required this.selected,
    required this.onSelected,
    required this.firstCustomIndex,
    required this.menuBuilder,
  });

  final List<String> names;
  final int selected;
  final ValueChanged<int> onSelected;
  final int firstCustomIndex;
  final List<PopupMenuItem> Function(String name) menuBuilder;

  @override
  Size get preferredSize => Size.fromHeight(
    TonalButtonSize.section.button + appBarContentGap + _stripInset,
  );

  @override
  State<GroupTabs> createState() => _GroupTabsState();
}

class _GroupTabsState extends State<GroupTabs> {
  static const _fadeExtent = 24.0;

  final _scrollController = ScrollController();
  final _hasMore = ValueNotifier(false);
  final _fade = ValueNotifier(0.0);
  _TabExtents? _extents;

  @override
  void didUpdateWidget(GroupTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected ||
        !listEquals(oldWidget.names, widget.names)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _hasMore.dispose();
    _fade.dispose();
    super.dispose();
  }

  void _reveal({bool jump = false}) {
    final extents = _extents;
    if (!mounted || extents == null || !_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    final index = widget.selected;
    if (!position.hasContentDimensions ||
        index < 0 ||
        index >= extents.widths.length) {
      return;
    }
    final center =
        _stripInset + extents.starts[index] + extents.widths[index] / 2;
    final target = (center - position.viewportDimension / 2).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (jump || context.disableAnimations) {
      position.jumpTo(target);
    } else {
      position.animateTo(
        target,
        duration: midDuration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  bool _handleMetrics(ScrollMetrics metrics) {
    _fade.value = (metrics.extentAfter / _fadeExtent).clamp(0.0, 1.0);
    final hasMore = metrics.maxScrollExtent > 0;
    if (hasMore != _hasMore.value) {
      _hasMore.value = hasMore;
      // The more button narrows the tabs it overflows.
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(jump: true));
    }
    return false;
  }

  Widget _buildMoreButton() {
    return TonalButtonTheme(
      size: TonalButtonSize.section,
      child: ElasticPress(
        child: PopupAnchor(
          targetBuilder: (open) => IconButton(
            tooltip: context.l10n.customGroups,
            onPressed: open,
            icon: const GlyphIcon(AppGlyphs.chevronDown),
          ),
          popupBuilder: (_) => PopupMenu(
            maxVisibleItems: 7,
            items: [
              for (final (index, group) in widget.names.indexed)
                PopupMenuItem(
                  label: group,
                  checked: index == widget.selected,
                  onPressed: () => widget.onSelected(index),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(int index) {
    final label = widget.names[index];
    final selected = index == widget.selected;
    final scheme = context.colorScheme;
    final tab = Card(
      isSelected: selected,
      fillsSelection: true,
      shape: AppShape.full,
      padding: const EdgeInsets.symmetric(horizontal: _tabPadding),
      onPressed: () => widget.onSelected(index),
      child: AnimatedDefaultTextStyle(
        duration: context.motionDuration(midDuration),
        style: AppTextStyle.subheadline
            .of(context, emphasized: true)
            .copyWith(
              color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
            ),
        child: EmojiText(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
    if (index < widget.firstCustomIndex) return tab;
    return ContextMenuRegion(
      menuBuilder: (_) => widget.menuBuilder(label),
      child: tab,
    );
  }

  Widget _buildTabs(_TabExtents extents, bool hasMore) {
    final last = widget.names.length - 1;
    return ListView.custom(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      padding: EdgeInsetsDirectional.only(
        start: _stripInset,
        end: hasMore ? 0 : _stripInset,
      ),
      itemExtentBuilder: (index, _) => index < extents.widths.length
          ? extents.widths[index] + (index < last ? _tabSpacing : 0)
          : null,
      childrenDelegate: _TabsDelegate(
        (_, index) => Padding(
          padding: EdgeInsetsDirectional.only(
            end: index < last ? _tabSpacing : 0,
          ),
          child: _tab(index),
        ),
        childCount: widget.names.length,
        extent: extents.total,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final extents = _extents = _TabExtents.of(context, widget.names, _extents);
    return Padding(
      padding: const EdgeInsets.only(
        top: appBarContentGap,
        bottom: _stripInset,
      ),
      child: SizedBox(
        height: TonalButtonSize.section.button,
        child: ValueListenableBuilder(
          valueListenable: _hasMore,
          builder: (_, hasMore, moreButton) {
            return Row(
              children: [
                Expanded(
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: (notification) =>
                        _handleMetrics(notification.metrics),
                    child: NotificationListener<ScrollUpdateNotification>(
                      onNotification: (notification) =>
                          _handleMetrics(notification.metrics),
                      child: CustomPaint(
                        foregroundPainter: _EdgeFadePainter(
                          // Overlays tabs, so it must match the backdrop behind.
                          color: Theme.of(context).scaffoldBackgroundColor,
                          fade: _fade,
                          extent: _fadeExtent,
                          textDirection: Directionality.of(context),
                        ),
                        child: _buildTabs(extents, hasMore),
                      ),
                    ),
                  ),
                ),
                if (hasMore)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: 8,
                      end: 16,
                    ),
                    child: moreButton,
                  ),
              ],
            );
          },
          child: _buildMoreButton(),
        ),
      ),
    );
  }
}

class _EdgeFadePainter extends CustomPainter {
  const _EdgeFadePainter({
    required this.color,
    required this.fade,
    required this.extent,
    required this.textDirection,
  }) : super(repaint: fade);

  final Color color;
  final ValueListenable<double> fade;
  final double extent;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = fade.value;
    if (opacity <= 0 || size.width <= 0 || size.height <= 0) {
      return;
    }
    final width = min(extent, size.width);
    final isLtr = textDirection == TextDirection.ltr;
    final rect = isLtr
        ? Rect.fromLTWH(size.width - width, 0, width, size.height)
        : Rect.fromLTWH(0, 0, width, size.height);
    final shader = LinearGradient(
      begin: isLtr ? Alignment.centerLeft : Alignment.centerRight,
      end: isLtr ? Alignment.centerRight : Alignment.centerLeft,
      colors: [
        color.withValues(alpha: 0),
        color.withValues(alpha: opacity),
      ],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_EdgeFadePainter oldDelegate) =>
      oldDelegate.color != color ||
      !identical(oldDelegate.fade, fade) ||
      oldDelegate.extent != extent ||
      oldDelegate.textDirection != textDirection;
}

/// The width each chip lays its label out at, worked out the way a
/// [Card]'s button sizes itself.
class _TabExtents {
  _TabExtents._(this._key, this.widths) : starts = _startsOf(widths);

  final Object _key;
  final List<double> widths;
  final List<double> starts;

  double get total => widths.isEmpty ? 0 : starts.last + widths.last;

  static List<double> _startsOf(List<double> widths) {
    final starts = <double>[];
    var start = 0.0;
    for (final width in widths) {
      starts.add(start);
      start += width + _tabSpacing;
    }
    return starts;
  }

  static _TabExtents of(
    BuildContext context,
    List<String> names,
    _TabExtents? previous,
  ) {
    final style = AppTextStyle.subheadline.of(context, emphasized: true);
    final minWidth = Card.minimumOf(context).minWidth;
    final padding = Card.paddingOf(
      context,
      const EdgeInsets.symmetric(horizontal: _tabPadding),
    ).horizontal;
    final key = (
      _NamesKey(names),
      style,
      MediaQuery.boldTextOf(context),
      MediaQuery.textScalerOf(context),
      Directionality.of(context),
      Localizations.maybeLocaleOf(context),
      minWidth,
      padding,
    );
    if (previous != null && previous._key == key) {
      return previous;
    }
    return _TabExtents._(key, [
      for (final name in names)
        max(
          minWidth,
          min(
                EmojiText.widthOf(context, name, style),
                PopupMenu.labelMaxWidth,
              ).ceilToDouble() +
              padding,
        ),
    ]);
  }
}

/// Reports the strip's whole extent, which a list of varied extents would
/// otherwise extrapolate from the chips it has built.
class _TabsDelegate extends SliverChildBuilderDelegate {
  _TabsDelegate(
    super.builder, {
    required super.childCount,
    required this.extent,
  }) : super(addAutomaticKeepAlives: false);

  final double extent;

  @override
  double? estimateMaxScrollOffset(
    int firstIndex,
    int lastIndex,
    double leadingScrollOffset,
    double trailingScrollOffset,
  ) => extent;
}

class _NamesKey {
  const _NamesKey(this.names);

  final List<String> names;

  @override
  bool operator ==(Object other) =>
      other is _NamesKey && listEquals(names, other.names);

  @override
  int get hashCode => Object.hashAll(names);
}
