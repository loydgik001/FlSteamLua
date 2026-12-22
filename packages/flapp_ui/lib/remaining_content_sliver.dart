// SPDX-License-Identifier: GPL-3.0-only
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Centers content below earlier slivers and grows when that content is taller
/// than the remaining viewport, keeping it in the parent's scroll region.
class RemainingContentSliver extends StatelessWidget {
  const RemainingContentSliver({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) => SliverToBoxAdapter(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: math.max(
            0.0,
            constraints.viewportMainAxisExtent -
                constraints.precedingScrollExtent,
          ),
        ),
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [child],
          ),
        ),
      ),
    ),
  );
}
