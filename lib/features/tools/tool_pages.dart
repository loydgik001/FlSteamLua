import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/game_entry.dart';
import '../../core/settings_store.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../content_sources/content_models.dart';
import '../content_sources/content_sources_page.dart';
import '../network/network_cover_image.dart';
import 'manifest_monitor.dart';
import 'manifest_monitor_downloads.dart';
import 'tools_service.dart';

export 'conversion_page.dart';

class ManifestMonitorPage extends StatefulWidget {
  const ManifestMonitorPage({
    super.key,
    required this.monitor,
    required this.downloads,
    required this.tasks,
    required this.steamPath,
  });

  final ManifestMonitor monitor;
  final ManifestMonitorDownloads downloads;
  final TaskCenter tasks;
  final String steamPath;

  @override
  State<ManifestMonitorPage> createState() => _ManifestMonitorPageState();
}

class _ManifestMonitorPageState extends State<ManifestMonitorPage> {
  final _scrollController = ScrollController();
  late final flapp.AppBarSearchState _searchState;
  String _query = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _searchState = flapp.AppBarSearchState(
      onSearch: (value) => setState(() => _query = value),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (!widget.monitor.isRunning && widget.steamPath.isEmpty) {
      appui.showAppError(
        context,
        FormatException(context.l10n.selectTheSteamFolderFirst),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.monitor.isRunning) {
        widget.monitor.stop();
      } else {
        await widget.monitor.start(widget.steamPath);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _selectSource(String? id) async {
    setState(() => _busy = true);
    try {
      await widget.downloads.selectSource(id);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _sourceLabel(ContentSourceDefinition source) =>
      source.configurationComplete
      ? source.name
      : context.l10n.sourceNeedsConfiguration(source.name);

  void _configureSource(ContentSourceDefinition source) =>
      Navigator.of(context).push(
        appui.buildAppPageRoute<void>(
          context: context,
          builder: (_) => ContentSourcesPage(
            registry: widget.downloads.registry,
            tasks: widget.tasks,
            initialSourceId: source.id,
          ),
        ),
      );

  Widget _interfacePicker({
    required bool compact,
    required bool running,
    required ContentSourceDefinition? source,
  }) {
    final downloads = widget.downloads;
    final label = downloads.sourceId == null
        ? context.l10n.manifestMonitorDefaultInterface
        : source == null
        ? context.l10n.manifestMonitorSourceUnavailable
        : _sourceLabel(source);
    return ui.PopupAnchor(
      targetBuilder: (open) => compact
          ? flapp.DashboardIconButton(
              key: const ValueKey('manifest-monitor-interface'),
              glyph: flapp.AppGlyphs.chevronDown,
              tooltip:
                  '${context.l10n.manifestMonitorDownloadInterface}: $label',
              onPressed: running || _busy ? null : open,
            )
          : Tooltip(
              message: context.l10n.manifestMonitorDownloadInterface,
              child: ui.TonalButton(
                key: const ValueKey('manifest-monitor-interface'),
                glyph: flapp.AppGlyphs.chevronDown,
                label: label,
                onPressed: running || _busy ? null : open,
              ),
            ),
      popupBuilder: (_) => ui.PopupMenu(
        items: [
          ui.PopupMenuItem(
            label: context.l10n.manifestMonitorDefaultInterface,
            checked: downloads.sourceId == null,
            onPressed: () => _selectSource(null),
          ),
          for (final option in downloads.sources)
            ui.PopupMenuItem(
              label: _sourceLabel(option),
              checked: option.id == downloads.sourceId,
              onPressed: () => _selectSource(option.id),
            ),
          if (compact && source != null)
            ui.PopupMenuItem(
              label: context.l10n.configureContentSources,
              glyph: flapp.AppGlyphs.settings,
              section: const ui.PopupMenuSection(),
              onPressed: () => _configureSource(source),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.monitor, widget.downloads]),
    builder: (context, _) {
      final running = widget.monitor.isRunning;
      final downloads = widget.downloads;
      final source = downloads.selectedSource;
      final sourceIssue = downloads.sourceId == null
          ? null
          : source == null
          ? context.l10n.manifestMonitorSourceUnavailable
          : !source.configurationComplete
          ? context.l10n.sourceNeedsConfiguration(source.name)
          : null;
      final query = _query.trim().toLowerCase();
      final logs = widget.monitor.logs
          .where((log) => query.isEmpty || log.toLowerCase().contains(query))
          .toList();
      return flapp.AppScaffold(
        title: context.l10n.manifestMonitoring,
        searchState: _searchState,
        searchHint: context.l10n.search,
        actions: [
          IconButton(
            key: const ValueKey('manifest-monitor-toggle'),
            tooltip: running
                ? context.l10n.stopMonitoring
                : context.l10n.startMonitoring,
            onPressed: !_busy && (running || sourceIssue == null)
                ? _toggle
                : null,
            icon: ui.GlyphIcon(
              running ? flapp.AppGlyphs.block : flapp.AppGlyphs.bolt,
              fill: 1,
            ),
          ),
        ],
        body: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            flapp.pageContentTopInset,
            16,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            children: [
              LayoutBuilder(
                key: const ValueKey('manifest-monitor-status'),
                builder: (context, constraints) {
                  final textScale =
                      MediaQuery.textScalerOf(context).scale(15) / 15;
                  final compact = constraints.maxWidth < 720 * textScale;
                  return _StatusCard(
                    glyph: running
                        ? flapp.AppGlyphs.sync
                        : flapp.AppGlyphs.clock,
                    title: running
                        ? context.l10n.monitorRunning
                        : context.l10n.monitorStopped,
                    subtitle:
                        sourceIssue ??
                        (widget.steamPath.isEmpty
                            ? context.l10n.selectTheSteamFolderFirst
                            : p.join(
                                widget.steamPath,
                                'logs',
                                'content_log.txt',
                              )),
                    tone: running
                        ? context.colorScheme.primary
                        : context.colorScheme.onSurfaceVariant,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * .45,
                          ),
                          child: _interfacePicker(
                            compact: compact,
                            running: running,
                            source: source,
                          ),
                        ),
                        if (!compact && source != null)
                          flapp.DashboardIconButton(
                            key: const ValueKey(
                              'manifest-monitor-configure-source',
                            ),
                            glyph: flapp.AppGlyphs.settings,
                            tooltip: context.l10n.configureContentSources,
                            onPressed: running || _busy
                                ? null
                                : () => _configureSource(source),
                          ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ui.Card(
                  key: const ValueKey('manifest-monitor-activity'),
                  inert: true,
                  padding: EdgeInsets.zero,
                  radius: ui.AppCorner.xl,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 10, 8, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.l10n.activityLog,
                                key: const ValueKey(
                                  'manifest-monitor-activity-title',
                                ),
                                style: ui.AppTextStyle.subheadline.of(
                                  context,
                                  emphasized: true,
                                ),
                              ),
                            ),
                            ui.TonalChip(
                              key: const ValueKey('manifest-monitor-count'),
                              label: '${widget.monitor.logs.length}',
                              color: context.colorScheme.primary.opacity15,
                              foregroundColor: context.colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              key: const ValueKey('manifest-monitor-clear'),
                              tooltip: context.l10n.clear,
                              onPressed: widget.monitor.logs.isEmpty
                                  ? null
                                  : widget.monitor.clearLogs,
                              icon: const ui.GlyphIcon(
                                flapp.AppGlyphs.clearAll,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 1,
                        child: ColoredBox(
                          color: context.colorScheme.outlineVariant.withValues(
                            alpha: .45,
                          ),
                        ),
                      ),
                      Expanded(
                        child: logs.isEmpty
                            ? ui.NullStatus(
                                label: context.l10n.noLogEntriesYet,
                                illustration: flapp.AppIllustration.search,
                              )
                            : ui.Scrollbar(
                                controller: _scrollController,
                                child: ListView.builder(
                                  controller: _scrollController,
                                  padding: const EdgeInsets.all(16),
                                  itemCount: logs.length,
                                  itemBuilder: (context, index) => Text(
                                    logs[index],
                                    style: ui.AppTextStyle.caption1
                                        .of(context)
                                        .copyWith(
                                          height: 1.6,
                                          color: context
                                              .colorScheme
                                              .onSurfaceVariant,
                                          fontFamily: 'Consolas',
                                        ),
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class ManifestPinsPage extends StatefulWidget {
  const ManifestPinsPage({
    super.key,
    required this.service,
    required this.tasks,
    required this.game,
  });

  final ToolsService service;
  final TaskCenter tasks;
  final GameEntry game;

  @override
  State<ManifestPinsPage> createState() => _ManifestPinsPageState();
}

class _ManifestPinsPageState extends State<ManifestPinsPage> {
  List<LuaDepot> _depots = const [];
  bool _hasLoaded = false;
  bool _loading = true;
  bool _busy = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final depots = await widget.service.depots(widget.game);
      if (mounted) {
        setState(() {
          _depots = depots;
          _hasLoaded = true;
        });
      }
    } catch (error) {
      if (!mounted) return;
      if (_hasLoaded) {
        appui.showAppError(context, error);
      } else {
        setState(() => _loadError = error);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(
    String title,
    Future<void> Function(TaskContext task) action,
  ) async {
    setState(() => _busy = true);
    try {
      await widget.tasks.run(title, action, appId: widget.game.appId);
      if (!mounted) return;
      appui.showAppSuccess(context, title);
      await _load();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pinInstalled() {
    final noMatches = context.l10n.noMatchingManifestsFound;
    return _run(context.l10n.updateManifestPins2, (task) async {
      final ids = await widget.service.installedManifests(widget.game);
      if (ids.isEmpty) {
        throw FormatException(noMatches);
      }
      task.checkCancelled();
      await widget.service.pinManifests(widget.game, ids);
      task.report('${ids.length} manifests', 1);
    });
  }

  Future<void> _pinLatest() {
    final noMatches = context.l10n.noMatchingManifestsFound;
    return _run(context.l10n.pinLatestPublicVersion, (task) async {
      final depotIds = (await widget.service.depots(widget.game))
          .map((depot) => depot.id);
      final ids = await widget.service.latestManifests(
        widget.game.appId,
        depotIds,
      );
      if (ids.isEmpty) {
        throw FormatException(noMatches);
      }
      task.checkCancelled();
      await widget.service.pinManifests(widget.game, ids);
      task.report('${ids.length} manifests', 1);
    });
  }

  Future<void> _unpin() =>
      _run(context.l10n.unpinKeepCommentedRecords, (task) async {
        task.checkCancelled();
        await widget.service.unpinManifests(widget.game);
      });

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: context.l10n.manifestVersionPins,
    isLoading: _loading,
    actions: [
      IconButton(
        tooltip: context.l10n.refresh,
        onPressed: _loading || _busy ? null : _load,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
      ),
    ],
    body: _loadError != null
        ? ui.NullStatus(
            label: context.l10n.operationFailed,
            description: appui.appErrorText(context, _loadError!),
            illustration: flapp.AppIllustration.error,
            action: ui.TonalButton(
              glyph: flapp.AppGlyphs.refresh,
              label: context.l10n.retry,
              onPressed: _load,
            ),
          )
        : ListView(
            padding: ui.Scrollbar.pageContentPadding(
              context,
              top: flapp.pageContentTopInset,
              bottom: 24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              _StatusCard(
                glyph: flapp.AppGlyphs.pin,
                title: widget.game.name,
                subtitle:
                    'AppID ${widget.game.appId} · ${context.l10n.depotEntryCount('${_depots.length}')}',
                tone: context.colorScheme.primary,
              ),
              ui.generateSection(
                title: context.l10n.actionsLabel,
                items: [
                  _ToolActionCard(
                    glyph: flapp.AppGlyphs.pin,
                    title: context.l10n.pinCurrentlyInstalledManifests,
                    subtitle: context.l10n.pinInstalledDescription,
                    onPressed: _loading || _busy ? null : _pinInstalled,
                  ),
                  _ToolActionCard(
                    glyph: flapp.AppGlyphs.cloudDownload,
                    title: context.l10n.pinLatestPublicManifests,
                    subtitle: context.l10n.latestPublicDescription,
                    onPressed: _loading || _busy ? null : _pinLatest,
                  ),
                  _ToolActionCard(
                    glyph: flapp.AppGlyphs.undo,
                    title: context.l10n.unpinKeepCommentedRecords,
                    subtitle: context.l10n.unpinDescription,
                    onPressed: _loading || _busy ? null : _unpin,
                  ),
                ],
              ),
              ui.generateSection(
                title: context.l10n.depotEntries,
                items: [
                  for (final depot in _depots)
                    ui.DecorationListItem(
                      leading: const ui.GlyphIcon(
                        flapp.AppGlyphs.layers,
                        size: 20,
                      ),
                      title: Text('Depot ${depot.id}'),
                      subtitle: Text(
                        'Manifest ${depot.manifestId ?? context.l10n.notConfigured}'
                        '${depot.key == null ? '' : ' · Key'}',
                      ),
                      trailing: ui.MetaChip(
                        label: depot.pinned
                            ? context.l10n.pinned
                            : context.l10n.notPinned,
                      ),
                    ),
                ],
                footer: _depots.isEmpty
                    ? context.l10n.noDepotEntries
                    : context.l10n.manifestPinFooter,
              ),
            ],
          ),
  );
}

class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage({super.key, required this.service});

  final ToolsService service;

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  List<DiagnosticItem> _items = const [];
  bool _hasLoaded = false;
  bool _loading = true;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final items = await widget.service.diagnose();
      if (mounted) {
        setState(() {
          _items = items;
          _hasLoaded = true;
        });
      }
    } catch (error) {
      if (!mounted) return;
      if (_hasLoaded) {
        appui.showAppError(context, error);
      } else {
        setState(() => _loadError = error);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final passed = _items.where((item) => item.ok).length;
    return flapp.AppScaffold(
      title: context.l10n.environmentDiagnostics,
      isLoading: _loading,
      actions: [
        IconButton(
          tooltip: context.l10n.refresh,
          onPressed: _loading ? null : _load,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
        ),
      ],
      body: _loadError != null
          ? ui.NullStatus(
              label: context.l10n.operationFailed,
              description: appui.appErrorText(context, _loadError!),
              illustration: flapp.AppIllustration.error,
              action: ui.TonalButton(
                glyph: flapp.AppGlyphs.refresh,
                label: context.l10n.retry,
                onPressed: _load,
              ),
            )
          : ListView(
              padding: ui.Scrollbar.pageContentPadding(
                context,
                top: flapp.pageContentTopInset,
                bottom: 24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                _StatusCard(
                  glyph: passed == _items.length
                      ? flapp.AppGlyphs.verified
                      : flapp.AppGlyphs.warning,
                  title: context.l10n.diagnosticsSummary(
                    '$passed',
                    '${_items.length}',
                  ),
                  subtitle: context.l10n.steamPathClientAndDataDirectories,
                  tone: passed == _items.length
                      ? context.colorScheme.primary
                      : context.colorScheme.error,
                ),
                ui.generateSection(
                  title: context.l10n.diagnostics,
                  items: [
                    for (final item in _items)
                      ui.DecorationListItem(
                        leading: ui.GlyphIcon(
                          item.ok
                              ? flapp.AppGlyphs.checkCircle
                              : flapp.AppGlyphs.error,
                          size: 20,
                          color: item.ok
                              ? context.colorScheme.primary
                              : context.colorScheme.error,
                        ),
                        title: Text(item.name),
                        subtitle: Text(
                          item.detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: ui.MetaChip(
                          label: item.ok
                              ? context.l10n.available
                              : context.l10n.missing,
                        ),
                      ),
                  ],
                  footer: _items.isEmpty
                      ? context.l10n.noDiagnosticsFound
                      : context.l10n.diagnosticsFooter,
                ),
              ],
            ),
    );
  }
}

class CoverDownloadPage extends StatefulWidget {
  const CoverDownloadPage({
    super.key,
    required this.service,
    required this.tasks,
    required this.settings,
    required this.game,
    this.onChanged,
  });

  final ToolsService service;
  final TaskCenter tasks;
  final SettingsStore settings;
  final GameEntry game;
  final VoidCallback? onChanged;

  @override
  State<CoverDownloadPage> createState() => _CoverDownloadPageState();
}

class _CoverDownloadPageState extends State<CoverDownloadPage> {
  bool _busy = false;
  String? _savedPath;

  Future<void> _download() async {
    setState(() => _busy = true);
    try {
      final file = await widget.tasks.run(
        context.l10n.downloadCover,
        (task) => widget.service.downloadCover(widget.game.appId, task: task),
        appId: widget.game.appId,
        activity: ProgressTaskActivity.download,
      );
      if (!mounted) return;
      setState(() => _savedPath = file.path);
      widget.onChanged?.call();
      appui.showAppSuccess(context, context.l10n.downloadCover);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: context.l10n.downloadCover,
    isLoading: _busy,
    body: ListView(
      padding: ui.Scrollbar.pageContentPadding(
        context,
        top: flapp.pageContentTopInset,
        bottom: 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: NetworkCoverImage(
              settings: widget.settings,
              appId: widget.game.appId,
              url: widget.game.imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => ColoredBox(
                color: context.colorScheme.surfaceContainerHighest,
                child: Center(
                  child: ui.GlyphIcon(
                    flapp.AppGlyphs.photos,
                    size: 48,
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _StatusCard(
          glyph: flapp.AppGlyphs.photos,
          title: widget.game.name,
          subtitle: context.l10n.saveToTheApplicationCoverCache,
          tone: context.colorScheme.primary,
        ),
        if (_savedPath case final savedPath?) ...[
          const SizedBox(height: 12),
          ui.Card(
            inert: true,
            padding: const EdgeInsets.all(16),
            child: SelectableText(savedPath),
          ),
        ],
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ui.TonalButton(
            glyph: flapp.AppGlyphs.cloudDownload,
            label: context.l10n.downloadCover,
            onPressed: _busy ? null : _download,
          ),
        ),
      ],
    ),
  );
}

class _ToolActionCard extends StatelessWidget {
  const _ToolActionCard({
    required this.glyph,
    required this.title,
    required this.subtitle,
    required this.onPressed,
  });

  final ui.Glyph glyph;
  final String title;
  final String subtitle;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ui.DecorationListItem(
    leading: ui.GlyphIcon(glyph, size: 20),
    title: Text(title),
    subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
    onPressed: onPressed,
    trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.glyph,
    required this.title,
    required this.subtitle,
    required this.tone,
    this.trailing,
  });

  final ui.Glyph glyph;
  final String title;
  final String subtitle;
  final Color tone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ui.Card(
    inert: true,
    padding: const EdgeInsets.all(18),
    child: Row(
      children: [
        _IconTile(glyph: glyph, color: tone),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: ui.AppTextStyle.headline.of(context, emphasized: true),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ui.AppTextStyle.caption1
                    .of(context)
                    .copyWith(color: context.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        if (trailing case final trailing?) ...[
          const SizedBox(width: 12),
          trailing,
        ],
      ],
    ),
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.glyph, this.color});

  final ui.Glyph glyph;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colorScheme.primary;
    return Container(
      width: 44,
      height: 44,
      decoration: ShapeDecoration(
        color: color.opacity15,
        shape: ui.AppShape.all(14),
      ),
      child: Center(child: ui.GlyphIcon(glyph, size: 22, color: color)),
    );
  }
}
