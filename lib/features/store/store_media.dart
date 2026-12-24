import 'dart:math' as math;

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../l10n/localization.dart';
import 'store_models.dart';
import 'store_screenshot.dart';
import 'store_video_player.dart';

class StoreMedia extends StatefulWidget {
  const StoreMedia({super.key, required this.details});

  final StoreGameDetails details;

  @override
  State<StoreMedia> createState() => _StoreMediaState();
}

class _StoreMediaState extends State<StoreMedia> {
  final _strip = ScrollController();
  int _selected = 0;
  StoreGameDetails get _details => widget.details;
  int get _videoCount => _details.movies.length;
  int get _count => _videoCount + _details.screenshots.length;

  @override
  void dispose() {
    _strip.dispose();
    super.dispose();
  }

  String _poster(int index) {
    if (index >= _videoCount) return _details.screenshots[index - _videoCount];
    final thumbnail = _details.movies[index].thumbnail;
    return thumbnail.isNotEmpty ? thumbnail : _details.headerImage;
  }

  void _select(int index, double stride) {
    setState(() => _selected = index);
    final position = _strip.position;
    final offset = ((index + .5) * stride - position.viewportDimension / 2)
        .clamp(0.0, position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _strip.jumpTo(offset);
    } else {
      _strip.animateTo(
        offset,
        duration: ui.midDuration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final video = _selected < _videoCount ? _details.movies[_selected] : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: video == null
              ? StoreScreenshot(
                  url: _poster(_selected),
                  onTap: () => showStoreScreenshotPreview(
                    context,
                    urls: _details.screenshots,
                    initialIndex: _selected - _videoCount,
                  ),
                )
              : Semantics(
                  label: l10n.storePlayTrailer,
                  button: true,
                  child: ui.PressSurface(
                    fill: ui.Colors.black,
                    shape: ui.AppShape.md,
                    clipsChild: true,
                    childFills: true,
                    onPressed: () =>
                        playStoreTrailer(context, _details.movies, _selected),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        flapp.AppImage(url: _poster(_selected)),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0, .65, 1],
                              colors: [
                                Color(0x12000000),
                                Color(0x0a000000),
                                Color(0xd0000000),
                              ],
                            ),
                          ),
                        ),
                        Center(child: _playIcon(62)),
                        Positioned(
                          left: 20,
                          right: 20,
                          bottom: 16,
                          child: Text(
                            video.name.isEmpty ? l10n.storeTrailer : video.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: ui.AppTextStyle.headline
                                .of(context)
                                .copyWith(color: ui.Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
        if (_count > 1)
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 8.0;
              const arrows = 88.0;
              final available = constraints.maxWidth - arrows;
              final visible = math.max(2, (available / 100).floor());
              final width = math.min(
                138.0,
                (available - (visible - 1) * gap) / visible,
              );
              final stride = width + gap;
              return Row(
                spacing: 4,
                children: [
                  ui.IconButton(
                    tooltip: l10n.storeMediaPrevious,
                    icon: const ui.GlyphIcon(
                      flapp.AppGlyphs.chevronBack,
                      size: 20,
                    ),
                    onPressed: () => _select((_selected - 1) % _count, stride),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: width * 9 / 16,
                      child: ListView.separated(
                        controller: _strip,
                        scrollDirection: Axis.horizontal,
                        itemCount: _count,
                        separatorBuilder: (_, _) => const SizedBox(width: gap),
                        itemBuilder: (context, index) {
                          final movie = index < _videoCount
                              ? _details.movies[index]
                              : null;
                          final selected = _selected == index;
                          return Semantics(
                            button: true,
                            selected: selected,
                            label: movie == null
                                ? l10n.screenshots
                                : movie.name.isEmpty
                                ? l10n.storeTrailer
                                : movie.name,
                            child: ui.PressSurface(
                              fill: ui.Colors.transparent,
                              shape: ui.AppShape.sm,
                              clipsChild: true,
                              childFills: true,
                              onPressed: () {
                                _select(index, stride);
                                if (movie != null) {
                                  playStoreTrailer(
                                    context,
                                    _details.movies,
                                    index,
                                  );
                                }
                              },
                              child: SizedBox(
                                width: width,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    flapp.AppImage(url: _poster(index)),
                                    if (!selected)
                                      const ColoredBox(
                                        color: Color(0x44000000),
                                      ),
                                    if (movie != null)
                                      Center(child: _playIcon(28)),
                                    if (selected)
                                      DecoratedBox(
                                        decoration: ShapeDecoration(
                                          shape: ui.AppShape.sm.copyWith(
                                            side: BorderSide(
                                              color: ui.Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                              width: 3,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  ui.IconButton(
                    tooltip: l10n.storeMediaNext,
                    icon: const ui.GlyphIcon(
                      flapp.AppGlyphs.chevronForward,
                      size: 20,
                    ),
                    onPressed: () => _select((_selected + 1) % _count, stride),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }

  static Widget _playIcon(double size) => Container(
    width: size,
    height: size,
    decoration: const ShapeDecoration(
      shape: CircleBorder(side: BorderSide(color: Color(0xafffffff))),
      color: Color(0x99000000),
    ),
    alignment: Alignment.center,
    child: ui.GlyphIcon(
      flapp.AppGlyphs.playPause(0),
      fill: 1,
      size: size * .52,
      color: ui.Colors.white,
    ),
  );
}
