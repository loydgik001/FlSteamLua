import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../app/widgets.dart' show formatGamePlaytime;
import '../../core/game_entry.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../library/game_card.dart';
import '../library/library_service.dart';
import '../library/steam_account_picker.dart';
import '../steam_protocol/steam_avatar.dart';
import 'cloud_remote_data.dart';
import 'cloud_service.dart';

/// Follows AchievementsPage's game browser and read-only detail layout, using
/// the library's shared GameCard and the existing FlClash page components.
class CloudStatsPage extends StatefulWidget {
  const CloudStatsPage({
    super.key,
    required this.service,
    this.games = const [],
    this.library,
    this.tasks,
  });

  final CloudService service;
  final List<GameEntry> games;
  final LibraryService? library;
  final TaskCenter? tasks;

  @override
  State<CloudStatsPage> createState() => _CloudStatsPageState();
}

class _CloudStatsPageState extends State<CloudStatsPage> {
  final _scroll = ScrollController();
  late final _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value.trim().toLowerCase()),
  );
  Map<String, SteamAccountOption> _accounts = {};
  List<CloudRemoteStats>? _stats;
  TaskContext? _task;
  String _query = '', _account = '';
  String? _error;
  bool _busy = false, _grid = true, _cancelled = false;
  late String _sourceName;

  @override
  void initState() {
    super.initState();
    _readAccounts();
    widget.library?.addListener(_accountsChanged);
    _sourceName = widget.service.storage(widget.service.activeStorageId).name;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refresh());
    });
  }

  @override
  void dispose() {
    widget.library?.removeListener(_accountsChanged);
    _task?.task.cancellationRequested = true;
    _scroll.dispose();
    super.dispose();
  }

  GameEntry _game(int appId) =>
      widget.games.where((game) => game.appId == appId).firstOrNull ??
      widget.library?.games.where((game) => game.appId == appId).firstOrNull ??
      GameEntry(appId: appId, name: context.l10n.cloudCleanupGameLabel(appId));

  String _accountName(String id) => _accounts[id]?.name ?? id;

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

  @override
  void didUpdateWidget(covariant CloudStatsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.library != widget.library) {
      oldWidget.library?.removeListener(_accountsChanged);
      widget.library?.addListener(_accountsChanged);
      _readAccounts();
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    final service = widget.service;
    final provider = service.provider;
    final sourceName = service.storage(service.activeStorageId).name;
    setState(() {
      _busy = true;
      _error = null;
      _cancelled = false;
      _sourceName = sourceName;
    });
    try {
      Future<void> load(TaskContext task) async {
        _task = task;
        final result = CloudRemoteStats.parse(
          await service.runNativeCloudCommand([
            'list-all-stats',
            provider,
          ], context: task),
        );
        task.checkCancelled();
        if (!mounted) return;
        setState(() {
          _stats = result;
          if (_account.isNotEmpty &&
              !result.any((stat) => stat.game.accountId == _account)) {
            _account = '';
          }
        });
      }

      if (widget.tasks case final tasks?) {
        await tasks.run(context.l10n.cloudRemoteStats, load);
      } else {
        await load(
          TaskContext(
            TaskProgress('cloud-stats', context.l10n.cloudRemoteStats),
            () {},
          ),
        );
      }
    } on TaskCancelled {
      if (mounted) setState(() => _cancelled = true);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      _task = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  List<SteamAccountOption> get _accountOptions {
    final ids =
        _stats?.map((stat) => stat.game.accountId).toSet().toList() ?? [];
    ids.sort();
    return [
      for (final id in ids)
        _accounts[id] ?? SteamAccountOption(id: id, name: id),
    ];
  }

  Widget _details(CloudRemoteStats stat) => _CloudStatsGamePage(
    service: widget.service,
    game: _game(stat.game.appId),
    stats: stat,
    accountName: _accountName(stat.game.accountId),
  );

  Widget _card(CloudRemoteStats stat) {
    final unlocked = stat.achievements.where((item) => item.unlocked).length;
    return GameCard(
      key: ValueKey('cloud-stats-game-${stat.game.path}'),
      game: _game(stat.game.appId),
      settings: widget.service.settings,
      showStatus: false,
      detailBuilder: (_) => _details(stat),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AppID ${stat.game.appId}',
            style: ui.AppTextStyle.caption1.of(context),
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.cloudStatsSummary(
              formatGamePlaytime(context.l10n, stat.minutesForever),
              unlocked,
              stat.achievements.length,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ui.AppTextStyle.caption1.of(context),
          ),
          if (stat.achievements.isNotEmpty) ...[
            const SizedBox(height: 8),
            ui.LinearProgressIndicator(
              value: unlocked / stat.achievements.length,
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(CloudRemoteStats stat) => ui.Card(
    key: ValueKey('cloud-stats-game-${stat.game.path}'),
    onPressed: () => Navigator.of(context).push(
      appui.buildAppPageRoute<void>(
        context: context,
        builder: (_) => _details(stat),
      ),
    ),
    child: ui.ListRow(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 100,
          height: 54,
          child: GameCoverImage(
            game: _game(stat.game.appId),
            settings: widget.service.settings,
          ),
        ),
      ),
      title: Text(_game(stat.game.appId).name),
      subtitle: Text(
        context.l10n.cloudStatsSummary(
          formatGamePlaytime(context.l10n, stat.minutesForever),
          stat.achievements.where((item) => item.unlocked).length,
          stat.achievements.length,
        ),
      ),
      trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
    ),
  );

  Widget _browser(List<Widget> slivers) => ui.Scrollbar(
    controller: _scroll,
    child: CustomScrollView(
      key: const ValueKey('cloud-stats-browser'),
      controller: _scroll,
      slivers: [
        const SliverToBoxAdapter(
          child: SizedBox(height: flapp.pageContentTopInset),
        ),
        ...slivers,
      ],
    ),
  );

  Widget _body() {
    final retry = ui.TonalButton(
      label: context.l10n.retry,
      glyph: flapp.AppGlyphs.refresh,
      onPressed: _refresh,
    );
    if (_error case final error?) {
      return _browser([
        flapp.RemainingContentSliver(
          child: ui.NullStatus(
            scrollable: false,
            label: context.l10n.cloudStatsLoadFailed,
            description: error,
            illustration: flapp.AppIllustration.error,
            action: retry,
          ),
        ),
      ]);
    }
    final stats = _stats;
    if (stats == null) {
      return _browser([
        if (_cancelled)
          flapp.RemainingContentSliver(
            child: ui.NullStatus(
              scrollable: false,
              label: context.l10n.operationCancelled,
              action: retry,
              illustration: flapp.AppIllustration.data,
            ),
          )
        else
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: ui.ActivityIndicator.page()),
          ),
      ]);
    }
    final groups = <String, List<CloudRemoteStats>>{};
    for (final stat in stats) {
      final id = stat.game.accountId;
      if (_account.isNotEmpty && id != _account) continue;
      if (!'${_game(stat.game.appId).name} ${stat.game.appId} $id ${_accountName(id)}'
          .toLowerCase()
          .contains(_query)) {
        continue;
      }
      groups.putIfAbsent(id, () => []).add(stat);
    }
    final accounts = groups.keys.toList()..sort();
    for (final items in groups.values) {
      items.sort((a, b) {
        final recent = b.lastPlayed.compareTo(a.lastPlayed);
        return recent != 0
            ? recent
            : _game(a.game.appId).name.compareTo(_game(b.game.appId).name);
      });
    }
    final searching = _query.isNotEmpty || _account.isNotEmpty;
    return _browser([
      if (groups.isEmpty)
        flapp.RemainingContentSliver(
          child: ui.NullStatus(
            scrollable: false,
            label: searching
                ? context.l10n.noMatchingGames
                : context.l10n.cloudRemoteStatsEmpty,
            description: searching ? null : context.l10n.cloudStatsEmptyHint,
            illustration: searching
                ? flapp.AppIllustration.search
                : flapp.AppIllustration.achievement,
            action: searching ? null : retry,
          ),
        )
      else ...[
        for (final account in accounts) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: ui.Scrollbar.pageContentPadding(
                context,
                top: 12,
                bottom: 12,
              ),
              child: Row(
                children: [
                  SteamAvatar(path: _accounts[account]?.avatarPath, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _accountName(account) == account
                          ? '${context.l10n.cloudRemoteAccount} $account'
                          : '${_accountName(account)} · $account',
                      style: ui.AppTextStyle.headline.of(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: ui.Scrollbar.pageContentPadding(
              context,
              top: 0,
              bottom: 12,
            ),
            sliver: _grid
                ? SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 560,
                          mainAxisExtent: 148,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                        ),
                    itemCount: groups[account]!.length,
                    itemBuilder: (_, index) => _card(groups[account]![index]),
                  )
                : SliverList.separated(
                    itemCount: groups[account]!.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) => _row(groups[account]![index]),
                  ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: context.l10n.cloudRemoteStats,
    titleWidget: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.l10n.cloudRemoteStats,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ui.AppTextStyle.pageTitle.of(context),
        ),
        Text(
          _sourceName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ui.AppTextStyle.caption1.of(context),
        ),
      ],
    ),
    searchState: _search,
    searchHint: context.l10n.searchGamesOrAppid,
    isLoading: _busy,
    actionGroups: [
      [
        SteamAccountSelectorButton(
          key: const ValueKey('cloud-stats-account-filter'),
          accounts: _accountOptions,
          selectedId: _account,
          allowAll: true,
          title: context.l10n.cloudAccountFilter,
          enabled: _stats != null && !_busy,
          onSelected: (id) => setState(() => _account = id),
        ),
        flapp.DashboardIconButton(
          key: const ValueKey('cloud-stats-layout'),
          glyph: _grid ? flapp.AppGlyphs.appsList : flapp.AppGlyphs.dashboard,
          tooltip: _grid ? context.l10n.listView : context.l10n.gridView,
          onPressed: () => setState(() => _grid = !_grid),
        ),
        flapp.DashboardIconButton(
          key: const ValueKey('cloud-stats-refresh'),
          glyph: flapp.AppGlyphs.refresh,
          tooltip: context.l10n.refresh,
          onPressed: _busy ? null : _refresh,
        ),
      ],
      if (_busy)
        [
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-stats-cancel'),
            glyph: flapp.AppGlyphs.close,
            tooltip: context.l10n.cancel,
            onPressed: () => _task?.task.cancellationRequested = true,
          ),
        ],
    ],
    body: _body(),
  );
}

class _CloudStatsGamePage extends StatefulWidget {
  const _CloudStatsGamePage({
    required this.service,
    required this.game,
    required this.stats,
    required this.accountName,
  });
  final CloudService service;
  final GameEntry game;
  final CloudRemoteStats stats;
  final String accountName;

  @override
  State<_CloudStatsGamePage> createState() => _CloudStatsGamePageState();
}

class _CloudStatsGamePageState extends State<_CloudStatsGamePage> {
  final _scroll = ScrollController();
  int _segment = 0;
  String _query = '', _filter = 'all';
  late final _search = flapp.AppBarSearchState(
    onSearch: (value) => setState(() => _query = value.trim().toLowerCase()),
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String _date(int value) => value == 0
      ? context.l10n.notRecorded
      : DateTime.fromMillisecondsSinceEpoch(value * 1000)
            .toLocal()
            .toString()
            .split('.')
            .first;

  @override
  Widget build(BuildContext context) {
    final stat = widget.stats;
    final account = widget.accountName == stat.game.accountId
        ? stat.game.accountId
        : '${widget.accountName} · ${stat.game.accountId}';
    final unlocked = stat.achievements.where((item) => item.unlocked).length;
    final bitfields = stat.achievements.map((item) => item.statId).toSet();
    final values = stat.stats
        .where((item) => !bitfields.contains(item.id))
        .toList();
    final achievements =
        stat.achievements
            .where(
              (item) =>
                  (_filter == 'all' ||
                      (_filter == 'unlocked') == item.unlocked) &&
                  '${item.name} ${item.statId}/${item.bit}'
                      .toLowerCase()
                      .contains(_query),
            )
            .toList()
          ..sort((a, b) => b.unlockTime.compareTo(a.unlockTime));
    final matchingValues = values
        .where((item) => '${item.id}'.contains(_query))
        .toList();
    return flapp.AppScaffold(
      title: widget.game.name,
      searchState: _search,
      searchHint: _segment == 0
          ? context.l10n.searchAchievements
          : context.l10n.searchStatisticNameOrId,
      actions: [
        if (_segment == 0)
          ui.PopupAnchor(
            targetBuilder: (open) => flapp.DashboardIconButton(
              glyph: flapp.AppGlyphs.filter,
              tooltip: context.l10n.filter,
              onPressed: open,
            ),
            popupBuilder: (_) => ui.PopupMenu(
              items: [
                for (final option in [
                  ('all', context.l10n.all),
                  ('unlocked', context.l10n.unlocked2),
                  ('locked', context.l10n.locked),
                ])
                  ui.PopupMenuItem(
                    label: option.$2,
                    checked: option.$1 == _filter,
                    onPressed: () => setState(() => _filter = option.$1),
                  ),
              ],
            ),
          ),
      ],
      body: ui.Scrollbar(
        controller: _scroll,
        child: CustomScrollView(
          key: const ValueKey('cloud-stats-details-browser'),
          controller: _scroll,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: ui.Scrollbar.pageContentPadding(
                  context,
                  top: flapp.pageContentTopInset,
                  bottom: 12,
                ),
                child: ui.Card(
                  radius: 24,
                  inert: true,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 120,
                            height: 68,
                            child: GameCoverImage(
                              game: widget.game,
                              settings: widget.service.settings,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.game.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.title3.of(context),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'AppID ${widget.game.appId} · $account',
                                style: ui.AppTextStyle.caption1.of(context),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                context.l10n.cloudStatsSummary(
                                  formatGamePlaytime(
                                    context.l10n,
                                    stat.minutesForever,
                                  ),
                                  unlocked,
                                  stat.achievements.length,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${context.l10n.cloudStatsRecentPlaytime(formatGamePlaytime(context.l10n, stat.minutesTwoWeeks))} · ${context.l10n.lastPlayed} ${_date(stat.lastPlayed)}',
                                style: ui.AppTextStyle.caption1.of(context),
                              ),
                              if (stat.achievements.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                ui.LinearProgressIndicator(
                                  value: unlocked / stat.achievements.length,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: ui.Scrollbar.pageContentPadding(
                  context,
                  top: 0,
                  bottom: 0,
                ),
                child: ui.SegmentedControl<int>(
                  segments: [
                    (
                      0,
                      context.l10n.cloudStatsAchievementsCount(
                        stat.achievements.length,
                      ),
                    ),
                    (1, context.l10n.cloudStatsValuesCount(values.length)),
                  ],
                  value: _segment,
                  onChanged: (value) => setState(() {
                    _segment = value;
                  }),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            if (_segment == 0)
              if (achievements.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ui.NullStatus(
                    scrollable: false,
                    label: stat.achievements.isEmpty
                        ? context.l10n.cloudStatsNoAchievements
                        : context.l10n.noMatchingAchievements,
                    illustration: flapp.AppIllustration.achievement,
                  ),
                )
              else
                SliverPadding(
                  padding: ui.Scrollbar.pageContentPadding(
                    context,
                    top: 24,
                    bottom: 24,
                  ),
                  sliver: SliverList.builder(
                    itemCount: achievements.length,
                    itemBuilder: (_, index) {
                      final achievement = achievements[index];
                      return ui.ItemPositionProvider(
                        position: ui.ItemPosition.get(
                          index,
                          achievements.length,
                        ),
                        child: ui.DecorationListItem(
                          key: ValueKey(
                            'cloud-stats-achievement-${achievement.statId}-${achievement.bit}',
                          ),
                          leading: ui.GlyphIcon(
                            achievement.unlocked
                                ? flapp.AppGlyphs.star
                                : flapp.AppGlyphs.lock,
                            size: 32,
                            color: achievement.unlocked
                                ? context.colorScheme.primary
                                : context.colorScheme.onSurfaceVariant,
                          ),
                          title: Text(
                            achievement.name.isEmpty
                                ? '${achievement.statId}/${achievement.bit}'
                                : achievement.name,
                          ),
                          subtitle: Text(
                            achievement.unlocked
                                ? '${context.l10n.cloudRemoteUnlockTime} · ${_date(achievement.unlockTime)}'
                                : context.l10n.locked,
                          ),
                          trailing: ui.MetaChip(
                            label: achievement.unlocked
                                ? context.l10n.unlocked2
                                : context.l10n.locked,
                          ),
                        ),
                      );
                    },
                  ),
                )
            else if (matchingValues.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: ui.NullStatus(
                  scrollable: false,
                  label: values.isEmpty
                      ? context.l10n.cloudStatsNoValues
                      : context.l10n.noMatchingStatistics,
                  illustration: flapp.AppIllustration.data,
                ),
              )
            else
              SliverPadding(
                padding: ui.Scrollbar.pageContentPadding(
                  context,
                  top: 24,
                  bottom: 24,
                ),
                sliver: SliverList.builder(
                  itemCount: matchingValues.length,
                  itemBuilder: (_, index) => ui.ItemPositionProvider(
                    position: ui.ItemPosition.get(index, matchingValues.length),
                    child: ui.DecorationListItem(
                      title: Text('${matchingValues[index].id}'),
                      trailing: SelectableText(
                        '${matchingValues[index].value}',
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
