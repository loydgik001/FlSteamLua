import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../core/game_entry.dart';
import '../../l10n/localization.dart';
import '../library/game_launch_options_button.dart';
import '../library/game_play_action.dart';
import 'multiplayer_service.dart';

class RoomGameLaunch extends StatelessWidget {
  const RoomGameLaunch({
    super.key,
    required this.service,
    required this.game,
    required this.compact,
  });

  final MultiplayerService service;
  final GameEntry game;
  final bool compact;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([service.tasks, service.settings]),
    builder: (context, _) {
      final labels = context.l10n;
      final label = game.isRunning ? labels.running : labels.launchGame;
      final busy =
          game.isRunning || hasRunningGameTask(service.tasks, game.appId);
      final onPressed = busy
          ? null
          : () => playLibraryGame(
              context,
              game: game,
              library: service.library!,
              tasks: service.tasks,
            );
      const key = ValueKey('mp-room-launch');
      final icon = ui.GlyphIcon(
        flapp.AppGlyphs.playPause(0),
        size: 20,
        fill: 1,
      );
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          if (compact)
            ui.IconButton.filled(
              key: key,
              tooltip: label,
              onPressed: onPressed,
              icon: icon,
            )
          else
            Flexible(
              child: ui.FilledButton.icon(
                key: key,
                onPressed: onPressed,
                icon: icon,
                label: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          GameLaunchOptionsButton(
            game: game,
            library: service.library!,
            tasks: service.tasks,
            loadLaunches: () => service.gameLaunches(game),
            defaultMode: service.settings.gameLaunchMode,
            busy: busy,
          ),
        ],
      );
    },
  );
}
