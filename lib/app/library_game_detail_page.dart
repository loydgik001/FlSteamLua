import 'dart:async';
import 'dart:math' as math;

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../core/game_entry.dart';
import '../features/key_cache/key_cache_service.dart';
import '../features/library/game_app_info.dart';
import '../features/library/game_artwork.dart';
import '../features/library/game_builds.dart';
import '../features/library/game_dlc_gallery.dart';
import '../features/library/game_header.dart';
import '../features/library/game_launch_command.dart';
import '../features/library/game_launch_options_button.dart';
import '../features/library/game_play_action.dart';
import '../features/library/game_versions.dart';
import '../features/library/local_steam_data.dart';
import '../features/library/manifest_pins.dart';
import '../features/multiplayer/multiplayer_service.dart';
import '../features/steam_protocol/app_info.dart';
import '../features/steam_protocol/steam_dlc_catalog.dart';
import '../l10n/localization.dart';
import 'app_services.dart';
import 'presentation/game_detail_widgets.dart';
import 'widgets.dart';

class LibraryGameDetailPage extends StatefulWidget {
  const LibraryGameDetailPage({
    super.key,
    required this.services,
    required this.game,
    required this.onDestination,
  });

  final AppServices services;
  final GameEntry game;
  final void Function(String, GameEntry) onDestination;

  @override
  State<LibraryGameDetailPage> createState() => _LibraryGameDetailPageState();
}

class _LibraryGameDetailPageState extends State<LibraryGameDetailPage> {
  final _scroll = ScrollController();
  final _inRoom = ValueNotifier(false);
  final _launchOptions = ValueNotifier<List<GameLaunch>>(const []);
  LibraryGameTab _tab = LibraryGameTab.overview;
  String? _selectedBranch;
  GameEntry? _entry;
  LocalGameVersion? _local;
  SteamGameVersion? _remote;
  LocalSteamLibraryAssets _assets = const LocalSteamLibraryAssets();
  Map<int, String> _pins = const {};
  bool _reading = false;
  bool _fetching = false;
  bool _cached = false;
  bool _manifestFailed = false;
  bool _pinsFailed = false;
  bool _fetchFailed = false;
  int _localRequest = 0;
  int _remoteRequest = 0;

  AppServices get _services => widget.services;
  GameEntry? get _libraryGame => _services.library.games
      .where((entry) => entry.appId == widget.game.appId)
      .firstOrNull;
  GameEntry get _game =>
      _entry ??
      GameEntry(
        appId: widget.game.appId,
        name: widget.game.name,
        coverUrl: widget.game.coverUrl,
      );

  @override
  void initState() {
    super.initState();
    _attach();
  }

  void _attach() {
    _entry = _libraryGame;
    _services.library.addListener(_libraryChanged);
    _services.settings.addListener(_settingsChanged);
    _services.tools.multiplayer.addListener(_roomChanged);
    _roomChanged();
    _refresh(force: false);
  }

  void _detach(AppServices services) {
    services.library.removeListener(_libraryChanged);
    services.settings.removeListener(_settingsChanged);
    services.tools.multiplayer.removeListener(_roomChanged);
  }

  void _settingsChanged() {
    if (mounted) setState(() {});
  }

  void _roomChanged() {
    _inRoom.value = _services.tools.multiplayer.phase != RoomPhase.idle;
  }

