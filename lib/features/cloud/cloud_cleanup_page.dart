import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/game_entry.dart';
import '../../core/steam_process_actions.dart';
import '../../core/storage_manager.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/process_observer.dart';
import '../network/network_cover_image.dart';
import 'cloud_local_cleanup.dart';
import 'cloud_service.dart';
import 'cloud_workflows.dart';

/// Resource-browser composition using FlClash ResourcesView's grouped rows,
/// shared game-cover rows, app-bar search and the host's common side sheets.
class CloudCleanupPage extends StatefulWidget {
  const CloudCleanupPage({
    super.key,
    required this.service,
    this.steam,
    this.tasks,
    this.games = const [],
    this.cleanup,
  });

  final CloudService service;
  final SteamProcessActions? steam;
  final TaskCenter? tasks;
  final List<GameEntry> games;
  final CloudLocalCleanup? cleanup;

  @override
  State<CloudCleanupPage> createState() => _CloudCleanupPageState();
}

class _CloudCleanupPageState extends State<CloudCleanupPage> {
  final _scroll = ScrollController();
  late final _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value.trim().toLowerCase()),
  );
  final _expanded = <int>{};
  final _selected = <String>{};
  String _query = '';
  CloudCleanupScan? _scan;
  CloudCleanupBackup? _backup;
  bool _busy = false;
  TaskContext? _active;

  CloudLocalCleanup get _cleanup =>
      widget.cleanup ??
      CloudLocalCleanup(
        steamPath: widget.service.settings.steamPath,
        kernelRoot: widget.service.kernelRoot,
        backupRoot: widget.service.paths.file('backups/cloud-cleanup'),
        coordinator: widget.service.coordinator,
        isSteamRunning:
            widget.steam?.isRunning ??
            () async => (await readRunningProcesses()).any(
              (item) =>
                  item.executablePath
                      .replaceAll('\\', '/')
                      .split('/')
                      .last
                      .toLowerCase() ==
                  'steam.exe',
            ),
      );

  @override
  void dispose() {
    _active?.task.cancellationRequested = true;
    _scroll.dispose();
    super.dispose();
  }

  GameEntry _game(int id) =>
      widget.games.where((game) => game.appId == id).firstOrNull ??
      GameEntry(appId: id, name: context.l10n.cloudCleanupGameLabel(id));
  String _gameName(int id) => _game(id).name;

  void _reset() {
    _scan = null;
    _selected.clear();
    _expanded.clear();
  }

  Future<void> _run(
    String title,
    Future<void> Function(TaskContext?) action, {
    bool mutation = false,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await runCloudOperation(
        context,
        widget.service,
        title: title,
        tasks: widget.tasks,
        mutation: mutation,
        announce: false,
        action: (task) async {
          _active = task;
          await action(task);
        },
      );
    } finally {
      _active = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scanNow() => _run(context.l10n.cloudCleanupRefresh, (
    task,
  ) async {
    final result = await _cleanup.scanContamination();
    task?.checkCancelled();
    if (!mounted) return;
    setState(() {
      _scan = result;
      _selected
        ..clear()
        ..addAll(
          result.items.where((item) => item.removable).map((item) => item.id),
        );
      _expanded.clear();
    });
  });

  String _kind(CloudCleanupKind kind) => switch (kind) {
    CloudCleanupKind.ghost => context.l10n.cloudCleanupGhost,
    CloudCleanupKind.foreignAppId => context.l10n.cloudCleanupForeignAppId,
    CloudCleanupKind.mangled => context.l10n.cloudCleanupMangledPath,
    CloudCleanupKind.crossAppName => context.l10n.cloudCleanupCrossAppName,
    CloudCleanupKind.unknown => context.l10n.cloudCleanupOrphanUnknown,
    CloudCleanupKind.tracked => context.l10n.cloudCleanupTrackedSave,
  };

  List<CloudCleanupItem> get _suspects =>
      _scan?.items.where((item) => item.removable).toList() ?? [];

  List<MapEntry<int, List<CloudCleanupItem>>> get _groups {
    final groups = <int, List<CloudCleanupItem>>{};
    for (final item in _scan?.items ?? <CloudCleanupItem>[]) {
      if ('${_gameName(item.appId)} ${item.appId} ${item.accountId} ${item.relativePath}'
          .toLowerCase()
          .contains(_query)) {
        groups.putIfAbsent(item.appId, () => []).add(item);
      }
    }
    final entries = groups.entries.toList()
      ..sort((a, b) {
        final diff =
            b.value.where((item) => item.removable).length -
            a.value.where((item) => item.removable).length;
        return diff != 0 ? diff : _gameName(a.key).compareTo(_gameName(b.key));
      });
    for (final entry in entries) {
      entry.value.sort((a, b) {
        final diff = (b.removable ? 1 : 0) - (a.removable ? 1 : 0);
        return diff != 0 ? diff : a.path.compareTo(b.path);
      });
    }
    return entries;
  }

  Future<void> _clean(Set<String> selection) async {
    final scan = _scan!;
    final items = scan.items
        .where((item) => selection.contains(item.id))
        .toList();
    final accepted = await confirmCloudOperation(
      context,
      title: context.l10n.cloudCleanupConfirmCleanup,
      steam: widget.steam,
      stopSteam: true,
      backup: true,
      explanation: context.l10n.cloudCleanupConfirmCleanupMessage,
      details: [
        for (final item in items)
          (
            '${_gameName(item.appId)} · ${item.accountId} · ${_kind(item.kind)}',
            item.path,
          ),
      ],
    );
    if (!accepted || !mounted) return;
    final cleanup = _cleanup;
    await _run(context.l10n.cloudCleanupExecuteCleanup, (task) async {
      final backup = await cleanup.clean(scan, selection, context: task);
      if (mounted) {
        setState(() => _backup = backup);
        appui.showAppSuccess(
          context,
          context.l10n.cloudCleanupBackupAt(backup.path),
        );
        final result = await cleanup.scanContamination();
        if (mounted) {
          setState(() {
            _scan = result;
            _selected.clear();
          });
        }
      }
    }, mutation: true);
  }

  Future<void> _backups() async {
    try {
      final backups = await _cleanup.backups();
      if (!mounted) return;
      final backup = await ui.showModalSideSheet<CloudCleanupBackup>(
        context: context,
        builder: (sheet) => flapp.SideSheetScaffold(
          title: sheet.l10n.cloudCleanupRestoreBackup,
          body: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: ui.Scrollbar.pageContentPadding(
                  context,
                  top: flapp.SideSheetScaffold.headerHeight + 16,
                  bottom: backups.isEmpty ? 0 : 24,
                ),
                sliver: SliverList.list(
                  children: [
                    if (backups.isNotEmpty)
                      ui.generateSection(
                        items: [
                          for (final backup in backups)
                            ui.DecorationListItem(
                              title: Text('${backup.createdAt.toLocal()}'),
                              subtitle: Text(
                                '${backup.files.length} ${sheet.l10n.files} · ${formatStorageBytes(backup.size)}\n${backup.path}',
                              ),
                              onPressed: () => Navigator.of(sheet).pop(backup),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              if (backups.isEmpty)
                flapp.RemainingContentSliver(
                  padding: ui.Scrollbar.pageContentPadding(context, bottom: 24),
                  child: ui.NullStatus(
                    label: sheet.l10n.noBackupsYet,
                    scrollable: false,
                    illustration: flapp.AppIllustration.data,
                  ),
                ),
            ],
          ),
        ),
      );
      if (backup != null && mounted) await _restore(backup);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _restore(CloudCleanupBackup backup) async {
    if (!await confirmCloudOperation(
          context,
          title: context.l10n.cloudCleanupConfirmRestore,
          steam: widget.steam,
          stopSteam: true,
          backup: true,
          explanation: context.l10n.cloudCleanupConfirmRestoreMessage,
          details: [
            (context.l10n.backupFolder, backup.path),
            for (final path in backup.files)
              (context.l10n.cloudDestination, path),
          ],
        ) ||
        !mounted) {
      return;
    }
    final cleanup = _cleanup;
    await _run(context.l10n.cloudCleanupRestoreBackup, (task) async {
      await cleanup.restore(backup, context: task);
      if (mounted) {
        setState(_reset);
        appui.showAppSuccess(context, context.l10n.completed2);
      }
    }, mutation: true);
  }

  void _toggle(CloudCleanupItem item) => setState(() {
    if (!_selected.remove(item.id)) _selected.add(item.id);
  });

  Widget _fileRow(CloudCleanupItem item) => ui.DecorationListItem(
    key: ValueKey('cloud-cleanup-${item.id}'),
    isSelected: _selected.contains(item.id),
    title: Text(
      item.relativePath,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${context.l10n.cloudCleanupAccountLabel(item.accountId)} · ${formatStorageBytes(item.size)}',
        ),
        Text(item.path, maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: [
            ui.MetaChip(label: _kind(item.kind)),
            if (!item.removable)
              ui.MetaChip(label: context.l10n.cloudCleanupReviewOnly),
          ],
        ),
      ],
    ),
    onPressed: _busy || !item.removable ? null : () => _toggle(item),
    trailing: item.removable
        ? ui.Checkbox(
            value: _selected.contains(item.id),
            isCircle: true,
            onChanged: _busy ? null : (_) => _toggle(item),
          )
        : null,
  );

  Widget _gameGroup(int id, List<CloudCleanupItem> items) {
    final game = _game(id);
    final suspect = items.where((item) => item.removable).toList();
    final size = items.fold<int>(0, (sum, item) => sum + item.size);
    final suspectSize = suspect.fold<int>(0, (sum, item) => sum + item.size);
    final expanded = _expanded.contains(id);
    void toggle() => setState(() {
      if (!_expanded.remove(id)) _expanded.add(id);
    });
    return Padding(
      key: ValueKey('cloud-cleanup-game-$id'),
      padding: const EdgeInsets.only(top: 12),
      child: ui.AnimatedEntries(
        grouped: true,
        children: [
          ui.DecorationListItem(
            key: ValueKey('cloud-cleanup-game-summary-$id'),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: NetworkCoverImage(
                key: ValueKey('cloud-cleanup-cover-$id'),
                settings: widget.service.settings,
                client: widget.service.client,
                appId: id,
                url: game.imageUrl,
                width: 88,
                height: 42,
                fit: BoxFit.cover,
              ),
            ),
            title: Text(
              game.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AppID $id · ${context.l10n.cloudCleanupGameFiles(items.length, formatStorageBytes(size))}',
                ),
                Text(
                  context.l10n.cloudCleanupSuspectFiles(
                    suspect.length,
                    formatStorageBytes(suspectSize),
                  ),
                ),
              ],
            ),
            trailing: ui.TonalButton(
              key: ValueKey('cloud-cleanup-expand-$id'),
              size: ui.TonalButtonSize.compact,
              label: expanded
                  ? context.l10n.cloudCleanupCollapse
                  : context.l10n.cloudCleanupViewFiles,
              glyph: expanded
                  ? flapp.AppGlyphs.chevronUp
                  : flapp.AppGlyphs.chevronDown,
              onPressed: toggle,
            ),
            onPressed: toggle,
          ),
          if (expanded) ...[
            for (final item in items) _fileRow(item),
            if (items.any((item) => _selected.contains(item.id)))
              ui.DecorationListItem(
                key: ValueKey('cloud-cleanup-game-clean-$id'),
                title: Text(context.l10n.cloudCleanupCleanSelected),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.delete),
                onPressed: _busy
                    ? null
                    : () => _clean(
                        items
                            .where((item) => _selected.contains(item.id))
                            .map((item) => item.id)
                            .toSet(),
                      ),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    final showEmpty = groups.isEmpty && !_busy;
    final suspects = _suspects;
    final games = _scan?.items.map((item) => item.appId).toSet().length ?? 0;
    final affected = suspects.map((item) => item.appId).toSet().length;
    return flapp.AppScaffold(
      title: context.l10n.cloudCleanupTitle,
      searchState: _search,
      searchHint: context.l10n.searchGamesOrAppid,
      isLoading: _busy,
      actionGroups: [
        [
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-cleanup-scan'),
            glyph: flapp.AppGlyphs.refresh,
            tooltip: context.l10n.cloudCleanupRefresh,
            onPressed: _busy ? null : _scanNow,
          ),
        ],
        [
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-cleanup-backups'),
            glyph: flapp.AppGlyphs.undo,
            tooltip: context.l10n.cloudCleanupRestoreBackup,
            onPressed: _busy ? null : _backups,
          ),
          if (_selected.isNotEmpty)
            flapp.DashboardIconButton(
              key: const ValueKey('cloud-cleanup-execute'),
              glyph: flapp.AppGlyphs.delete,
              tooltip: context.l10n.cloudCleanupCleanSelected,
              onPressed: _busy ? null : () => _clean({..._selected}),
            ),
        ],
      ],
      body: ui.Scrollbar(
        controller: _scroll,
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                flapp.pageContentTopInset,
                16,
                showEmpty ? 0 : 24,
              ),
              sliver: SliverList.list(
                children: [
                  if (_scan != null)
                    ui.generateSection(
                      items: [
                        ui.DecorationListItem(
                          title: Text(
                            context.l10n.cloudCleanupScanSummary(
                              games,
                              affected,
                              suspects.length,
                            ),
                          ),
                          subtitle: Text(
                            context.l10n.cloudCleanupSelectedCount(
                              _selected.length,
                            ),
                          ),
                        ),
                        if (suspects.isNotEmpty)
                          ui.DecorationListItem(
                            key: const ValueKey('cloud-cleanup-clean-all'),
                            leading: const ui.GlyphIcon(flapp.AppGlyphs.delete),
                            title: Text(
                              context.l10n.cloudCleanupCleanAll,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                            subtitle: Text(
                              context.l10n.cloudCleanupSuspectFiles(
                                suspects.length,
                                formatStorageBytes(
                                  suspects.fold<int>(
                                    0,
                                    (sum, item) => sum + item.size,
                                  ),
                                ),
                              ),
                            ),
                            trailing: const ui.GlyphIcon(
                              flapp.AppGlyphs.chevronForward,
                            ),
                            onPressed: _busy
                                ? null
                                : () => _clean(
                                    suspects.map((item) => item.id).toSet(),
                                  ),
                          ),
                      ],
                    ),
                  if (_backup != null)
                    ui.generateSection(
                      items: [
                        ui.DecorationListItem(
                          title: Text(context.l10n.cloudCleanupBackupVerified),
                          subtitle: SelectableText(_backup!.path),
                          leading: const ui.GlyphIcon(flapp.AppGlyphs.undo),
                          onPressed: _busy ? null : () => _restore(_backup!),
                        ),
                      ],
                    ),
                  if (_scan?.unresolved.isNotEmpty == true)
                    ui.generateSection(
                      footer: context.l10n.cloudCleanupSkippedPaths,
                      items: [
                        for (final path in _scan!.unresolved)
                          ui.DecorationListItem(
                            title: Text(path),
                            invalid: true,
                          ),
                      ],
                    ),
                  if (groups.isNotEmpty)
                    ui.AnimatedEntries(
                      children: [
                        for (final group in groups)
                          _gameGroup(group.key, group.value),
                      ],
                    ),
                ],
              ),
            ),
            if (showEmpty)
              flapp.RemainingContentSliver(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: ui.NullStatus(
                  scrollable: false,
                  label: _scan == null
                      ? context.l10n.cloudCleanupRefresh
                      : _query.isNotEmpty
                      ? context.l10n.noSearchResults
                      : context.l10n.cloudCleanupNoFindings,
                  description: _scan == null
                      ? context.l10n.cloudCleanupScanHint
                      : null,
                  illustration: _query.isNotEmpty
                      ? flapp.AppIllustration.search
                      : flapp.AppIllustration.data,
                  action: _scan != null
                      ? null
                      : ui.TonalButton(
                          label: context.l10n.cloudCleanupRefresh,
                          glyph: flapp.AppGlyphs.refresh,
                          onPressed: _scanNow,
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
