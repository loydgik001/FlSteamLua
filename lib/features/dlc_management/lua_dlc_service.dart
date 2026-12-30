import 'dart:convert';

import '../../core/game_entry.dart';
import '../../core/task_center.dart';
import '../content_sources/lua_import_summary.dart';
import '../content_sources/content_resolver.dart';
import '../content_sources/content_source_registry.dart';
import '../library/library_service.dart';
import '../store/store_service.dart';
import 'dlc_attachment_service.dart';
import 'lua_dlc_document.dart';

export 'dlc_attachment.dart';
export 'lua_dlc_document.dart';

enum LuaDlcSaveException implements Exception { missingLua, sourceChanged }

class LuaDlcSnapshot {
  LuaDlcSnapshot({
    required this.game,
    required this.source,
    required List<int> officialDlcIds,
    required this.document,
    required this.canEdit,
    Map<int, Set<int>> dlcDepotIds = const {},
    Iterable<int> knownDlcIds = const [],
    this.catalog,
  }) : officialDlcIds = List.unmodifiable(officialDlcIds),
       dlcDepotIds = {
         for (final entry in dlcDepotIds.entries)
           entry.key: Set<int>.of(entry.value),
       },
       _knownDlcIds = {...officialDlcIds, ...knownDlcIds};

  final GameEntry game;
  final String source;
  final List<int> officialDlcIds;
  final bool canEdit;
  final Map<int, Set<int>> dlcDepotIds;
  final Set<int> _knownDlcIds;
  SteamDlcCatalog? catalog;
  LuaDlcDocument document;

  int get appId => game.appId;

  bool get isDirty => document.source != source;

  SteamDlcInfo infoFor(int appId) =>
      catalog?.dlcs[appId] ?? SteamDlcInfo(appId: appId);

  Set<int> missingDepotKeys(LuaDlcEntry entry) => DlcAttachmentCandidate(
    info: infoFor(entry.appId),
    luaEntry: entry,
  ).missingDepotIds;

  List<DlcAttachmentCandidate> get officialDlc => [
    for (final id in officialDlcIds)
      DlcAttachmentCandidate(
        info: infoFor(id),
        luaEntry: LuaDlcEntry(appId: id),
      ),
  ];
}

class LuaDlcSaveResult {
  const LuaDlcSaveResult({
    required this.snapshot,
    required this.changed,
    required this.validation,
  });

  final LuaDlcSnapshot snapshot;
  final int changed;
  final LuaValidationResult validation;
}

class LuaDlcService {
  LuaDlcService({
    required this.library,
    required this.store,
    required this.sources,
    required this.resolver,
  });

  final LibraryService library;
  final StoreService store;
  final ContentSourceRegistry sources;
  final ContentResolver resolver;
  late final SteamDlcCatalogService _catalogs = SteamDlcCatalogService(
    keyCache: sources.keyCache,
  );
  late final DlcAttachmentService _attachments = DlcAttachmentService(
    sources: sources,
    catalogs: _catalogs,
  );

  Future<LuaDlcSnapshot> load(
    GameEntry game, {
    Future<void>? cancelled,
    bool forceRefresh = false,
  }) async {
    final current = library.games
        .where((item) => item.appId == game.appId)
        .firstOrNull;
    final canEdit = current?.hasLua == true;
    final source = canEdit ? await library.readLua(game.appId) : '';
    var catalog = await _catalogs.load(game.appId, forceRefresh: forceRefresh);
    catalog = await _classifyLuaDlcIds(catalog, source);
    final ids = catalog.dlcIds;
    return LuaDlcSnapshot(
      game: current ?? game,
      source: source,
      officialDlcIds: ids,
      document: LuaDlcDocument.parse(
        source: source,
        targetAppId: game.appId,
        knownDlcIds: ids,
        dlcDepotIds: catalog.dlcDepotIds,
      ),
      canEdit: canEdit,
      knownDlcIds: ids,
      dlcDepotIds: catalog.dlcDepotIds,
      catalog: catalog,
    );
  }

  Future<List<DlcAttachmentCandidate>> candidates(
    LuaDlcSnapshot snapshot, {
    String? sourceId,
    TaskContext? task,
  }) async {
    task?.checkCancelled();
    if (sourceId == null) return snapshot.officialDlc;

    final source = sources.source(sourceId);
    if (source.kind == ContentSourceKind.database) {
      final result = await _attachments.load(
        snapshot.catalog!,
        sourceId: sourceId,
        resolveMetadata: false,
        task: task,
      );
      return result.candidates;
    }

    final bundle = await resolver.resolve(
      snapshot.appId,
      ContentPlan(
        luaSourceId: sourceId,
        dlcIds: snapshot.officialDlcIds.toSet(),
      ),
      task: task,
    );
    task?.checkCancelled();
    final sourceLua = utf8.decode(bundle.lua!.bytes);
    final catalog = await _classifyLuaDlcIds(
      snapshot.catalog!,
      sourceLua,
      task: task,
    );
    _applyCatalog(snapshot, catalog);
    final knownDlcIds = catalog.dlcIds;
    final sourceDocument = LuaDlcDocument.parse(
      source: sourceLua,
      targetAppId: snapshot.appId,
      knownDlcIds: knownDlcIds,
      dlcDepotIds: snapshot.dlcDepotIds,
    );

    _registerDlcIds(snapshot, knownDlcIds);
    return [
      for (final entry in sourceDocument.entries)
        DlcAttachmentCandidate(
          info: snapshot.infoFor(entry.appId),
          luaEntry: entry,
        ),
    ];
  }