  @override
  void didUpdateWidget(LibraryGameDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.game.appId != widget.game.appId ||
        oldWidget.services != widget.services) {
      _detach(oldWidget.services);
      _tab = LibraryGameTab.overview;
      _selectedBranch = null;
      _local = null;
      _remote = null;
      _assets = const LocalSteamLibraryAssets();
      _launchOptions.value = const [];
      _cached = false;
      _pins = const {};
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _attach();
    }
  }

  void _libraryChanged() {
    final next = _libraryGame;
    final previous = _entry;
    if (identical(next, previous)) return;
    setState(() => _entry = next);
    if (previous?.libraryPath != next?.libraryPath ||
        previous?.isInstalled != next?.isInstalled ||
        previous?.sizeOnDisk != next?.sizeOnDisk ||
        previous?.luaPath != next?.luaPath ||
        previous?.versionPinned != next?.versionPinned) {
      unawaited(_readFiles());
    }
  }

  void _refresh({bool force = true}) {
    unawaited(_readFiles());
    unawaited(_fetch(force: force));
  }

  Future<void> _readFiles() async {
    final request = ++_localRequest;
    final game = _game;
    setState(() {
      _reading = true;
      _manifestFailed = false;
      _pinsFailed = false;
    });
    try {
      try {
        final local = await LocalGameVersion.read(game);
        if (!mounted || request != _localRequest) return;
        setState(() => _local = local);
        _syncLaunchOptions();
      } on Exception {
        if (!mounted || request != _localRequest) return;
        _manifestFailed = true;
      }
      if (game.hasLua && game.versionPinned) {
        try {
          final source = await _services.library.readLua(game.appId);
          if (mounted && request == _localRequest) {
            _pins = LuaManifestPins.parse(source).values;
          }
        } on Exception {
          if (mounted && request == _localRequest) _pinsFailed = true;
        }
      } else {
        _pins = const {};
      }
    } finally {
      if (mounted && request == _localRequest) setState(() => _reading = false);
    }
  }

  Future<void> _fetch({bool force = false}) async {
    final request = ++_remoteRequest;
    final keyCache = _services.keyCache;
    final appId = widget.game.appId;
    final language = steamLanguageFor(_services.settings.language);
    final localDataReader = _services.library.localSteamData;
    final steamPath = _services.settings.steamPath;
    setState(() {
      _fetching = true;
      _fetchFailed = false;
    });
    try {
      final cached = await keyCache.cachedPublicAppMetadataRecord(appId);
      if (!mounted || request != _remoteRequest) return;
      if (_remote == null && cached != null) {
        setState(() {
          _remote = SteamGameVersion.fromInfo(
            cached.info,
            language: language,
            localAssets: _assets,
          );
          _cached = true;
        });
        _syncLaunchOptions();
      }
      final localData = await localDataReader.read(
        steamPath,
        appId,
        language: language,
      );
      if (!mounted || request != _remoteRequest) return;
      final assets = localData.assets;
      _assets = LocalSteamLibraryAssets(
        heroFile: assets.heroFile ?? _assets.heroFile,
        logoFile: assets.logoFile ?? _assets.logoFile,
        headerFile: assets.headerFile ?? _assets.headerFile,
        portraitFile: assets.portraitFile ?? _assets.portraitFile,
      );
      final localStamp = localData.appInfo?.stamp;
      final reusable =
          cached != null &&
          cached.isFresh(DateTime.now().toUtc(), SteamAppInfoCacheRecord.ttl) &&
          (localStamp == null || localStamp == cached.localAppInfoStamp);
      var immediate = force && _remote != null
          ? _remote!.info
          : reusable
          ? cached.info
          : localData.appInfo?.info ?? cached?.info;
      if (immediate == null && _assets.hasArtwork) {
        immediate = SteamAppInfo.fromData(appId, {});
      }
      if (immediate case final info?) {
        setState(() {
          _remote = SteamGameVersion.fromInfo(
            info,
            language: language,
            localAssets: _assets,
          );
          if (!force) _cached = true;
        });
        _syncLaunchOptions();
      }
      if (!force && reusable) return;
      final info = await keyCache.loadPublicAppMetadata(
        appId,
        forceRefresh: true,
        localAppInfoStamp: localStamp,
      );
      if (!mounted || request != _remoteRequest) return;
      setState(() {
        _remote = SteamGameVersion.fromInfo(
          info,
          language: language,
          localAssets: _assets,
        );
        _cached = false;
      });
      _syncLaunchOptions();
    } catch (_) {
      if (!mounted || request != _remoteRequest) return;
      _fetchFailed = _remote == null;
      _cached = _remote != null;
    } finally {
      if (mounted && request == _remoteRequest) {
        setState(() => _fetching = false);
      }
    }
  }

  @override
  void dispose() {
    _detach(_services);
    _inRoom.dispose();
    _launchOptions.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _syncLaunchOptions() {
    _launchOptions.value = availableGameLaunchOptions(
      _remote,
      branch: _local?.branch ?? _selectedBranch ?? 'public',
    );
  }

  Future<void> _deleteLua(GameEntry game) async {
    final labels = context.l10n;
    final accepted = await ui.showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (dialog) => ui.AlertDialog(
          title: labels.deleteLuaRecord,
          destructive: true,
          actions: [
            ui.TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(labels.cancel),
            ),
            ui.TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(labels.delete),
            ),
          ],
          child: Text(
            '${labels.onlyThisLuaFileWillBeDeletedTheGameStaysInstalled}\n\n${game.luaPath}',
          ),
        ),
      ),
    );
    if (accepted != true || !mounted) return;
    await showAction(
      context,
      () => _services.tasks.run(
        labels.deleteLuaRecord2,
        (_) => _services.library.deleteLua(game.appId),
        appId: game.appId,
      ),
    );
  }

  void _select(LibraryGameTab tab, double collapseOffset, {String? branch}) {
    if (_scroll.offset > collapseOffset) _scroll.jumpTo(collapseOffset);
    setState(() {
      _tab = tab;
      _selectedBranch = branch;
    });
    _syncLaunchOptions();
  }

  @override
  Widget build(BuildContext context) {
    final current = _game;
    final labels = context.l10n;
    final versions = GameVersions(
      local: _local,
      remote: _remote,
      pins: _pins,
      cached: _cached,
    );
    final loading = _fetching || _reading;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
        final margin = math.max(width < 700 ? 18.0 : 26.0, (width - 1320) / 2);
        late final GameHeader header;
        void select(LibraryGameTab tab, {String? branch}) =>
            _select(tab, header.collapseOffset, branch: branch);
        header = GameHeader(
          margin: margin,
          width: width,
          viewportHeight: constraints.maxHeight,
          scale: scale,
          game: current,
          version: _remote,
          selected: _tab,
          select: select,
          play: ListenableBuilder(
            listenable: _services.tasks,
            builder: (context, _) {
              final busy = hasRunningGameTask(_services.tasks, current.appId);
              final (icon, label) = current.isRunning
                  ? (flapp.AppGlyphs.close, labels.stopGame)
                  : current.isInstalled
                  ? (flapp.AppGlyphs.playPause(0), labels.play)
                  : (flapp.AppGlyphs.cloudDownload, labels.installWithSteam);
              final play = ui.FilledButton.icon(
                onPressed: busy
                    ? null
                    : () => playLibraryGame(
                        context,
                        game: current,
                        library: _services.library,
                        tasks: _services.tasks,
                      ),
                icon: ui.GlyphIcon(icon, size: 20, fill: 1),
                label: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: ui.ButtonStyle.from(minimumSize: const Size(154, 46)),
              );
              return Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  Flexible(child: play),
                  if (current.isInstalled)
                    Flexible(
                      child: GameLaunchOptionsButton(
                        game: current,
                        library: _services.library,
                        tasks: _services.tasks,
                        launches: _launchOptions,
                        defaultMode: _services.settings.gameLaunchMode,
                        showLabel: true,
                        busy: busy,
                      ),
                    ),
                  if (_entry case final game?)
                    Flexible(child: _roomButton(game)),
                ],
              );
            },
          ),
        );
        return flapp.AppScaffold(
          title: current.name,
          transparentAppBar: true,
          titleReveal: (controller: _scroll, offset: header.titleOffset),
          isLoading: loading,
          actions: [
            ui.IconButton(
              tooltip: labels.refresh,
              onPressed: _fetching ? null : _refresh,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
            ),
            ..._actions(current),
          ],
          body: ui.ScrollbarMetricsScope.sheet(
            child: CustomScrollView(
              key: const ValueKey('library-game-scroll'),
              controller: _scroll,
              slivers: [
                SliverPersistentHeader(pinned: true, delegate: header),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(margin, 24, margin, 0),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      if (_manifestFailed || _pinsFailed || _fetchFailed)
                        SliverToBoxAdapter(child: _notice(context)),
                      ..._content(
                        current,
                        versions,
                        (name) => select(LibraryGameTab.depots, branch: name),
                      ),
                    ],
                  ),
                ),
                // Short tabs still have enough scroll extent to keep the tab strip pinned.
                SliverLayoutBuilder(
                  builder: (context, geometry) => SliverToBoxAdapter(
                    child: SizedBox(
                      height: math.max(
                        36.0,
                        geometry.viewportMainAxisExtent +
                            header.collapseOffset -
                            geometry.precedingScrollExtent,
                      ),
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

  Widget _roomButton(GameEntry game) => ValueListenableBuilder(
    valueListenable: _inRoom,
    builder: (context, inRoom, _) => ui.OutlinedButton.icon(
      key: ValueKey('multiplayer-${game.appId}'),
      onPressed: () => widget.onDestination('multiplayer', game),
      icon: ui.GlyphIcon(
        inRoom ? flapp.AppGlyphs.link : flapp.AppGlyphs.add,
        size: 19,
      ),
      label: Text(
        inRoom ? context.l10n.mpReturnRoom : context.l10n.mpHost,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      style: ui.ButtonStyle.from(minimumSize: const Size(134, 46)),
    ),
  );

  List<Widget> _actions(GameEntry current) {
    final labels = context.l10n;
    final library = _services.library;
    return [
      if (current.installPath != null)
        ui.IconButton(
          tooltip: labels.openGameFolder,
          onPressed: () =>
              showAction(context, () => library.openDirectory(current.appId)),
          icon: const ui.GlyphIcon(flapp.AppGlyphs.folder, size: 20),
        ),
      ui.IconButton(
        tooltip: current.isFavorite ? labels.unfavorite : labels.favorite,
        onPressed: _entry == null
            ? null
            : () => showAction(
                context,
                () => library.setFavorite(current.appId, !current.isFavorite),
              ),
        icon: ui.GlyphIcon(
          flapp.AppGlyphs.star,
          fill: current.isFavorite ? 1 : 0,
          size: 20,
        ),
      ),
      ui.PopupAnchor(
        targetBuilder: (open) => ui.IconButton(
          tooltip: labels.manage,
          onPressed: open,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.more, size: 21),
        ),
        popupBuilder: (_) => ui.PopupMenu(
          items: [
            for (final (id, label, glyph) in [
              ('achievements', labels.manageAchievements, flapp.AppGlyphs.star),
              ('cloud', labels.manageSaves, flapp.AppGlyphs.cloudSync),
              ('trainers', labels.trainers, flapp.AppGlyphs.gameTrainer),
              ('onlinefix', labels.onlineFixes, flapp.AppGlyphs.connections),
              if (current.hasLua)
                (
                  'lua_dlc_management',
                  labels.dlcAnalysis,
                  flapp.AppGlyphs.puzzle,
                ),
              (
                'key_cache',
                labels.keySubscriptionsOfflineLua,
                flapp.AppGlyphs.cloudDownload,
              ),
              ('patch_settings', labels.gamePatches, flapp.AppGlyphs.gamePatch),
              ('lua_extraction', labels.luaExtraction, flapp.AppGlyphs.code),
              (
                'denuvo_extraction',
                labels.denuvoTicketExtraction,
                flapp.AppGlyphs.ticketExtraction,
              ),
            ])
              ui.PopupMenuItem(
                label: label,
                glyph: glyph,
                onPressed: () => widget.onDestination(id, current),
              ),
            ui.PopupMenuItem(
              label: labels.openSteamStore,
              glyph: flapp.AppGlyphs.openExternal,
              section: const ui.PopupMenuSection(),
              onPressed: () =>
                  showAction(context, () => library.openStore(current.appId)),
            ),
            if (current.hasLua)
              ui.PopupMenuItem(
                label: labels.deleteLuaRecord2,
                glyph: flapp.AppGlyphs.delete,
                danger: true,
                onPressed: () => _deleteLua(current),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _notice(BuildContext context) {
    final labels = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        spacing: 10,
        children: [
          ui.GlyphIcon(
            flapp.AppGlyphs.warning,
            size: 20,
            color: colors.warning,
          ),
          Expanded(
            child: Text(
              [
                if (_manifestFailed) labels.gameLocalManifestError,
                if (_pinsFailed) labels.gameLocalPinsError,
                if (_fetchFailed) labels.gameLocalMetadataError,
              ].join(' · '),
              style: ui.AppTextStyle.footnote.of(context),
            ),
          ),
          ui.TextButton(onPressed: _refresh, child: Text(labels.retry)),
        ],
      ),
    );
  }

  List<Widget> _content(
    GameEntry game,
    GameVersions versions,
    ValueChanged<String> openDepots,
  ) {
    final remote = versions.remote;
    final labels = context.l10n;
    final hasLocal = versions.local != null || versions.pins.isNotEmpty;
    if (_tab == LibraryGameTab.overview) {
      return [
        SliverToBoxAdapter(
          child: GameColumns(
            main: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 24,
              children: [
                BuildComparison(versions: versions),
                if (versions.local?.depots.isNotEmpty == true)
                  InstalledContent(
                    versions: versions,
                    open: () => openDepots(versions.branch),
                  ),
              ],
            ),
            side: _localFiles(game),
          ),
        ),
      ];
    }
    if (_tab == LibraryGameTab.depots && (remote != null || hasLocal)) {
      final selection = _selectedBranch;
      return [
        GameDepots(
          versions: versions,
          branch: selection != null && versions.branchNames.contains(selection)
              ? selection
              : versions.branch,
          onChanged: openDepots,
        ),
      ];
    }
    if (remote == null) {
      return [
        if (_tab == LibraryGameTab.builds && hasLocal)
          SliverToBoxAdapter(child: BuildComparison(versions: versions)),
        SliverToBoxAdapter(
          child: _fetching
              ? const Center(child: ui.ActivityIndicator.page())
              : ui.NullStatus(
                  label: labels.gameLocalDataUnavailable,
                  scrollable: false,
                  illustration: flapp.AppIllustration.data,
                ),
        ),
      ];
    }
    return switch (_tab) {
      LibraryGameTab.builds => [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 26),
            child: BuildComparison(versions: versions),
          ),
        ),
        GameBranches(versions: versions, onOpen: openDepots),
      ],
      LibraryGameTab.dlc => [
        SliverToBoxAdapter(
          child: GameDlcGallery(
            key: ObjectKey(remote),
            service: SteamDlcCatalogService(keyCache: _services.keyCache),
            version: remote,
            installed: {...?versions.local?.depots.keys},
          ),
        ),
      ],
      LibraryGameTab.information => [
        SliverToBoxAdapter(child: LibraryAppInfo(version: remote)),
      ],
      LibraryGameTab.artwork => [
        SliverToBoxAdapter(
          child: remote.hasArtwork
              ? GameArtwork(version: remote)
              : ui.NullStatus(
                  label: labels.gameArtworkEmpty,
                  scrollable: false,
                  illustration: flapp.AppIllustration.data,
                ),
        ),
      ],
      LibraryGameTab.overview ||
      LibraryGameTab.depots => throw StateError('Unexpected game tab'),
    };
  }

  Widget _localFiles(GameEntry game) {
    final labels = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    final library = _services.library;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 24,
      children: [
        GameSection(
          labels.gameLocalLocation,
          child: ui.Card(
            padding: const EdgeInsets.all(18),
            inert: true,
            radius: ui.AppCorner.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    Expanded(
                      child: Text(
                        labels.contentImportAppIdLabel(game.appId),
                        style: ui.AppTextStyle.headline
                            .of(context)
                            .copyWith(color: colors.onSurface),
                      ),
                    ),
                    ui.IconButton(
                      tooltip: labels.copyAppid,
                      icon: const ui.GlyphIcon(flapp.AppGlyphs.copy, size: 17),
                      onPressed: () => showAction(
                        context,
                        () => Clipboard.setData(
                          ClipboardData(text: game.appId.toString()),
                        ),
                        success: labels.gameIdCopied,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    flapp.DashboardChip(
                      label: game.isRunning
                          ? labels.running
                          : game.isInstalled
                          ? labels.installed
                          : labels.notInstalled,
                      tone: game.isInstalled || game.isRunning
                          ? flapp.DashboardChipTone.ok
                          : flapp.DashboardChipTone.idle,
                      dot: true,
                    ),
                    if (game.versionPinned)
                      flapp.DashboardChip(
                        label: labels.versionPinned,
                        tone: flapp.DashboardChipTone.warn,
                      ),
                    if (_local?.language case final lang? when lang.isNotEmpty)
                      flapp.DashboardChip(
                        label: labels.librarySteamLanguage(lang),
                      ),
                  ],
                ),
                if (game.installPath case final path?)
                  ui.PressRegion(
                    onTap: () => showAction(
                      context,
                      () => library.openDirectory(game.appId),
                    ),
                    overlay: ui.PressRegion.pressOverlay,
                    shape: ui.AppShape.sm,
                    child: Row(
                      spacing: 10,
                      children: [
                        ui.GlyphIcon(
                          flapp.AppGlyphs.folder,
                          color: colors.primary,
                          size: 19,
                        ),
                        Expanded(
                          child: Text(
                            path,
                            style: ui.AppTextStyle.footnote.of(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (game.hasLua) ...[
                  const ui.Divider(),
                  ListenableBuilder(
                    listenable: library.luaEnabledState(game.appId),
                    builder: (_, _) {
                      final enabled = library.luaEnabledState(game.appId).value;
                      return Row(
                        spacing: 12,
                        children: [
                          const ui.GlyphIcon(flapp.AppGlyphs.code, size: 19),
                          Expanded(
                            child: Text(
                              enabled ? labels.luaEnabled : labels.luaDisabled,
                              style: ui.AppTextStyle.subheadline.of(
                                context,
                                emphasized: true,
                              ),
                            ),
                          ),
                          ui.Switch(
                            value: enabled,
                            onChanged: (value) => showAction(
                              context,
                              () => library.toggleLua(game.appId, value),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (destination, glyph, label) in [
              ('achievements', flapp.AppGlyphs.star, labels.achievements),
              ('cloud', flapp.AppGlyphs.cloudSync, labels.cloudSaves),
            ])
              ui.OutlinedButton.icon(
                onPressed: () => widget.onDestination(destination, game),
                icon: ui.GlyphIcon(glyph, size: 18),
                label: Text(label),
              ),
          ],
        ),
      ],
    );
  }
}
