import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/file_recovery_sheet.dart';
import '../library/manifest_validation_feedback.dart';
import '../dlc_management/dlc_attachment_service.dart';
import 'content_import_service.dart';
import 'content_resolver.dart';
import 'content_source_registry.dart';
import 'content_sources_page.dart';
import 'lua_import_summary.dart';
import 'lua_structure_page.dart';

ui.PagedSheetMotion _sheetMotionOf(BuildContext context) {
  final motion = appui.AppPageMotionScope.of(context);
  if (MediaQuery.disableAnimationsOf(context) ||
      motion == appui.AppPageMotion.none) {
    return ui.PagedSheetMotion.none;
  }
  return motion == appui.AppPageMotion.fade
      ? ui.PagedSheetMotion.fade
      : ui.PagedSheetMotion.card;
}

Future<ContentImportResult?> showContentImportDialog(
  BuildContext context, {
  required ContentSourceRegistry registry,
  required ContentResolver resolver,
  required ContentImportService importer,
  required TaskCenter tasks,
  required int appId,
  required String gameName,
  String? initialLuaSourceId,
  SteamDlcCatalogService? catalogService,
}) async {
  final result = await ui.showFormSheet<ContentImportResult>(
    context: context,
    props: ui.nestedPagedSheetProps,
    builder: (_) => ui.NestedPagedSheet(
      motion: _sheetMotionOf(context),
      builder: (_) => ContentImportDialog(
        registry: registry,
        resolver: resolver,
        importer: importer,
        tasks: tasks,
        appId: appId,
        gameName: gameName,
        initialLuaSourceId: initialLuaSourceId,
        catalogService: catalogService,
      ),
    ),
  );
  if (result != null && result.written.isNotEmpty && context.mounted) {
    if (showLuaValidationFeedback(
      context,
      result.validationOutcome,
      gameName: gameName,
    )) {
      return result;
    }
    appui.showAppFeedback(
      context,
      context.l10n.luaImportReady(gameName),
      level: flapp.MessageLevel.success,
      actionState: flapp.MessageActionState(
        actionText: context.l10n.installWithSteam,
        action: () async {
          try {
            if (!await launchUrl(Uri.parse('steam://install/$appId'))) {
              throw StateError('Steam could not open the installation page');
            }
          } catch (error) {
            if (context.mounted) appui.showAppError(context, error);
          }
        },
      ),
    );
  }
  return result;
}

class ContentImportDialog extends StatefulWidget {
  const ContentImportDialog({
    super.key,
    required this.registry,
    required this.resolver,
    required this.importer,
    required this.tasks,
    required this.appId,
    required this.gameName,
    this.initialLuaSourceId,
    this.catalogService,
  });
  final ContentSourceRegistry registry;
  final ContentResolver resolver;
  final ContentImportService importer;
  final TaskCenter tasks;
  final int appId;
  final String gameName;
  final String? initialLuaSourceId;
  final SteamDlcCatalogService? catalogService;

  @override
  State<ContentImportDialog> createState() => _ContentImportDialogState();
}

class _ContentImportDialogState extends State<ContentImportDialog> {
  String? _luaSource;
  String? _manifestSource;
  final _selectedDlcIds = <int>{};
  bool _pinManifests = false;
  bool _refreshMetadata = true;
  bool _overwrite = false;
  bool _busy = true;
  String? _taskId;
  ContentImportPreview? _preview;
  int _planRevision = 0;
  late final SteamDlcCatalogService _catalogService =
      widget.catalogService ??
      SteamDlcCatalogService(keyCache: widget.registry.keyCache);
  late final DlcAttachmentService _dlcAttachments = DlcAttachmentService(
    sources: widget.registry,
    catalogs: _catalogService,
  );
  SteamDlcCatalog? _catalog;
  late final Future<SteamDlcCatalog?> _catalogFuture;

  @override
  void initState() {
    super.initState();
    _initialize();
    _catalogFuture = _loadCatalog();
  }

  Future<SteamDlcCatalog?> _loadCatalog() async {
    try {
      final catalog = await _catalogService.load(widget.appId);
      if (!mounted) return catalog;
      setState(() => _catalog = catalog);
      final resolved = await _catalogService.resolve(catalog);
      if (mounted) setState(() => _catalog = resolved);
      return resolved;
    } catch (_) {
      // Preview and import still work while public metadata is unavailable.
      // The structure page reports incomplete classification and allows retry.
      return _catalog;
    }
  }

