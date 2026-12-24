import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../l10n/localization.dart';
import 'game_versions.dart';

class GameArtwork extends StatelessWidget {
  const GameArtwork({super.key, required this.version});

  final SteamGameVersion version;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final items = [
      if (version.portraitUrl.isNotEmpty)
        (version.portraitUrl, labels.gameArtworkPortrait, 2 / 3),
      if (version.heroUrl.isNotEmpty)
        (version.heroUrl, labels.gameArtworkHero, 3840 / 1240),
      if (version.headerUrl.isNotEmpty)
        (version.headerUrl, labels.gameArtworkHeader, 920 / 430),
      if (version.logoUrl.isNotEmpty)
        (version.logoUrl, labels.gameArtworkLogo, 16 / 9),
    ];
    final urls = [for (final item in items) item.$1];
    Widget image(int index) {
      final (url, name, _) = items[index];
      final isLogo = url == version.logoUrl;
      return Semantics(
        label: name,
        button: true,
        child: ui.PressSurface(
          fill: const Color(0xff1b2635),
          shape: ui.AppShape.md,
          clipsChild: true,
          childFills: true,
          onPressed: () =>
              flapp.showImagePreview(context, urls: urls, initialIndex: index),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: isLogo
                    ? const EdgeInsets.fromLTRB(20, 14, 20, 32)
                    : EdgeInsets.zero,
                child: flapp.AppImage(
                  url: url,
                  fit: isLogo ? BoxFit.contain : BoxFit.cover,
                  placeholder: const SizedBox.shrink(),
                ),
              ),
              Positioned(
                left: 12,
                bottom: 10,
                child: DecoratedBox(
                  decoration: const ShapeDecoration(
                    color: Color(0xaa12171c),
                    shape: ui.AppShape.sm,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Text(
                      name,
                      style: ui.AppTextStyle.caption1
                          .of(context, emphasized: true)
                          .copyWith(color: ui.Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 16.0;
        final width = constraints.maxWidth;
        if (items.length == 4 && width >= 610) {
          final portrait = (width - gap) * .28;
          return SizedBox(
            height: portrait * 1.5,
            child: Row(
              spacing: gap,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: portrait, child: image(0)),
                Expanded(
                  child: Column(
                    spacing: gap,
                    children: [
                      AspectRatio(aspectRatio: items[1].$3, child: image(1)),
                      Expanded(
                        child: Row(
                          spacing: gap,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: image(2)),
                            Expanded(child: image(3)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (index, item) in items.indexed)
              SizedBox(
                width: item.$1 == version.heroUrl
                    ? width
                    : ((width - gap) / 2).clamp(0, 420),
                child: AspectRatio(aspectRatio: item.$3, child: image(index)),
              ),
          ],
        );
      },
    );
  }
}
