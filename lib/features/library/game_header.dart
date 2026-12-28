import 'dart:io';
import 'dart:math' as math;

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/presentation/game_detail_widgets.dart';
import '../../app/widgets.dart';
import '../../core/game_entry.dart';
import '../../core/storage_manager.dart';
import '../../l10n/localization.dart';
import 'game_versions.dart';

enum LibraryGameTab { overview, builds, depots, dlc, information, artwork }

class GameHeader extends SliverPersistentHeaderDelegate {
  GameHeader({
    required this.width,
    required this.viewportHeight,
    required this.scale,
    required this.game,
    required this.version,
    required this.play,
    required this.selected,
    required this.select,
    required this.margin,
  });

  final double width;
  final double viewportHeight;
  final double scale;
  final double margin;
  final GameEntry game;
  final SteamGameVersion? version;
  final Widget play;
  final LibraryGameTab selected;
  final ValueChanged<LibraryGameTab> select;

  double get _height => (width * 1240 / 3840).clamp(
    190.0,
    math.max(190.0, math.min(380.0, viewportHeight * .49)),
  );
  bool get _compact =>
      width - 2 * margin < (game.isInstalled ? 900 : 740) * scale;
  double get _actionHeight => (_compact ? 116 : 80) * scale;
  double get collapseOffset => maxExtent - minExtent;
  double get titleOffset => _height - ui.pageToolbarHeight;

  @override
  double get minExtent => ui.pageToolbarHeight + GameDetailTabs.height;

  @override
  double get maxExtent => _height + _actionHeight + GameDetailTabs.height;

  @override
  bool shouldRebuild(GameHeader oldDelegate) => oldDelegate != this;

  late final Widget _background = RepaintBoundary(
    child: _Background(game: game, version: version),
  );
  late final Widget _wordmark = RepaintBoundary(
    child: _Wordmark(game: game, version: version),
  );
  late final Widget _tabs = _GameTabs(selected: selected, select: select);
  late final Widget _actions = _GameActions(
    game: game,
    play: play,
    compact: _compact,
  );

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final offset = math.min(shrinkOffset, collapseOffset);
    final reduced = MediaQuery.disableAnimationsOf(context);
    final background = ui.SurfaceLevel.page.colorOf(
      ui.Theme.of(context).colorScheme,
    );
    final visibleHeight = math.max(0.0, _height - offset);
    const panelCorner = ui.AppCorner.xxl;
    final visibleActions = (collapseOffset - offset).clamp(0.0, _actionHeight);
    return ColoredBox(
      color: background,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          if (visibleHeight > 0)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: visibleHeight + panelCorner,
              child: ClipRect(
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: -offset * (reduced ? 1 : .5),
                      height: _height + panelCorner,
                      child: _background,
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: -offset,
                      height: _height,
                      child: _wordmark,
                    ),
                  ],
                ),
              ),
            ),
          if (visibleHeight > 0)
            Positioned(
              left: 0,
              right: 0,
              top: visibleHeight,
              bottom: 0,
              child: DecoratedBox(
                key: const ValueKey('library-game-panel'),
                decoration: ShapeDecoration(
                  color: background,
                  shape: ui.AppShape.top(panelCorner),
                ),
              ),
            ),
          if (visibleActions > 0)
            Positioned(
              left: margin,
              right: margin,
              height: _actionHeight,
              bottom: GameDetailTabs.height,
              child: IgnorePointer(
                ignoring: visibleActions < _actionHeight / 2,
                child: Opacity(
                  opacity: visibleActions / _actionHeight,
                  child: _actions,
                ),
              ),
            ),
          Positioned(
            left: margin,
            right: margin,
            bottom: 0,
            height: GameDetailTabs.height,
            child: _tabs,
          ),
        ],
      ),
    );
  }
}

class _Background extends StatelessWidget {
  const _Background({required this.game, required this.version});
  final GameEntry game;
  final SteamGameVersion? version;