  Future<void> supplementKeys(
    LuaDlcSnapshot snapshot, {
    TaskContext? task,
  }) async {
    await resolveMetadata(snapshot, task: task);
  }

  Future<void> resolveMetadata(
    LuaDlcSnapshot snapshot, {
    Iterable<int>? ids,
    TaskContext? task,
    bool forceRefresh = false,
  }) async {
    final catalog = await _catalogs.resolve(
      snapshot.catalog!,
      ids: ids,
      task: task,
      forceRefresh: forceRefresh,
    );
    _applyCatalog(snapshot, catalog);
  }

  void _applyCatalog(LuaDlcSnapshot snapshot, SteamDlcCatalog catalog) {
    final merged = _catalogs.merge(snapshot.catalog!, catalog);
    snapshot.catalog = merged;
    snapshot.dlcDepotIds.clear();
    _registerDlcIds(snapshot, merged.dlcIds, dlcDepotIds: merged.dlcDepotIds);
  }

  static void _registerDlcIds(
    LuaDlcSnapshot snapshot,
    Iterable<int> knownDlcIds, {
    Map<int, Set<int>> dlcDepotIds = const {},
  }) {
    snapshot._knownDlcIds.addAll(knownDlcIds);
    for (final entry in dlcDepotIds.entries) {
      snapshot.dlcDepotIds.putIfAbsent(entry.key, () => {}).addAll(entry.value);
    }
    snapshot.document = LuaDlcDocument.parse(
      source: snapshot.document.source,
      targetAppId: snapshot.appId,
      knownDlcIds: snapshot._knownDlcIds,
      dlcDepotIds: snapshot.dlcDepotIds,
    );
  }

  int stageAdd(
    LuaDlcSnapshot snapshot,
    Iterable<LuaDlcEntry> additions, {
    bool manual = false,
  }) => _stage(snapshot, snapshot.document.merge(additions, manual: manual));

  int stageAddCandidates(
    LuaDlcSnapshot snapshot,
    Iterable<DlcAttachmentCandidate> candidates, {
    bool manual = false,
  }) => stageAdd(
    snapshot,
    candidates
        .where((candidate) => candidate.canAdd)
        .map((candidate) => candidate.luaEntry),
    manual: manual,
  );

  int stageRemove(LuaDlcSnapshot snapshot, int appId) =>
      _stage(snapshot, snapshot.document.remove(appId));

  int _stage(LuaDlcSnapshot snapshot, LuaDlcEdit edit) {
    if (!snapshot.canEdit) throw LuaDlcSaveException.missingLua;
    if (edit.changed == 0) return 0;
    snapshot.document = LuaDlcDocument.parse(
      source: edit.source,
      targetAppId: snapshot.appId,
      knownDlcIds: snapshot._knownDlcIds,
      dlcDepotIds: snapshot.dlcDepotIds,
    );
    return edit.changed;
  }

  Future<LuaDlcSaveResult> saveDraft(LuaDlcSnapshot snapshot) async {
    final game = library.games
        .where((item) => item.appId == snapshot.appId)
        .firstOrNull;
    if (!snapshot.canEdit || game?.hasLua != true) {
      throw LuaDlcSaveException.missingLua;
    }
    if (await library.readLua(snapshot.appId) != snapshot.source) {
      throw LuaDlcSaveException.sourceChanged;
    }
    if (!snapshot.isDirty) {
      return LuaDlcSaveResult(
        snapshot: snapshot,
        changed: 0,
        validation: const LuaValidationResult(LuaValidationStatus.notNeeded),
      );
    }
    final draft = snapshot.document.source;
    final validation = await library.saveLua(snapshot.appId, draft);
    return LuaDlcSaveResult(
      snapshot: LuaDlcSnapshot(
        game: game!,
        source: draft,
        officialDlcIds: snapshot.officialDlcIds,
        document: LuaDlcDocument.parse(
          source: draft,
          targetAppId: snapshot.appId,
          knownDlcIds: snapshot._knownDlcIds,
          dlcDepotIds: snapshot.dlcDepotIds,
        ),
        canEdit: true,
        dlcDepotIds: snapshot.dlcDepotIds,
        knownDlcIds: snapshot._knownDlcIds,
        catalog: snapshot.catalog,
      ),
      changed: 1,
      validation: validation,
    );
  }

  Future<SteamDlcCatalog> _classifyLuaDlcIds(
    SteamDlcCatalog catalog,
    String source, {
    TaskContext? task,
  }) async {
    final summary = LuaImportSummary.parse(
      source: source,
      targetAppId: catalog.appId,
      storeDlcIds: catalog.dlcIds,
    );
    return _catalogs.classify(catalog, summary.otherAppIds, task: task);
  }
}
