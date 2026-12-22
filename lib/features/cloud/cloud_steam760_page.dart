import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/game_entry.dart';
import '../../core/steam_process_actions.dart';
import '../../core/storage_manager.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../network/network_cover_image.dart';
import 'cloud_service.dart';
import 'cloud_workflows.dart';

class CloudSteam760Page extends StatefulWidget {
  const CloudSteam760Page({
    super.key,
    required this.service,
    this.tasks,
    this.steamProcess,
    this.initialGameAppId,
    this.accountId,
    this.games = const [],
  });

  final CloudService service;
  final TaskCenter? tasks;
  final SteamProcessActions? steamProcess;
  final int? initialGameAppId;
  final String? accountId;
  final List<GameEntry> games;

  @override
  State<CloudSteam760Page> createState() => _CloudSteam760PageState();
}

class _PartialDeletion implements Exception {
  const _PartialDeletion(this.message);
  final String message;
  @override
  String toString() => message;
}

class _CloudSteam760PageState extends State<CloudSteam760Page> {
  final _scroll = ScrollController();
  late final _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value.trim().toLowerCase()),
  );
  List<Cloud760File> _files = [];
  final _selected = <String>{};
  final _expanded = <int?>{};
  Map<String, dynamic>? _quota, _deletion;
  TaskContext? _activeTask;
  String _query = '';
  Object? _loadError;
  String? _accountId;
  DateTime? _checkedAt;
  int? _game;
  bool _busy = false;

  CloudService get service => widget.service;

  @override
  void initState() {
    super.initState();
    _game = widget.initialGameAppId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.initialGameAppId != null) {
        unawaited(_refresh());
      }
    });
  }

  void _cancelActive() {
    final task = _activeTask;
    if (task == null) return;
    task.task.cancellationRequested = true;
    widget.tasks?.cancel(task.task.id);
  }

  @override
  void dispose() {
    _cancelActive();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _run(
    String title,
    Future<void> Function(TaskContext) action, {
    bool isRefresh = false,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      if (isRefresh) _loadError = null;
    });
    Future<void> execute(TaskContext task) async {
      _activeTask = task;
      await action(task);
      task.checkCancelled();
    }

    try {
      final tasks = widget.tasks;
      if (tasks == null) {
        await execute(
          TaskContext(TaskProgress('cloud760-page', title, appId: 760), () {}),
        );
      } else {
        await tasks.run(title, execute, appId: 760);
      }
    } on TaskCancelled {
      if (mounted) {
        appui.showAppFeedback(context, context.l10n.operationCancelled);
      }
    } on _PartialDeletion {
      // Individual cloud deletion failures remain visible in the result list.
    } catch (error) {
      if (!mounted) return;
      if (isRefresh && _files.isEmpty) {
        setState(() => _loadError = error);
      } else {
        appui.showAppError(context, error);
      }
    } finally {
      _activeTask = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() async {
    final accountChanged = context.l10n.cloud760AccountChanged;
    final steamRequired = context.l10n.cloud760SteamRequired;
    await _run(context.l10n.cloud760Connect, (task) async {
      final steam = widget.steamProcess;
      if (steam != null && !await steam.isRunning()) {
        throw StateError(steamRequired);
      }
      task.checkCancelled();
      final inventory = await service.readSteam760Inventory(context: task);
      if (widget.accountId != null && inventory.accountId != widget.accountId) {
        throw StateError(accountChanged);
      }
      task.checkCancelled();
      final quota = await service.quotaSteam760(context: task);
      task.checkCancelled();
      final quotaAccount = quota['account_id'];
      if (quotaAccount is String && quotaAccount != inventory.accountId) {
        throw StateError(accountChanged);
      }
      if (!mounted) return;
      setState(() {
        if (_accountId != inventory.accountId) {
          _selected.clear();
          _expanded.clear();
          _deletion = null;
        }
        final files = inventory.files;
        _accountId = inventory.accountId;
        _files = files..sort((a, b) => a.name.compareTo(b.name));
        _quota = quota;
        _checkedAt = DateTime.now();
        _selected.retainAll(files.map((file) => file.name));
        _expanded.retainAll(files.map((file) => file.gameAppId));
      });
    }, isRefresh: true);
  }

  List<Cloud760File> get _visible => _files
      .where(
        (file) =>
            (_game == null || file.gameAppId == _game) &&
            ('${file.name} ${file.gameAppId == null ? context.l10n.cloud760OtherFiles : _gameEntry(file.gameAppId!).name}')
                .toLowerCase()
                .contains(_query),
      )
      .toList();

  List<int> get _gameIds =>
      _files.map((file) => file.gameAppId).nonNulls.toSet().toList()..sort();

  GameEntry _gameEntry(int id) =>
      widget.games.where((game) => game.appId == id).firstOrNull ??
      GameEntry(appId: id, name: context.l10n.cloud760Game(id));

  List<MapEntry<int?, List<Cloud760File>>> _groups(List<Cloud760File> files) {
    final groups = <int?, List<Cloud760File>>{};
    for (final file in files) {
      groups.putIfAbsent(file.gameAppId, () => []).add(file);
    }
    return groups.entries.toList()..sort((a, b) {
      if (a.key == null) return b.key == null ? 0 : 1;
      if (b.key == null) return -1;
      return a.key!.compareTo(b.key!);
    });
  }

  void _toggleFiles(List<Cloud760File> files) => setState(() {
    final names = files.map((file) => file.name).toSet();
    if (_selected.containsAll(names)) {
      _selected.removeAll(names);
    } else {
      _selected.addAll(names);
    }
  });

  String _timestamp(Cloud760File file) => file.timestamp <= 0
      ? context.l10n.notRecorded
      : DateTime.fromMillisecondsSinceEpoch(file.timestamp * 1000)
            .toLocal()
            .toString()
            .split('.')
            .first;

  Future<int?> _pickGame({required bool includeAll}) =>
      ui.showModalSideSheet<int>(
        context: context,
        builder: (sheet) => flapp.SideSheetScaffold(
          title: includeAll
              ? sheet.l10n.cloud760GameFilter
              : sheet.l10n.cloud760ClearGame,
          body: ListView(
            padding: ui.Scrollbar.pageContentPadding(
              context,
              top: flapp.SideSheetScaffold.headerHeight + 16,
              bottom: 24,
            ),
            children: [
              ui.generateSection(
                items: [
                  if (includeAll)
                    ui.DecorationListItem(
                      title: Text(sheet.l10n.cloud760AllGames),
                      trailing: _game == null
                          ? const ui.GlyphIcon(flapp.AppGlyphs.checkCircle)
                          : null,
                      onPressed: () => Navigator.of(sheet).pop(0),
                    ),
                  for (final id in _gameIds)
                    ui.DecorationListItem(
                      title: Text(_gameEntry(id).name),
                      subtitle: Text(
                        '${sheet.l10n.cloud760Game(id)} · st/$id/',
                      ),
                      trailing: _game == id
                          ? const ui.GlyphIcon(flapp.AppGlyphs.checkCircle)
                          : null,
                      onPressed: () => Navigator.of(sheet).pop(id),
                    ),
                ],
              ),
            ],
          ),
        ),
      );

  Future<void> _filterGame() async {
    final id = await _pickGame(includeAll: true);
    if (id != null && mounted) setState(() => _game = id == 0 ? null : id);
  }

  Future<void> _delete(
    Map<String, dynamic> request, {
    required String title,
    required List<(String, String)> details,
    bool all = false,
  }) async {
    final accountId = int.parse(_accountId!);
    if (_busy ||
        !await confirmCloudOperation(
          context,
          title: title,
          details: details,
          explanation: all
              ? context.l10n.cloud760ClearAllWarning
              : context.l10n.cloud760DeleteWarning,
        ) ||
        !mounted) {
      return;
    }
    await _run(title, (task) async {
      final result = await service.runSteam760({
        ...request,
        'account_id': accountId,
      }, context: task);
      task.checkCancelled();
      if (!mounted) return;
      final accepted = result['accepted'] as int? ?? 0;
      final failed = result['failed'] as int? ?? 0;
      final outcomes = result['results'] as List? ?? const [];
      final deleted = {
        for (final item in outcomes)
          if (item['accepted'] == true) item['name'] as String,
      };
      final deletedBytes = _files
          .where((file) => deleted.contains(file.name))
          .fold<int>(0, (sum, file) => sum + file.size);
      final quota = _quota!;
      final summary = context.l10n.cloud760DeleteResult(accepted, failed);
      task.log(summary);
      setState(() {
        _deletion = result;
        _files.removeWhere((file) => deleted.contains(file.name));
        _quota = {
          ...quota,
          'available_bytes': ((quota['available_bytes'] as int) + deletedBytes)
              .clamp(0, quota['total_bytes'] as int),
        };
        _checkedAt = DateTime.now();
        _expanded.retainAll(_files.map((file) => file.gameAppId));
        _selected
          ..clear()
          ..addAll([
            for (final item in outcomes)
              if (item['accepted'] != true) item['name'] as String,
          ]);
      });
      if (failed > 0) throw _PartialDeletion(summary);
      if (result['ok'] != true) {
        throw StateError(result['error'] as String? ?? context.l10n.failed);
      }
    });
  }

  Future<void> _deleteSelected() => _delete(
    {'operation': 'delete', 'files': _selected.toList()..sort()},
    title: context.l10n.cloud760DeleteSelected,
    details: [(context.l10n.files, _selected.join('\n'))],
  );

  Future<void> _clearGame() async {
    final id = await _pickGame(includeAll: false);
    if (id == null || !mounted) return;
    await _delete(
      {'operation': 'clear-game', 'game_app_id': id},
      title: context.l10n.cloud760ClearGame,
      details: [
        (context.l10n.cloud760Game(id), 'st/$id/'),
        (
          context.l10n.files,
          _files
              .where((file) => file.gameAppId == id)
              .map((file) => file.name)
              .join('\n'),
        ),
      ],
    );
  }

  Future<void> _clearAll() => _delete(
    {'operation': 'clear-all'},
    title: context.l10n.cloud760ClearAll,
    details: [
      (context.l10n.cloud760Target, '760'),
      (context.l10n.files, _files.map((file) => file.name).join('\n')),
    ],
    all: true,
  );

  Future<void> _console() {
    final failure = context.l10n.cloud760ConsoleFailed;
    return _run(context.l10n.cloud760OpenConsole, (_) async {
      if (!await launchUrl(
        Uri.parse('steam://open/console'),
        mode: LaunchMode.externalApplication,
      )) {
        throw StateError(failure);
      }
    });
  }

  Future<void> _copyCommand() =>
      _run(context.l10n.cloud760CopyCommand, (_) async {
        await Clipboard.setData(const ClipboardData(text: 'cloud_sync_up 760'));
        if (mounted) {
          appui.showAppSuccess(context, context.l10n.cloud760CommandCopied);
        }
      });

  void _fileDetails(Cloud760File file) => ui.showModalSideSheet<void>(
    context: context,
    builder: (sheet) => flapp.SideSheetScaffold(
      title: sheet.l10n.cloud760FileDetails,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          16,
          flapp.SideSheetScaffold.headerHeight + 16,
          16,
          24,
        ),
        children: [
          ui.generateSection(
            items: [
              ui.DecorationListItem(
                title: Text(sheet.l10n.path),
                subtitle: SelectableText(file.name),
              ),
              ui.DecorationListItem(
                title: Text(sheet.l10n.fileSizeLabel),
                subtitle: Text(formatStorageBytes(file.size)),
              ),
              ui.DecorationListItem(
                title: Text(sheet.l10n.updatedLabel),
                subtitle: Text(_timestamp(file)),
              ),
              ui.DecorationListItem(
                title: Text(sheet.l10n.cloud760Persisted),
                subtitle: Text(
                  file.persisted
                      ? sheet.l10n.cloud760Yes
                      : sheet.l10n.cloud760No,
                ),
              ),
              ui.DecorationListItem(
                title: Text(sheet.l10n.cloud760Target),
                subtitle: const Text('760'),
              ),
            ],
          ),
          ui.generateSection(
            items: [
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.delete),
                title: Text(sheet.l10n.delete),
                onPressed: _busy
                    ? null
                    : () {
                        Navigator.of(sheet).pop();
                        unawaited(
                          _delete(
                            {
                              'operation': 'delete',
                              'files': [file.name],
                            },
                            title: context.l10n.delete,
                            details: [(context.l10n.path, file.name)],
                          ),
                        );
                      },
              ),
            ],
          ),
        ],
      ),
    ),
  );

  void _deletionDetails() {
    final deletion = _deletion!;
    ui.showModalSideSheet<void>(
      context: context,
      builder: (sheet) => flapp.SideSheetScaffold(
        title: sheet.l10n.cloud760DeletionResults,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            16,
            flapp.SideSheetScaffold.headerHeight + 16,
            16,
            24,
          ),
          children: [
            ui.ListFooter(text: sheet.l10n.cloud760AcceptedHint),
            ui.generateSection(
              items: [
                for (final item in deletion['results'] as List? ?? const [])
                  ui.DecorationListItem(
                    title: SelectableText(item['name'] as String),
                    trailing: ui.MetaChip(
                      label: item['accepted'] == true
                          ? sheet.l10n.cloud760Accepted
                          : sheet.l10n.failed,
                    ),
                    invalid: item['accepted'] != true,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<ui.PopupMenuItem> _menu() => [
    ui.PopupMenuItem(
      label: context.l10n.clearSelection,
      glyph: flapp.AppGlyphs.close,
      onPressed: _busy || _selected.isEmpty
          ? null
          : () => setState(_selected.clear),
    ),
    ui.PopupMenuItem(
      label: context.l10n.cloud760ClearGame,
      glyph: flapp.AppGlyphs.resources,
      onPressed: _busy || _gameIds.isEmpty ? null : _clearGame,
    ),
    ui.PopupMenuItem(
      label: context.l10n.cloud760ClearAll,
      glyph: flapp.AppGlyphs.delete,
      danger: true,
      onPressed: _busy || _files.isEmpty ? null : _clearAll,
    ),
    ui.PopupMenuItem(
      label: context.l10n.cloud760OpenConsole,
      glyph: flapp.AppGlyphs.logs,
      onPressed: _busy ? null : _console,
    ),
    ui.PopupMenuItem(
      label: context.l10n.cloud760CopyCommand,
      glyph: flapp.AppGlyphs.copy,
      onPressed: _busy ? null : _copyCommand,
    ),
  ];

  Widget _fileRow(Cloud760File file) => ui.DecorationListItem(
    key: ValueKey('cloud760-file-${file.name}'),
    isSelected: _selected.contains(file.name),
    leading: const ui.GlyphIcon(flapp.AppGlyphs.profiles),
    title: Text(
      file.gameAppId == null
          ? file.name
          : file.name.substring('st/${file.gameAppId}/'.length),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
    subtitle: Text('${formatStorageBytes(file.size)} · ${_timestamp(file)}'),
    onPressed: () => _fileDetails(file),
    trailing: ui.Checkbox(
      key: ValueKey('cloud760-select-${file.name}'),
      value: _selected.contains(file.name),
      onChanged: _busy ? null : (_) => _toggleFiles([file]),
    ),
  );

  Widget _gameGroup(int? id, List<Cloud760File> files) {
    final game = id == null ? null : _gameEntry(id);
    final expanded = _expanded.contains(id);
    final size = files.fold<int>(0, (sum, file) => sum + file.size);
    final selected = files.every((file) => _selected.contains(file.name));
    void expand() => setState(() {
      if (!_expanded.remove(id)) _expanded.add(id);
    });

    return Padding(
      key: ValueKey('cloud760-game-${id ?? 'other'}'),
      padding: const EdgeInsets.only(top: 12),
      child: ui.AnimatedEntries(
        grouped: true,
        children: [
          ui.DecorationListItem(
            key: ValueKey('cloud760-game-summary-${id ?? 'other'}'),
            isSelected: selected,
            leading: game == null
                ? const ui.GlyphIcon(flapp.AppGlyphs.profiles)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: NetworkCoverImage(
                      key: ValueKey('cloud760-cover-$id'),
                      settings: service.settings,
                      client: service.client,
                      appId: id!,
                      url: game.imageUrl,
                      width: 88,
                      height: 42,
                      fit: BoxFit.cover,
                    ),
                  ),
            title: Text(
              game?.name ?? context.l10n.cloud760OtherFiles,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${id == null ? '' : '${context.l10n.cloud760Game(id)} · '}'
              '${context.l10n.cloudCleanupGameFiles(files.length, formatStorageBytes(size))}',
            ),
            onPressed: expand,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: ui.TonalButton(
                    key: ValueKey('cloud760-expand-${id ?? 'other'}'),
                    size: ui.TonalButtonSize.compact,
                    label: expanded
                        ? context.l10n.cloudCleanupCollapse
                        : context.l10n.cloudCleanupViewFiles,
                    glyph: expanded
                        ? flapp.AppGlyphs.chevronUp
                        : flapp.AppGlyphs.chevronDown,
                    onPressed: expand,
                  ),
                ),
                ui.Checkbox(
                  key: ValueKey('cloud760-select-game-${id ?? 'other'}'),
                  value: selected,
                  onChanged: _busy ? null : (_) => _toggleFiles(files),
                ),
              ],
            ),
          ),
          if (expanded) ...files.map(_fileRow),
        ],
      ),
    );
  }

  Widget _accountOverview() => ui.DecorationListItem(
    key: const ValueKey('cloud760-account'),
    title: Row(
      children: [
        Expanded(child: Text(context.l10n.accountId)),
        Text(
          context.l10n.cloudLastChecked,
          key: const ValueKey('cloud760-last-checked'),
        ),
      ],
    ),
    subtitle: Row(
      children: [
        Expanded(
          child: Text(_accountId!, key: const ValueKey('cloud760-account-id')),
        ),
        Text(
          _checkedAt!.toLocal().toString().split('.').first,
          key: const ValueKey('cloud760-refreshed-at'),
        ),
      ],
    ),
  );

  Widget _quotaOverview(Map<String, dynamic> quota) {
    final total = quota['total_bytes'] as int;
    final available = quota['available_bytes'] as int;
    final used = total - available;
    final accountEnabled = quota['account_enabled'];
    final appEnabled = quota['app_enabled'];
    final scheme = Theme.of(context).colorScheme;
    return ui.DecorationListItem(
      key: const ValueKey('cloud760-quota'),
      title: Row(
        children: [
          Expanded(child: Text(context.l10n.cloud760SharedQuota)),
          if (accountEnabled is bool && appEnabled is bool)
            ui.MetaChip(
              label: accountEnabled && appEnabled
                  ? context.l10n.configurationEnabled
                  : context.l10n.disabled,
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ui.ProportionBar(
              key: const ValueKey('cloud760-quota-bar'),
              segments: [
                (color: scheme.primary, value: used),
                (color: scheme.surfaceContainerHighest, value: available),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.cloud760QuotaUsage(
                    formatStorageBytes(used),
                    formatStorageBytes(total),
                  ),
                ),
              ),
              Text(
                '${(total > 0 ? used * 100 / total : 0).toStringAsFixed(1)}%',
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final quota = _quota;
    final deletion = _deletion;
    final loadError = _loadError;
    final allVisibleSelected =
        visible.isNotEmpty &&
        visible.every((file) => _selected.contains(file.name));
    final ui.NullStatus? emptyStatus;
    if (_busy) {
      emptyStatus = null;
    } else if (loadError != null) {
      emptyStatus = ui.NullStatus(
        key: const ValueKey('cloud760-load-error'),
        scrollable: false,
        label: context.l10n.cloudLoadFailed,
        description: appui.appErrorText(context, loadError),
        illustration: flapp.AppIllustration.error,
        action: Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            ui.TonalButton(label: context.l10n.retry, onPressed: _refresh),
            ui.TonalButton(
              label: context.l10n.details,
              onPressed: () => appui.AppDialogs.alert(
                context,
                title: context.l10n.cloudLoadFailed,
                message: '$loadError',
              ),
            ),
          ],
        ),
      );
    } else if (_checkedAt == null) {
      emptyStatus = ui.NullStatus(
        scrollable: false,
        label: context.l10n.cloud760Connect,
        description: context.l10n.cloud760SteamRequired,
        illustration: flapp.AppIllustration.steam,
        action: ui.TonalButton(
          label: context.l10n.cloud760Connect,
          glyph: flapp.AppGlyphs.cloudSync,
          onPressed: _refresh,
        ),
      );
    } else if (visible.isEmpty) {
      emptyStatus = ui.NullStatus(
        scrollable: false,
        label: _query.isNotEmpty || _game != null
            ? context.l10n.noSearchResults
            : context.l10n.cloudNoFiles,
        illustration: _query.isNotEmpty || _game != null
            ? flapp.AppIllustration.search
            : flapp.AppIllustration.data,
      );
    } else {
      emptyStatus = null;
    }
    return flapp.AppScaffold(
      title: context.l10n.cloud760Title,
      titleWidget: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.cloud760Title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ui.AppTextStyle.pageTitle.of(context),
          ),
          if (_checkedAt != null)
            Text(
              context.l10n.cloud760Selection(_selected.length, visible.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ui.AppTextStyle.caption1.of(context),
            ),
        ],
      ),
      isLoading: _busy,
      searchState: _search,
      searchHint: context.l10n.cloud760Search,
      actionGroups: [
        [
          flapp.DashboardIconButton(
            key: const ValueKey('cloud760-select-all'),
            glyph: flapp.AppGlyphs.checkCircle,
            selected: allVisibleSelected,
            tooltip: allVisibleSelected
                ? context.l10n.clearSelection
                : context.l10n.selectAllFiltered,
            onPressed: _busy || visible.isEmpty
                ? null
                : () => _toggleFiles(visible),
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('cloud760-game-filter'),
            glyph: flapp.AppGlyphs.filter,
            selected: _game != null,
            tooltip: context.l10n.cloud760GameFilter,
            onPressed: _busy || _gameIds.isEmpty ? null : _filterGame,
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('cloud760-refresh'),
            glyph: flapp.AppGlyphs.refresh,
            tooltip: _checkedAt == null
                ? context.l10n.cloud760Connect
                : context.l10n.refresh,
            onPressed: _busy ? null : _refresh,
          ),
        ],
        [
          if (_selected.isNotEmpty)
            flapp.DashboardIconButton(
              key: const ValueKey('cloud760-delete-selected'),
              glyph: flapp.AppGlyphs.delete,
              tooltip: context.l10n.cloud760DeleteSelected,
              onPressed: _busy ? null : _deleteSelected,
            ),
          ui.PopupAnchor(
            targetBuilder: (open) => flapp.DashboardIconButton(
              key: const ValueKey('cloud760-actions'),
              glyph: flapp.AppGlyphs.more,
              tooltip: context.l10n.actions,
              onPressed: open,
            ),
            popupBuilder: (_) => ui.PopupMenu(items: _menu()),
          ),
        ],
      ],
      body: ui.Scrollbar(
        controller: _scroll,
        child: CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                16,
                flapp.pageContentTopInset,
                16,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  children: [
                    if (quota != null)
                      ui.generateSection(
                        footer: context.l10n.cloud760InventoryHint,
                        last: true,
                        items: [_accountOverview(), _quotaOverview(quota)],
                      ),
                    if (deletion != null)
                      ui.generateSection(
                        items: [
                          ui.DecorationListItem(
                            key: const ValueKey('cloud760-deletion-results'),
                            leading: const ui.GlyphIcon(flapp.AppGlyphs.logs),
                            title: Text(
                              context.l10n.cloud760DeleteResult(
                                deletion['accepted'] as int? ?? 0,
                                deletion['failed'] as int? ?? 0,
                              ),
                            ),
                            subtitle: Text(context.l10n.cloud760AcceptedHint),
                            trailing: const ui.GlyphIcon(
                              flapp.AppGlyphs.chevronForward,
                            ),
                            onPressed: _deletionDetails,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            if (emptyStatus case final status?)
              flapp.RemainingContentSliver(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: status,
              ),
            if (visible.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverToBoxAdapter(
                  child: ui.AnimatedEntries(
                    children: [
                      for (final group in _groups(visible))
                        _gameGroup(group.key, group.value),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
