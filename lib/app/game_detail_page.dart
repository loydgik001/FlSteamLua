import 'dart:async';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:url_launcher/url_launcher.dart';

import '../core/game_entry.dart';
import '../features/store/store_info.dart';
import '../features/store/store_media.dart';
import '../features/store/store_service.dart';
import '../l10n/localization.dart';
import 'feedback.dart' as appui;
import 'presentation/game_detail_widgets.dart';
import 'widgets.dart';

class GameDetailPage extends StatefulWidget {
  const GameDetailPage({
    super.key,
    required this.store,
    required this.game,
    required this.onOpenGame,
    this.onAddGame,
  });

  final StoreService store;
  final GameEntry game;
  final void Function(BuildContext, GameEntry) onOpenGame;
  final Future<void> Function(GameEntry)? onAddGame;

  @override
  State<GameDetailPage> createState() => _GameDetailPageState();
}

class _GameDetailPageState extends State<GameDetailPage> {
  Completer<void>? _cancel;
  late Future<StoreGameDetails> _request;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(GameDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.game.appId != widget.game.appId ||
        oldWidget.store != widget.store) {
      _load();
    }
  }

  void _load() {
    _cancel?.complete();
    final cancel = _cancel = Completer<void>();
    _adding = false;
    _request = widget.store.details(
      widget.game.appId,
      cancelled: cancel.future,
    );
  }

  @override
  void dispose() {
    _cancel?.complete();
    super.dispose();
  }

  Future<void> _add(StoreGameDetails details) async {
    if (details.isDlc) {
      final base = details.parentGame;
      if (base == null) {
        appui.showAppError(context, context.l10n.baseGameUnavailable);
        return;
      }
      appui.showAppFeedback(context, context.l10n.dlcAddRedirectedToBaseGame);
      widget.onOpenGame(context, base.toGameEntry());
      return;
    }
    final request = _request;
    setState(() => _adding = true);
    try {
      await showAction(context, () => widget.onAddGame!(details.toGameEntry()));
    } finally {
      if (mounted && request == _request) setState(() => _adding = false);
    }
  }

  Future<void> _open(Uri url) => showAction(context, () async {
    if (!await launchUrl(url, mode: LaunchMode.externalApplication) &&
        mounted) {
      appui.showAppError(context, context.l10n.sourceBrowserOpenFailed);
    }
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<StoreGameDetails>(
    key: ObjectKey(_request),
    future: _request,
    builder: (context, snapshot) {
      final details = snapshot.data;
      final loading = snapshot.connectionState != ConnectionState.done;
      final l10n = context.l10n;
      return flapp.AppScaffold(
        title: details?.name ?? widget.game.name,
        isLoading: loading,
        actions: [
          ui.IconButton(
            tooltip: l10n.openSteamStore,
            onPressed: () => _open(
              Uri.https('store.steampowered.com', '/app/${widget.game.appId}/'),
            ),
            icon: const ui.GlyphIcon(flapp.AppGlyphs.openExternal),
          ),
        ],
        body: ui.NullStatusSwitcher(
          isLoading: loading,
          isEmpty: snapshot.hasError,
          nullStatus: ui.NullStatus(
            label: l10n.storeUnavailable,
            description: l10n.storeDetailsUnavailable,
            illustration: flapp.AppIllustration.error,
            action: ui.TonalButton(
              glyph: flapp.AppGlyphs.refresh,
              label: l10n.retry,
              onPressed: () => setState(_load),
            ),
          ),
          child: details == null
              ? const SizedBox.shrink()
              : _content(context, details),
        ),
      );
    },
  );

  Widget _content(BuildContext context, StoreGameDetails details) {
    final labels = context.l10n;
    final hasDlc = details.dlcIds.isNotEmpty;
    final hasPackages = details.packages.isNotEmpty;
    final hasDemos = details.demos.isNotEmpty;
    final editions = [
      if (hasPackages) labels.storePackages,
      if (hasDemos) labels.storeDemo,
      if (hasDlc) labels.storeDlcLabel,
    ];
    final hasLanguages = details.supportedLanguages.isNotEmpty;
    final hasRequirements = details.requirements.isNotEmpty;
    return _StoreBody(
      background: details.backgroundImage,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          _Spotlight(
            details: details,
            adding: _adding,
            add: widget.onAddGame == null ? null : () => _add(details),
          ),
          if (details.parentGame case final parent?)
            _relatedGame(
              context,
              parent.toGameEntry(),
              label: labels.viewBaseGame,
              key: const ValueKey('game-detail-view-base-game'),
            ),
        ],
      ),
      sections: [
        (
          flapp.AppGlyphs.dashboard,
          labels.gameLocalOverview,
          StoreInfo(store: widget.store, details: details, open: _open),
        ),
        if (editions.isNotEmpty)
          (
            flapp.AppGlyphs.puzzle,
            editions.length == 1
                ? editions.single
                : hasDlc
                ? labels.storeEdition
                : labels.storeEditionsAndDemos,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 24,
              children: [
                if (hasPackages)
                  GameSection(
                    labels.storePackages,
                    child: Column(
                      spacing: 10,
                      children: [
                        for (final package in details.packages)
                          ui.Card(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 16,
                            ),
                            onPressed: () => _open(
                              Uri.https(
                                'store.steampowered.com',
                                '/sub/${package.packageId}/',
                              ),
                            ),
                            child: Row(
                              spacing: 14,
                              children: [
                                const ui.GlyphIcon(
                                  flapp.AppGlyphs.resources,
                                  size: 22,
                                ),
                                Expanded(
                                  child: Text(
                                    package.title.isEmpty
                                        ? labels.storePackageId(
                                            package.packageId,
                                          )
                                        : package.title,
                                    style: ui.AppTextStyle.subheadline.of(
                                      context,
                                      emphasized: true,
                                    ),
                                  ),
                                ),
                                const ui.GlyphIcon(
                                  flapp.AppGlyphs.openExternal,
                                  size: 17,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                if (hasDemos)
                  GameSection(
                    labels.storeDemo,
                    child: Column(
                      spacing: 10,
                      children: [
                        for (final demo in details.demos)
                          _relatedGame(
                            context,
                            GameEntry(
                              appId: demo.appId,
                              name: demo.description,
                            ),
                            label: labels.storeDemo,
                          ),
                      ],
                    ),
                  ),
                if (hasDlc)
                  _StoreDlc(
                    store: widget.store,
                    ids: details.dlcIds,
                    item: _relatedGame,
                  ),
              ],
            ),
          ),
        if (hasRequirements || hasLanguages)
          (
            hasRequirements
                ? flapp.AppGlyphs.devices
                : flapp.AppGlyphs.language,
            hasLanguages && hasRequirements
                ? labels.storeSpecsAndLanguages
                : hasLanguages
                ? labels.supportedLanguages
                : labels.storeSystemRequirements,
            StoreCompatibility(details),
          ),
        if (details.ratings.isNotEmpty ||
            details.requiredAge > 0 ||
            details.contentNotes.isNotEmpty ||
            details.drmNotice.isNotEmpty ||
            details.extUserAccountNotice.isNotEmpty ||
            details.legalNotice.isNotEmpty)
          (
            flapp.AppGlyphs.info,
            labels.storeContentAndLegal,
            StoreNotices(details),
          ),
      ],
    );
  }

  Widget _relatedGame(
    BuildContext context,
    GameEntry game, {
    String? label,
    Key? key,
  }) {
    final id = context.l10n.contentImportAppIdLabel(game.appId);
    final title = game.name.isEmpty ? id : game.name;
    return ui.Card(
      key: key,
      padding: const EdgeInsets.all(10),
      onPressed: () => widget.onOpenGame(context, game.copyWith(name: title)),
      child: Row(
        spacing: 16,
        children: [
          flapp.AppImage(
            url: game.imageUrl,
            width: 112,
            height: 52,
            borderRadius: ui.AppRadius.sm,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ui.AppTextStyle.subheadline.of(
                    context,
                    emphasized: true,
                  ),
                ),
                if (label != null || game.name.isNotEmpty)
                  Text(
                    label ?? id,
                    style: ui.AppTextStyle.footnote.of(context),
                  ),
              ],
            ),
          ),
          const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
        ],
      ),
    );
  }
}

class _Spotlight extends StatelessWidget {
  const _Spotlight({
    required this.details,
    required this.add,
    required this.adding,
  });

  final StoreGameDetails details;
  final VoidCallback? add;
  final bool adding;

  @override
  Widget build(BuildContext context) {
    final colors = ui.Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final media = details.movies.isNotEmpty || details.screenshots.isNotEmpty;
    final cover = AspectRatio(
      aspectRatio: 460 / 215,
      child: flapp.AppImage(
        url: details.headerImage,
        borderRadius: ui.AppRadius.md,
        previewable: true,
        previewUrls: [
          details.headerImage,
          if (details.capsuleImage.isNotEmpty) details.capsuleImage,
        ],
      ),
    );
    final actions = Wrap(
      spacing: 14,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: [
        if (details.isFree ||
            details.priceText.isNotEmpty ||
            details.comingSoon)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              if (details.price case final price?
                  when price.discountPercent > 0)
                flapp.DashboardChip(
                  label: l10n.storeDiscount(price.discountPercent),
                  tone: flapp.DashboardChipTone.ok,
                ),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (details.price case final price?
                        when price.discountPercent > 0 &&
                            price.initialFormatted.isNotEmpty)
                      Text(
                        price.initialFormatted,
                        style: ui.AppTextStyle.caption1
                            .of(context)
                            .copyWith(
                              decoration: TextDecoration.lineThrough,
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                    Text(
                      details.isFree
                          ? l10n.free
                          : details.priceText.isNotEmpty
                          ? details.priceText
                          : l10n.comingSoon,
                      style: ui.AppTextStyle.title2.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        if (add != null)
          ui.FilledButton.icon(
            key: const ValueKey('game-detail-add-to-library'),
            onPressed: adding ? null : add,
            icon: adding
                ? const ui.ActivityIndicator(size: 16)
                : const ui.GlyphIcon(flapp.AppGlyphs.add, size: 20),
            label: Text(l10n.storeAddGame),
            style: ui.ButtonStyle.from(
              minimumSize: const Size(134, 46),
              shape: ui.AppShape.md,
            ),
          ),
      ],
    );
    final blurb = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        if (details.description.isNotEmpty)
          flapp.ExpandableText(
            text: details.description,
            expandLabel: l10n.showMore,
            collapseLabel: l10n.showLess,
            collapsedLines: 5,
            style: ui.AppTextStyle.subheadline
                .of(context)
                .copyWith(height: 1.55),
          ),
        Wrap(
          spacing: 7,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (details.isDlc) flapp.DashboardChip(label: l10n.storeDlcLabel),
            for (final tag in details.genres.toSet())
              flapp.DashboardChip(label: tag),
            Text(
              l10n.contentImportAppIdLabel(details.appId),
              style: ui.AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth >=
            810 * MediaQuery.textScalerOf(context).scale(14) / 14;
        if (wide) {
          return GameColumns(
            main: media ? StoreMedia(details: details) : cover,
            side: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [if (media) cover, actions, blurb],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 18,
          children: [
            actions,
            if (media) StoreMedia(details: details) else cover,
            blurb,
          ],
        );
      },
    );
  }
}

class _StoreDlc extends StatefulWidget {
  const _StoreDlc({required this.store, required this.ids, required this.item});

  final StoreService store;
  final List<int> ids;
  final Widget Function(BuildContext, GameEntry) item;

  @override
  State<_StoreDlc> createState() => _StoreDlcState();
}

class _StoreDlcState extends State<_StoreDlc> {
  final _cancel = Completer<void>();
  final _names = <int, String>{};
  bool _loading = false;
  int? _failedStart;
  int _visible = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _cancel.complete();
    super.dispose();
  }

  Future<void> _load() async {
    final start = _failedStart ?? _visible;
    final batch = widget.ids.skip(start).take(16).toList();
    setState(() {
      _loading = true;
      _failedStart = null;
      _visible = start + batch.length;
    });
    try {
      final names = await widget.store.namesForIds(
        batch,
        cancelled: _cancel.future,
      );
      if (mounted) _names.addAll(names);
    } on StoreRequestCancelled {
      return;
    } on StoreException {
      _failedStart = start;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    return GameSection(
      labels.storeDlcCount(widget.ids.length),
      trailing: _loading ? const ui.ActivityIndicator(size: 18) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth >= 810
                  ? (constraints.maxWidth - 12) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final id in widget.ids.take(_visible))
                    SizedBox(
                      width: width,
                      child: widget.item(
                        context,
                        GameEntry(appId: id, name: _names[id] ?? ''),
                      ),
                    ),
                ],
              );
            },
          ),
          if (_failedStart != null)
            ui.ListFooter(text: labels.storeDlcNamesUnavailable),
          if (_failedStart != null || _visible < widget.ids.length)
            ui.TextButton(
              onPressed: _loading ? null : _load,
              child: Text(
                _failedStart != null ? labels.retry : labels.loadMore,
              ),
            ),
        ],
      ),
    );
  }
}

