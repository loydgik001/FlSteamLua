import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:url_launcher/url_launcher.dart';

import '../core/game_entry.dart';
import '../core/task_center.dart';
import '../features/content_sources/content_import_dialog.dart';
import '../features/network/network_cover_image.dart';
import '../features/steam_protocol/steam_dlc_catalog.dart';
import '../features/store/store_screenshot.dart';
import '../features/store/store_service.dart';
import 'app_services.dart';
import 'widgets.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

class GameDetailPage extends StatefulWidget {
  const GameDetailPage({
    super.key,
    required this.services,
    required this.game,
    required this.onDestination,
    required this.onOpenGame,
  });
  final AppServices services;
  final GameEntry game;
  final void Function(String, GameEntry) onDestination;
  final void Function(BuildContext, GameEntry) onOpenGame;

  @override
  State<GameDetailPage> createState() => _GameDetailPageState();
}

class _GameDetailPageState extends State<GameDetailPage> {
  StoreGameDetails? _details;
  String? _detailsError;
  String? _dlcError;
  bool _loadingDetails = true;
  bool _loadingDlc = false;
  SteamDlcCatalog? _dlcCatalog;
  bool _resolvedDlc = false;
  SteamDlcCatalogService get _catalogService =>
      SteamDlcCatalogService(keyCache: services.keyCache);
  Completer<void> _cancel = Completer<void>();

  AppServices get services => widget.services;
  GameEntry get game =>
      services.library.games
          .where((item) => item.appId == widget.game.appId)
          .firstOrNull ??
      GameEntry(
        appId: widget.game.appId,
        name: widget.game.name,
        coverUrl: widget.game.coverUrl,
        ownership: widget.game.ownership,
      );
  bool get _inLibrary =>
      services.library.games.any((item) => item.appId == widget.game.appId);
  bool get _busy => services.tasks.tasks.any(
    (task) =>
        task.appId == widget.game.appId && task.status == TaskStatus.running,
  );

  @override
  void initState() {
    super.initState();
    _loadDetails();
    unawaited(_loadDlcCatalog());
  }

