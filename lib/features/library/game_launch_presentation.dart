import '../../core/game_launch_mode.dart';
import '../../l10n/app_localizations.dart';

String gameLaunchModeLabel(AppLocalizations labels, GameLaunchMode mode) =>
    switch (mode) {
      GameLaunchMode.steam => labels.gameLaunchModeSteam,
      GameLaunchMode.steamReadyExecutable => labels.gameLaunchModeSteamReady,
      GameLaunchMode.executableOnly => labels.gameLaunchModeExecutableOnly,
    };

String gameLaunchModeDescription(
  AppLocalizations labels,
  GameLaunchMode mode,
) => switch (mode) {
  GameLaunchMode.steam => labels.gameLaunchModeSteamDescription,
  GameLaunchMode.steamReadyExecutable =>
    labels.gameLaunchModeSteamReadyDescription,
  GameLaunchMode.executableOnly =>
    labels.gameLaunchModeExecutableOnlyDescription,
};