class _StoreBody extends StatefulWidget {
  const _StoreBody({
    required this.header,
    required this.sections,
    required this.background,
  });

  final Widget header;
  final List<(ui.Glyph, String, Widget)> sections;
  final String background;

  @override
  State<_StoreBody> createState() => _StoreBodyState();
}

class _StoreBodyState extends State<_StoreBody> {
  final _scroll = ScrollController();
  int _selected = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final margin = ((constraints.maxWidth - 1330) / 2).clamp(
        24.0,
        double.infinity,
      );
      final colors = ui.Theme.of(context).colorScheme;
      final page = ui.SurfaceLevel.page.colorOf(colors);
      final tabs = widget.sections.length > 1;
      final padding = ui.Scrollbar.pageContentPadding(
        context,
        horizontal: margin,
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          if (widget.background.isNotEmpty)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 480,
              child: IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    flapp.AppImage(
                      url: widget.background,
                      placeholder: const SizedBox.shrink(),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [page.withValues(alpha: .85), page],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ui.AppBarClearance(
            child: CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: padding.copyWith(
                      top: ui.appBarContentGap,
                      bottom: 16,
                    ),
                    child: widget.header,
                  ),
                ),
                if (tabs)
                  SliverLayoutBuilder(
                    builder: (context, geometry) {
                      final anchor = geometry.precedingScrollExtent;
                      return PinnedHeaderSliver(
                        child: Padding(
                          padding: padding,
                          child: GameDetailTabs<int>(
                            key: const ValueKey('store-game-tabs'),
                            tabs: [
                              for (final (index, (icon, label, _))
                                  in widget.sections.indexed)
                                (index, icon, label),
                            ],
                            selected: _selected,
                            onChanged: (index) {
                              if (_scroll.offset > anchor) {
                                _scroll.jumpTo(anchor);
                              }
                              setState(() => _selected = index);
                            },
                          ),
                        ),
                      );
                    },
                  ),
                SliverLayoutBuilder(
                  builder: (context, geometry) => SliverToBoxAdapter(
                    child: ClipRect(
                      clipper: _BelowStoreTabs(
                        geometry.scrollOffset + geometry.overlap,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: tabs
                              ? (geometry.viewportMainAxisExtent -
                                        GameDetailTabs.height)
                                    .clamp(0.0, double.infinity)
                              : 0,
                        ),
                        child: Padding(
                          padding: padding.copyWith(top: 14, bottom: 40),
                          child: widget.sections[_selected].$3,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

// The strip is transparent. Only the page artwork should show through its gaps.
class _BelowStoreTabs extends CustomClipper<Rect> {
  const _BelowStoreTabs(this.top);
  final double top;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, top, size.width, size.height);

  @override
  bool shouldReclip(_BelowStoreTabs oldClipper) => oldClipper.top != top;
}
