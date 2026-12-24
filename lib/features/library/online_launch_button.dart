import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/widgets.dart';
import '../../core/game_entry.dart';
import '../../l10n/localization.dart';
import 'library_service.dart';

class OnlineLaunchButton extends StatelessWidget {
  const OnlineLaunchButton({
    super.key,
    required this.game,
    required this.library,
    this.showLabel = false,
    this.busy = false,
  });

  final GameEntry game;
  final LibraryService library;
  final bool showLabel;
  final bool busy;

  @override
  Widget build(BuildContext context) => ui.PopupAnchor(
    targetBuilder: (open) {
      final key = ValueKey('online-launch-${game.appId}');
      final label = context.l10n.onlineLaunch;
      final onPressed = game.isRunning || busy ? null : open;
      const icon = ui.GlyphIcon(flapp.AppGlyphs.connections, size: 19);
      if (showLabel) {
        return ui.OutlinedButton.icon(
          key: key,
          onPressed: onPressed,
          icon: icon,
          label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          style: ui.ButtonStyle.from(minimumSize: const Size(134, 46)),
        );
      }
      return ui.IconButton(
        key: key,
        tooltip: label,
        onPressed: onPressed,
        icon: icon,
      );
    },
    popupBuilder: (_) => ui.PopupMenu(
      items: [
        ui.PopupMenuItem(
          label: context.l10n.onlineFixOnly,
          glyph: flapp.AppGlyphs.connections,
          onPressed: () => showAction(
            context,
            () => library.launch(
              game.appId,
              launchArguments: const ['-onlinefix'],
            ),
          ),
        ),
        ui.PopupMenuItem(
          label: context.l10n.onlineFixWithRealAppId,
          glyph: flapp.AppGlyphs.link,
          onPressed: () => showAction(
            context,
            () => library.launch(
              game.appId,
              launchArguments: const ['-onlinefix', '-realappid'],
            ),
          ),
        ),
      ],
    ),
  );
}