  @override
  Widget build(BuildContext context) {
    final banner = version?.heroUrl ?? '';
    final hasBanner = version?.heroFile != null || banner.isNotEmpty;
    final cover = game.coverUrl ?? '';
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff3c586c), Color(0xff19232e)],
            ),
          ),
        ),
        if (hasBanner || cover.isNotEmpty)
          flapp.AppImage(
            key: const ValueKey('library-game-background'),
            url: hasBanner ? banner : cover,
            file: version?.heroFile == null ? null : File(version!.heroFile!),
            fit: BoxFit.cover,
            placeholder: const SizedBox.shrink(),
          ),
        if (!hasBanner) const ColoredBox(color: Color(0x77000000)),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.68, 1],
              colors: [Color(0x00000000), Color(0x5507090e)],
            ),
          ),
        ),
      ],
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.game, required this.version});
  final GameEntry game;
  final SteamGameVersion? version;

  @override
  Widget build(BuildContext context) {
    final art = version;
    final name = Text(
      game.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: ui.AppTextStyle.largeTitle
          .of(context, emphasized: true)
          .copyWith(
            color: ui.Colors.white,
            shadows: const [Shadow(blurRadius: 12, color: ui.Colors.black54)],
          ),
    );
    if (art == null || (art.logoFile == null && art.logoUrl.isEmpty)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(32, 72, 32, 30),
        child: Align(alignment: Alignment.bottomLeft, child: name),
      );
    }
    final alignment = switch (art.logoPosition) {
      'TopLeft' => Alignment.topLeft,
      'TopRight' => Alignment.topRight,
      'TopCenter' => Alignment.topCenter,
      'Center' || 'CenterCenter' => Alignment.center,
      'CenterLeft' => Alignment.centerLeft,
      'CenterRight' => Alignment.centerRight,
      'BottomRight' => Alignment.bottomRight,
      'BottomCenter' => Alignment.bottomCenter,
      _ => Alignment.bottomLeft,
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(
        28,
        alignment.y < 0 ? ui.pageToolbarHeight : 26,
        28,
        24,
      ),
      child: FractionallySizedBox(
        alignment: alignment,
        widthFactor: art.logoWidth,
        heightFactor: art.logoHeight,
        child: Semantics(
          label: game.name,
          image: true,
          child: flapp.AppImage(
            key: const ValueKey('library-game-logo'),
            url: art.logoUrl,
            file: art.logoFile == null ? null : File(art.logoFile!),
            fit: BoxFit.contain,
            alignment: alignment,
            placeholder: const SizedBox.shrink(),
            errorBuilder: (_, _, _) => Align(alignment: alignment, child: name),
          ),
        ),
      ),
    );
  }
}

class _GameActions extends StatelessWidget {
  const _GameActions({
    required this.game,
    required this.play,
    required this.compact,
  });

  final GameEntry game;
  final Widget play;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    final metrics = [
      (
        flapp.AppGlyphs.recentPlay,
        labels.lastPlayed,
        game.lastPlayed?.toLocal().toString().split(' ').first ??
            labels.notRecorded,
      ),
      (
        flapp.AppGlyphs.clock,
        labels.playtime,
        formatGamePlaytime(labels, game.playtimeMinutes),
      ),
      if (game.sizeOnDisk > 0)
        (
          flapp.AppGlyphs.drive,
          labels.diskSpace,
          formatStorageBytes(game.sizeOnDisk),
        ),
    ];
    final stats = Row(
      spacing: 8,
      children: [
        for (final (icon, title, value) in metrics)
          Expanded(
            child: Row(
              spacing: 10,
              children: [
                if (!compact)
                  ui.GlyphIcon(icon, color: colors.primary, size: 22),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ui.AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colors.onSurfaceVariant),
                      ),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ui.AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: colors.onSurface)
                            .toTabular,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [play, stats],
      );
    }
    return Row(
      spacing: 36,
      children: [
        play,
        Expanded(child: stats),
      ],
    );
  }
}

class _GameTabs extends StatelessWidget {
  const _GameTabs({required this.selected, required this.select});
  final LibraryGameTab selected;
  final ValueChanged<LibraryGameTab> select;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final tabs = [
      (
        LibraryGameTab.overview,
        flapp.AppGlyphs.dashboard,
        labels.gameLocalOverview,
      ),
      (LibraryGameTab.builds, flapp.AppGlyphs.branch, labels.gameLocalVersions),
      (LibraryGameTab.depots, flapp.AppGlyphs.layers, labels.gameLocalDepots),
      (LibraryGameTab.dlc, flapp.AppGlyphs.puzzle, labels.storeDlcLabel),
      (
        LibraryGameTab.information,
        flapp.AppGlyphs.info,
        labels.gameLocalApplication,
      ),
      (LibraryGameTab.artwork, flapp.AppGlyphs.photos, labels.gameArtwork),
    ];
    return GameDetailTabs(
      key: const ValueKey('library-game-tabs'),
      tabs: tabs,
      selected: selected,
      onChanged: select,
    );
  }
}