  bool _hasImportManifests(ContentSourceDefinition source) =>
      source.capabilities.contains(ContentCapability.manifestIds) ||
      source.capabilities.contains(ContentCapability.manifestFiles);

  List<ContentSourceDefinition> _manifestSourcesFor(
    ContentSourceDefinition? luaSource,
  ) => luaSource != null && _hasImportManifests(luaSource)
      ? [luaSource]
      : widget.registry.sources
            .where(
              (source) =>
                  source.enabled &&
                  !source.capabilities.contains(ContentCapability.lua) &&
                  _hasImportManifests(source),
            )
            .toList();

  Future<void> _initialize() async {
    try {
      await widget.registry.initialize();
      final luaSources = widget.registry.sources
          .where(
            (source) =>
                source.enabled &&
                source.capabilities.contains(ContentCapability.lua),
          )
          .toList();
      final remembered = widget.registry.importSelection();
      final readySources = luaSources
          .where((source) => source.configurationComplete)
          .toList();
      final requestedLua = luaSources
          .where((source) => source.id == widget.initialLuaSourceId)
          .firstOrNull;
      final rememberedLua =
          requestedLua ??
          luaSources
              .where((source) => source.id == remembered?.luaSourceId)
              .firstOrNull ??
          (readySources.length == 1 ? readySources.single : null);
      final manifestSource =
          remembered != null && rememberedLua?.id == remembered.luaSourceId
          ? _manifestSourcesFor(rememberedLua)
                .where((source) => source.id == remembered.manifestSourceId)
                .firstOrNull
                ?.id
          : null;
      if (!mounted) return;
      setState(() {
        _selectedDlcIds.clear();
        _luaSource = rememberedLua?.id;
        _manifestSource = manifestSource;
        _planRevision++;
        _preview = null;
        _overwrite = false;
        _busy = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        appui.showAppError(context, error);
      }
    }
  }

  void _changed(VoidCallback change) => setState(() {
    change();
    _planRevision++;
    _preview = null;
    _overwrite = false;
  });

  void _rememberSelection() {
    unawaited(
      widget.registry.rememberImportSelection(
        ContentImportSelection(
          luaSourceId: _luaSource,
          manifestSourceId: _manifestSource,
        ),
      ),
    );
  }

  Future<void> _configureSource(String? id) async {
    await ui
        .sheetNavigatorOf(context)
        .push(
          appui.buildAppPageRoute<void>(
            context: context,
            builder: (_) => ContentSourcesPage(
              registry: widget.registry,
              tasks: widget.tasks,
              initialSourceId: id,
            ),
          ),
        );
    if (!mounted) return;
    await _initialize();
  }

  Future<void> _prepare() async {
    final sourceId = _luaSource;
    if (_busy || sourceId == null) return;
    final revision = _planRevision;
    final selectedIds = Set<int>.unmodifiable(_selectedDlcIds);
    final manifestSource = _manifestSource;
    final pinManifests = _pinManifests;
    final refreshMetadata = _refreshMetadata;
    var selectionChanged = false;
    setState(() {
      _busy = true;
      _preview = null;
    });
    try {
      final preview = await widget.tasks.run(context.l10n.previewContent, (
        task,
      ) async {
        _taskId = task.task.id;
        var dlcPlan = DlcAttachmentPlan.empty(
          appId: widget.appId,
          sourceId: sourceId,
        );
        if (selectedIds.isNotEmpty) {
          final attachments = await _loadDlcAttachments(
            sourceId,
            refreshMetadata: refreshMetadata,
            task: task,
          );
          task.checkCancelled();
          if (revision != _planRevision) throw const TaskCancelled();
          final invalid = selectedIds.difference(attachments.addableIds);
          if (invalid.isNotEmpty) {
            selectionChanged = true;
            if (mounted) {
              _changed(() {
                _selectedDlcIds.removeAll(invalid);
                _catalog = attachments.catalog;
              });
            }
            throw DlcAttachmentValidationException(
              missingDlcIds: invalid,
              missingDepotIds: {
                for (final candidate in attachments.candidates)
                  if (invalid.contains(candidate.appId))
                    ...candidate.missingDepotIds,
              },
            );
          }
          dlcPlan = attachments.planFor(selectedIds);
          if (mounted) setState(() => _catalog = attachments.catalog);
        }
        final bundle = await widget.resolver.resolve(
          widget.appId,
          ContentPlan(
            luaSourceId: sourceId,
            manifestSourceId: manifestSource,
            dlcIds: selectedIds,
          ),
          pinManifests: pinManifests,
          refreshMetadata: refreshMetadata,
          task: task,
        );
        task.checkCancelled();
        return widget.importer.preview(bundle, dlcPlan: dlcPlan);
      }, appId: widget.appId);
      if (mounted && revision == _planRevision) {
        setState(() => _preview = preview);
      }
    } catch (error) {
      if (mounted && (revision == _planRevision || selectionChanged)) {
        _showImportError(error, selectionChanged: selectionChanged);
      }
    } finally {
      _taskId = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<DlcAttachmentResult> _loadDlcAttachments(
    String sourceId, {
    required bool refreshMetadata,
    TaskContext? task,
  }) async {
    final unavailable = context.l10n.contentImportSteamCmdDlcUnavailable;
    final catalog = await _catalogFuture;
    task?.checkCancelled();
    if (catalog == null) throw StateError(unavailable);
    return _dlcAttachments.load(
      _catalog ?? catalog,
      sourceId: sourceId,
      resolveMetadata: refreshMetadata,
      task: task,
    );
  }

  void _showImportError(Object error, {bool selectionChanged = false}) {
    if (error is DlcAttachmentValidationException) {
      final labels = context.l10n;
      appui.showAppError(
        context,
        [
          labels.contentImportDlcValidationFailed,
          if (error.missingDlcIds.isNotEmpty)
            labels.contentImportDlcInvalidAppIds(
              error.missingDlcIds.join(', '),
            ),
          if (error.missingDepotIds.isNotEmpty)
            labels.contentImportDlcInvalidDepotIds(
              error.missingDepotIds.join(', '),
            ),
          if (selectionChanged) labels.contentImportDlcReconfirm,
        ].join('\n'),
      );
      return;
    }
    appui.showAppError(context, error);
  }

  Future<void> _commit() async {
    final preview = _preview;
    if (_busy || preview == null) return;
    setState(() {
      _busy = true;
    });
    try {
      final result = await widget.tasks.run(context.l10n.importContent, (
        task,
      ) async {
        _taskId = task.task.id;
        return widget.importer.commit(
          preview,
          overwrite: _overwrite,
          task: task,
        );
      }, appId: widget.appId);
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (mounted) {
        _showImportError(error);
      }
    } finally {
      _taskId = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  LuaImportSummary? _luaSummaryFor(ContentImportPreview? preview) {
    final lua = preview?.bundle.lua;
    if (lua == null) return null;
    return LuaImportSummary.parse(
      source: utf8.decode(lua.bytes),
      targetAppId: widget.appId,
      storeDlcIds: _catalog?.dlcIds ?? const [],
      knownDepotIds: _catalog?.knownDepotIds ?? const [],
    );
  }

  Future<void> _pushDetail(WidgetBuilder builder) => Navigator.of(context).push(
    ui.PagedSheetRoute<void>(builder: builder, motion: _sheetMotionOf(context)),
  );

  Future<void> _openLuaStructure(ContentImportPreview preview) async {
    final summary = _luaSummaryFor(preview);
    if (summary == null) return;
    await showLuaStructureSheet(
      context,
      summary: summary,
      catalog: _catalog,
      catalogFuture: _catalogFuture,
      catalogService: _catalogService,
    );
  }

  Future<void> _openRawLua(ContentImportPreview preview) {
    final lua = preview.bundle.lua;
    if (lua == null) return Future.value();
    return _pushDetail((_) => _LuaSourcePage(source: utf8.decode(lua.bytes)));
  }

  Future<void> _openManifestCache(ContentImportPreview preview) => _pushDetail(
    (_) => _ManifestCachePage(
      entries: [
        for (final entry in preview.entries)
          if (entry.artifact.capability == ContentCapability.manifestFiles)
            entry,
      ],
    ),
  );

  Future<void> _openDlcSelection() async {
    final sourceId = _luaSource;
    if (_busy || sourceId == null) return;
    final revision = _planRevision;
    final refreshMetadata = _refreshMetadata;
    DlcAttachmentResult? attachments;
    setState(() => _busy = true);
    try {
      attachments = await widget.tasks.run(
        context.l10n.contentImportDlcSelection,
        (task) async {
          _taskId = task.task.id;
          return _loadDlcAttachments(
            sourceId,
            refreshMetadata: refreshMetadata,
            task: task,
          );
        },
        appId: widget.appId,
      );
    } catch (error) {
      if (mounted && revision == _planRevision) _showImportError(error);
    } finally {
      _taskId = null;
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted || revision != _planRevision || attachments == null) return;
    final result = attachments;
    setState(() => _catalog = result.catalog);
    final selected = await Navigator.of(context).push<Set<int>>(
      ui.PagedSheetRoute<Set<int>>(
        motion: _sheetMotionOf(context),
        builder: (_) =>
            _DlcSelectionPage(result: result, selected: _selectedDlcIds),
      ),
    );
    if (!mounted || revision != _planRevision || selected == null) return;
    _changed(() {
      _selectedDlcIds
        ..clear()
        ..addAll(selected);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.registry,
    builder: (context, _) {
      final luaSources = widget.registry.sources
          .where(
            (s) => s.enabled && s.capabilities.contains(ContentCapability.lua),
          )
          .toList();
      final selectedLua = luaSources
          .where((s) => s.id == _luaSource)
          .firstOrNull;
      final manifestSources = _manifestSourcesFor(selectedLua);
      final preview = _preview;
      final canSave =
          !_busy &&
          selectedLua != null &&
          selectedLua.configurationComplete &&
          (_manifestSource == null ||
              manifestSources.any(
                (source) =>
                    source.id == _manifestSource &&
                    source.configurationComplete,
              )) &&
          (preview == null || !preview.hasConflicts || _overwrite);
      return flapp.FormPage(
        title: context.l10n.contentImport,
        actions: [
          flapp.FormPageAction(
            glyph: flapp.AppGlyphs.undo,
            tooltip: context.l10n.fileRecoveryTitle,
            onPressed: _busy
                ? null
                : () async {
                    final restored = await showFileRecoverySheet(
                      context: context,
                      library: widget.importer.library,
                      tasks: widget.tasks,
                      appId: widget.appId,
                    );
                    if (restored && mounted) setState(() => _preview = null);
                  },
          ),
        ],
        onSave: preview == null ? _prepare : _commit,
        saveLabel: preview == null
            ? context.l10n.previewContent
            : context.l10n.importContent,
        saving: _busy,
        canSave: canSave,
        onCancel: () {
          final id = _taskId;
          if (_busy && id != null) {
            widget.tasks.cancel(id);
          } else {
            Navigator.of(context).pop();
          }
        },
        children: [
          ui.generateSection(
            title: context.l10n.game,
            items: [
              flapp.FormRow(
                title: context.l10n.game,
                trailing: Text(widget.gameName),
              ),
              flapp.FormRow(title: 'AppID', trailing: Text('${widget.appId}')),
            ],
          ),
          if (luaSources.isEmpty && !_busy)
            ui.ListFooter(text: context.l10n.contentImportNoLuaSource),
          ui.generateSection(
            title: context.l10n.contentSources,
            items: [
              flapp.FormRowSelect<String>(
                key: const ValueKey('content-import-lua-source'),
                title: context.l10n.luaContentSource,
                value: selectedLua?.id,
                options: [
                  for (final source in luaSources)
                    (
                      source.id,
                      source.configurationComplete
                          ? source.name
                          : context.l10n.sourceNeedsConfiguration(source.name),
                    ),
                ],
                enabled: !_busy,
                onChanged: (value) {
                  _changed(() {
                    if (_luaSource != value) {
                      _manifestSource = null;
                      _selectedDlcIds.clear();
                    }
                    _luaSource = value;
                  });
                  _rememberSelection();
                },
              ),
              flapp.FormRowSelect<String>(
                key: const ValueKey('content-import-manifest-source'),
                title: context.l10n.manifestContentSource,
                value: _manifestSource ?? '',
                options: [
                  ('', context.l10n.noManifestSource),
                  for (final source in manifestSources)
                    (
                      source.id,
                      source.configurationComplete
                          ? source.name
                          : context.l10n.sourceNeedsConfiguration(source.name),
                    ),
                ],
                enabled: !_busy,
                onChanged: (value) {
                  _changed(() {
                    _manifestSource = value == '' ? null : value;
                  });
                  _rememberSelection();
                },
              ),
            ],
          ),
          ui.generateSection(
            items: [
              ui.DecorationListItem(
                key: const ValueKey('import-configure-source'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.settings),
                title: Text(
                  selectedLua?.configurationComplete == false
                      ? context.l10n.sourceNeedsConfiguration(selectedLua!.name)
                      : context.l10n.configureContentSources,
                ),
                trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
                onPressed: _busy
                    ? null
                    : () => _configureSource(
                        selectedLua?.configurationComplete == false
                            ? selectedLua?.id
                            : null,
                      ),
              ),
              if (_manifestSource != null &&
                  _manifestSource != _luaSource &&
                  manifestSources.any(
                    (source) =>
                        source.id == _manifestSource &&
                        !source.configurationComplete,
                  ))
                ui.DecorationListItem(
                  title: Text(context.l10n.configureManifestSource),
                  onPressed: _busy
                      ? null
                      : () => _configureSource(_manifestSource),
                  trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
                ),
            ],
          ),
          if ((_catalog?.dlcIds.isNotEmpty ?? false) &&
              selectedLua?.kind == ContentSourceKind.database)
            ui.generateSection(
              title: context.l10n.includeDlc,
              items: [
                ui.DecorationListItem(
                  key: const ValueKey('content-import-dlc-selection'),
                  leading: const ui.GlyphIcon(flapp.AppGlyphs.dataUsage),
                  title: Text(context.l10n.contentImportDlcSelection),
                  subtitle: Text(
                    context.l10n.contentImportDlcSelectionSummary(
                      _selectedDlcIds.length,
                      _catalog!.dlcIds.length,
                    ),
                  ),
                  trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
                  onPressed: _busy ? null : _openDlcSelection,
                ),
              ],
            ),
          ui.generateSection(
            title: context.l10n.advanced,
            items: [
              flapp.FormRowSwitch(
                title: context.l10n.pinManifestVersions,
                value: _pinManifests,
                onChanged: _busy
                    ? null
                    : (value) => _changed(() => _pinManifests = value),
              ),
              if (selectedLua?.kind == ContentSourceKind.database)
                flapp.FormRowSwitch(
                  title: context.l10n.refreshContentMetadata,
                  value: _refreshMetadata,
                  onChanged: _busy
                      ? null
                      : (value) => _changed(() => _refreshMetadata = value),
                ),
            ],
          ),
          if (preview != null) ...[
            ui.generateSection(
              title: context.l10n.contentPreview,
              items: [
                ui.DecorationListItem(
                  key: const ValueKey('content-import-files'),
                  leading: const ui.GlyphIcon(flapp.AppGlyphs.resources),
                  title: Text(context.l10n.contentImportFiles),
                  subtitle: Text(
                    context.l10n.contentImportFilesCount(
                      preview.entries.length,
                    ),
                  ),
                  trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
                  onPressed: () => _pushDetail(
                    (_) => _ImportFilesPage(
                      entries: preview.entries,
                      overwrite: _overwrite,
                    ),
                  ),
                ),
              ],
            ),
            if (preview.hasConflicts)
              ui.generateSection(
                items: [
                  flapp.FormRowSwitch(
                    key: const ValueKey('content-import-replace'),
                    title: context.l10n.contentImportReplace,
                    value: _overwrite,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _overwrite = value),
                  ),
                ],
              ),
            if (preview.bundle.lua != null)
              ui.generateSection(
                title: context.l10n.contentImportLuaStructure,
                items: [
                  ui.DecorationListItem(
                    key: const ValueKey('content-import-lua-structure'),
                    leading: const ui.GlyphIcon(flapp.AppGlyphs.dataUsage),
                    title: Text(context.l10n.contentImportLuaStructure),
                    subtitle: Text(
                      context.l10n.contentImportLuaCommandCount(
                        _luaSummaryFor(preview)?.commands.length ?? 0,
                      ),
                    ),
                    trailing: const ui.GlyphIcon(
                      flapp.AppGlyphs.chevronForward,
                    ),
                    onPressed: () => _openLuaStructure(preview),
                  ),
                  ui.DecorationListItem(
                    key: const ValueKey('content-import-lua-raw'),
                    leading: const ui.GlyphIcon(flapp.AppGlyphs.code),
                    title: Text(context.l10n.contentImportRawLua),
                    trailing: const ui.GlyphIcon(
                      flapp.AppGlyphs.chevronForward,
                    ),
                    onPressed: () => _openRawLua(preview),
                  ),
                ],
              ),
            if (preview.bundle.manifestFiles.isNotEmpty)
              ui.generateSection(
                title: context.l10n.contentImportManifestCache,
                items: [
                  ui.DecorationListItem(
                    key: const ValueKey('content-import-manifest-cache'),
                    leading: const ui.GlyphIcon(flapp.AppGlyphs.resources),
                    title: Text(context.l10n.contentImportManifestCache),
                    subtitle: Text(
                      context.l10n.contentImportManifestCacheNote,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const ui.GlyphIcon(
                      flapp.AppGlyphs.chevronForward,
                    ),
                    onPressed: () => _openManifestCache(preview),
                  ),
                ],
              ),
          ],
        ],
      );
    },
  );
}

class _LuaSourcePage extends StatelessWidget {
  const _LuaSourcePage({required this.source});

  final String source;

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.contentImportRawLua,
    sectioned: false,
    onBack: () => Navigator.of(context).pop(),
    onSave: () => Navigator.of(context).pop(),
    onCancel: () => Navigator.of(context).pop(),
    showActions: false,
    children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: SelectableText(
          source,
          style: const TextStyle(fontFamily: 'JetBrainsMono', fontSize: 12),
        ),
      ),
    ],
  );
}

class _ManifestCachePage extends StatelessWidget {
  const _ManifestCachePage({required this.entries});

  final List<ContentImportEntry> entries;

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.contentImportManifestCache,
    sectioned: false,
    onBack: () => Navigator.of(context).pop(),
    onSave: () => Navigator.of(context).pop(),
    onCancel: () => Navigator.of(context).pop(),
    showActions: false,
    children: [
      ui.ListFooter(text: context.l10n.contentImportManifestCacheNote),
      ui.generateSection(
        title: context.l10n.contentImportManifestCache,
        items: [
          for (final entry in entries)
            flapp.FormRow(
              title:
                  entry.artifact.depotId == null ||
                      entry.artifact.manifestId == null
                  ? entry.artifact.filename
                  : context.l10n.contentImportManifestIdentity(
                      entry.artifact.depotId!,
                      entry.artifact.manifestId!,
                    ),
              trailing: Text(
                entry.isIdentical
                    ? context.l10n.contentImportCacheMatches
                    : entry.exists
                    ? context.l10n.contentImportCacheConflict
                    : context.l10n.contentImportCacheWillWrite,
              ),
            ),
        ],
      ),
    ],
  );
}

class _ImportFilesPage extends StatelessWidget {
  const _ImportFilesPage({required this.entries, required this.overwrite});

  final List<ContentImportEntry> entries;
  final bool overwrite;

  String _status(BuildContext context, ContentImportEntry entry) {
    if (entry.isIdentical) return context.l10n.contentImportCacheMatches;
    if (entry.exists) {
      return overwrite
          ? context.l10n.fileWillBeBackedUpAndReplaced
          : context.l10n.fileExistsChooseReplace;
    }
    return entry.artifact.capability == ContentCapability.lua
        ? context.l10n.contentImportLuaFile
        : context.l10n.manifestFiles;
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.contentImportFiles,
    onBack: () => Navigator.of(context).pop(),
    onSave: () => Navigator.of(context).pop(),
    onCancel: () => Navigator.of(context).pop(),
    showActions: false,
    children: [
      ui.generateSection(
        title: context.l10n.contentImportFiles,
        items: [
          for (final entry in entries)
            ui.DecorationListItem(
              leading: ui.GlyphIcon(
                entry.artifact.capability == ContentCapability.lua
                    ? flapp.AppGlyphs.code
                    : flapp.AppGlyphs.resources,
              ),
              title: SelectableText(entry.path),
              subtitle: Text(_status(context, entry)),
            ),
        ],
      ),
    ],
  );
}

class _DlcSelectionPage extends StatefulWidget {
  const _DlcSelectionPage({required this.result, required this.selected});

  final DlcAttachmentResult result;
  final Set<int> selected;

  @override
  State<_DlcSelectionPage> createState() => _DlcSelectionPageState();
}

class _DlcSelectionPageState extends State<_DlcSelectionPage> {
  late final Set<int> _selected = widget.selected.intersection(
    widget.result.addableIds,
  );

  bool get _allSelected =>
      widget.result.addableIds.isNotEmpty &&
      widget.result.addableIds.every(_selected.contains);

  void _toggleAll() => setState(() {
    if (_allSelected) {
      _selected.clear();
    } else {
      _selected.addAll(widget.result.addableIds);
    }
  });

  void _toggle(int appId) => setState(() {
    if (!_selected.add(appId)) _selected.remove(appId);
  });

  String _status(BuildContext context, DlcAttachmentCandidate candidate) {
    final labels = context.l10n;
    return switch (candidate.status) {
      DlcAttachmentStatus.ready =>
        candidate.info.depotKind == DlcDepotKind.shared
            ? labels.luaDlcSharedDepot
            : labels.luaDlcSeparateDepots(
                (candidate.info.depotIds.toList()..sort()).join(', '),
              ),
      DlcAttachmentStatus.missingDepotKeys => labels.luaDlcMissingDepotKeys(
        (candidate.missingDepotIds.toList()..sort()).join(', '),
      ),
      DlcAttachmentStatus.metadataPending => labels.luaDlcDepotUnknown,
    };
  }

  String _name(BuildContext context, DlcAttachmentCandidate candidate) {
    final name = candidate.info.localizedName(
      Localizations.localeOf(context).languageCode,
    );
    return name.isEmpty
        ? context.l10n.contentImportAppIdLabel(candidate.appId)
        : name;
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.contentImportDlcSelection,
    onBack: () => Navigator.of(context).pop(),
    onSave: () => Navigator.of(context).pop(Set<int>.unmodifiable(_selected)),
    onCancel: () => Navigator.of(context).pop(),
    saveLabel: context.l10n.done,
    children: [
      ui.generateSection(
        items: [
          flapp.FormRow(
            key: const ValueKey('content-import-dlc-select-all'),
            title: context.l10n.selectAll,
            onPressed: widget.result.addableIds.isEmpty ? null : _toggleAll,
            trailing: ui.Checkbox(
              value: _allSelected,
              isCircle: true,
              onChanged: widget.result.addableIds.isEmpty
                  ? null
                  : (_) => _toggleAll(),
            ),
          ),
          for (final candidate in widget.result.candidates)
            ui.DecorationListItem(
              key: ValueKey('content-import-dlc-${candidate.appId}'),
              title: Text(_name(context, candidate)),
              subtitle: Text(
                '${context.l10n.contentImportAppIdLabel(candidate.appId)} · ${_status(context, candidate)}',
              ),
              onPressed: candidate.canAdd
                  ? () => _toggle(candidate.appId)
                  : null,
              trailing: ui.Checkbox(
                value: _selected.contains(candidate.appId),
                isCircle: true,
                onChanged: candidate.canAdd
                    ? (_) => _toggle(candidate.appId)
                    : null,
              ),
            ),
        ],
      ),
    ],
  );
}

Future<List<ContentImportResult>?> showLocalContentImportDialog(
  BuildContext context, {
  required ContentResolver resolver,
  required ContentImportService importer,
  required TaskCenter tasks,
  required List<String> paths,
}) => ui.showFormSheet<List<ContentImportResult>>(
  context: context,
  builder: (_) => LocalContentImportDialog(
    resolver: resolver,
    importer: importer,
    tasks: tasks,
    paths: paths,
  ),
);

class LocalContentImportDialog extends StatefulWidget {
  const LocalContentImportDialog({
    super.key,
    required this.resolver,
    required this.importer,
    required this.tasks,
    required this.paths,
  });
  final ContentResolver resolver;
  final ContentImportService importer;
  final TaskCenter tasks;
  final List<String> paths;
  @override
  State<LocalContentImportDialog> createState() =>
      _LocalContentImportDialogState();
}

class _LocalContentImportDialogState extends State<LocalContentImportDialog> {
  final List<ContentImportPreview> _previews = [];
  final Map<int, ContentImportResult> _results = {};
  final Map<int, String> _failures = {};
  bool _busy = true;
  bool _overwrite = false;
  String? _taskId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _prepare();
    });
  }

