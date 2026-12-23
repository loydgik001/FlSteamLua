import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:intl/intl.dart';

import '../../core/game_entry.dart';
import '../../core/settings_store.dart';

import '../network/network_cover_image.dart';
import '../library/library_service.dart';
import '../library/steam_account_picker.dart';
import 'achievement_icon.dart';
import 'achievement_models.dart';
import 'achievement_service.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

class AchievementsPage extends StatefulWidget {
  const AchievementsPage({
    super.key,
    required this.service,
    required this.games,
    required this.steamPath,
    required this.settings,
    this.selectedGame,
    this.language = 'zh',
    this.steamRunningReader,
    this.library,
    this.initialMode,
    this.initialAccountId,
    this.onSelectionChanged,
  });
  final AchievementService service;
  final List<GameEntry> games;
  final String steamPath;
  final SettingsStore settings;
  final GameEntry? selectedGame;
  final String language;
  final Future<bool> Function()? steamRunningReader;
  final LibraryService? library;
  final AchievementEditMode? initialMode;
  final String? initialAccountId;
  final void Function(AchievementEditMode mode, String? accountId)?
  onSelectionChanged;

  @override
  State<AchievementsPage> createState() => _AchievementsPageState();
}

class _AchievementsPageState extends State<AchievementsPage> {
  static const _listFadeExtent = 24.0;
  final _gameSearch = TextEditingController();
  final _achievementSearch = TextEditingController();
  final _statsSearch = TextEditingController();
  String _search = '';
  String _statSearch = '';
  String _filter = 'all';
  String _gameSort = 'name';
  bool _gameGrid = true;
  bool _openingGame = false;
  int _segment = 0;
  late AchievementEditMode _mode = widget.initialMode ?? widget.service.mode;
  String? _accountId;
  List<SteamAccountOption> _accounts = const [];
  bool _choosingMode = true;
  late final flapp.AppBarSearchState _searchState;

  bool get _editorOpen => widget.selectedGame != null;

