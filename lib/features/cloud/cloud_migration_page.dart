import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;

// Workflow adapted from CloudRedirect d00e36704873ac580c18b326eadd5a3a35bacfc1,
// ui/Pages/MigrationPage.xaml and MigrationPage.xaml.cs. SPDX-License-Identifier: MIT
// Host presentation uses the existing FlClash page, card and side-sheet stack.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/game_entry.dart';
import '../../core/steam_process_actions.dart';
import '../../core/storage_manager.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/game_card.dart';
import '../library/library_service.dart';
import 'cloud_migration.dart';
import 'cloud_recovery_sheet.dart';
import 'cloud_remote_data.dart';
import 'cloud_service.dart';
import 'cloud_storage_page.dart';
import 'cloud_workflows.dart';

enum _MigrationPhase { choose, scanning, previewing, copying, result }

class _PartialMigrationFailure implements Exception {
  const _PartialMigrationFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class CloudMigrationPage extends StatefulWidget {
  const CloudMigrationPage({
    super.key,
    required this.service,
    this.games = const [],
    this.library,
    this.tasks,
    this.steam,
  });
  final CloudService service;
  final List<GameEntry> games;
  final LibraryService? library;
  final TaskCenter? tasks;
  final SteamProcessActions? steam;

  @override
  State<CloudMigrationPage> createState() => _CloudMigrationPageState();
}

class _CloudMigrationPageState extends State<CloudMigrationPage> {
  final _scroll = ScrollController();
  final _selected = <String>{};
  final _clock = Stopwatch();
  late final _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value.trim().toLowerCase()),
  );
  late final _migration = CloudMigration(
    storeFor: (id) => service.remoteFor(id, context: _task),
    targetFor: (id) => service.targetFor(id, context: _task),
    backupRoot: service.paths.file('backups/cloud-migration'),
    coordinator: service.coordinator,
    resourcesFor: service.storageResources,
  );
  _MigrationPhase _phase = _MigrationPhase.choose;
  List<CloudRemoteGame>? _inventory;
  CloudMigrationPlan? _plan;
  CloudMigrationResult? _result;
  TaskContext? _task;
  String? _source, _destination;
  String _query = '';
  bool _cancelled = false, _failed = false;
  CloudService get service => widget.service;
  bool get _busy => switch (_phase) {
    _MigrationPhase.scanning ||
    _MigrationPhase.previewing ||
    _MigrationPhase.copying => true,
    _ => false,
  };
  List<CloudStorageProfile> get _profiles => service.storageProfiles
      .where((profile) => service.repositoryStorage(profile.id))
      .toList();

  @override
  void initState() {
    super.initState();
    widget.tasks?.addListener(_progressChanged);
    _pickDefaults();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_scan());
    });
  }

  @override
  void dispose() {
    _task?.task.cancellationRequested = true;
    widget.tasks?.removeListener(_progressChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _pickDefaults() {
    final profiles = _profiles;
    _source = profiles.any((profile) => profile.id == service.browsingStorageId)
        ? service.browsingStorageId
        : profiles.firstOrNull?.id;
    _destination = profiles
        .where((profile) => profile.id != _source)
        .firstOrNull
        ?.id;
  }

  void _progressChanged() {
    if (mounted && _busy) setState(() {});
  }

  GameEntry _game(CloudRemoteGame game) =>
      widget.games.where((item) => item.appId == game.appId).firstOrNull ??
      widget.library?.games
          .where((item) => item.appId == game.appId)
          .firstOrNull ??
      GameEntry(
        appId: game.appId,
        name: context.l10n.cloudCleanupGameLabel(game.appId),
      );

  List<CloudRemoteGame> get _visible => (_inventory ?? [])
      .where(
        (game) =>
            '${game.appId == 0 ? context.l10n.cloudMetadataSync : _game(game).name} ${game.path}'
                .toLowerCase()
                .contains(_query),
      )
      .toList();

  Future<bool> _run(
    _MigrationPhase phase,
    String title,
    Future<void> Function(TaskContext task) action, {
    bool mutation = false,
  }) async {
    if (_busy) return false;
    setState(() {
      _phase = phase;
      _failed = false;
      _cancelled = false;
    });
    try {
      Future<void> execute(TaskContext task) async {
        _task = task;
        if (mutation) {
          await service.runMutation(() => action(task));
        } else {
          await action(task);
        }
      }

      if (widget.tasks case final tasks?) {
        await tasks.run(title, execute);
      } else {
        await execute(
          TaskContext(TaskProgress('cloud-migration', title), _progressChanged),
        );
      }
      return true;
    } on TaskCancelled {
      if (mounted) setState(() => _cancelled = true);
    } on _PartialMigrationFailure {
      // The result panel and task retain per-file failures for an exact retry.
    } catch (error) {
      if (mounted) {
        setState(() => _failed = true);
        appui.showAppError(context, error);
      }
    } finally {
      _task = null;
      _clock.stop();
      if (mounted) {
        setState(
          () => _phase = _result == null
              ? _MigrationPhase.choose
              : _MigrationPhase.result,
        );
      }
    }
    return false;
  }

  Future<void> _scan() async {
    final source = _source;
    if (source == null) return;
    setState(() {
      _plan = null;
      _result = null;
      _inventory = null;
      _selected.clear();
    });
    await _run(_MigrationPhase.scanning, context.l10n.cloudMigrationScanning, (
      task,
    ) async {
      final inventory = await _migration.games(source, context: task);
      task.checkCancelled();
      if (mounted) {
        setState(() {
          _inventory = inventory;
          _selected
            ..clear()
            ..addAll(inventory.map((game) => game.path));
        });
      }
    });
  }

  void _choose(String id, {required bool destination}) {
    setState(() {
      _plan = null;
      _result = null;
      _failed = false;
      _cancelled = false;
      _phase = _MigrationPhase.choose;
      if (destination) {
        _destination = id;
      } else {
        _source = id;
        _inventory = null;
        _selected.clear();
      }
    });
    if (!destination) unawaited(_scan());
  }

  void _swap() {
    final source = _source;
    setState(() {
      _source = _destination;
      _destination = source;
      _inventory = null;
      _selected.clear();
    });
    unawaited(_scan());
  }

  Future<void> _configure() async {
    await Navigator.of(context).push(
      appui.buildAppPageRoute<bool>(
        context: context,
        builder: (_) => CloudStoragePage(
          service: service,
          tasks: widget.tasks,
          steam: widget.steam,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _pickDefaults();
      _inventory = null;
      _selected.clear();
    });
    await _scan();
  }

  Future<void> _start() async {
    final source = _source, destination = _destination;
    if (source == null || destination == null || _selected.isEmpty) return;
    final success = await _run(
      _MigrationPhase.previewing,
      context.l10n.cloudMigrationPreparing,
      (task) async {
        final plan = await _migration.preview(
          source,
          destination,
          _inventory!.where((game) => _selected.contains(game.path)).toList(),
          context: task,
        );
        task.checkCancelled();
        if (mounted) setState(() => _plan = plan);
      },
    );
    if (success && mounted) await _review();
  }

  Future<void> _review({bool retry = false}) async {
    final plan = _plan!;
    final paths = retry ? _result!.failed.keys.toSet() : null;
    final files = plan.files
        .where((file) => paths == null || paths.contains(file.path))
        .toList();
    final running = widget.steam != null && await widget.steam!.isRunning();
    if (!mounted) return;
    final accepted = await ui.showModalSideSheet<bool>(
      context: context,
      builder: (_) => _MigrationPreviewSheet(
        plan: plan,
        files: files,
        steamRunning: running,
        source: service.storage(plan.source.storageId).name,
        destination: service.storage(plan.destination.storageId).name,
      ),
    );
    if (accepted != true || !mounted) return;
    _result ??= CloudMigrationResult();
    _clock
      ..reset()
      ..start();
    final l10n = context.l10n;
    await _run(_MigrationPhase.copying, l10n.cloudRemoteMigration, (
      task,
    ) async {
      if (widget.steam != null && await widget.steam!.isRunning()) {
        await widget.steam!.stop();
        if (await widget.steam!.isRunning()) {
          throw const SteamRunningException();
        }
      }
      final result = await _migration.copy(
        plan,
        overwriteConflicts: true,
        context: task,
        previous: _result,
        onlyPaths: paths,
        progressLabel: l10n.cloudRemoteCopying,
      );
      final summary = l10n.completedSkippedFailed(
        '${result.copied.length}',
        '${result.skipped.length}',
        '${result.failed.length}',
      );
      task.log(summary);
      if (result.failed.isNotEmpty) throw _PartialMigrationFailure(summary);
    }, mutation: true);
  }

  Future<void> _activate() async {
    final destination = _plan!.destination;
    if (!await confirmCloudOperation(
          context,
          title: context.l10n.cloudRemoteActivateDestination,
          details: [(context.l10n.cloudRemoteDestination, destination.summary)],
        ) ||
        !mounted) {
      return;
    }
    await _run(
      _MigrationPhase.previewing,
      context.l10n.cloudRemoteActivateDestination,
      (_) async {
        if (!(await service.targetFor(destination.storageId))
            .matches(destination)) {
          throw const FormatException(
            'Storage configuration changed after migration',
          );
        }
        await service.activateStorage(destination.storageId);
      },
    );
  }

  Future<void> _selectStorage(bool destination) async {
    final id = destination ? _destination : _source;
    final other = destination ? _source : _destination;
    final selected = await ui.showModalSideSheet<String>(
      context: context,
      builder: (sheet) => flapp.SideSheetScaffold(
        title: destination
            ? sheet.l10n.cloudRemoteDestination
            : sheet.l10n.cloudRemoteSource,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            16,
            flapp.SideSheetScaffold.headerHeight + 16,
            16,
            24,
          ),
          children: [
            ui.generateGroup([
              for (final profile in _profiles)
                ui.DecorationListItem(
                  key: ValueKey('cloud-migration-storage-${profile.id}'),
                  leading: ui.GlyphIcon(
                    profile.provider == 'folder'
                        ? flapp.AppGlyphs.resources
                        : flapp.AppGlyphs.cloudSync,
                  ),
                  title: Text(profile.name),
                  subtitle: Text(
                    profile.summary,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isSelected: profile.id == id,
                  trailing: profile.id == id ? const ui.SelectionCheck() : null,
                  onPressed: profile.id == other
                      ? null
                      : () => Navigator.of(sheet).pop(profile.id),
                ),
            ]),
          ],
        ),
      ),
    );
    if (!mounted || selected == null || selected == id) return;
    _choose(selected, destination: destination);
  }

  Widget _storage(bool destination) {
    final id = destination ? _destination : _source;
    final profile = id == null ? null : service.storage(id);
    return ui.Card(
      key: ValueKey(
        destination ? 'cloud-migration-destination' : 'cloud-migration-source',
      ),
      onPressed: _busy ? null : () => _selectStorage(destination),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            destination
                ? context.l10n.cloudRemoteDestination
                : context.l10n.cloudRemoteSource,
            style: ui.AppTextStyle.caption1.of(context),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              ui.GlyphIcon(
                profile?.provider == 'folder'
                    ? flapp.AppGlyphs.resources
                    : flapp.AppGlyphs.cloudSync,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  profile?.name ?? context.l10n.cloudMigrationChooseStorage,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ui.AppTextStyle.headline.of(context),
                ),
              ),
              const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            profile?.summary ?? context.l10n.cloudMigrationChooseStorage,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ui.AppTextStyle.caption1.of(context),
          ),
        ],
      ),
    );
  }

  Widget _direction() => LayoutBuilder(
    builder: (_, constraints) {
      final wide = constraints.maxWidth >= 600;
      final swap = flapp.DashboardIconButton(
        key: const ValueKey('cloud-migration-swap'),
        glyph: flapp.AppGlyphs.swap,
        tooltip: context.l10n.cloudMigrationSwap,
        onPressed: _busy || _destination == null ? null : _swap,
      );
      return wide
          ? IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _storage(false)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Center(child: swap),
                  ),
                  Expanded(child: _storage(true)),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _storage(false),
                Center(child: swap),
                _storage(true),
              ],
            );
    },
  );

  void _toggle(CloudRemoteGame game) => setState(() {
    if (!_selected.remove(game.path)) _selected.add(game.path);
  });

  Widget _gameCard(CloudRemoteGame game) => ui.Card(
    key: ValueKey('cloud-migration-game-${game.path}'),
    isSelected: _selected.contains(game.path),
    onPressed: _busy ? null : () => _toggle(game),
    child: ui.ListRow(
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ui.Checkbox(
            value: _selected.contains(game.path),
            isCircle: true,
            onChanged: _busy ? null : (_) => _toggle(game),
          ),
          const SizedBox(width: 12),
          game.appId == 0
              ? const SizedBox(
                  width: 92,
                  height: 48,
                  child: Center(
                    child: ui.GlyphIcon(flapp.AppGlyphs.clock, size: 28),
                  ),
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 92,
                    height: 48,
                    child: GameCoverImage(
                      game: _game(game),
                      settings: service.settings,
                    ),
                  ),
                ),
        ],
      ),
      title: Text(
        game.appId == 0 ? context.l10n.cloudMetadataSync : _game(game).name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        'AppID ${game.appId} · ${context.l10n.cloudRemoteAccount} ${game.accountId}',
      ),
    ),
  );

  Widget _progress() {
    final plan = _plan, result = _result;
    final total = plan?.files.length ?? 0;
    final processed =
        (result?.copied.length ?? 0) +
        (result?.skipped.length ?? 0) +
        (result?.failed.length ?? 0);
    final bytes =
        plan?.files
            .where((file) => result?.copied.contains(file.path) ?? false)
            .fold<int>(0, (sum, file) => sum + file.size) ??
        0;
    final seconds = _clock.elapsedMilliseconds / 1000;
    return ui.Card(
      inert: true,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(switch (_phase) {
            _MigrationPhase.copying => context.l10n.cloudRemoteProgress,
            _MigrationPhase.scanning => context.l10n.cloudMigrationScanning,
            _ => context.l10n.cloudMigrationPreparing,
          }, style: ui.AppTextStyle.headline.of(context)),
          const SizedBox(height: 16),
          ui.LinearProgressIndicator(
            value: _phase == _MigrationPhase.copying && total > 0
                ? processed / total
                : null,
          ),
          const SizedBox(height: 12),
          if (_phase == _MigrationPhase.copying)
            Text(context.l10n.cloudMigrationProgressCount(processed, total)),
          if (seconds >= 1 && bytes > 0)
            Text(
              context.l10n.cloudMigrationTransfer(
                formatStorageBytes(bytes),
                formatStorageBytes((bytes / seconds).round()),
              ),
            ),
          if (seconds >= 1 && processed > 0 && processed < total)
            Text(
              context.l10n.cloudMigrationEta(
                ((total - processed) * seconds / processed).ceil(),
              ),
              style: ui.AppTextStyle.caption1.of(context),
            ),
          if (_task?.task.message.isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text(
              _task!.task.message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: ui.TonalButton(
              key: const ValueKey('cloud-migration-cancel'),
              label: context.l10n.cancel,
              glyph: flapp.AppGlyphs.close,
              onPressed: () => _task?.task.cancellationRequested = true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _results() {
    final result = _result!, plan = _plan!;
    final complete =
        !_cancelled &&
        result.failed.isEmpty &&
        result.copied.length + result.skipped.length == plan.files.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ui.Card(
          inert: true,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ui.GlyphIcon(
                    complete
                        ? flapp.AppGlyphs.checkCircle
                        : flapp.AppGlyphs.warning,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _cancelled
                          ? context.l10n.operationCancelled
                          : complete
                          ? context.l10n.cloudMigrationComplete
                          : context.l10n.cloudMigrationPartial,
                      style: ui.AppTextStyle.headline.of(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.completedSkippedFailed(
                  '${result.copied.length}',
                  '${result.skipped.length}',
                  '${result.failed.length}',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.cloudMigrationPreserveSource,
                style: ui.AppTextStyle.caption1.of(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            ui.TonalButton(
              key: const ValueKey('cloud-migration-back'),
              label: context.l10n.cloudMigrationBack,
              glyph: flapp.AppGlyphs.chevronBack,
              onPressed: () => setState(() {
                _result = null;
                _plan = null;
                _failed = false;
                _cancelled = false;
                _phase = _MigrationPhase.choose;
              }),
            ),
            if (result.failed.isNotEmpty)
              ui.TonalButton(
                key: const ValueKey('cloud-migration-retry'),
                label: context.l10n.cloudRemoteRetryFailed,
                glyph: flapp.AppGlyphs.refresh,
                onPressed: () => _review(retry: true),
              ),
            if (complete &&
                service.activeStorageId != plan.destination.storageId)
              ui.TonalButton(
                key: const ValueKey('cloud-migration-activate'),
                label: context.l10n.cloudRemoteActivateDestination,
                glyph: flapp.AppGlyphs.check,
                onPressed: _activate,
              ),
          ],
        ),
        if (result.failed.isNotEmpty)
          ui.generateSection(
            title: context.l10n.cloudRemoteFailed,
            items: [
              for (final file in result.failed.entries)
                ui.DecorationListItem(
                  title: Text(file.key),
                  subtitle: Text(file.value),
                ),
            ],
          ),
        if (result.backupPaths.isNotEmpty)
          ui.generateSection(
            title: context.l10n.cloudRemoteBackup,
            items: [
              for (final path in result.backupPaths)
                ui.DecorationListItem(title: SelectableText(path)),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final choosing = _phase == _MigrationPhase.choose;
    final accounts = visible.map((game) => game.accountId).toSet().toList()
      ..sort();
    return flapp.AppScaffold(
      title: choosing && _inventory?.isNotEmpty == true
          ? context.l10n.selected(
              '${_selected.length}',
              '${_inventory!.length}',
            )
          : context.l10n.cloudRemoteMigration,
      searchState: _search,
      searchHint: context.l10n.searchGamesOrAppid,
      isLoading: _busy,
      actionGroups: [
        [
          if (choosing) ...[
            flapp.DashboardIconButton(
              key: const ValueKey('cloud-migration-select-all'),
              glyph: flapp.AppGlyphs.selectAll,
              tooltip: context.l10n.selectAllFiltered,
              onPressed: visible.every((game) => _selected.contains(game.path))
                  ? null
                  : () => setState(
                      () => _selected.addAll(visible.map((game) => game.path)),
                    ),
            ),
            flapp.DashboardIconButton(
              key: const ValueKey('cloud-migration-clear'),
              glyph: flapp.AppGlyphs.clearAll,
              tooltip: context.l10n.clearSelection2,
              onPressed: _selected.isEmpty
                  ? null
                  : () => setState(_selected.clear),
            ),
          ],
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-migration-refresh'),
            glyph: flapp.AppGlyphs.refresh,
            tooltip: context.l10n.refresh,
            onPressed: _busy ? null : _scan,
          ),
        ],
        [
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-migration-backups'),
            glyph: flapp.AppGlyphs.clock,
            tooltip: context.l10n.cloudMigrationBackups,
            onPressed: _busy
                ? null
                : () => showCloudMigrationBackupsSheet(
                    context,
                    service: service,
                    tasks: widget.tasks,
                    steam: widget.steam,
                  ),
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-migration-settings'),
            glyph: flapp.AppGlyphs.settings,
            tooltip: context.l10n.cloudStorages,
            onPressed: _busy ? null : _configure,
          ),
        ],
      ],
      trailingAction: choosing
          ? ui.TonalButtonGroup(
              key: const ValueKey('cloud-migration-confirm-group'),
              children: [
                flapp.DashboardIconButton(
                  key: const ValueKey('cloud-migration-start'),
                  glyph: flapp.AppGlyphs.check,
                  tooltip: context.l10n.cloudMigrationStart,
                  selected: true,
                  onPressed:
                      _destination == null ||
                          _source == _destination ||
                          _selected.isEmpty
                      ? null
                      : _start,
                ),
              ],
            )
          : null,
      body: Column(
        children: [
          Expanded(
            child: ui.Scrollbar(
              controller: _scroll,
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverPadding(
                    padding: ui.Scrollbar.pageContentPadding(
                      context,
                      top: flapp.pageContentTopInset,
                      bottom: 12,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Row(
                              children: [
                                const ui.GlyphIcon(
                                  flapp.AppGlyphs.cloudSync,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${context.l10n.cloudActiveTarget} · ${service.storage(service.activeStorageId).name}',
                                    style: ui.AppTextStyle.caption1.of(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _direction(),
                          if (_busy)
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: _progress(),
                            ),
                          if (_phase == _MigrationPhase.result)
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: _results(),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (!_busy && _phase == _MigrationPhase.choose) ...[
                    if (visible.isEmpty)
                      flapp.RemainingContentSliver(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: ui.NullStatus(
                          label: _failed
                              ? context.l10n.cloudMigrationScanFailed
                              : _profiles.length < 2
                              ? context.l10n.cloudMigrationNeedStorages
                              : _cancelled
                              ? context.l10n.operationCancelled
                              : _query.isNotEmpty
                              ? context.l10n.noMatchingGames
                              : context.l10n.cloudMigrationNoSourceData,
                          action: ui.TonalButton(
                            label: _profiles.length < 2
                                ? context.l10n.cloudStorages
                                : context.l10n.refresh,
                            onPressed: _profiles.length < 2
                                ? _configure
                                : _scan,
                          ),
                          illustration: _failed
                              ? flapp.AppIllustration.error
                              : _query.isNotEmpty
                              ? flapp.AppIllustration.search
                              : flapp.AppIllustration.data,
                          scrollable: false,
                        ),
                      ),
                    for (final account in accounts) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: ui.Scrollbar.pageContentPadding(
                            context,
                            top: 12,
                            bottom: 8,
                          ),
                          child: Text(
                            '${context.l10n.cloudRemoteAccount} $account',
                            style: ui.AppTextStyle.subheadline.of(context),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: ui.Scrollbar.pageContentPadding(
                          context,
                          top: 0,
                          bottom: 12,
                        ),
                        sliver: SliverList.separated(
                          itemCount: visible
                              .where((game) => game.accountId == account)
                              .length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, index) => _gameCard(
                            visible
                                .where((game) => game.accountId == account)
                                .elementAt(index),
                          ),
                        ),
                      ),
                    ],
                  ],
                  if (_busy || !choosing || visible.isNotEmpty)
                    const SliverToBoxAdapter(child: SizedBox(height: 12)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MigrationPreviewSheet extends StatelessWidget {
  const _MigrationPreviewSheet({
    required this.plan,
    required this.files,
    required this.source,
    required this.destination,
    required this.steamRunning,
  });
  final CloudMigrationPlan plan;
  final List<CloudMigrationFile> files;
  final String source, destination;
  final bool steamRunning;

  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    fadeBottom: false,
    title: context.l10n.cloudRemotePreview,
    body: Column(
      children: [
        Expanded(
          child: flapp.FadeEdge(
            side: flapp.FadeEdgeSide.bottom,
            extent: 24,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                16,
                flapp.SideSheetScaffold.headerHeight + 16,
                16,
                24,
              ),
              children: [
                Text(
                  '$source → $destination',
                  style: ui.AppTextStyle.headline.of(context),
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.cloudMigrationPreviewSummary(
                    files.length,
                    formatStorageBytes(
                      files.fold<int>(0, (sum, file) => sum + file.size),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ui.ListFooter(
                  text: files.any((file) => file.conflict)
                      ? context.l10n.cloudRemoteConflictsNeedReview
                      : context.l10n.cloudMigrationPreserveSource,
                ),
                if (steamRunning)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: ui.ListFooter(text: context.l10n.cloudSteamMustStop),
                  ),
                ui.generateSection(
                  items: [
                    for (final file in files)
                      ui.DecorationListItem(
                        title: SelectableText(file.path),
                        subtitle: Text(
                          '${formatStorageBytes(file.size)}${file.conflict ? '\nSHA256 ${file.destinationDigest}\n→ ${file.sourceDigest}' : ''}',
                        ),
                        trailing: ui.MetaChip(
                          label: file.identical
                              ? context.l10n.cloudRemoteSameContent
                              : file.conflict
                              ? context.l10n.cloudRemoteConflicts
                              : context.l10n.cloudRemoteFilesToCopy,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 12,
            children: [
              ui.TonalButton(
                label: context.l10n.cancel,
                onPressed: () => Navigator.of(context).pop(false),
              ),
              Flexible(
                child: ui.TonalButton(
                  key: const ValueKey('cloud-confirm-operation'),
                  label: steamRunning
                      ? context.l10n.cloudStopAndContinue
                      : context.l10n.cloudMigrationStart,
                  onPressed: files.isEmpty
                      ? null
                      : () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