  Future<void> _prepare() async {
    final l10n = context.l10n;
    try {
      await widget.tasks.run(context.l10n.previewContent, (task) async {
        _taskId = task.task.id;
        final games = await widget.resolver.discoverLocalGames(
          widget.paths,
          task: task,
        );
        if (games.isEmpty) {
          throw FormatException(l10n.contentImportNoLocalLua);
        }
        for (final appId in games) {
          task.checkCancelled();
          final bundle = await widget.resolver.resolveLocal(
            appId,
            widget.paths,
            task: task,
          );
          _previews.add(await widget.importer.preview(bundle));
        }
      });
    } on TaskCancelled {
      _previews.clear();
    } catch (error) {
      _previews.clear();
      if (mounted) {
        appui.showAppError(context, error);
      }
    } finally {
      _taskId = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _commit() async {
    setState(() {
      _busy = true;
    });
    try {
      await widget.tasks.run(context.l10n.importContent, (task) async {
        _taskId = task.task.id;
        for (final preview in _previews.where(
          (p) => !_results.containsKey(p.bundle.appId),
        )) {
          task.checkCancelled();
          try {
            final result = await widget.importer.commit(
              preview,
              overwrite: _overwrite,
              task: task,
            );
            _results[preview.bundle.appId] = result;
            _failures.remove(preview.bundle.appId);
            if (mounted) {
              final appId = preview.bundle.appId;
              final gameName = widget.importer.library.games
                  .where((game) => game.appId == appId)
                  .firstOrNull
                  ?.name;
              showLuaValidationFeedback(
                context,
                result.validationOutcome,
                gameName: gameName ?? 'AppID $appId',
              );
            }
          } on TaskCancelled {
            rethrow;
          } catch (error) {
            _failures[preview.bundle.appId] = '$error';
          }
          if (mounted) setState(() {});
        }
        if (_failures.isNotEmpty) {
          throw StateError(
            _failures.entries
                .map((entry) => 'AppID ${entry.key}: ${entry.value}')
                .join('\n'),
          );
        }
      });
      if (_failures.isEmpty && mounted) {
        Navigator.pop(context, _results.values.toList());
      }
    } catch (error) {
      if (mounted) {
        appui.showAppError(context, error);
      }
    } finally {
      _taskId = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave =
        !_busy &&
        _previews.isNotEmpty &&
        (!_previews.any((preview) => preview.hasConflicts) || _overwrite);
    return flapp.FormPage(
      title: context.l10n.importLocalContent,
      sectioned: false,
      actions: [
        flapp.FormPageAction(
          glyph: flapp.AppGlyphs.undo,
          tooltip: context.l10n.fileRecoveryTitle,
          onPressed: _busy
              ? null
              : () async {
                  final restored = await showFileRecoverySheet(
                    context: context,
                    library: widget.importer.library,
                    tasks: widget.tasks,
                  );
                  if (restored && mounted) {
                    setState(() {
                      _busy = true;
                      _previews.clear();
                      _results.clear();
                      _failures.clear();
                    });
                    await _prepare();
                  }
                },
        ),
      ],
      onSave: _commit,
      saveLabel: context.l10n.importContent,
      saving: _busy,
      canSave: canSave,
      onCancel: () {
        final id = _taskId;
        if (_busy && id != null) {
          widget.tasks.cancel(id);
        } else {
          Navigator.pop(
            context,
            _results.isEmpty ? null : _results.values.toList(),
          );
        }
      },
      children: [
        ui.ListFooter(text: context.l10n.contentImportPerGame),
        for (final path in widget.paths) ui.ListFooter(text: path),
        for (final preview in _previews)
          flapp.CollapsibleSection(
            label: 'AppID ${preview.bundle.appId}',
            itemCount:
                preview.entries.length +
                (_failures[preview.bundle.appId] == null ? 0 : 1),
            initiallyExpanded: _previews.length == 1,
            itemBuilder: (context, index) {
              if (index < preview.entries.length) {
                final entry = preview.entries[index];
                return ui.DecorationListItem(
                  leading: ui.GlyphIcon(
                    _results[preview.bundle.appId]?.wroteLua == true
                        ? flapp.AppGlyphs.checkCircle
                        : entry.exists
                        ? flapp.AppGlyphs.sync
                        : flapp.AppGlyphs.code,
                  ),
                  title: SelectableText(entry.path),
                  subtitle: Text(
                    entry.exists
                        ? (_overwrite
                              ? context.l10n.fileWillBeBackedUpAndReplaced
                              : context.l10n.fileExistsChooseReplace)
                        : context.l10n.manifestFiles,
                  ),
                );
              }
              return ui.DecorationListItem(
                leading: ui.GlyphIcon(
                  flapp.AppGlyphs.error,
                  color: context.colorScheme.error,
                ),
                title: SelectableText(_failures[preview.bundle.appId]!),
              );
            },
          ),
        if (_previews.any((preview) => preview.hasConflicts))
          ui.generateSection(
            items: [
              flapp.FormRowSwitch(
                title: context.l10n.contentImportReplace,
                value: _overwrite,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _overwrite = value),
              ),
            ],
          ),
      ],
    );
  }
}
