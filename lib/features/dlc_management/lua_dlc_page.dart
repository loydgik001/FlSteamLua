import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/game_entry.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../content_sources/lua_structure_page.dart';
import '../content_sources/content_resolver.dart';
import '../content_sources/content_source_registry.dart';
import '../content_sources/lua_import_summary.dart';
import '../library/library_service.dart';
import '../library/manifest_validation_feedback.dart';
import '../store/store_service.dart';
import 'lua_dlc_service.dart';
import 'lua_dlc_status.dart';

enum _DraftDecision { save, discard }

class LuaDlcPage extends StatefulWidget {
  const LuaDlcPage({
    super.key,
    required this.game,
    required this.library,
    required this.store,
    required this.sources,
    required this.resolver,
    required this.tasks,
    this.service,
  });

  final GameEntry game;
  final LibraryService library;
  final StoreService store;
  final ContentSourceRegistry sources;
  final ContentResolver resolver;
  final TaskCenter tasks;
  final LuaDlcService? service;

  @override
  State<LuaDlcPage> createState() => _LuaDlcPageState();
}

class _LuaDlcPageState extends State<LuaDlcPage> {
  static const _listFadeExtent = 24.0;

  late final LuaDlcService _service =
      widget.service ??
      LuaDlcService(
        library: widget.library,
        store: widget.store,
        sources: widget.sources,
        resolver: widget.resolver,
      );
  final _currentScroll = ScrollController();
  final _sourceScroll = ScrollController();
  final _cancelled = Completer<void>();
  final Set<int> _requestedMetadata = {};
  LuaDlcSnapshot? _snapshot;
  List<DlcAttachmentCandidate> _candidates = const [];
  String? _sourceId;
  Object? _loadError;
  Object? _sourceError;
  bool _loading = true;
  bool _loadingSource = false;
  bool _supplementingKeys = false;
  bool _saving = false;
  bool _allowPop = false;
  bool _confirmingDraft = false;

  bool get _dirty =>
      _snapshot != null && _snapshot!.document.source != _snapshot!.source;
  int _request = 0;
  int _metadataRevision = 0;
  int _metadataCandidateRefreshes = 0;

  @override
  void initState() {
    super.initState();
    widget.sources.addListener(_sourcesChanged);
    unawaited(_load());
  }

  @override
  void dispose() {
    _cancelled.complete();
    widget.sources.removeListener(_sourcesChanged);
    _currentScroll.dispose();
    _sourceScroll.dispose();
    super.dispose();
  }

  List<ContentSourceDefinition> get _sources => widget.sources.sources
      .where(
        (source) =>
            source.enabled &&
            source.configurationComplete &&
            source.capabilities.contains(ContentCapability.lua),
      )
      .toList(growable: false);

  void _sourcesChanged() {
    if (!mounted) return;
    final removed =
        _sourceId != null && !_sources.any((source) => source.id == _sourceId);
    setState(() {
      if (removed) _sourceId = null;
    });
    if (removed && _snapshot != null) unawaited(_loadCandidates());
  }

  String get _sourceName =>
      _sources.where((source) => source.id == _sourceId).firstOrNull?.name ??
      context.l10n.luaDlcSteamCmdSource;

