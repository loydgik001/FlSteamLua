import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../core/game_entry.dart';
import '../../core/game_launch_mode.dart';
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import 'game_launch_presentation.dart';
import 'game_play_action.dart';
import 'game_versions.dart';
import 'library_service.dart';

class GameLaunchOptionsButton extends StatelessWidget {
  const GameLaunchOptionsButton({
    super.key,
    required this.game,
    required this.library,
    required this.tasks,
    this.launches,
    this.loadLaunches,
    required this.defaultMode,
    this.showLabel = false,
    this.busy = false,
  }) : assert((launches == null) != (loadLaunches == null));

  final GameEntry game;
  final LibraryService library;
  final TaskCenter tasks;
  final ValueListenable<List<GameLaunch>>? launches;
  final Future<List<GameLaunch>> Function()? loadLaunches;
  final GameLaunchMode defaultMode;
  final bool showLabel;
  final bool busy;

  @override
  Widget build(BuildContext context) => ui.PopupAnchor(
    targetBuilder: (open) {
      final key = ValueKey('game-launch-options-${game.appId}');
      final labels = context.l10n;
      final onPressed = game.isRunning || busy ? null : open;
      const icon = ui.GlyphIcon(flapp.AppGlyphs.swap, size: 19);
      if (showLabel) {
        return ui.OutlinedButton.icon(
          key: key,
          onPressed: onPressed,
          icon: icon,
          label: Text(
            labels.otherLaunchMethods,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          style: ui.ButtonStyle.from(minimumSize: const Size(154, 46)),
        );
      }
      return ui.IconButton(
        key: key,
        tooltip: labels.otherLaunchMethods,
        onPressed: onPressed,
        icon: icon,
      );
    },
    popupBuilder: (_) {
      if (launches case final options?) {
        return ValueListenableBuilder<List<GameLaunch>>(
          valueListenable: options,
          builder: (_, entries, _) => _menu(context, entries),
        );
      }
      return _RoomLaunchMenu(
        load: loadLaunches!,
        menu: (entries) => _menu(context, entries),
      );
    },
  );

  Widget _menu(BuildContext context, List<GameLaunch> customLaunches) {
    final labels = context.l10n;
    return ui.PopupMenu(
      items: [
        for (final (index, mode) in GameLaunchMode.values.indexed)
          _modeItem(
            context,
            mode,
            section: index == 0
                ? ui.PopupMenuSection(title: labels.gameLaunchModes)
                : null,
          ),
        ui.PopupMenuItem(
          label: labels.gameLaunchModeGoldbergLan,
          subtitle: labels.gameLaunchModeGoldbergLanDescription,
          glyph: flapp.AppGlyphs.lanTransfer,
          section: ui.PopupMenuSection(title: labels.onlineLaunchOptions),
          onPressed: () => playLibraryGame(
            context,
            game: game,
            library: library,
            tasks: tasks,
            goldbergLan: true,
          ),
        ),
        ui.PopupMenuItem(
          label: labels.onlineFixOnly,
          glyph: flapp.AppGlyphs.connections,
          onPressed: () => playLibraryGame(
            context,
            game: game,
            library: library,
            tasks: tasks,
            launchArguments: const ['-onlinefix'],
          ),
        ),
        ui.PopupMenuItem(
          label: labels.onlineFixWithRealAppId,
          glyph: flapp.AppGlyphs.link,
          onPressed: () => playLibraryGame(
            context,
            game: game,
            library: library,
            tasks: tasks,
            launchArguments: const ['-onlinefix', '-realappid'],
          ),
        ),
        if (customLaunches.isNotEmpty)
          for (final (index, launch) in customLaunches.indexed)
            ui.PopupMenuItem(
              label: launch.description.isEmpty
                  ? p.basename(launch.executable)
                  : launch.description,
              detail: launch.type.isEmpty ? null : launch.type,
              glyph: flapp.AppGlyphs.logs,
              section: index == 0
                  ? ui.PopupMenuSection(title: labels.libraryLaunchOptions)
                  : null,
              onPressed: () => playLibraryGame(
                context,
                game: game,
                library: library,
                tasks: tasks,
                steamLaunchOption: launch.steamOption,
                gameLaunchOption: launch.steamOption == null ? launch : null,
              ),
            ),
      ],
    );
  }

  ui.PopupMenuItem _modeItem(
    BuildContext context,
    GameLaunchMode mode, {
    required ui.PopupMenuSection? section,
  }) => ui.PopupMenuItem(
    label: gameLaunchModeLabel(context.l10n, mode),
    glyph: switch (mode) {
      GameLaunchMode.steam => flapp.AppGlyphs.connections,
      GameLaunchMode.steamReadyExecutable => flapp.AppGlyphs.cloudDownload,
      GameLaunchMode.executableOnly => flapp.AppGlyphs.code,
    },
    checked: mode == defaultMode,
    section: section,
    onPressed: () => playLibraryGame(
      context,
      game: game,
      library: library,
      tasks: tasks,
      mode: mode,
    ),
  );
}

class _RoomLaunchMenu extends StatefulWidget {
  const _RoomLaunchMenu({required this.load, required this.menu});

  final Future<List<GameLaunch>> Function() load;
  final Widget Function(List<GameLaunch>) menu;

  @override
  State<_RoomLaunchMenu> createState() => _RoomLaunchMenuState();
}

class _RoomLaunchMenuState extends State<_RoomLaunchMenu> {
  late final _entries = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<GameLaunch>>(
    future: _entries,
    builder: (_, snapshot) => widget.menu(snapshot.data ?? const []),
  );
}
