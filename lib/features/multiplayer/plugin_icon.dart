import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;

import 'multiplayer_service.dart';

class MultiplayerPluginIcon extends StatelessWidget {
  const MultiplayerPluginIcon({
    super.key,
    required this.plugin,
    this.size = 36,
  });

  final MultiplayerPlugin plugin;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bytes = plugin.icon;
    final fallback = ui.GlyphIcon(flapp.AppGlyphs.puzzle, size: size);
    if (bytes == null) return fallback;
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
    return Image(
      image: ResizeImage(
        MemoryImage(bytes),
        width: pixels,
        height: pixels,
        policy: ResizeImagePolicy.fit,
      ),
      width: size,
      height: size,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
