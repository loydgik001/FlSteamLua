import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/game_entry.dart';
import '../../core/game_launch_mode.dart';
import 'game_versions.dart';

const _windows = {'windows'};
const _supportedArchitectures = {'64', '32'};
final _launchListSeparator = RegExp(r'[,\s;]+');

List<GameLaunch> availableGameLaunchOptions(
  SteamGameVersion? version, {
  required String branch,
}) {
  if (version == null) return const [];
  final installedBranch = branch.trim().toLowerCase().isEmpty
      ? 'public'
      : branch.trim().toLowerCase();
  final selected = <String, ({GameLaunch launch, int score})>{};
  for (final launch in version.launches) {
    if (launch.executable.isEmpty) continue;
    final systems = _tokens(launch.osList);
    if (systems.isNotEmpty && !systems.any(_windows.contains)) continue;
    final architectures = _tokens(launch.osArch);
    if (architectures.isNotEmpty &&
        !architectures.any(_supportedArchitectures.contains)) {
      continue;
    }
    final betaKey = launch.betaKey.trim().toLowerCase();
    if (betaKey.isNotEmpty && betaKey != installedBranch) continue;

    final option = launch.steamOption;
    final key = option == null
        ? 'direct:${launch.executable}\u0000${launch.arguments}\u0000${launch.workingDirectory}'
        : 'option:$option';
    final score = architectures.contains('64')
        ? 2
        : architectures.contains('32')
        ? 1
        : 0;
    final existing = selected[key];
    if (existing == null || score > existing.score) {
      selected[key] = (launch: launch, score: score);
    }
  }
  return List.unmodifiable([for (final entry in selected.values) entry.launch]);
}

class GameLaunchCommand {
  const GameLaunchCommand({
    required this.executable,
    required this.arguments,
    required this.workingDirectory,
    required this.runInShell,
  });

  final String executable;
  final List<String> arguments;
  final String workingDirectory;
  final bool runInShell;
}

GameLaunchCommand resolveGameLaunchCommand(GameEntry game, GameLaunch launch) {
  final root = _installRoot(game);
  final executable = _resolveWithin(root, launch.executable);
  if (!File(executable).existsSync()) {
    throw const GameLaunchException(GameLaunchFailure.executableMissing);
  }
  final workingDirectory = launch.workingDirectory.trim().isEmpty
      ? p.dirname(executable)
      : _resolveWithin(root, launch.workingDirectory, allowRoot: true);
  if (!Directory(workingDirectory).existsSync()) {
    throw const GameLaunchException(GameLaunchFailure.invalidExecutable);
  }
  final extension = p.extension(executable).toLowerCase();
  return GameLaunchCommand(
    executable: executable,
    arguments: parseWindowsCommandLineArguments(launch.arguments),
    workingDirectory: workingDirectory,
    runInShell: extension == '.bat' || extension == '.cmd',
  );
}

List<String> parseWindowsCommandLineArguments(String commandLine) {
  if (commandLine.trim().isEmpty) return const [];
  final arguments = <String>[];
  final current = StringBuffer();
  var inQuotes = false;
  var hasToken = false;

  void finishToken() {
    if (!hasToken) return;
    arguments.add(current.toString());
    current.clear();
    hasToken = false;
  }

  for (var index = 0; index < commandLine.length; index++) {
    final character = commandLine[index];
    if (character == ' ' ||
        character == '\t' ||
        character == '\r' ||
        character == '\n') {
      if (inQuotes) {
        current.write(character);
        hasToken = true;
      } else {
        finishToken();
      }
      continue;
    }
    if (character == '\\') {
      var slashes = 0;
      while (index < commandLine.length && commandLine[index] == '\\') {
        slashes++;
        index++;
      }
      if (index < commandLine.length && commandLine[index] == '"') {
        current.write('\\' * (slashes ~/ 2));
        hasToken = true;
        if (slashes.isEven) {
          inQuotes = !inQuotes;
        } else {
          current.write('"');
        }
      } else {
        current.write('\\' * slashes);
        hasToken = true;
        index--;
      }
      continue;
    }
    if (character == '"') {
      hasToken = true;
      if (inQuotes &&
          index + 1 < commandLine.length &&
          commandLine[index + 1] == '"') {
        current.write('"');
        index++;
      } else {
        inQuotes = !inQuotes;
      }
      continue;
    }
    current.write(character);
    hasToken = true;
  }
  if (inQuotes) {
    throw const GameLaunchException(GameLaunchFailure.invalidArguments);
  }
  finishToken();
  return List.unmodifiable(arguments);
}

String _installRoot(GameEntry game) {
  final installPath = game.installPath;
  if (installPath == null || installPath.trim().isEmpty) {
    throw const GameLaunchException(GameLaunchFailure.executableMissing);
  }
  return p.normalize(p.absolute(installPath));
}

String _resolveWithin(String root, String relative, {bool allowRoot = false}) {
  final normalized = relative.trim().replaceAll(r'\', '/');
  if (normalized.isEmpty ||
      RegExp(r'^[a-zA-Z]:').hasMatch(normalized) ||
      p.windows.isAbsolute(normalized) ||
      p.posix.isAbsolute(normalized)) {
    throw const GameLaunchException(GameLaunchFailure.invalidExecutable);
  }
  final target = p.normalize(
    p.absolute(p.joinAll([root, ...p.posix.split(normalized)])),
  );
  if (!p.isWithin(root, target) && !(allowRoot && p.equals(root, target))) {
    throw const GameLaunchException(GameLaunchFailure.invalidExecutable);
  }
  return target;
}

Set<String> _tokens(String value) => {
  for (final token in value.toLowerCase().split(_launchListSeparator))
    if (token.isNotEmpty) token,
};