  @override
  void didUpdateWidget(GameDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.game.appId != widget.game.appId ||
        oldWidget.services != widget.services) {
      _cancel.complete();
      _cancel = Completer<void>();
      _details = null;
      _detailsError = null;
      _dlcCatalog = null;
      _resolvedDlc = false;
      _loadingDlc = false;
      _dlcError = null;
      _loadDetails();
      unawaited(_loadDlcCatalog());
    }
  }

  @override
  void dispose() {
    if (!_cancel.isCompleted) _cancel.complete();
    super.dispose();
  }

  Future<void> _loadDetails() async {
    final token = _cancel;
    setState(() {
      _loadingDetails = true;
      _detailsError = null;
    });
    try {
      final details = await services.store.details(
        widget.game.appId,
        cancelled: token.future,
      );
      if (mounted && identical(token, _cancel)) {
        setState(() => _details = details);
      }
    } on StoreRequestCancelled {
      return;
    } catch (error) {
      if (mounted && identical(token, _cancel)) {
        setState(() => _detailsError = '$error');
      }
    } finally {
      if (mounted && identical(token, _cancel)) {
        setState(() => _loadingDetails = false);
      }
    }
  }

  Future<void> _loadDlcCatalog() async {
    final token = _cancel;
    try {
      final catalog = await _catalogService.load(widget.game.appId);
      if (mounted && identical(token, _cancel)) {
        setState(() => _dlcCatalog = catalog);
      }
    } catch (error) {
      if (mounted && identical(token, _cancel)) {
        setState(() => _dlcError = '$error');
      }
    }
  }

  Future<void> _loadDlc() async {
    final catalog = _dlcCatalog;
    if (catalog == null || _loadingDlc || _resolvedDlc) return;
    final token = _cancel;
    setState(() {
      _loadingDlc = true;
      _dlcError = null;
    });
    try {
      final resolved = await _catalogService.resolve(catalog);
      if (!mounted || !identical(token, _cancel)) return;
      setState(() {
        _dlcCatalog = resolved;
        _resolvedDlc = resolved.dlcs.values.every(
          (info) => info.metadataResolved,
        );
      });
    } catch (error) {
      if (mounted && identical(token, _cancel)) {
        setState(() => _dlcError = '$error');
      }
    } finally {
      if (mounted && identical(token, _cancel)) {
        setState(() => _loadingDlc = false);
      }
    }
  }

  Future<void> _run(String title, Future<void> Function(TaskContext) action) =>
      showAction(
        context,
        () => services.tasks.run(title, action, appId: game.appId),
      );

  Future<void> _launch() async {
    final current = game;
    await _run(context.l10n.launch((current.name).toString()), (task) async {
      task.checkCancelled();
      await services.library.launch(current.appId);
    });
  }

  Future<void> _stop() async {
    final current = game;
    await _run(context.l10n.stop((current.name).toString()), (_) async {
      await services.library.stop(current.appId);
    });
  }

  Future<void> _download() async {
    final details = _details;
    if (_loadingDetails || details == null) return;
    if (details.isDlc) {
      final parent = details.parentGame;
      if (parent == null) {
        appui.showAppError(context, context.l10n.baseGameUnavailable);
        return;
      }
      appui.showAppFeedback(context, context.l10n.dlcAddRedirectedToBaseGame);
      widget.onOpenGame(context, parent.toGameEntry());
      return;
    }
    final result = await showContentImportDialog(
      context,
      registry: services.contentSources,
      resolver: services.contentResolver,
      importer: services.contentImporter,
      tasks: services.tasks,
      appId: game.appId,
      gameName: game.name,
    );
    if (result != null && result.written.isNotEmpty) {
      await services.library.updateGameMetadata(
        game.appId,
        name: game.name,
        coverUrl: game.coverUrl,
      );
    }
  }

  Future<void> _deleteLua() async {
    final current = game;
    final accepted = await ui.showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (context) => ui.AlertDialog(
          title: context.l10n.deleteLuaRecord,
          destructive: true,
          actions: [
            ui.TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            ui.TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.delete),
            ),
          ],
          child: SizedBox(
            width: 440,
            child: Text(
              '${context.l10n.onlyThisLuaFileWillBeDeletedTheGameStaysInstalled}\n\n${current.luaPath}',
            ),
          ),
        ),
      ),
    );
    if (accepted == true && mounted) {
      await _run(
        context.l10n.deleteLuaRecord2,
        (_) => services.library.deleteLua(current.appId),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      services.library,
      services.library.luaChanges,
      services.tasks,
      services.settings,
    ]),
    builder: (context, _) {
      final current = game;
      final colors = ui.Theme.of(context).colorScheme;
      return flapp.AppScaffold(
        title: current.name,
        actions: [
          ui.IconButton(
            onPressed: !_inLibrary
                ? null
                : () => showAction(
                    context,
                    () => services.library.setFavorite(
                      current.appId,
                      !current.isFavorite,
                    ),
                  ),
            tooltip: (current.isFavorite
                ? context.l10n.unfavorite
                : context.l10n.favorite),
            icon: ui.GlyphIcon(
              flapp.AppGlyphs.star,
              fill: current.isFavorite ? 1 : 0,
            ),
          ),
          ui.PopupAnchor(
            targetBuilder: (open) => ui.IconButton(
              tooltip: context.l10n.manage,
              onPressed: open,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.more),
            ),
            popupBuilder: (_) => ui.PopupMenu(
              items: [
                for (final action in [
                  ('cloud', context.l10n.manageSaves),
                  ('achievements', context.l10n.manageAchievements),
                  ('trainers', context.l10n.trainers),
                  ('onlinefix', context.l10n.onlineFixes),
                  ('lua_dlc_management', context.l10n.dlcAnalysis),
                  ('key_cache', context.l10n.keySubscriptionsOfflineLua),
                  ('patch_settings', context.l10n.gamePatches),
                  ('lua_extraction', context.l10n.luaExtraction),
                  ('denuvo_extraction', context.l10n.denuvoTicketExtraction),
                ])
                  ui.PopupMenuItem(
                    label: action.$2,
                    onPressed: () => widget.onDestination(action.$1, current),
                  ),
              ],
            ),
          ),
        ],
        body: ListView(
          padding: ui.Scrollbar.pageContentPadding(
            context,
            horizontal: 28,
            top: flapp.pageContentTopInset,
            bottom: 32,
          ),
          children: [
            ui.Card(
              radius: ui.AppCorner.xxl,
              inert: true,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth > 760;
                  final cover = ClipRRect(
                    key: const ValueKey('game-detail-cover'),
                    borderRadius: wide
                        ? const BorderRadius.only(
                            topLeft: Radius.circular(ui.AppCorner.xxl),
                            bottomLeft: Radius.circular(ui.AppCorner.xxl),
                          )
                        : const BorderRadius.only(
                            topLeft: Radius.circular(ui.AppCorner.xxl),
                            topRight: Radius.circular(ui.AppCorner.xxl),
                          ),
                    child: SizedBox(
                      width: wide ? 330 : constraints.maxWidth,
                      height: 185,
                      child: NetworkCoverImage(
                        settings: services.settings,
                        appId: current.appId,
                        url: _details?.headerImage ?? current.imageUrl,
                        fit: BoxFit.cover,
                        previewable: true,
                        errorBuilder: (_, _, _) => DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                colors.primaryContainer,
                                colors.secondaryContainer,
                              ],
                            ),
                          ),
                          child: ui.GlyphIcon(
                            flapp.AppGlyphs.appsList,
                            size: 60,
                            color: colors.primary.withValues(alpha: .4),
                          ),
                        ),
                      ),
                    ),
                  );
                  final content = Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          current.name,
                          style: ui.AppTextStyle.title1.of(
                            context,
                            emphasized: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            flapp.DashboardChip(
                              label: 'AppID ${current.appId}',
                            ),
                            if (current.isRunning)
                              flapp.DashboardChip(
                                label: context.l10n.running,
                                tone: flapp.DashboardChipTone.ok,
                                dot: true,
                              ),
                            if (current.isInstalled)
                              flapp.DashboardChip(
                                label: context.l10n.installed,
                              ),
                            if (current.hasLua)
                              flapp.DashboardChip(
                                label: current.luaEnabled
                                    ? context.l10n.luaConfigured
                                    : context.l10n.luaDisabled,
                                tone: current.luaEnabled
                                    ? flapp.DashboardChipTone.ok
                                    : flapp.DashboardChipTone.idle,
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          key: const ValueKey('game-detail-actions'),
                          spacing: 10,
                          runSpacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (current.isInstalled)
                              ui.FilledButton.icon(
                                onPressed: _busy
                                    ? null
                                    : current.isRunning
                                    ? _stop
                                    : _launch,
                                icon: ui.GlyphIcon(
                                  current.isRunning
                                      ? flapp.AppGlyphs.close
                                      : flapp.AppGlyphs.playPause(0),
                                ),
                                label: Text(
                                  (current.isRunning
                                      ? context.l10n.stopGame
                                      : context.l10n.play),
                                ),
                              )
                            else
                              ui.FilledButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _run(
                                        context.l10n.installWithSteam,
                                        (_) => services.library.install(
                                          current.appId,
                                        ),
                                      ),
                                icon: const ui.GlyphIcon(
                                  flapp.AppGlyphs.cloudDownload,
                                ),
                                label: Text(context.l10n.installWithSteam),
                              ),
                            ui.OutlinedButton.icon(
                              key: const ValueKey('game-detail-add-to-library'),
                              onPressed:
                                  _busy || _loadingDetails || _details == null
                                  ? null
                                  : _download,
                              icon: const ui.GlyphIcon(flapp.AppGlyphs.add),
                              label: Text(
                                (current.hasLua
                                    ? context.l10n.getLuaManifests
                                    : context.l10n.addToLibrary),
                              ),
                            ),
                            if (_details?.isDlc == true)
                              ui.TonalButton(
                                key: const ValueKey(
                                  'game-detail-view-base-game',
                                ),
                                onPressed: _details!.parentGame == null
                                    ? null
                                    : () => widget.onOpenGame(
                                        context,
                                        _details!.parentGame!.toGameEntry(),
                                      ),
                                glyph: flapp.AppGlyphs.appsList,
                                label: context.l10n.viewBaseGame,
                              ),
                            if (current.installPath != null)
                              ui.IconButton(
                                onPressed: () => _run(
                                  context.l10n.openGameFolder,
                                  (_) => services.library.openDirectory(
                                    current.appId,
                                  ),
                                ),
                                tooltip: context.l10n.openGameFolder,
                                style: ui.ButtonStyle.from(
                                  minimumSize: const Size.square(40),
                                  fixedSize: const Size.square(40),
                                  padding: EdgeInsets.zero,
                                  tapTargetSize: ui.TapTargetSize.shrinkWrap,
                                  shape: ui.AppShape.full,
                                ),
                                icon: const ui.GlyphIcon(
                                  flapp.AppGlyphs.resources,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                  return wide
                      ? Row(
                          children: [
                            cover,
                            Expanded(child: content),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [cover, content],
                        );
                },
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _metric(
                  context,
                  flapp.AppGlyphs.clock,
                  context.l10n.playtime,
                  formatGamePlaytime(context.l10n, current.playtimeMinutes),
                ),
                _metric(
                  context,
                  flapp.AppGlyphs.undo,
                  context.l10n.lastPlayed,
                  current.lastPlayed == null
                      ? context.l10n.notRecorded
                      : _date(current.lastPlayed!),
                ),
                if (current.sizeOnDisk > 0)
                  _metric(
                    context,
                    flapp.AppGlyphs.dataUsage,
                    context.l10n.diskSpace,
                    '${(current.sizeOnDisk / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB',
                  ),
                if (_details?.isFree == true ||
                    _details?.priceText.isNotEmpty == true)
                  _metric(
                    context,
                    flapp.AppGlyphs.verified,
                    context.l10n.storePrice,
                    _details!.isFree ? context.l10n.free : _details!.priceText,
                  ),
              ],
            ),
            const SizedBox(height: 24),
            LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 12.0;
                final width = constraints.maxWidth >= 480
                    ? (constraints.maxWidth - spacing) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    _destination(
                      context,
                      width,
                      flapp.AppGlyphs.star,
                      context.l10n.achievements,
                      context.l10n.viewAndManageGameAchievements,
                      'achievements',
                    ),
                    _destination(
                      context,
                      width,
                      flapp.AppGlyphs.cloudSync,
                      context.l10n.cloudSaves,
                      context.l10n.backUpSyncAndRestoreProgress,
                      'cloud',
                    ),
                  ],
                );
              },
            ),
            if (current.hasLua) ...[
              const SizedBox(height: 24),
              ui.generateSection(
                title: context.l10n.luaRecord,
                items: [
                  ui.DecorationListItem(
                    leading: const ui.GlyphIcon(flapp.AppGlyphs.code),
                    title: Text(context.l10n.luaRecord),
                    subtitle: Text(
                      current.luaEnabled
                          ? context.l10n.enabledTakesEffectAfterRestartingSteam
                          : context.l10n.disabledFileIsPreserved,
                    ),
                    onPressed: () => showAction(
                      context,
                      () => services.library.toggleLua(
                        current.appId,
                        !services.library.luaEnabledState(current.appId).value,
                      ),
                    ),
                    trailing: ui.Switch(
                      value: services.library
                          .luaEnabledState(current.appId)
                          .value,
                      onChanged: (value) => showAction(
                        context,
                        () => services.library.toggleLua(current.appId, value),
                      ),
                    ),
                  ),
                  ui.DecorationListItem(
                    leading: const ui.GlyphIcon(flapp.AppGlyphs.delete),
                    title: Text(context.l10n.delete),
                    subtitle: ui.SelectableText(current.luaPath!),
                    onPressed: _deleteLua,
                    trailing: const ui.GlyphIcon(
                      flapp.AppGlyphs.chevronForward,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.aboutThisGame,
                    style: ui.AppTextStyle.title3.of(context),
                  ),
                ),
                ui.TextButton.icon(
                  onPressed: () => showAction(context, () async {
                    if (!await launchUrl(
                      Uri.https(
                        'store.steampowered.com',
                        '/app/${current.appId}/',
                      ),
                      mode: LaunchMode.externalApplication,
                    )) {
                      throw StateError('Could not open Steam store');
                    }
                  }),
                  icon: const ui.GlyphIcon(
                    flapp.AppGlyphs.openExternal,
                    size: 16,
                  ),
                  label: Text(context.l10n.steamStore),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loadingDetails)
              const _StoreDetailsLoading()
            else if (_detailsError != null)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 300),
                child: ui.NullStatus(
                  label: context.l10n.steamStore,
                  description: context
                      .l10n
                      .storeDetailsAreUnavailableLocalGameActionsRemainAvailable,
                  illustration: flapp.AppIllustration.error,
                  scrollable: false,
                  action: ui.TonalButton(
                    glyph: flapp.AppGlyphs.refresh,
                    label: context.l10n.retry,
                    onPressed: _loadDetails,
                  ),
                ),
              )
            else if (_details != null) ...[
              ui.Card(
                padding: EdgeInsets.zero,
                inert: true,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_details!.description.isNotEmpty)
                        ui.SelectableText(
                          _details!.description,
                          style: const TextStyle(height: 1.8),
                        ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final genre in _details!.genres)
                            flapp.DashboardChip(label: genre),
                        ],
                      ),
                      if (_details!.developers.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            '${context.l10n.developer}: ${_details!.developers.join(', ')}',
                          ),
                        ),
                      if (_details!.releaseDate.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${context.l10n.released}: ${_details!.releaseDate}',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (_details!.screenshots.isNotEmpty) ...[
                const SizedBox(height: 20),
                SizedBox(
                  height: 190,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _details!.screenshots.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) => StoreScreenshot(
                      url: _details!.screenshots[index],
                      width: 320,
                      height: 190,
                      onTap: () => showStoreScreenshotPreview(
                        context,
                        urls: _details!.screenshots,
                        initialIndex: index,
                      ),
                    ),
                  ),
                ),
              ],
            ],
            if (_dlcCatalog?.dlcIds.isNotEmpty == true) ...[
              const SizedBox(height: 24),
              flapp.CollapsibleSection(
                key: const ValueKey('game-dlc-section'),
                label: 'DLC',
                itemCount: _dlcCatalog!.dlcIds.length,
                initiallyExpanded: false,
                loading: _loadingDlc,
                onExpandedChanged: (expanded) {
                  if (expanded) _loadDlc();
                },
                itemBuilder: (context, index) {
                  final id = _dlcCatalog!.dlcIds[index];
                  final name = _dlcCatalog!.dlcs[id]!.localizedName(
                    Localizations.localeOf(context).languageCode,
                  );
                  return ui.DecorationListItem(
                    leading: const ui.GlyphIcon(flapp.AppGlyphs.dataUsage),
                    title: Text(
                      name.isEmpty
                          ? context.l10n.contentImportAppIdLabel(id)
                          : name,
                    ),
                    subtitle: Text('AppID $id'),
                  );
                },
              ),
            ],
            if (_dlcError != null)
              ui.ListFooter(
                text: context.l10n.contentImportSteamCmdDlcUnavailable,
              ),
          ],
        ),
      );
    },
  );

  Widget _metric(
    BuildContext context,
    ui.Glyph glyph,
    String label,
    String value,
  ) => ui.Card(
    padding: EdgeInsets.zero,
    inert: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ui.GlyphIcon(
            glyph,
            size: 20,
            color: ui.Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: ui.AppTextStyle.footnote.of(context)),
              const SizedBox(height: 4),
              Text(value, style: ui.AppTextStyle.subheadline.of(context)),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _destination(
    BuildContext context,
    double width,
    ui.Glyph glyph,
    String title,
    String description,
    String destination,
  ) => SizedBox(
    width: width,
    child: ui.Card(
      padding: const EdgeInsets.all(20),
      onPressed: () => widget.onDestination(destination, game),
      child: Row(
        children: [
          ui.GlyphIcon(glyph, color: ui.Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ui.AppTextStyle.subheadline.of(context)),
                const SizedBox(height: 5),
                Text(description, style: ui.AppTextStyle.footnote.of(context)),
              ],
            ),
          ),
          const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
        ],
      ),
    ),
  );

  static String _date(DateTime date) =>
      '${date.toLocal().year}-${date.toLocal().month.toString().padLeft(2, '0')}-${date.toLocal().day.toString().padLeft(2, '0')}';
}

class _StoreDetailsLoading extends StatelessWidget {
  const _StoreDetailsLoading();

  @override
  Widget build(BuildContext context) => ui.Card(
    key: const ValueKey('store-details-loading'),
    padding: EdgeInsets.zero,
    inert: true,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ui.SkeletonPill(width: width, height: 14),
              const SizedBox(height: 10),
              ui.SkeletonPill(width: width * .92, height: 14),
              const SizedBox(height: 10),
              ui.SkeletonPill(width: width * .78, height: 14),
              const SizedBox(height: 22),
              ui.SkeletonPill(width: width * .34, height: 22),
            ],
          );
        },
      ),
    ),
  );
}