  @override
  void initState() {
    super.initState();
    _accountId = widget.initialAccountId ?? widget.service.accountId;
    _searchState = flapp.AppBarSearchState(
      onSearch: (value) {
        if (!_editorOpen) {
          _gameSearch.text = value;
        } else if (_segment == 0) {
          _achievementSearch.text = value;
          _search = value;
        } else {
          _statsSearch.text = value;
          _statSearch = value;
        }
        setState(() {});
      },
    );
    widget.library?.addListener(_accountsChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initializeMode();
    });
  }

  Future<void> _initializeMode() async {
    final reader = widget.steamRunningReader;
    if (widget.initialMode == null &&
        reader != null &&
        widget.service.game == null) {
      await _run(() async {
        final running = await reader();
        if (mounted) {
          setState(
            () => _mode = running
                ? AchievementEditMode.online
                : AchievementEditMode.offline,
          );
        }
      });
      if (!mounted) return;
    }
    await _run(() async {
      if (widget.library case final library?) {
        await library.refreshAccounts();
      } else {
        await widget.service.loadAccounts();
      }
      if (mounted) setState(_readAccounts);
    });
    if (!mounted) return;
    if (widget.selectedGame case final game?) {
      if (widget.initialMode == null || !_canResume(game)) {
        await _load(game);
      }
    }
    if (mounted) setState(() => _choosingMode = false);
  }

  void _readAccounts() {
    final accounts = widget.library?.accounts ?? widget.service.accounts;
    _accounts = steamAccountOptions(
      accounts: accounts,
      avatarPath: widget.library?.avatarPath,
    );
    final recent = accounts.where((account) => account.mostRecent).firstOrNull;
    _accountId ??=
        widget.service.accountId ??
        recent?.accountId ??
        accounts.firstOrNull?.accountId;
  }

  void _accountsChanged() {
    if (mounted) setState(_readAccounts);
  }

  @override
  void didUpdateWidget(covariant AchievementsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.library != widget.library) {
      oldWidget.library?.removeListener(_accountsChanged);
      widget.library?.addListener(_accountsChanged);
      _readAccounts();
    }
    if (widget.selectedGame != null &&
        widget.selectedGame?.appId != oldWidget.selectedGame?.appId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load(widget.selectedGame!);
      });
    }
  }

  @override
  void dispose() {
    widget.library?.removeListener(_accountsChanged);
    _gameSearch.dispose();
    _achievementSearch.dispose();
    _statsSearch.dispose();
    super.dispose();
  }

  bool _canResume(GameEntry game) =>
      widget.service.game?.appId == game.appId &&
      widget.service.mode == _mode &&
      (_mode == AchievementEditMode.online ||
          widget.service.accountId == _accountId) &&
      widget.service.data != null;

  Future<void> _openGame(GameEntry game) async {
    if (_choosingMode || _openingGame) return;
    setState(() => _openingGame = true);
    try {
      if (!_canResume(game)) {
        if (!await _confirmDiscard() || !mounted) return;
        widget.service.discardChanges();
      }
      await Navigator.of(context).push(
        appui.buildAppPageRoute<void>(
          context: context,
          builder: (_) => AchievementsPage(
            service: widget.service,
            games: widget.games,
            steamPath: widget.steamPath,
            settings: widget.settings,
            selectedGame: game,
            language: widget.language,
            steamRunningReader: widget.steamRunningReader,
            library: widget.library,
            initialMode: _mode,
            initialAccountId: _accountId,
            onSelectionChanged: (mode, accountId) {
              if (mounted) {
                setState(() {
                  _mode = mode;
                  _accountId = accountId;
                });
              }
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _openingGame = false);
    }
  }

  Future<bool> _run(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (error) {
      if (mounted) {
        appui.showAppError(context, error);
      }
      return false;
    }
  }

  Future<void> _load(
    GameEntry game, {
    AchievementEditMode? mode,
    String? accountId,
  }) async {
    if (widget.service.isLoading || widget.service.isSaving) return;
    if (!await _confirmDiscard() || !mounted) return;
    setState(() {
      _mode = mode ?? _mode;
      _accountId = accountId ?? _accountId;
      _filter = 'all';
      _search = '';
      _statSearch = '';
      _achievementSearch.clear();
      _statsSearch.clear();
    });
    widget.onSelectionChanged?.call(_mode, _accountId);
    await _run(
      () => widget.service.load(
        game,
        steamPath: widget.steamPath,
        mode: _mode,
        accountId: _accountId,
        language: widget.language == 'zh' ? 'schinese' : 'english',
      ),
    );
    if (mounted) {
      setState(() {
        if (widget.service.mode == AchievementEditMode.offline) {
          _accountId = widget.service.accountId;
        }
        _readAccounts();
      });
      widget.onSelectionChanged?.call(_mode, _accountId);
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!widget.service.hasChanges) return true;
    final localeText = context.l10n;
    return await ui.showFloatingDialog<bool>(
          context: context,
          child: Builder(
            builder: (context) => ui.AlertDialog(
              title: localeText.discardPendingChanges,
              destructive: true,
              actions: [
                ui.TextButton(
                  child: Text(localeText.keepEditing),
                  onPressed: () => Navigator.pop(context, false),
                ),
                ui.TextButton(
                  child: Text(localeText.discardAndContinue),
                  onPressed: () => Navigator.pop(context, true),
                ),
              ],
              child: Text(localeText.achievementSwitchDiscardHint),
            ),
          ),
        ) ==
        true;
  }

  String _modeLabel(AchievementEditMode mode) =>
      mode == AchievementEditMode.offline
      ? context.l10n.achievementOfflineMode
      : context.l10n.achievementOnlineMode;

  List<ui.PopupMenuItem> _modeMenu(bool busy) => [
    for (final mode in AchievementEditMode.values)
      ui.PopupMenuItem(
        label: _modeLabel(mode),
        checked: mode == _mode,
        onPressed: busy
            ? null
            : () async {
                if (mode == _mode) return;
                final game = widget.service.game ?? widget.selectedGame;
                if (_editorOpen && game != null) {
                  await _load(game, mode: mode);
                } else {
                  if (!await _confirmDiscard() || !mounted) return;
                  widget.service.discardChanges();
                  setState(() => _mode = mode);
                }
              },
      ),
  ];

  Widget _accountAction(bool busy) => SteamAccountSelectorButton(
    key: const ValueKey('achievement-account-menu'),
    accounts: _accounts,
    selectedId: _accountId,
    enabled: !busy,
    onSelected: (id) async {
      if (id == _accountId) return;
      final game = widget.service.game ?? widget.selectedGame;
      if (_editorOpen && game != null) {
        await _load(game, accountId: id);
      } else {
        if (!await _confirmDiscard() || !mounted) return;
        widget.service.discardChanges();
        setState(() => _accountId = id);
      }
    },
  );

  void _batch(String action) {
    final service = widget.service;
    for (final item in service.data!.achievements) {
      if ((item.permission & 3) != 0) continue;
      if (action == 'invert' && !service.isAchievementKnown(item)) continue;
      final current = service.effectiveAchieved(item);
      service.setAchievement(item.id, switch (action) {
        'unlock' => true,
        'lock' => false,
        _ => !current,
      });
    }
  }

  Widget _cover(GameEntry game, {double? width, double? height}) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: NetworkCoverImage(
      settings: widget.settings,
      appId: game.appId,
      url: game.imageUrl,
      width: width,
      height: height,
      fit: BoxFit.cover,
    ),
  );

  Widget _gameBrowser(BuildContext context, List<GameEntry> allGames) {
    final service = widget.service;
    final busy =
        service.isLoading || service.isSaving || _choosingMode || _openingGame;
    final contentTopPadding = service.hasChanges
        ? 0.0
        : flapp.pageContentTopInset;
    final query = _gameSearch.text.trim().toLowerCase();
    final games = allGames.where((game) {
      return query.isEmpty ||
          game.name.toLowerCase().contains(query) ||
          '${game.appId}'.contains(query);
    }).toList();
    games.sort(
      (a, b) => switch (_gameSort) {
        'name_desc' => b.name.toLowerCase().compareTo(a.name.toLowerCase()),
        'appid' => a.appId.compareTo(b.appId),
        'appid_desc' => b.appId.compareTo(a.appId),
        _ => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      },
    );
    Widget fadeList(Widget child) => service.hasChanges
        ? flapp.FadeEdge(
            key: const ValueKey('achievement-game-list-fade'),
            extent: _listFadeExtent,
            child: child,
          )
        : child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (service.hasChanges &&
            service.game != null &&
            service.data != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              16,
              flapp.pageContentTopInset,
              16,
              0,
            ),
            child: ui.generateGroup([
              ui.DecorationListItem(
                key: const ValueKey('achievement-continue-editing'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.edit),
                title: Text(
                  context.l10n.continueEditing((service.game!.name).toString()),
                ),
                subtitle: Text(
                  '${service.changeCount} ${context.l10n.pendingChanges}',
                ),
                onPressed: busy ? null : () => _openGame(service.game!),
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
        ],
        Expanded(
          child: games.isEmpty
              ? ui.NullStatus(
                  label: allGames.isEmpty
                      ? context.l10n.yourLibraryHasNoGamesYet
                      : context.l10n.noMatchingGames,
                  illustration: allGames.isEmpty
                      ? flapp.AppIllustration.achievement
                      : flapp.AppIllustration.search,
                )
              : _gameGrid
              ? fadeList(
                  GridView.builder(
                    padding: ui.Scrollbar.pageContentPadding(
                      context,
                      top: contentTopPadding,
                      bottom: 24,
                    ),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 280,
                          childAspectRatio: 1.65,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                    itemCount: games.length,
                    itemBuilder: (context, index) {
                      final game = games[index];
                      return ui.Card(
                        key: ValueKey('achievement-game-${game.appId}'),
                        onPressed: busy ? null : () => _openGame(game),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _cover(game)),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
                              child: Text(
                                game.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyle.subheadline.of(context),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                              child: Text(
                                'AppID ${game.appId}',
                                style: AppTextStyle.footnote.of(context),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                )
              : fadeList(
                  ListView.separated(
                    padding: ui.Scrollbar.pageContentPadding(
                      context,
                      top: contentTopPadding,
                      bottom: 24,
                    ),
                    itemCount: games.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final game = games[index];
                      return ui.Card(
                        key: ValueKey('achievement-game-${game.appId}'),
                        onPressed: busy ? null : () => _openGame(game),
                        child: ui.ListRow(
                          leading: _cover(game, width: 88, height: 42),
                          title: Text(game.name),
                          subtitle: Text('AppID ${game.appId}'),
                          trailing: const ui.GlyphIcon(
                            flapp.AppGlyphs.chevronForward,
                            size: 18,
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final localeText = context.l10n;
    final service = widget.service;
    final count = service.changeCount;
    final offline = service.mode == AchievementEditMode.offline;
    final confirmed = await ui.showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (context) => ui.AlertDialog(
          title: localeText.saveChanges((count).toString()),
          actions: [
            ui.TextButton(
              child: Text(localeText.cancel),
              onPressed: () => Navigator.pop(context, false),
            ),
            ui.TextButton(
              child: Text(
                offline
                    ? localeText.achievementSaveLocal
                    : localeText.saveToSteam,
              ),
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
          child: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    service.game!.name,
                    style: ui.AppTextStyle.headline.of(context),
                  ),
                  const SizedBox(height: 16),
                  if (offline) ...[
                    Text(localeText.achievementOfflineSaveHint),
                    const SizedBox(height: 12),
                  ],
                  ui.generateGroup([
                    for (final item in service.data!.achievements)
                      if (service.pending.containsKey(item.id) ||
                          service.pendingTimes.containsKey(item.id))
                        ui.DecorationListItem(
                          leading: ui.GlyphIcon(
                            service.effectiveAchieved(item)
                                ? flapp.AppGlyphs.lockOpen
                                : flapp.AppGlyphs.lock,
                          ),
                          title: Text(item.name),
                          subtitle: Text(
                            [
                              item.id,
                              if (service.pendingTimes.containsKey(item.id))
                                '${_timeLabel(item.unlockedAt)} → ${_timeLabel(service.effectiveUnlockedAt(item))}',
                            ].join('\n'),
                          ),
                          trailing: Text(
                            service.effectiveAchieved(item)
                                ? localeText.unlock
                                : localeText.lock,
                          ),
                        ),
                    for (final stat in service.data!.stats)
                      if (service.pendingStats.containsKey(stat.id))
                        ui.DecorationListItem(
                          leading: const ui.GlyphIcon(flapp.AppGlyphs.status),
                          title: Text(stat.name),
                          subtitle: Text(stat.id),
                          trailing: Text(
                            '${stat.valueKnown ? stat.value : localeText.achievementUnknownValue} → ${service.pendingStats[stat.id]}',
                          ),
                        ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    final saved = await _run(service.save);
    if (mounted && saved) {
      appui.showAppSuccess(
        context,
        offline
            ? localeText.achievementOfflineSaved
            : localeText.savedAndConfirmedByReadingBackFromSteam,
      );
    }
  }

  Widget _achievementIcon(Achievement item, bool current) {
    final preferred = current ? item.iconUrl : item.lockedIconUrl;
    final alternate = current ? item.lockedIconUrl : item.iconUrl;
    final url = preferred?.isNotEmpty == true ? preferred : alternate;
    return AchievementIcon(
      key: ValueKey('achievement-icon-${item.id}'),
      settings: widget.settings,
      url: url,
      achieved: current,
    );
  }

  String _timeLabel(DateTime? value) => value == null
      ? context.l10n.achievementNoTime
      : DateFormat('yyyy-MM-dd HH:mm:ss').format(value.toLocal());

  Future<void> _editTime(Achievement item) async {
    final result = await ui.showFormSheet<_AchievementTimeEdit>(
      context: context,
      builder: (_) => _AchievementTimeForm(
        initial: widget.service.effectiveUnlockedAt(item),
      ),
    );
    if (result != null && mounted) {
      await _run(
        () async => widget.service.setAchievementTime(item.id, result.value),
      );
    }
  }

  Widget _achievementRow(Achievement item, bool busy) {
    final service = widget.service;
    final known = service.isAchievementKnown(item);
    final current = service.effectiveAchieved(item);
    final protected = (item.permission & 3) != 0;
    final staged =
        service.pending.containsKey(item.id) ||
        service.pendingTimes.containsKey(item.id);
    final switchControl = ui.Switch(
      value: current,
      onChanged: busy || protected
          ? null
          : (value) => service.setAchievement(item.id, value),
    );
    return ui.DecorationListItem(
      key: ValueKey('achievement-toggle-${item.id}'),
      leading: _achievementIcon(item, current),
      isSelected: staged,
      title: Row(
        children: [
          Expanded(child: Text(item.name)),
          if (staged) ...[
            const SizedBox(width: 8),
            ui.TonalChip(
              label: context.l10n.pending,
              color: context.colorScheme.tertiaryContainer,
              foregroundColor: context.colorScheme.onTertiaryContainer,
            ),
          ],
          if (protected)
            ui.Tooltip(
              message: service.mode == AchievementEditMode.offline
                  ? context.l10n.achievementOfflineReadOnly
                  : context.l10n.thisAchievementIsManagedByTheGameServer,
              child: const ui.GlyphIcon(flapp.AppGlyphs.verified, size: 16),
            ),
        ],
      ),
      subtitle: Text(
        [
          item.description,
          item.id,
          if (!known) context.l10n.achievementUnknownState,
          if (item.hidden) context.l10n.hiddenAchievement,
          if (service.effectiveUnlockedAt(item) case final time?)
            _timeLabel(time),
        ].where((text) => text.isNotEmpty).join(' · '),
      ),
      onPressed: busy || protected
          ? null
          : () => service.setAchievement(item.id, !current),
      trailing: known && service.mode != AchievementEditMode.offline
          ? switchControl
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (service.mode == AchievementEditMode.offline)
                  IconButton(
                    key: ValueKey('achievement-time-${item.id}'),
                    tooltip: context.l10n.achievementEditTime,
                    onPressed: busy || protected || !current
                        ? null
                        : () => _editTime(item),
                    icon: const ui.GlyphIcon(flapp.AppGlyphs.clock, size: 18),
                  ),
                if (known)
                  switchControl
                else
                  ui.PopupAnchor(
                    targetBuilder: (open) => IconButton(
                      tooltip: context.l10n.achievementUnknownState,
                      onPressed: busy || protected ? null : open,
                      icon: const ui.GlyphIcon(flapp.AppGlyphs.more, size: 20),
                    ),
                    popupBuilder: (_) => ui.PopupMenu(
                      items: [
                        ui.PopupMenuItem(
                          label: context.l10n.unlock,
                          onPressed: () =>
                              service.setAchievement(item.id, true),
                        ),
                        ui.PopupMenuItem(
                          label: context.l10n.lock,
                          onPressed: () =>
                              service.setAchievement(item.id, false),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _editStat(GameStat stat) async {
    final value = await ui.showFormSheet<num>(
      context: context,
      builder: (context) => _StatEditDialog(
        stat: stat,
        initialValue: widget.service.isStatKnown(stat)
            ? widget.service.pendingStats[stat.id] ?? stat.value
            : null,
      ),
    );
    if (value != null) {
      try {
        widget.service.setStat(stat.id, value);
      } catch (error) {
        if (mounted) {
          appui.showAppError(context, error);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.service,
    builder: (context, _) {
      final service = widget.service;
      final busy =
          service.isLoading ||
          service.isSaving ||
          _choosingMode ||
          _openingGame;
      final snapshot = service.data;
      final allGames = <int, GameEntry>{
        for (final game in widget.games) game.appId: game,
        if (service.game != null) service.game!.appId: service.game!,
      };
      final sortedGames = allGames.values.toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      if (!_editorOpen) {
        return flapp.AppScaffold(
          title: '${context.l10n.achievements} · ${_modeLabel(_mode)}',
          titleMenuItems: _modeMenu(busy),
          searchState: _searchState,
          searchHint: context.l10n.searchGamesOrAppid,
          actionGroups: [
            [
              ui.PopupAnchor(
                key: const ValueKey('achievement-filter'),
                targetBuilder: (open) => flapp.DashboardIconButton(
                  glyph: flapp.AppGlyphs.sort,
                  tooltip: context.l10n.sort,
                  onPressed: open,
                ),
                popupBuilder: (_) => ui.PopupMenu(
                  items: [
                    for (final option in [
                      ('name', context.l10n.nameAscending),
                      ('name_desc', context.l10n.nameDescending),
                      ('appid', context.l10n.appidAscending),
                      ('appid_desc', context.l10n.appidDescending),
                    ])
                      ui.PopupMenuItem(
                        label: option.$2,
                        checked: _gameSort == option.$1,
                        onPressed: () => setState(() => _gameSort = option.$1),
                      ),
                  ],
                ),
              ),
              flapp.DashboardIconButton(
                glyph: _gameGrid
                    ? flapp.AppGlyphs.appsList
                    : flapp.AppGlyphs.dashboard,
                tooltip: _gameGrid
                    ? context.l10n.listView
                    : context.l10n.gridView,
                onPressed: () => setState(() => _gameGrid = !_gameGrid),
              ),
            ],
            if (_mode == AchievementEditMode.offline) [_accountAction(busy)],
          ],
          body: _gameBrowser(context, sortedGames),
        );
      }
      final game = service.game ?? widget.selectedGame;
      final unlocked =
          snapshot?.achievements
              .where(
                (item) =>
                    service.isAchievementKnown(item) &&
                    service.effectiveAchieved(item),
              )
              .length ??
          0;
      final total = snapshot?.achievements.length ?? 0;
      final stats =
          snapshot?.stats
              .where(
                (stat) => '${stat.name} ${stat.id}'.toLowerCase().contains(
                  _statSearch.trim().toLowerCase(),
                ),
              )
              .toList() ??
          <GameStat>[];
      final achievements =
          snapshot?.achievements.where((achievement) {
            final known = service.isAchievementKnown(achievement);
            final current = service.effectiveAchieved(achievement);
            if (_filter == 'unlocked' && (!known || !current)) return false;
            if (_filter == 'locked' && (!known || current)) return false;
            if (_filter == 'unknown' && known) return false;
            if (_filter == 'pending' &&
                !service.pending.containsKey(achievement.id) &&
                !service.pendingTimes.containsKey(achievement.id)) {
              return false;
            }
            final query = _search.toLowerCase();
            return '${achievement.name} ${achievement.id} ${achievement.description}'
                .toLowerCase()
                .contains(query);
          }).toList() ??
          [];
      final canBatch =
          !busy &&
          snapshot != null &&
          snapshot.achievements.any((item) => (item.permission & 3) == 0);
      return flapp.AppScaffold(
        title: '${context.l10n.achievements} · ${_modeLabel(_mode)}',
        titleMenuItems: _modeMenu(busy),
        isLoading: busy,
        backAction: service.isSaving
            ? null
            : () => Navigator.of(context).maybePop(),
        searchState: _searchState,
        searchHint: _segment == 0
            ? context.l10n.searchAchievements
            : context.l10n.searchStatisticNameOrId,
        actionGroups: [
          [
            if (_segment == 0)
              ui.PopupAnchor(
                targetBuilder: (open) => flapp.DashboardIconButton(
                  glyph: flapp.AppGlyphs.filter,
                  tooltip: context.l10n.filter,
                  onPressed: open,
                ),
                popupBuilder: (_) => ui.PopupMenu(
                  items: [
                    for (final filter in [
                      ('all', context.l10n.all),
                      ('unlocked', context.l10n.unlocked2),
                      ('locked', context.l10n.locked),
                      ('unknown', context.l10n.achievementUnknownState),
                      ('pending', context.l10n.pending),
                    ])
                      ui.PopupMenuItem(
                        label: filter.$2,
                        checked: _filter == filter.$1,
                        onPressed: () => setState(() => _filter = filter.$1),
                      ),
                  ],
                ),
              ),
            flapp.DashboardIconButton(
              key: const ValueKey('achievement-reload'),
              glyph: flapp.AppGlyphs.refresh,
              tooltip: context.l10n.reload,
              onPressed: busy || game == null ? null : () => _load(game),
            ),
          ],
          [
            if (_mode == AchievementEditMode.offline) _accountAction(busy),
            if (_segment == 0 && snapshot != null) ...[
              flapp.DashboardIconButton(
                key: const ValueKey('achievement-unlock-all'),
                glyph: flapp.AppGlyphs.lockOpen,
                tooltip: context.l10n.unlockAll,
                onPressed: canBatch ? () => _batch('unlock') : null,
              ),
              flapp.DashboardIconButton(
                key: const ValueKey('achievement-lock-all'),
                glyph: flapp.AppGlyphs.lock,
                tooltip: context.l10n.lockAll,
                onPressed: canBatch ? () => _batch('lock') : null,
              ),
              flapp.DashboardIconButton(
                key: const ValueKey('achievement-invert'),
                glyph: flapp.AppGlyphs.sync,
                tooltip: context.l10n.invert,
                onPressed: canBatch ? () => _batch('invert') : null,
              ),
            ],
            if (service.hasChanges)
              ui.PopupAnchor(
                key: const ValueKey('achievement-more'),
                targetBuilder: (open) => flapp.DashboardIconButton(
                  glyph: flapp.AppGlyphs.more,
                  tooltip: context.l10n.more,
                  onPressed: busy ? null : open,
                ),
                popupBuilder: (_) => ui.PopupMenu(
                  items: [
                    ui.PopupMenuItem(
                      glyph: flapp.AppGlyphs.delete,
                      label: context.l10n.discard,
                      danger: true,
                      onPressed: busy ? null : service.discardChanges,
                    ),
                  ],
                ),
              ),
          ],
        ],
        trailingAction: flapp.DashboardIconButton(
          key: const ValueKey('achievement-save'),
          glyph: flapp.AppGlyphs.check,
          tooltip: context.l10n.saveChanges2,
          onPressed: busy || !service.hasChanges ? null : _save,
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                flapp.pageContentTopInset,
                16,
                12,
              ),
              child: ui.Card(
                radius: 24,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      if (game != null) ...[
                        _cover(game, width: 120, height: 68),
                        const SizedBox(width: 14),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              game?.name ?? context.l10n.achievements,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.title3.of(context),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'AppID ${game?.appId ?? ''}${snapshot == null ? '' : ' · $unlocked / $total ${context.l10n.unlocked}'}',
                              style: AppTextStyle.footnote.of(context),
                            ),
                            if (snapshot != null) ...[
                              const SizedBox(height: 8),
                              ui.LinearProgressIndicator(
                                value: total == 0 ? 0 : unlocked / total,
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
            if (snapshot == null && busy)
              const Expanded(child: _AchievementLoadingSkeleton())
            else if (snapshot == null && !busy)
              Expanded(
                child: ui.NullStatus(
                  label: context.l10n.couldNotLoadAchievements,
                  description: _mode == AchievementEditMode.offline
                      ? context.l10n.achievementOfflineLoadHint
                      : context.l10n.startSteamSignInThenSelectReload,
                  illustration: flapp.AppIllustration.achievement,
                ),
              )
            else if (snapshot != null)
              Expanded(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: ui.SegmentedControl<int>(
                        segments: [
                          (
                            0,
                            '${context.l10n.achievements} (${snapshot.achievements.length})',
                          ),
                          (
                            1,
                            '${context.l10n.statistics} (${snapshot.stats.length})',
                          ),
                        ],
                        value: _segment,
                        onChanged: (value) => setState(() => _segment = value),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: flapp.FadeEdge(
                        key: const ValueKey('achievement-list-fade'),
                        extent: _listFadeExtent,
                        child: IndexedStack(
                          index: _segment,
                          children: [
                            Column(
                              children: [
                                Expanded(
                                  child: achievements.isEmpty
                                      ? ui.NullStatus(
                                          label: context
                                              .l10n
                                              .noMatchingAchievements,
                                          illustration:
                                              flapp.AppIllustration.search,
                                        )
                                      : ListView.builder(
                                          scrollCacheExtent:
                                              const ScrollCacheExtent.pixels(0),
                                          padding:
                                              ui.Scrollbar.pageContentPadding(
                                                context,
                                                top: _listFadeExtent,
                                                bottom: 24,
                                              ),
                                          itemCount: achievements.length,
                                          itemBuilder: (context, index) {
                                            final item = achievements[index];
                                            return ui.ItemPositionProvider(
                                              position: ui.ItemPosition.get(
                                                index,
                                                achievements.length,
                                              ),
                                              child: _achievementRow(
                                                item,
                                                busy,
                                              ),
                                            );
                                          },
                                        ),
                                ),
                              ],
                            ),
                            Column(
                              children: [
                                Expanded(
                                  child: stats.isEmpty
                                      ? ui.NullStatus(
                                          label: snapshot.stats.isEmpty
                                              ? context
                                                    .l10n
                                                    .noReadableLocalStatisticsForThisGame
                                              : context
                                                    .l10n
                                                    .noMatchingStatistics,
                                          illustration:
                                              flapp.AppIllustration.data,
                                        )
                                      : ListView.builder(
                                          padding:
                                              ui.Scrollbar.pageContentPadding(
                                                context,
                                                top: _listFadeExtent,
                                                bottom: 24,
                                              ),
                                          itemCount: stats.length,
                                          itemBuilder: (context, index) {
                                            final stat = stats[index];
                                            final readOnly =
                                                service.mode ==
                                                    AchievementEditMode
                                                        .offline &&
                                                (stat.permission & 3) != 0;
                                            final staged = service.pendingStats
                                                .containsKey(stat.id);
                                            return ui.ItemPositionProvider(
                                              position: ui.ItemPosition.get(
                                                index,
                                                stats.length,
                                              ),
                                              child: ui.DecorationListItem(
                                                isSelected: staged,
                                                leading: const ui.GlyphIcon(
                                                  flapp.AppGlyphs.status,
                                                ),
                                                title: Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(stat.name),
                                                    ),
                                                    if (staged) ...[
                                                      const SizedBox(width: 8),
                                                      ui.TonalChip(
                                                        label: context
                                                            .l10n
                                                            .pending,
                                                        color: context
                                                            .colorScheme
                                                            .tertiaryContainer,
                                                        foregroundColor: context
                                                            .colorScheme
                                                            .onTertiaryContainer,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                subtitle: Text(stat.id),
                                                onPressed: busy || readOnly
                                                    ? null
                                                    : () => _editStat(stat),
                                                trailing: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      service.isStatKnown(stat)
                                                          ? '${service.pendingStats[stat.id] ?? stat.value}'
                                                          : context
                                                                .l10n
                                                                .achievementUnknownValue,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    ui.Tooltip(
                                                      message: readOnly
                                                          ? context
                                                                .l10n
                                                                .achievementOfflineReadOnly
                                                          : context
                                                                .l10n
                                                                .editStatistic,
                                                      child: ui.GlyphIcon(
                                                        readOnly
                                                            ? flapp
                                                                  .AppGlyphs
                                                                  .lock
                                                            : flapp
                                                                  .AppGlyphs
                                                                  .edit,
                                                        size: 18,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _AchievementLoadingSkeleton extends StatelessWidget {
  const _AchievementLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motionDuration(const Duration(milliseconds: 280)),
      curve: Curves.easeOutCubic,
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
      child: ListView.builder(
        padding: ui.Scrollbar.pageContentPadding(context, top: 24, bottom: 24),
        itemCount: 5,
        itemBuilder: (_, _) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ui.SkeletonPill(width: 48, height: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ui.SkeletonPill(width: 220, height: 16),
                    const SizedBox(height: 8),
                    const ui.SkeletonPill(width: 320, height: 12),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              const ui.SkeletonPill(width: 52, height: 28),
            ],
          ),
        ),
      ),
    );
  }
}

class _AchievementTimeEdit {
  const _AchievementTimeEdit(this.value);
  final DateTime? value;
}

class _AchievementTimeForm extends StatefulWidget {
  const _AchievementTimeForm({required this.initial});
  final DateTime? initial;

  @override
  State<_AchievementTimeForm> createState() => _AchievementTimeFormState();
}

class _AchievementTimeFormState extends State<_AchievementTimeForm> {
  late final TextEditingController _date;
  late final TextEditingController _time;

  @override
  void initState() {
    super.initState();
    final initial = (widget.initial ?? DateTime.now()).toLocal();
    _date = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(initial),
    );
    _time = TextEditingController(text: DateFormat('HH:mm:ss').format(initial));
  }

  @override
  void dispose() {
    _date.dispose();
    _time.dispose();
    super.dispose();
  }

  void _save() {
    final date = _date.text.trim();
    final time = _time.text.trim();
    DateTime? parsed;
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) &&
        RegExp(r'^\d{2}:\d{2}:\d{2}$').hasMatch(time)) {
      try {
        parsed = DateFormat('yyyy-MM-dd HH:mm:ss').parseStrict('$date $time');
      } on FormatException {
        // The form retains invalid input so it can be corrected in place.
      }
    }
    final seconds = parsed == null
        ? null
        : parsed.toUtc().millisecondsSinceEpoch ~/ 1000;
    if (seconds == null || seconds <= 0 || seconds > 0xffffffff) {
      appui.showAppError(context, context.l10n.achievementInvalidTime);
      return;
    }
    Navigator.pop(context, _AchievementTimeEdit(parsed!.toUtc()));
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.achievementEditTime,
    saveLabel: context.l10n.stageChange,
    onSave: _save,
    actions: [
      flapp.FormPageAction(
        glyph: flapp.AppGlyphs.clearField,
        tooltip: context.l10n.achievementClearTime,
        onPressed: () =>
            Navigator.pop(context, const _AchievementTimeEdit(null)),
      ),
    ],
    children: [
      ui.generateSection(
        items: [
          flapp.FormRow(
            title: context.l10n.achievementDate,
            trailing: flapp.FormRowTextField(
              key: const ValueKey('achievement-time-date'),
              controller: _date,
              hintText: context.l10n.achievementDateFormat,
              autofocus: true,
            ),
          ),
          flapp.FormRow(
            title: context.l10n.achievementTime,
            trailing: flapp.FormRowTextField(
              key: const ValueKey('achievement-time-clock'),
              controller: _time,
              hintText: context.l10n.achievementTimeFormat,
              onFieldSubmitted: (_) => _save(),
            ),
          ),
        ],
        footer: context.l10n.achievementTimeFormatHint,
      ),
    ],
  );
}

class _StatEditDialog extends StatefulWidget {
  const _StatEditDialog({required this.stat, required this.initialValue});

  final GameStat stat;
  final num? initialValue;

  @override
  State<_StatEditDialog> createState() => _StatEditDialogState();
}

class _StatEditDialogState extends State<_StatEditDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialValue?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = num.tryParse(_controller.text.trim());
    final stat = widget.stat;
    if (parsed == null ||
        !parsed.isFinite ||
        (stat.type == StatType.integer && parsed != parsed.round()) ||
        (stat.minimum != null && parsed < stat.minimum!) ||
        (stat.maximum != null && parsed > stat.maximum!)) {
      appui.showAppError(context, context.l10n.enterAValidValueInRange);
      return;
    }
    Navigator.pop(context, parsed);
  }

  @override
  Widget build(BuildContext context) {
    final localeText = context.l10n;
    final stat = widget.stat;
    return flapp.FormPage(
      title: stat.name,
      onSave: _submit,
      saveLabel: localeText.stageChange,
      children: [
        ui.generateSection(
          title: localeText.editStatistic,
          items: [
            flapp.FormRow(
              title: stat.type == StatType.integer
                  ? localeText.integerValue
                  : localeText.value,
              trailing: flapp.FormRowTextField(
                controller: _controller,
                autofocus: true,
                keyboardType: TextInputType.numberWithOptions(
                  signed: true,
                  decimal: stat.type == StatType.floating,
                ),
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
              ),
            ),
          ],
        ),
        ui.ListFooter(text: '${stat.minimum ?? '−∞'} … ${stat.maximum ?? '∞'}'),
      ],
    );
  }
}
