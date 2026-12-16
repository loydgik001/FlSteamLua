import 'dart:io';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:prism_ui/icons/icons.dart';

class SteamAvatar extends StatelessWidget {
  const SteamAvatar({
    super.key,
    required this.path,
    this.size = 32,
    this.shape,
  });

  final String? path;
  final double size;
  final OutlinedBorder? shape;

  @override
  Widget build(BuildContext context) {
    final path = this.path;
    final avatar = SizedBox.square(
      dimension: size,
      child: path == null
          ? _fallback(context)
          : Image.file(
              File(path),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _fallback(context),
            ),
    );
    final shape = this.shape;
    return shape == null
        ? ClipOval(child: avatar)
        : ClipPath(
            clipper: ShapeBorderClipper(shape: shape),
            child: avatar,
          );
  }

  Widget _fallback(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: Center(
      child: GlyphIcon(
        flapp.AppGlyphs.account,
        size: size * .58,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}
