import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;

import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/game_entry.dart';
import '../../core/steam_process_actions.dart';
import '../../core/storage_manager.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../patching/ticket_authorization.dart';
import '../library/library_service.dart';
import '../library/game_card.dart';
import '../library/steam_account_picker.dart';
import 'cloud_service.dart';
import 'cloud_backups_sheet.dart';
import 'cloud_storage_page.dart';
import 'cloud_redirect_plugin_page.dart';
import 'cloud_steam760_page.dart';
import 'cloud_cleanup_page.dart';
import 'cloud_migration_page.dart';
import 'cloud_stats_page.dart';
import 'cloud_save_diagnostics_sheet.dart';
import 'cloud_workflows.dart';

DateTime? _latestCloudSaveAt(Iterable<CloudSave> saves) {
  DateTime? latest;
  for (final save in saves) {
    final modifiedAt = save.modifiedAt;
    if (modifiedAt != null && (latest == null || modifiedAt.isAfter(latest))) {
      latest = modifiedAt;
    }
  }
  return latest;
}

String _formatCloudSaveAt(BuildContext context, DateTime? value) =>
    value == null
    ? context.l10n.notRecorded
    : value.toLocal().toString().split('.').first;

class CloudPage extends StatefulWidget {
  const CloudPage({
    super.key,
    required this.service,
    this.game,
    this.games = const [],
    this.tasks,
    this.steamProcess,
    this.library,
  });
  final CloudService service;
  final GameEntry? game;
  final List<GameEntry> games;
  final TaskCenter? tasks;
  final SteamProcessActions? steamProcess;
  final LibraryService? library;
  @override
  State<CloudPage> createState() => _CloudPageState();
}

class _CloudPageState extends State<CloudPage> {
  late final _search = flapp.AppBarSearchState(
    onSearch: (v) => setState(() => _query = v.trim().toLowerCase()),
  );
  String _query = '', _account = '';
  CloudService get service => widget.service;
  Map<String, SteamAccountOption> _accounts = {};
  void _readAccounts() {
    final library = widget.library;
    _accounts = {
      for (final account in steamAccountOptions(
        accounts: library?.accounts ?? const [],
        avatarPath: library?.avatarPath,
      ))
        account.id: account,
    };
  }

  void _accountsChanged() {
    if (mounted) setState(_readAccounts);
  }

  String _accountLabel(String id) => _accounts[id]?.name ?? id;

