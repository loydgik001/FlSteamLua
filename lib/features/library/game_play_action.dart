import 'package:flutter/widgets.dart';

import '../../app/widgets.dart' show showAction;
import '../../core/game_entry.dart';
import '../../core/game_launch_mode.dart';
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import 'game_versions.dart';
import 'library_service.dart';

bool hasRunningGameTask(TaskCenter tasks, int appId) => tasks.tasks.any(
  (task) => task.appId == appId && task.status == TaskStatus.running,
);

Future<void> playLibraryGame(
  BuildContext context, {
  required GameEntry game,
  required LibraryService library,
  required TaskCenter tasks,
  GameLaunchMode? mode,
  bool goldbergLan = false,
  List<String> launchArguments = const [],
  int? steamLaunchOption,
  GameLaunch? gameLaunchOption,
}) async {
  if (hasRunningGameTask(tasks, game.appId)) return;
  final labels = context.l10n;
  final title = game.isRunning
      ? labels.stop(game.name)
      : game.isInstalled
      ? labels.launch(game.name)
      : labels.installWithSteam;
  await showAction(
    context,
    () => tasks.run(title, (task) async {
      task.checkCancelled();
      if (game.isRunning) {
        await library.stop(game.appId);
      } else if (goldbergLan) {
        await library.launchGoldbergLan(game.appId, task: task);
      } else if (game.isInstalled) {
        await library.launch(
          game.appId,
          mode: mode,
          launchArguments: launchArguments,
          steamLaunchOption: steamLaunchOption,
          gameLaunchOption: gameLaunchOption,
          task: task,
        );
      } else {
        await library.install(game.appId);
      }
    }, appId: game.appId),
  );
}
