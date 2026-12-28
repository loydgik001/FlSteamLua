enum GameLaunchMode { steam, steamReadyExecutable, executableOnly }

GameLaunchMode gameLaunchModeFromName(Object? value) => switch (value) {
  'steam' => GameLaunchMode.steam,
  'executableOnly' => GameLaunchMode.executableOnly,
  _ => GameLaunchMode.steamReadyExecutable,
};

enum GameLaunchFailure {
  executableMissing,
  invalidExecutable,
  invalidArguments,
  steamNotReady,
}

class GameLaunchException implements Exception {
  const GameLaunchException(this.failure);

  final GameLaunchFailure failure;

  @override
  String toString() => 'Game launch failed: ${failure.name}';
}
