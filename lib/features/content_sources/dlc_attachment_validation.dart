import 'dart:convert';

import '../dlc_management/dlc_attachment.dart';
import 'lua_import_summary.dart';

class DlcAttachmentValidationException implements Exception {
  DlcAttachmentValidationException({
    Iterable<int> missingDlcIds = const [],
    Iterable<int> missingDepotIds = const [],
  }) : missingDlcIds = _orderedIds(missingDlcIds),
       missingDepotIds = _orderedIds(missingDepotIds);

  final List<int> missingDlcIds;
  final List<int> missingDepotIds;

  @override
  String toString() =>
      'DLC content is incomplete or does not match the selected plan. '
      'DLC IDs: ${missingDlcIds.join(', ')}. '
      'Depot IDs: ${missingDepotIds.join(', ')}.';
}

void validateDlcAttachmentContent({
  required int appId,
  required List<int> luaBytes,
  required DlcAttachmentPlan plan,
}) {
  if (plan.selectedAppIds.isEmpty) return;
  if (plan.appId != appId) {
    throw DlcAttachmentValidationException(missingDlcIds: plan.selectedAppIds);
  }
  final summary = LuaImportSummary.parse(
    source: utf8.decode(luaBytes),
    targetAppId: appId,
    storeDlcIds: plan.selectedAppIds,
  );
  final appCommands = <int, List<LuaImportCommand>>{};
  final tokenCommands = <int, List<LuaImportCommand>>{};
  for (final command in summary.commands) {
    if (command.kind == LuaImportCommandKind.addAppId) {
      appCommands.putIfAbsent(command.appId, () => []).add(command);
    } else if (command.kind == LuaImportCommandKind.addToken) {
      tokenCommands.putIfAbsent(command.appId, () => []).add(command);
    }
  }
  final missingDlcIds = plan.selectedAppIds.difference(
    appCommands.keys.toSet(),
  );
  final missingDepotIds = <int>{};
  for (final dlc in plan.requiredDepotKeys.entries) {
    for (final depot in dlc.value.entries) {
      final commands = (appCommands[depot.key] ?? const <LuaImportCommand>[])
          .where((command) => command.value != null)
          .toList(growable: false);
      final expected = depot.value.toLowerCase();
      if (commands.isEmpty ||
          commands.any(
            (command) =>
                !command.hasDepotKey ||
                command.value!.toLowerCase() != expected,
          )) {
        missingDlcIds.add(dlc.key);
        missingDepotIds.add(depot.key);
      }
    }
  }
  for (final entry in plan.entries) {
    final commands = tokenCommands[entry.appId];
    if (entry.token != null &&
        commands != null &&
        commands.any(
          (command) => command.value != null && command.value != entry.token,
        )) {
      missingDlcIds.add(entry.appId);
    }
  }
  if (missingDlcIds.isNotEmpty || missingDepotIds.isNotEmpty) {
    throw DlcAttachmentValidationException(
      missingDlcIds: missingDlcIds,
      missingDepotIds: missingDepotIds,
    );
  }
}

List<int> _orderedIds(Iterable<int> ids) =>
    List.unmodifiable(ids.toSet().toList()..sort());