  @override
  void initState() {
    super.initState();
    service.addListener(_changed);
    _readAccounts();
    widget.library?.addListener(_accountsChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_initialLoad());
    });
  }

  Future<void> _initialLoad() async {
    if (widget.steamProcess != null && await widget.steamProcess!.isRunning()) {
      final steamId = WindowsTicketRegistry.activeSteamId();
      if (steamId != null && mounted) {
        _account = (BigInt.parse(steamId) & BigInt.from(0xffffffff)).toString();
      }
    }
    if (!mounted) return;
    await _refresh(automatic: true);
  }

  @override
  void didUpdateWidget(covariant CloudPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.library != widget.library) {
      oldWidget.library?.removeListener(_accountsChanged);
      widget.library?.addListener(_accountsChanged);
      _readAccounts();
    }
    if (oldWidget.service != service) {
      oldWidget.service.removeListener(_changed);
      service.addListener(_changed);
    }
  }

  @override
  void dispose() {
    service.removeListener(_changed);
    widget.library?.removeListener(_accountsChanged);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _refresh({bool automatic = false}) async {
    await runCloudOperation(
      context,
      service,
      title: context.l10n.refreshCloudSaves,
      tasks: widget.tasks,
      appId: widget.game?.appId,
      mutation: false,
      announce: false,
      showErrorFeedback: () => _visibleSaves.isNotEmpty,
      action: (task) => automatic
          ? service.refreshIfNeeded(appId: widget.game?.appId, context: task)
          : service.refresh(appId: widget.game?.appId, context: task),
    );
  }

  Future<void> _toggleRedirect(bool enabled) async {
    final title = context.l10n.localSaveRedirection;
    await runCloudOperation(
      context,
      service,
      title: title,
      tasks: widget.tasks,
      appId: widget.game?.appId,
      success: context.l10n.cloudConfigurationSavedRestart,
      action: (_) async {
        await service.redirectEnabled.set(enabled);
      },
    );
  }

  GameEntry _game(int id) => widget.game?.appId == id
      ? widget.game!
      : widget.games.where((game) => game.appId == id).firstOrNull ??
            widget.library?.games
                .where((game) => game.appId == id)
                .firstOrNull ??
            GameEntry(appId: id, name: 'App $id');

  String _gameName(int id) => _game(id).name;

  Iterable<CloudSave> get _visibleSaves => service.saves.where(
    (save) =>
        (widget.game == null || save.appId == widget.game!.appId) &&
        save.storageId == service.browsingStorageId &&
        save.location != CloudSaveLocation.cache &&
        (_account.isEmpty || save.accountId == _account) &&
        '${_gameName(save.appId)} ${save.appId} ${save.accountId}'
            .toLowerCase()
            .contains(_query),
  );

  void _backups([int? appId]) => ui.showModalSideSheet<void>(
    context: context,
    builder: (_) => CloudBackupsSheet(
      service: service,
      appId: appId ?? widget.game?.appId,
      gameName: _gameName,
      tasks: widget.tasks,
      steam: widget.steamProcess,
    ),
  );
  void _caches() => ui.showModalSideSheet<void>(
    context: context,
    builder: (_) => _CloudCacheSheet(
      service: service,
      appId: widget.game?.appId,
      account: _account,
      gameName: _gameName,
      tasks: widget.tasks,
      steam: widget.steamProcess,
    ),
  );
  Future<void> _storages() async {
    final browsed = await Navigator.of(context).push(
      appui.buildAppPageRoute<bool>(
        context: context,
        builder: (_) => CloudStoragePage(
          service: service,
          appId: widget.game?.appId,
          tasks: widget.tasks,
          steam: widget.steamProcess,
        ),
      ),
    );
    if (mounted && browsed != true) await _refresh(automatic: true);
  }

  void _plugin() => Navigator.of(context).push(
    appui.buildAppPageRoute<void>(
      context: context,
      builder: (_) => CloudRedirectPluginPage(
        service: service,
        tasks: widget.tasks,
        steamProcess: widget.steamProcess,
      ),
    ),
  );

  void _steam760() => Navigator.of(context).push(
    appui.buildAppPageRoute<void>(
      context: context,
      builder: (_) => CloudSteam760Page(
        service: service,
        tasks: widget.tasks,
        steamProcess: widget.steamProcess,
        games: [
          ...widget.games,
          if (widget.game != null) widget.game!,
          ...?widget.library?.games,
        ],
      ),
    ),
  );

  void _showGame(int appId, String account) => ui.showModalSideSheet<void>(
    context: context,
    builder: (_) => _GameSaveSheet(
      service: service,
      storageId: service.browsingStorageId,
      appId: appId,
      account: account,
      name: _gameName(appId),
      tasks: widget.tasks,
      steam: widget.steamProcess,
    ),
  );
  List<SteamAccountOption> get _accountOptions {
    final ids = {
      ..._accounts.keys,
      ...service.saves.map((save) => save.accountId),
    }.toList()..sort();
    return [
      for (final id in ids)
        _accounts[id] ?? SteamAccountOption(id: id, name: id),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final groups = <(int, String), List<CloudSave>>{};
    for (final save in _visibleSaves) {
      groups.putIfAbsent((save.appId, save.accountId), () => []).add(save);
    }
    final rows = groups.entries.toList()
      ..sort((a, b) => _gameName(a.key.$1).compareTo(_gameName(b.key.$1)));
    final status = service.status;
    final providerAvailable = service.providerAvailable(status.provider);
    final unavailableStorage =
        !providerAvailable ||
        !service.providerAvailable(service.browsingStorage.provider);
    final error = service.lastError;
    final errorTexts = localizationsFor(service.settings.language);
    final emptyDescription =
        error == 'Bad state: ${errorTexts.cloud760Unsupported}'
        ? context.l10n.cloud760UnavailableHint
        : error == 'FormatException: ${errorTexts.cloudUnknownStorage}'
        ? context.l10n.cloudStorageUnavailableHint
        : error ??
              (unavailableStorage
                  ? context.l10n.cloudSwitchProviderHintShort
                  : '');
    return flapp.AppScaffold(
      title: widget.game == null
          ? context.l10n.cloudSaves
          : '${widget.game!.name} · ${context.l10n.cloudSaves}',
      searchState: _search,
      searchHint: context.l10n.searchGamesOrAppid,
      isLoading: service.loading,
      actionGroups: [
        [
          SteamAccountSelectorButton(
            key: const ValueKey('cloud-account-filter'),
            accounts: _accountOptions,
            selectedId: _account,
            allowAll: true,
            title: context.l10n.cloudAccountFilter,
            onSelected: (id) => setState(() => _account = id),
          ),
          flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.refresh,
            tooltip: context.l10n.refresh,
            onPressed: service.loading ? null : _refresh,
          ),
        ],
        [
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-stats-entry'),
            glyph: flapp.AppGlyphs.star,
            tooltip: context.l10n.cloudRemoteStats,
            onPressed: () => Navigator.of(context).push(
              appui.buildAppPageRoute<void>(
                context: context,
                builder: (_) => CloudStatsPage(
                  service: service,
                  games: [
                    ...widget.games,
                    if (widget.game != null) widget.game!,
                  ],
                  library: widget.library,
                  tasks: widget.tasks,
                ),
              ),
            ),
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-steam760-entry'),
            glyph: flapp.AppGlyphs.cloudSync,
            tooltip: context.l10n.cloud760Title,
            onPressed: _steam760,
          ),
          ui.PopupAnchor(
            targetBuilder: (open) => flapp.DashboardIconButton(
              key: const ValueKey('cloud-maintenance'),
              glyph: flapp.AppGlyphs.wrench,
              tooltip: context.l10n.manage,
              onPressed: open,
            ),
            popupBuilder: (_) => ui.PopupMenu(
              items: [
                ui.PopupMenuItem(
                  label: context.l10n.cloudPluginCache,
                  glyph: flapp.AppGlyphs.memory,
                  onPressed: _caches,
                ),
                ui.PopupMenuItem(
                  label: context.l10n.cloudCleanupTitle,
                  glyph: flapp.AppGlyphs.delete,
                  onPressed: () => Navigator.of(context).push(
                    appui.buildAppPageRoute<void>(
                      context: context,
                      builder: (_) => CloudCleanupPage(
                        service: service,
                        steam: widget.steamProcess,
                        tasks: widget.tasks,
                        games: widget.games,
                      ),
                    ),
                  ),
                ),
                ui.PopupMenuItem(
                  label: context.l10n.cloudRemoteMigration,
                  glyph: flapp.AppGlyphs.cloudSync,
                  onPressed: () => Navigator.of(context).push(
                    appui.buildAppPageRoute<void>(
                      context: context,
                      builder: (_) => CloudMigrationPage(
                        service: service,
                        games: widget.games,
                        library: widget.library,
                        tasks: widget.tasks,
                        steam: widget.steamProcess,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        [
          flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.clock,
            tooltip: context.l10n.saveBackups,
            onPressed: () => _backups(),
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-plugin-management'),
            glyph: flapp.AppGlyphs.layers,
            tooltip: context.l10n.cloudRedirectPlugin,
            onPressed: _plugin,
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-configure'),
            glyph: flapp.AppGlyphs.settings,
            tooltip: context.l10n.cloudStorages,
            onPressed: _storages,
          ),
        ],
      ],
      trailingAction: ui.Tooltip(
        message: service.pluginStatus?.installed != true
            ? context.l10n.cloudInstallPluginFirst
            : !providerAvailable
            ? context.l10n.cloudSwitchProviderHint
            : context.l10n.localSaveRedirection,
        child: ui.Switch(
          key: const ValueKey('cloud-redirect-enabled'),
          value: service.redirectEnabled.value,
          semanticLabel: context.l10n.localSaveRedirection,
          onChanged:
              service.redirectAvailable &&
                  !service.pluginBusy &&
                  !service.redirectEnabled.isPending
              ? _toggleRedirect
              : null,
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: ui.Scrollbar.pageContentPadding(
              context,
              top: flapp.pageContentTopInset,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  ui.generateSection(
                    items: [
                      ui.DecorationListItem(
                        key: const ValueKey('cloud-storage-status'),
                        leading: const ui.GlyphIcon(
                          flapp.AppGlyphs.cloudDownload,
                        ),
                        title: Text(
                          '${context.l10n.cloudBrowsing} · ${service.browsingStorage.name}',
                        ),
                        subtitle: Text(
                          [
                            '${context.l10n.cloudActiveTarget} · ${service.storage(service.activeStorageId).name}',
                            if (service.checkedAt != null)
                              '${context.l10n.cloudLastChecked} · ${_formatCloudSaveAt(context, service.checkedAt)}',
                          ].join('\n'),
                        ),
                        onPressed: _storages,
                        trailing: ui.MetaChip(
                          label: status.pendingRestart
                              ? context.l10n.cloudPendingRestart
                              : status.enabled
                              ? context.l10n.configurationEnabled
                              : context.l10n.disabled,
                        ),
                      ),
                    ],
                  ),
                  const ui.ListSectionGap(),
                ],
              ),
            ),
          ),
          if (rows.isEmpty && !service.loading)
            flapp.RemainingContentSliver(
              padding: ui.Scrollbar.pageContentPadding(context, bottom: 24),
              child: ui.NullStatus(
                key: const ValueKey('cloud-empty-status'),
                scrollable: false,
                label: service.lastError != null
                    ? context.l10n.cloudLoadFailed
                    : _query.isNotEmpty
                    ? context.l10n.noSearchResults
                    : context.l10n.noRedirectedSavesFound,
                description: emptyDescription.isEmpty ? null : emptyDescription,
                illustration: service.lastError != null
                    ? flapp.AppIllustration.error
                    : _query.isNotEmpty
                    ? flapp.AppIllustration.search
                    : flapp.AppIllustration.data,
                action: service.lastError == null && !unavailableStorage
                    ? null
                    : Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          if (service.lastError != null)
                            ui.TonalButton(
                              label: context.l10n.retry,
                              onPressed: _refresh,
                            ),
                          if (unavailableStorage)
                            ui.TonalButton(
                              label: context.l10n.cloudStorages,
                              onPressed: _storages,
                            ),
                        ],
                      ),
              ),
            ),
          if (rows.isNotEmpty)
            SliverPadding(
              padding: ui.Scrollbar.pageContentPadding(context, bottom: 24),
              sliver: SliverToBoxAdapter(
                child: ui.AnimatedEntries(
                  grouped: true,
                  children: [
                    for (final row in rows)
                      ui.DecorationListItem(
                        key: ValueKey('cloud-game-${row.key.$1}-${row.key.$2}'),
                        leading: ClipRRect(
                          key: ValueKey(
                            'cloud-game-cover-${row.key.$1}-${row.key.$2}',
                          ),
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 72,
                            height: 48,
                            child: GameCoverImage(
                              game: _game(row.key.$1),
                              settings: service.settings,
                            ),
                          ),
                        ),
                        title: Text(_gameName(row.key.$1)),
                        subtitle: Text(
                          [
                            _accountLabel(row.key.$2) == row.key.$2
                                ? row.key.$2
                                : '${_accountLabel(row.key.$2)} · ${row.key.$2}',
                            '${context.l10n.cloudLastSaved} · ${_formatCloudSaveAt(context, _latestCloudSaveAt(row.value))}',
                          ].join('\n'),
                        ),
                        trailing: const ui.GlyphIcon(
                          flapp.AppGlyphs.chevronForward,
                        ),
                        onPressed: () => _showGame(row.key.$1, row.key.$2),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GameSaveSheet extends StatefulWidget {
  const _GameSaveSheet({
    required this.service,
    required this.storageId,
    required this.appId,
    required this.account,
    required this.name,
    this.tasks,
    this.steam,
  });
  final CloudService service;
  final String storageId;
  final int appId;
  final String account, name;
  final TaskCenter? tasks;
  final SteamProcessActions? steam;
  @override
  State<_GameSaveSheet> createState() => _GameSaveSheetState();
}

class _GameSaveSheetState extends State<_GameSaveSheet> {
  CloudService get service => widget.service;
  @override
  void initState() {
    super.initState();
    service.addListener(_changed);
  }

  @override
  void dispose() {
    service.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  List<CloudSave> get _saves => service.saves
      .where(
        (v) =>
            v.appId == widget.appId &&
            v.accountId == widget.account &&
            v.storageId == widget.storageId,
      )
      .toList();

  String _locationTag(BuildContext context, CloudSave save) =>
      save.location == CloudSaveLocation.cache
      ? context.l10n.cloudPluginCache
      : service.storage(save.storageId).name;

  ui.Glyph _locationGlyph(CloudSave save) => switch (save.location) {
    CloudSaveLocation.folder => flapp.AppGlyphs.resources,
    CloudSaveLocation.remote => flapp.AppGlyphs.cloudSync,
    CloudSaveLocation.cache => flapp.AppGlyphs.memory,
  };

  bool _canPull(CloudSave save) =>
      save.isRemote &&
      save.storageId == service.activeStorageId &&
      service.status.pluginInstalled;

  List<ui.PopupMenuItem> _saveMenu(
    BuildContext context,
    CloudSave save,
    bool busy,
  ) => [
    if (!save.isRemote)
      ui.PopupMenuItem(
        label: context.l10n.openFolder,
        glyph: flapp.AppGlyphs.openExternal,
        onPressed: busy ? null : () => _action('open', save),
      ),
    ui.PopupMenuItem(
      label: context.l10n.backUpThisGame,
      glyph: flapp.AppGlyphs.upload,
      onPressed: busy ? null : () => _action('backup', save),
    ),
    ui.PopupMenuItem(
      label: save.isRepository
          ? context.l10n.cloudExportRepository
          : context.l10n.export,
      glyph: flapp.AppGlyphs.export,
      onPressed: busy ? null : () => _action('export', save),
    ),
    if (save.isRepository)
      ui.PopupMenuItem(
        label: context.l10n.diagnostics,
        glyph: flapp.AppGlyphs.info,
        onPressed: busy ? null : () => _action('diagnostics', save),
      ),
    if (save.isRemote && save.isRepository)
      ui.PopupMenuItem(
        label: context.l10n.cloudPull,
        subtitle: save.storageId == service.activeStorageId
            ? context.l10n.cloudPullHint
            : context.l10n.cloudSyncActiveOnly,
        glyph: flapp.AppGlyphs.cloudDownload,
        onPressed: busy || !_canPull(save) ? null : () => _action('pull', save),
      ),
    if (save.location == CloudSaveLocation.folder &&
        service.provider != 'folder' &&
        service.repositoryStorage(service.activeStorageId))
      ui.PopupMenuItem(
        label: context.l10n.cloudRepositoryCopy,
        glyph: flapp.AppGlyphs.sync,
        onPressed: busy ? null : () => _action('upload', save),
      ),
    ui.PopupMenuItem(
      label: context.l10n.previewDeletion,
      glyph: flapp.AppGlyphs.delete,
      danger: true,
      onPressed: busy ? null : () => _action('delete', save),
    ),
  ];

  Widget _saveCard(BuildContext context, CloudSave save, bool busy) {
    final error = service.locationErrors[save.id];
    final sync = service.syncResults[save.id];
    return ui.ContextMenuRegion(
      key: ValueKey('cloud-save-${save.location.name}'),
      menuItems: _saveMenu(context, save, busy),
      child: ui.DecorationListItem(
        leading: ui.GlyphIcon(_locationGlyph(save), size: 20),
        title: SelectableText(save.path),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              save.detailsLoaded
                  ? '${save.fileCount} ${context.l10n.files} · ${formatStorageBytes(save.size)}'
                  : context.l10n.cloudLoadFiles,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ui.MetaChip(label: _locationTag(context, save)),
                ui.MetaChip(
                  label:
                      '${context.l10n.cloudLastSaved} · ${_formatCloudSaveAt(context, save.modifiedAt)}',
                ),
              ],
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${context.l10n.failed} · $error',
                  style: ui.AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: context.colorScheme.error),
                ),
              ),
            if (sync != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${context.l10n.cloudSyncVerified} · '
                  '${sync.at.toLocal().toString().split('.').first}',
                ),
              ),
          ],
        ),
        onPressed: busy ? null : () => _action('files', save),
        trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
      ),
    );
  }

  Future<void> _action(String action, CloudSave save) async {
    try {
      if (action == 'open') {
        await service.openSave(save);
        return;
      }
      if (action == 'files') {
        await ui.showModalSideSheet<void>(
          context: context,
          builder: (_) => CloudFilesSheet(
            title: context.l10n.cloudLoadFiles,
            load: () => service.inspectSave(save),
          ),
        );
        return;
      }
      if (action == 'diagnostics') {
        await ui.showModalSideSheet<void>(
          context: context,
          builder: (_) =>
              CloudSaveDiagnosticsSheet(service: service, save: save),
        );
        return;
      }
      String title;
      Future<void> Function(TaskContext?) operation;
      TaskActivity? activity;
      var backup = false;
      var stop = false;
      String? explanation;
      final details = <(String, String)>[
        (context.l10n.cloudGameAccount, '${widget.name} · ${save.accountId}'),
        (_locationTag(context, save), save.path),
      ];
      if (action == 'backup') {
        activity = ProgressTaskActivity.backup;
        title = context.l10n.backUpThisGame;
        stop = !save.isRemote;
        operation = (task) async {
          await service.backup(save.appId, selection: save, context: task);
        };
      } else if (action == 'delete') {
        title = context.l10n.deleteThisGameSSaves;
        stop = !save.isRemote || !service.requiresSteamSession(save.storageId);
        backup = true;
        final preview = await service.previewDelete(
          save.appId,
          selection: save,
        );
        if (!mounted) return;
        details.add((
          context.l10n.files,
          '${preview.fileCount} · ${formatStorageBytes(preview.size)}',
        ));
        details.add((context.l10n.backupFolder, preview.backupDirectory));
        operation = (task) async {
          await service.delete(preview, context: task);
        };
      } else if (action == 'export') {
        activity = ProgressTaskActivity.download;
        title = save.isRepository
            ? context.l10n.cloudExportRepository
            : context.l10n.export;
        explanation = save.isRepository ? context.l10n.cloudExportHint : null;
        final folder = await FilePicker.platform.getDirectoryPath();
        if (folder == null || !mounted) return;
        final destination = p.join(folder, save.accountId, '${save.appId}');
        details.add((context.l10n.cloudDestination, destination));
        operation = (task) =>
            service.download(save, destination, context: task);
      } else if (action == 'upload') {
        activity = ProgressTaskActivity.transfer;
        title = context.l10n.cloudRepositoryCopy;
        stop = true;
        backup = true;
        final target = await service.targetFor(service.activeStorageId);
        if (!mounted) return;
        details.add((context.l10n.cloudDestination, target.summary));
        operation = (task) => service.upload(save, context: task);
      } else {
        activity = ProgressTaskActivity.download;
        title = context.l10n.cloudPull;
        stop = true;
        backup = true;
        explanation = context.l10n.cloudPullHint;
        final target = await service.targetFor(save.storageId);
        if (!mounted) return;
        details.add((
          context.l10n.cloudDestination,
          '${target.summary}\n${p.join(service.settings.steamPath, 'cloud_redirect', 'storage', save.accountId, '${save.appId}')}',
        ));
        operation = (task) async {
          await service.synchronize(save, context: task);
        };
      }
      if (!mounted) return;
      if (!await confirmCloudOperation(
        context,
        title: title,
        details: details,
        steam: widget.steam,
        stopSteam: stop,
        backup: backup,
        explanation: explanation,
      )) {
        return;
      }
      if (!mounted) return;
      await runCloudOperation(
        context,
        service,
        title: title,
        action: operation,
        tasks: widget.tasks,
        activity: activity,
        appId: save.appId,
        success: action == 'pull' ? context.l10n.cloudSyncVerified : null,
      );
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _compare(CloudSave local, CloudSave remote) async {
    try {
      final result = await service.compareRepository(local, remote);
      if (!mounted) return;
      await ui.showModalSideSheet<void>(
        context: context,
        builder: (sheet) => flapp.SideSheetScaffold(
          title: sheet.l10n.cloudCompare,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              16,
              flapp.SideSheetScaffold.headerHeight + 16,
              16,
              24,
            ),
            children: [
              ui.ListFooter(text: sheet.l10n.cloudCompareHint),
              if (result.localOnly.isEmpty &&
                  result.remoteOnly.isEmpty &&
                  result.changed.isEmpty)
                ui.NullStatus(
                  label: sheet.l10n.cloudManifestEqual,
                  scrollable: false,
                  illustration: flapp.AppIllustration.data,
                ),
              for (final group in [
                (sheet.l10n.cloudLocalOnly, result.localOnly),
                (sheet.l10n.cloudRemoteOnly, result.remoteOnly),
                (sheet.l10n.cloudChangedFiles, result.changed),
              ])
                if (group.$2.isNotEmpty)
                  ui.generateSection(
                    title: group.$1,
                    items: [
                      for (final file in group.$2)
                        ui.DecorationListItem(title: SelectableText(file)),
                    ],
                  ),
            ],
          ),
        ),
      );
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saves = _saves;
    final repositories =
        saves.where((v) => v.location != CloudSaveLocation.cache).toList()
          ..sort((a, b) {
            final location = a.location.index.compareTo(b.location.index);
            return location == 0 ? a.path.compareTo(b.path) : location;
          });
    final caches =
        saves.where((v) => v.location == CloudSaveLocation.cache).toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    final local =
        repositories.where((v) => !v.isRemote).firstOrNull ??
        caches.firstOrNull;
    final remote = repositories.where((v) => v.isRemote).firstOrNull;
    final busy = saves.any(service.isSaveBusy);
    return flapp.SideSheetScaffold(
      title: widget.name,
      actions: [
        flapp.SideSheetHeaderButton(
          tooltip: context.l10n.saveBackups,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.clock),
          onPressed: () => ui.showModalSideSheet<void>(
            context: context,
            builder: (_) => CloudBackupsSheet(
              service: service,
              appId: widget.appId,
              gameName: (_) => widget.name,
              tasks: widget.tasks,
              steam: widget.steam,
            ),
          ),
        ),
      ],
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
                title: Text(context.l10n.accountId),
                subtitle: Text('${widget.account} · App ${widget.appId}'),
              ),
            ],
          ),
          if (saves.isEmpty)
            ui.NullStatus(
              label: context.l10n.noRedirectedSavesFound,
              scrollable: false,
              illustration: flapp.AppIllustration.data,
            ),
          if (repositories.isNotEmpty)
            ui.generateSection(
              title: context.l10n.cloudRepositoryGroup,
              items: [
                for (final save in repositories) _saveCard(context, save, busy),
              ],
            ),
          if (caches.isNotEmpty)
            ui.generateSection(
              title: context.l10n.cloudPluginCache,
              items: [
                for (final save in caches) _saveCard(context, save, busy),
              ],
            ),
          if (local != null && remote != null && remote.isRepository)
            ui.generateSection(
              items: [
                ui.DecorationListItem(
                  title: Text(context.l10n.cloudCompare),
                  onPressed: busy ? null : () => _compare(local, remote),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _CloudCacheSheet extends StatefulWidget {
  const _CloudCacheSheet({
    required this.service,
    required this.gameName,
    required this.account,
    this.appId,
    this.tasks,
    this.steam,
  });

  final CloudService service;
  final String Function(int) gameName;
  final String account;
  final int? appId;
  final TaskCenter? tasks;
  final SteamProcessActions? steam;

  @override
  State<_CloudCacheSheet> createState() => _CloudCacheSheetState();
}

class _CloudCacheSheetState extends State<_CloudCacheSheet> {
  @override
  void initState() {
    super.initState();
    widget.service.addListener(_changed);
  }

  @override
  void dispose() {
    widget.service.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final caches =
        service.saves
            .where(
              (save) =>
                  save.location == CloudSaveLocation.cache &&
                  save.storageId == service.activeStorageId &&
                  (widget.appId == null || save.appId == widget.appId) &&
                  (widget.account.isEmpty || save.accountId == widget.account),
            )
            .toList()
          ..sort((a, b) {
            final name = widget
                .gameName(a.appId)
                .compareTo(widget.gameName(b.appId));
            return name == 0 ? a.accountId.compareTo(b.accountId) : name;
          });
    return flapp.SideSheetScaffold(
      title: context.l10n.cloudPluginCache,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          16,
          flapp.SideSheetScaffold.headerHeight + 16,
          16,
          24,
        ),
        children: [
          ui.ListFooter(
            text:
                '${context.l10n.cloudActiveTarget} · ${service.storage(service.activeStorageId).name}',
          ),
          if (caches.isEmpty)
            ui.NullStatus(
              label: context.l10n.noRedirectedSavesFound,
              scrollable: false,
              illustration: flapp.AppIllustration.data,
            ),
          ui.AnimatedEntries(
            grouped: true,
            children: [
              for (final save in caches)
                ui.DecorationListItem(
                  key: ValueKey('cloud-cache-${save.appId}-${save.accountId}'),
                  leading: const ui.GlyphIcon(flapp.AppGlyphs.memory),
                  title: Text(widget.gameName(save.appId)),
                  subtitle: Text('${save.accountId}\n${save.path}'),
                  trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
                  onPressed: () => ui.showModalSideSheet<void>(
                    context: context,
                    builder: (_) => _GameSaveSheet(
                      service: service,
                      storageId: service.activeStorageId,
                      appId: save.appId,
                      account: save.accountId,
                      name: widget.gameName(save.appId),
                      tasks: widget.tasks,
                      steam: widget.steam,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
