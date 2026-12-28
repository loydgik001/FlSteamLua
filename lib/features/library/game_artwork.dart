import 'dart:io';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../l10n/localization.dart';
import 'game_versions.dart';

enum _ArtworkKind { portrait, hero, header, logo }

class GameArtwork extends StatelessWidget {
  const GameArtwork({super.key, required this.version});

  final SteamGameVersion version;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final items = [
      if (version.portraitFile != null || version.portraitUrl.isNotEmpty)
        (
          kind: _ArtworkKind.portrait,
          url: version.portraitUrl,
          label: labels.gameArtworkPortrait,
          ratio: 2 / 3,
          file: version.portraitFile,
        ),
      if (version.heroFile != null || version.heroUrl.isNotEmpty)
        (
          kind: _ArtworkKind.hero,
          url: version.heroUrl,
          label: labels.gameArtworkHero,
          ratio: 3840 / 1240,
          file: version.heroFile,
        ),
      if (version.headerFile != null || version.headerUrl.isNotEmpty)
        (
          kind: _ArtworkKind.header,
          url: version.headerUrl,
          label: labels.gameArtworkHeader,
          ratio: 920 / 430,
          file: version.headerFile,
        ),
      if (version.logoFile != null || version.logoUrl.isNotEmpty)
        (
          kind: _ArtworkKind.logo,
          url: version.logoUrl,
          label: labels.gameArtworkLogo,
          ratio: 16 / 9,
          file: version.logoFile,
        ),
    ];
    final urls = [for (final item in items) item.url];
    final providers = <ImageProvider<Object>>[
      for (final item in items)
        if (item.file case final file?)
          FileImage(File(file))
        else
          NetworkImage(item.url),
    ];
    Widget image(int index) {
      final item = items[index];
      final isLogo = item.kind == _ArtworkKind.logo;
      return Semantics(
        label: item.label,
        button: true,
        child: ui.PressSurface(
          fill: const Color(0xff1b2635),
          shape: ui.AppShape.md,
          clipsChild: true,
          childFills: true,
          onPressed: () => flapp.showImagePreview(
            context,
            urls: urls,
            providers: providers,
            initialIndex: index,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: isLogo
                    ? const EdgeInsets.fromLTRB(20, 14, 20, 32)
                    : EdgeInsets.zero,
                child: flapp.AppImage(
                  url: item.url,
                  provider: providers[index],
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
                      item.label,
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
                      AspectRatio(aspectRatio: items[1].ratio, child: image(1)),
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
                width: item.kind == _ArtworkKind.hero
                    ? width
                    : ((width - gap) / 2).clamp(0, 420),
                child: AspectRatio(
                  aspectRatio: item.ratio,
                  child: image(index),
                ),
              ),
          ],
        );
      },
    );
  }
}