  bool get _isKeySource => _sources.any(
    (source) =>
        source.id == _sourceId && source.kind == ContentSourceKind.database,
  );

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final snapshot = await _service.load(
        widget.game,
        cancelled: _cancelled.future,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() => _snapshot = snapshot);
      _requestedMetadata.clear();
      await _loadCandidates(resolveMetadata: false);
      unawaited(
        _loadMetadata({
          ...snapshot.officialDlcIds,
          ...snapshot.document.entries.map((entry) => entry.appId),
        }, forceRefresh: forceRefresh),
      );
    } on StoreRequestCancelled {
      return;
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadCandidates({bool resolveMetadata = true}) async {
    final snapshot = _snapshot;
    if (snapshot == null) return;
    final request = ++_request;
    final metadataRevision = _metadataRevision;
    final sourceId = _sourceId;
    setState(() {
      _loadingSource = true;
      _sourceError = null;
      _candidates = const [];
    });
    try {
      var candidates = sourceId == null
          ? snapshot.officialDlc
          : await widget.tasks.run(
              context.l10n.dlcAnalysis2('${widget.game.appId}'),
              (task) =>
                  _service.candidates(snapshot, sourceId: sourceId, task: task),
              appId: widget.game.appId,
            );
      if (!mounted || request != _request) return;
      if (metadataRevision != _metadataRevision && _isKeySource) {
        candidates = await _service.candidates(snapshot, sourceId: sourceId);
        if (!mounted || request != _request) return;
      }
      setState(() => _candidates = candidates);
      if (resolveMetadata) {
        unawaited(_loadMetadata(candidates.map((item) => item.appId)));
      }
    } catch (error) {
      if (mounted && request == _request) {
        setState(() => _sourceError = error);
      }
    } finally {
      if (mounted && request == _request) {
        setState(() => _loadingSource = false);
      }
    }
  }

  Future<void> _loadMetadata(
    Iterable<int> ids, {
    bool forceRefresh = false,
  }) async {
    final pending = ids.where(_requestedMetadata.add).toList(growable: false);
    if (pending.isEmpty) return;
    try {
      while (mounted) {
        final snapshot = _snapshot!;
        await _service.resolveMetadata(
          snapshot,
          ids: pending,
          forceRefresh: forceRefresh,
        );
        forceRefresh = false;
        if (!mounted) return;
        // A save produces another snapshot while metadata is loading. Apply
        // the now-cached associations to that Lua before exposing actions.
        if (!identical(snapshot, _snapshot)) continue;
        setState(() => _metadataRevision++);
        await _refreshMetadataCandidates();
        return;
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _refreshMetadataCandidates() async {
    final request = _request;
    final sourceId = _sourceId;
    if (_loadingSource) return;
    setState(() => _metadataCandidateRefreshes++);
    try {
      while (mounted && request == _request) {
        final snapshot = _snapshot!;
        final candidates = sourceId == null
            ? snapshot.officialDlc
            : _isKeySource
            ? await _service.candidates(snapshot, sourceId: sourceId)
            : [
                for (final candidate in _candidates)
                  DlcAttachmentCandidate(
                    info: snapshot.infoFor(candidate.appId),
                    luaEntry: candidate.luaEntry,
                  ),
              ];
        if (!mounted || request != _request) return;
        if (!identical(snapshot, _snapshot)) continue;
        setState(() => _candidates = candidates);
        return;
      }
    } finally {
      if (mounted) setState(() => _metadataCandidateRefreshes--);
    }
  }

  Future<void> _supplementKeys() async {
    final snapshot = _snapshot!;
    final sourceId = _sourceId!;
    final request = _request;
    bool isCurrentRequest() =>
        mounted && request == _request && sourceId == _sourceId;
    var matchingKeys = false;
    setState(() => _supplementingKeys = true);
    try {
      await widget.tasks.run(context.l10n.luaDlcSupplementKeys, (task) async {
        await _service.supplementKeys(snapshot, task: task);
        if (!isCurrentRequest()) return;
        setState(() => _metadataCandidateRefreshes++);
        matchingKeys = true;
        while (isCurrentRequest()) {
          final current = _snapshot!;
          if (!identical(current, snapshot)) {
            await _service.resolveMetadata(current, task: task);
            if (!isCurrentRequest()) return;
            if (!identical(current, _snapshot)) continue;
          }
          final candidates = await _service.candidates(
            current,
            sourceId: sourceId,
            task: task,
          );
          if (!isCurrentRequest()) return;
          // Saving remains available during lookup. If it completed while
          // cached candidates were read, apply associations to its snapshot.
          if (!identical(current, _snapshot)) continue;
          setState(() {
            _candidates = candidates;
            _sourceError = null;
          });
          return;
        }
      }, appId: widget.game.appId);
      if (mounted && isCurrentRequest()) {
        appui.showAppSuccess(context, context.l10n.luaDlcKeyLookupComplete);
      }
    } catch (error) {
      if (mounted && isCurrentRequest()) appui.showAppError(context, error);
    } finally {
      if (mounted) {
        setState(() {
          _supplementingKeys = false;
          if (matchingKeys) _metadataCandidateRefreshes--;
        });
      }
    }
  }

  void _add(
    Iterable<DlcAttachmentCandidate> candidates, {
    bool manual = false,
  }) {
    if (_metadataCandidateRefreshes != 0 || _saving) return;
    final changed = _service.stageAddCandidates(
      _snapshot!,
      candidates,
      manual: manual,
    );
    setState(() {});
    appui.showAppFeedback(
      context,
      changed == 0
          ? context.l10n.luaDlcNoChanges
          : context.l10n.luaDlcDraftUpdated,
    );
  }

  void _remove(int appId) {
    if (_saving) return;
    final changed = _service.stageRemove(_snapshot!, appId);
    setState(() {});
    if (changed != 0) {
      appui.showAppFeedback(context, context.l10n.luaDlcDraftUpdated);
    }
  }

  Future<bool> _save() async {
    if (_saving || !_dirty) return !_dirty;
    setState(() => _saving = true);
    try {
      final result = await _service.saveDraft(_snapshot!);
      if (!mounted) return false;
      setState(() => _snapshot = result.snapshot);
      appui.showAppSuccess(
        context,
        context.l10n.luaSavedTheOriginalWasBackedUp,
      );
      showLuaValidationFeedback(
        context,
        result.validation,
        gameName: widget.game.name,
      );
      return true;
    } catch (error) {
      if (mounted) _showSaveError(error);
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _confirmDraft({required bool leaving}) async {
    if (_saving || _confirmingDraft) return false;
    if (!_dirty) return true;
    _confirmingDraft = true;
    try {
      final l10n = context.l10n;
      final choice = await ui.showFloatingDialog<_DraftDecision>(
        context: context,
        child: Builder(
          builder: (dialogContext) => ui.AlertDialog(
            title: l10n.luaDlcUnsavedTitle,
            actions: [
              ui.TextButton(
                key: const ValueKey('lua-dlc-keep-editing'),
                child: Text(l10n.cancel),
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
              ui.TextButton(
                key: const ValueKey('lua-dlc-discard'),
                child: Text(l10n.discard),
                onPressed: () =>
                    Navigator.of(dialogContext).pop(_DraftDecision.discard),
              ),
              ui.TextButton(
                key: const ValueKey('lua-dlc-save-and-continue'),
                child: Text(
                  leaving ? l10n.luaDlcSaveAndLeave : l10n.luaDlcSaveAndReload,
                ),
                onPressed: () =>
                    Navigator.of(dialogContext).pop(_DraftDecision.save),
              ),
            ],
            child: Text(l10n.theseChangesHaveNotBeenSavedToTheLuaFile),
          ),
        ),
      );
      if (!mounted || choice == null) return false;
      return choice == _DraftDecision.discard || await _save();
    } finally {
      _confirmingDraft = false;
    }
  }

  Future<void> _close() async {
    if (!await _confirmDraft(leaving: true) || !mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<void> _reload() async {
    if (!await _confirmDraft(leaving: false) || !mounted) return;
    await _load(forceRefresh: true);
  }

  void _showSaveError(Object error) =>
      appui.showAppError(context, switch (error) {
        LuaDlcSaveException.missingLua => context.l10n.luaDlcNoFile,
        LuaDlcSaveException.sourceChanged => context.l10n.luaDlcSourceChanged,
        _ => error,
      });

  Future<void> _inspectLua() {
    final snapshot = _snapshot!;
    return showLuaStructureSheet(
      context,
      summary: LuaImportSummary.parse(
        source: snapshot.document.source,
        targetAppId: snapshot.appId,
        storeDlcIds: snapshot.officialDlcIds,
      ),
      catalog: snapshot.catalog,
      catalogService: SteamDlcCatalogService(keyCache: widget.sources.keyCache),
    );
  }

  Widget _sourcePicker() => ui.PopupAnchor(
    key: const ValueKey('lua-dlc-source'),
    targetBuilder: (open) => Tooltip(
      message: context.l10n.luaDlcSourceLabel(_sourceName),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 190),
        child: ui.TonalButton(
          glyph: flapp.AppGlyphs.picker,
          label: _sourceName,
          onPressed: _saving ? null : open,
        ),
      ),
    ),
    popupBuilder: (_) => ui.PopupMenu(
      items: [
        ui.PopupMenuItem(
          label: context.l10n.luaDlcSteamCmdSource,
          glyph: flapp.AppGlyphs.appsList,
          checked: _sourceId == null,
          onPressed: () {
            setState(() => _sourceId = null);
            unawaited(_loadCandidates());
          },
        ),
        for (final source in _sources)
          ui.PopupMenuItem(
            label: source.name,
            glyph: source.kind == ContentSourceKind.database
                ? flapp.AppGlyphs.key
                : flapp.AppGlyphs.code,
            checked: _sourceId == source.id,
            onPressed: () {
              setState(() => _sourceId = source.id);
              unawaited(_loadCandidates());
            },
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return PopScope(
      canPop: (!_dirty && !_saving) || _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) unawaited(_close());
      },
      child: flapp.AppScaffold(
        title: '${context.l10n.dlcAnalysis}${_dirty ? ' *' : ''}',
        backAction: _close,
        trailingAction: ui.TonalButton(
          key: const ValueKey('lua-dlc-save'),
          glyph: flapp.AppGlyphs.check,
          label: context.l10n.save,
          onPressed: _dirty && !_saving && !_loading ? () => _save() : null,
        ),
        isLoading: _loading || _loadingSource || _supplementingKeys || _saving,
        actions: [
          _sourcePicker(),
          if (_isKeySource)
            flapp.DashboardIconButton(
              key: const ValueKey('lua-dlc-supplement-keys'),
              glyph: flapp.AppGlyphs.key,
              tooltip: context.l10n.luaDlcSupplementKeys,
              onPressed:
                  snapshot != null &&
                      !_loading &&
                      !_loadingSource &&
                      !_supplementingKeys &&
                      !_saving
                  ? _supplementKeys
                  : null,
            ),
          flapp.DashboardIconButton(
            key: const ValueKey('lua-dlc-inspect'),
            glyph: flapp.AppGlyphs.dataUsage,
            tooltip: context.l10n.contentImportLuaStructure,
            onPressed: snapshot?.canEdit == true && !_saving
                ? _inspectLua
                : null,
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('lua-dlc-refresh'),
            glyph: flapp.AppGlyphs.refresh,
            tooltip: context.l10n.refresh,
            onPressed:
                _loading || _loadingSource || _supplementingKeys || _saving
                ? null
                : _reload,
          ),
        ],
        body: Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            flapp.pageContentTopInset,
            16,
            16,
          ),
          child: _loadError != null
              ? _errorStatus(_loadError!, _reload)
              : snapshot == null
              ? const ui.ActivityIndicator.page()
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final left = _pane(current: true);
                    final right = _pane(current: false);
                    return constraints.maxWidth >= 720
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: left),
                              const SizedBox(width: 16),
                              Expanded(child: right),
                            ],
                          )
                        : Column(
                            children: [
                              Expanded(child: left),
                              const SizedBox(height: 16),
                              Expanded(child: right),
                            ],
                          );
                  },
                ),
        ),
      ),
    );
  }

  Widget _errorStatus(Object error, VoidCallback retry) => ui.NullStatus(
    label: appui.appErrorText(context, error),
    illustration: flapp.AppIllustration.error,
    action: ui.TonalButton(label: context.l10n.retry, onPressed: retry),
  );

  Widget _pane({required bool current}) {
    final snapshot = _snapshot!;
    final configuredIds = snapshot.document.entries
        .map((entry) => entry.appId)
        .toSet();
    var entries = current
        ? snapshot.document.entries
        : [
            for (final candidate in _candidates)
              if (!configuredIds.contains(candidate.appId)) candidate.luaEntry,
            for (final candidate in _candidates)
              if (configuredIds.contains(candidate.appId)) candidate.luaEntry,
          ];
    final candidateById = {for (final item in _candidates) item.appId: item};
    final groupHeaders = <int, (String, int)>{};
    if (!current && (_sourceId == null || _isKeySource)) {
      final groups = <String, List<LuaDlcEntry>>{};
      for (final entry in entries) {
        groups.putIfAbsent(_depotGroupKey(entry), () => []).add(entry);
      }
      final orderedGroups = groups.entries.toList()
        ..sort((first, second) => first.key.compareTo(second.key));
      entries = [for (final group in orderedGroups) ...group.value];
      for (final group in orderedGroups) {
        groupHeaders[group.value.first.appId] = (
          _depotGroupTitle(group.value.first),
          group.value.length,
        );
      }
    }
    final addable = _candidates.where((candidate) => candidate.canAdd).toList();
    final scroll = current ? _currentScroll : _sourceScroll;
    final error = current ? null : _sourceError;
    final loading = !current && _loadingSource;
    final paneId = current ? 'current' : 'source';
    return Column(
      key: ValueKey(current ? 'lua-dlc-current-pane' : 'lua-dlc-source-pane'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            4,
            4,
            ui.Scrollbar.gutterOf(context) + 4,
            0,
          ),
          child: ConstrainedBox(
            key: ValueKey('lua-dlc-$paneId-header'),
            constraints: BoxConstraints(
              minHeight: ui.TonalButtonSize.bar.button,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    current ? context.l10n.luaDlcCurrentTitle : _sourceName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ui.AppTextStyle.headline.of(
                      context,
                      emphasized: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ui.MetaChip(
                  key: ValueKey(
                    current ? 'lua-dlc-current-count' : 'lua-dlc-source-count',
                  ),
                  label: '${entries.length}',
                ),
                if (!current) ...[
                  const SizedBox(width: 8),
                  ui.TonalButton(
                    key: const ValueKey('lua-dlc-add-all'),
                    glyph: flapp.AppGlyphs.add,
                    label: context.l10n.luaDlcAddAll,
                    onPressed:
                        snapshot.canEdit &&
                            !_saving &&
                            _metadataCandidateRefreshes == 0 &&
                            !loading &&
                            addable.isNotEmpty
                        ? () => _add(addable)
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: error != null
              ? _errorStatus(error, _loadCandidates)
              : current && !snapshot.canEdit
              ? ui.NullStatus(
                  label: context.l10n.luaDlcNoFile,
                  illustration: flapp.AppIllustration.lua,
                )
              : ui.NullStatusSwitcher(
                  isLoading: loading,
                  isEmpty: entries.isEmpty,
                  nullStatus: ui.NullStatus(
                    label: current
                        ? context.l10n.luaDlcCurrentEmpty
                        : context.l10n.luaDlcSourceEmpty,
                    illustration: flapp.AppIllustration.lua,
                  ),
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: ui.FloatingBarScope(
                      inset: 0,
                      child: ui.Scrollbar(
                        key: ValueKey('lua-dlc-$paneId-scrollbar'),
                        controller: scroll,
                        child: flapp.FadeEdge(
                          key: ValueKey('lua-dlc-$paneId-fade'),
                          side: flapp.FadeEdgeSide.both,
                          extent: _listFadeExtent,
                          child: ui.KeyedAnimatedList<LuaDlcEntry>(
                            key: ValueKey('lua-dlc-$paneId-list'),
                            items: entries,
                            keyOf: (entry) => entry.appId,
                            controller: scroll,
                            separator: const SizedBox(height: 8),
                            padding: const EdgeInsets.fromLTRB(
                              0,
                              _listFadeExtent,
                              0,
                              _listFadeExtent,
                            ),
                            itemBuilder: (context, entry) => Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (groupHeaders[entry.appId]
                                    case final header?)
                                  ui.ListHeader(
                                    key: ValueKey(
                                      'lua-dlc-group-${_depotGroupKey(entry)}',
                                    ),
                                    title: header.$1,
                                    trailing: ui.MetaChip(
                                      label: '${header.$2}',
                                    ),
                                  ),
                                _tile(
                                  entry,
                                  current: current,
                                  candidate: candidateById[entry.appId],
                                  alreadyConfigured:
                                      !current &&
                                      configuredIds.contains(entry.appId),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  String _depotGroupKey(LuaDlcEntry entry) {
    final info = _snapshot!.infoFor(entry.appId);
    return switch (info.depotKind) {
      DlcDepotKind.shared when info.unusedDepotIds.isNotEmpty =>
        '0-unused-${(info.unusedDepotIds.toList()..sort()).join(',')}',
      DlcDepotKind.shared => '0-shared',
      DlcDepotKind.separate =>
        '1-${(info.depotIds.toList()..sort()).join(',')}',
      DlcDepotKind.unknown => '2-unknown',
    };
  }

  String _depotGroupTitle(LuaDlcEntry entry) {
    final info = _snapshot!.infoFor(entry.appId);
    return switch (info.depotKind) {
      DlcDepotKind.shared when info.unusedDepotIds.isNotEmpty =>
        context.l10n.luaDlcUnusedSeparateDepots(
          (info.unusedDepotIds.toList()..sort()).join(', '),
        ),
      DlcDepotKind.shared => context.l10n.luaDlcSharedDepot,
      DlcDepotKind.separate => context.l10n.luaDlcSeparateDepots(
        (info.depotIds.toList()..sort()).join(', '),
      ),
      DlcDepotKind.unknown => context.l10n.luaDlcDepotUnknown,
    };
  }

  Widget _tile(
    LuaDlcEntry entry, {
    required bool current,
    required DlcAttachmentCandidate? candidate,
    required bool alreadyConfigured,
  }) {
    final snapshot = _snapshot!;
    final metadata = snapshot.infoFor(entry.appId);
    final name = metadata.localizedName(
      Localizations.localeOf(context).languageCode,
    );
    final disabled = !current && candidate?.canAdd != true;
    final attachment = current || candidate == null
        ? DlcAttachmentCandidate(info: metadata, luaEntry: entry)
        : candidate;
    final missingKeys = attachment.missingDepotIds.toList()..sort();
    final canEdit =
        snapshot.canEdit &&
        !_saving &&
        !_loadingSource &&
        !disabled &&
        (current || _metadataCandidateRefreshes == 0);
    final action = canEdit
        ? () =>
              current ? _remove(entry.appId) : _add([candidate!], manual: true)
        : null;
    final disabledReason = metadata.depotKind == DlcDepotKind.unknown
        ? context.l10n.luaDlcDepotUnknown
        : _sourceId == null
        ? context.l10n.luaDlcSeparateNeedsKeySource
        : context.l10n.luaDlcMissingDepotKeys(missingKeys.join(', '));
    return GestureDetector(
      key: ValueKey(
        'lua-dlc-${current ? 'current' : 'candidate'}-${entry.appId}',
      ),
      onDoubleTap: current ? null : action,
      child: Opacity(
        key: ValueKey(
          'lua-dlc-opacity-${current ? 'current' : 'candidate'}-${entry.appId}',
        ),
        opacity: disabled ? .38 : 1,
        child: ui.Card(
          inert: true,
          radius: 20,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                flapp.AppImage(
                  url: metadata.imageUrl,
                  width: 88,
                  height: 52,
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name.isEmpty
                            ? context.l10n.contentImportAppIdLabel(entry.appId)
                            : name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ui.AppTextStyle.subheadline.of(
                          context,
                          emphasized: true,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            context.l10n.contentImportAppIdLabel(entry.appId),
                            style: ui.AppTextStyle.caption1
                                .of(context)
                                .copyWith(
                                  color: context.colorScheme.onSurfaceVariant,
                                ),
                          ),
                          LuaDlcStatus(
                            appId: entry.appId,
                            hasKey: entry.hasKey,
                            info: metadata,
                            missingKeys: missingKeys.toSet(),
                            showDetails: current,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                flapp.DashboardIconButton(
                  key: ValueKey(
                    'lua-dlc-${current ? 'remove' : 'add'}-${entry.appId}',
                  ),
                  glyph: current
                      ? flapp.AppGlyphs.remove
                      : alreadyConfigured
                      ? flapp.AppGlyphs.check
                      : flapp.AppGlyphs.add,
                  tooltip: current
                      ? context.l10n.removeDlc
                      : disabled
                      ? disabledReason
                      : alreadyConfigured
                      ? context.l10n.luaDlcApplySourceAgain
                      : context.l10n.addToLua,
                  selected: alreadyConfigured,
                  selectedBackgroundColor: context.colorScheme.primaryContainer,
                  selectedForegroundColor:
                      context.colorScheme.onPrimaryContainer,
                  onPressed: action,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
