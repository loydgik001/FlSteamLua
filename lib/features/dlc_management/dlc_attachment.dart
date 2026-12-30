import '../steam_protocol/steam_dlc_catalog.dart';
import 'lua_dlc_document.dart';

export '../steam_protocol/steam_dlc_catalog.dart';
export 'lua_dlc_document.dart' show LuaDlcEntry;

enum DlcAttachmentStatus { ready, missingDepotKeys, metadataPending }

class DlcAttachmentCandidate {
  factory DlcAttachmentCandidate({
    required SteamDlcInfo info,
    required LuaDlcEntry luaEntry,
  }) {
    final missing = <int>{
      if (info.depotKind == DlcDepotKind.separate)
        for (final id in info.depotIds)
          if (!luaEntry.depotKeys.containsKey(id) &&
              !(id == luaEntry.appId && luaEntry.key != null))
            id,
    };
    final status = switch (info.depotKind) {
      DlcDepotKind.shared => DlcAttachmentStatus.ready,
      DlcDepotKind.separate =>
        missing.isEmpty
            ? DlcAttachmentStatus.ready
            : DlcAttachmentStatus.missingDepotKeys,
      DlcDepotKind.unknown => DlcAttachmentStatus.metadataPending,
    };
    return DlcAttachmentCandidate._(
      info: info,
      luaEntry: _immutableEntry(luaEntry),
      status: status,
      missingDepotIds: Set.unmodifiable(missing),
    );
  }

  const DlcAttachmentCandidate._({
    required this.info,
    required this.luaEntry,
    required this.status,
    required this.missingDepotIds,
  });

  final SteamDlcInfo info;
  final LuaDlcEntry luaEntry;
  final DlcAttachmentStatus status;
  final Set<int> missingDepotIds;

  bool get canAdd => status == DlcAttachmentStatus.ready;
  int get appId => luaEntry.appId;
  String get name => info.name;
  String get headerImage => info.imageUrl;
  String? get key => luaEntry.key;
  Map<int, String> get depotKeys => luaEntry.depotKeys;
  String? get token => luaEntry.token;
  bool get hasKey => luaEntry.hasKey;
}

class DlcAttachmentResult {
  DlcAttachmentResult({
    required this.catalog,
    required this.sourceId,
    required Iterable<DlcAttachmentCandidate> candidates,
  }) : candidates = List.unmodifiable(candidates);

  final SteamDlcCatalog catalog;
  final String sourceId;
  final List<DlcAttachmentCandidate> candidates;

  Set<int> get addableIds => Set.unmodifiable({
    for (final candidate in candidates)
      if (candidate.canAdd) candidate.appId,
  });

  DlcAttachmentPlan planFor(Iterable<int> selectedIds) {
    final byId = {
      for (final candidate in candidates) candidate.appId: candidate,
    };
    final selected = <DlcAttachmentCandidate>[];
    for (final id in selectedIds.toSet()) {
      final candidate = byId[id];
      if (candidate == null || !candidate.canAdd) {
        throw DlcAttachmentException(appId: id, status: candidate?.status);
      }
      selected.add(candidate);
    }
    return DlcAttachmentPlan(
      appId: catalog.appId,
      sourceId: sourceId,
      entries: selected.map((candidate) => candidate.luaEntry),
      requiredDepotKeys: {
        for (final candidate in selected)
          candidate.appId: {
            if (candidate.info.depotKind == DlcDepotKind.separate)
              for (final depotId in candidate.info.depotIds)
                depotId: candidate.depotKeys[depotId] ?? candidate.key!,
          },
      },
    );
  }
}

class DlcAttachmentPlan {
  DlcAttachmentPlan({
    required this.appId,
    required this.sourceId,
    required Iterable<LuaDlcEntry> entries,
    required Map<int, Map<int, String>> requiredDepotKeys,
  }) : entries = List.unmodifiable(entries.map(_immutableEntry)),
       selectedAppIds = Set.unmodifiable(entries.map((entry) => entry.appId)),
       requiredDepotKeys = Map.unmodifiable({
         for (final entry in requiredDepotKeys.entries)
           entry.key: Map<int, String>.unmodifiable(entry.value),
       });

  const DlcAttachmentPlan.empty({required this.appId, required this.sourceId})
    : entries = const [],
      selectedAppIds = const {},
      requiredDepotKeys = const {};

  final int appId;
  final String sourceId;
  final List<LuaDlcEntry> entries;
  final Set<int> selectedAppIds;
  final Map<int, Map<int, String>> requiredDepotKeys;
}

class DlcAttachmentException implements Exception {
  const DlcAttachmentException({required this.appId, this.status});

  final int appId;
  final DlcAttachmentStatus? status;

  @override
  String toString() =>
      'DLC $appId cannot be attached: ${status?.name ?? 'unknown'}';
}

LuaDlcEntry _immutableEntry(LuaDlcEntry entry) => LuaDlcEntry(
  appId: entry.appId,
  key: entry.key,
  depotKeys: Map.unmodifiable(entry.depotKeys),
  token: entry.token,
);
