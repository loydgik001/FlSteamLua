import 'dart:io';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/presentation/game_detail_widgets.dart';
import '../../core/storage_manager.dart';
import '../../l10n/localization.dart';
import 'game_versions.dart';

class LibraryAppInfo extends StatelessWidget {
  const LibraryAppInfo({super.key, required this.version});

  final SteamGameVersion version;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    final aliases = version.localizedNames.entries.where(
      (entry) => entry.value != version.info.name,
    );
    final hasLanguages =
        version.languages.isNotEmpty ||
        version.audioLanguages.isNotEmpty ||
        version.subtitleLanguages.isNotEmpty;
    final secondary = [
      if (version.reviewPercentage != null ||
          version.metacritic != null ||
          version.deckRating != null)
        _compatibility(context),
      if (hasLanguages)
        GameLanguages(
          languages: version.languages
              .map(labels.librarySteamLanguage)
              .toList(),
          audio: version.audioLanguages
              .map(labels.librarySteamLanguage)
              .toSet(),
          subtitles: version.subtitleLanguages
              .map(labels.librarySteamLanguage)
              .toSet(),
        ),
      if (aliases.isNotEmpty)
        GameSection(
          labels.libraryLocalizedNames,
          child: Wrap(
            spacing: 10,
            runSpacing: 12,
            children: [
              for (final entry in aliases)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      labels.librarySteamLanguage(entry.key),
                      style: ui.AppTextStyle.caption1
                          .of(context)
                          .copyWith(color: colors.onSurfaceVariant),
                    ),
                    Text(
                      entry.value,
                      style: ui.AppTextStyle.subheadline.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
    ];
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 26,
      children: [
        _identity(context),
        if (version.launches.isNotEmpty)
          GameSection(labels.libraryLaunchOptions, child: _launches(context)),
        if (version.cloudQuota != null ||
            version.cloudMaxFiles != null ||
            version.cloudPaths.isNotEmpty)
          GameSection(labels.libraryCloudSettings, child: _cloud(context)),
      ],
    );
    if (secondary.isEmpty) return main;
    return GameColumns(
      main: main,
      side: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 26,
        children: secondary,
      ),
    );
  }

  Widget _identity(BuildContext context) {
    final l10n = context.l10n;
    final tags = [
      if (version.type.isNotEmpty) version.type,
      if (version.releaseState.isNotEmpty)
        l10n.libraryReleaseState(version.releaseState),
      if (version.osList.isNotEmpty) ...version.osList.split(','),
      if (version.controller == 'full') l10n.storeFullController,
      if (version.controller == 'partial') l10n.storePartialController,
    ];
    return ui.Card(
      inert: true,
      radius: ui.AppCorner.lg,
      padding: const EdgeInsets.all(18),
      child: Column(
        spacing: 14,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (version.headerFile != null || version.headerUrl.isNotEmpty)
            AspectRatio(
              aspectRatio: 460 / 215,
              child: flapp.AppImage(
                url: version.headerUrl,
                file: version.headerFile == null
                    ? null
                    : File(version.headerFile!),
                borderRadius: ui.AppRadius.md,
                previewable: true,
              ),
            ),
          Text(
            version.info.name,
            style: ui.AppTextStyle.title2
                .of(context, emphasized: true)
                .copyWith(color: ui.Theme.of(context).colorScheme.onSurface),
          ),
          if (tags.isNotEmpty)
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final tag in tags) flapp.DashboardChip(label: tag),
              ],
            ),
          Wrap(
            spacing: 28,
            runSpacing: 14,
            children: [
              if (version.developers.isNotEmpty)
                _fact(context, l10n.developer, version.developers.join(' · ')),
              if (version.publishers.isNotEmpty)
                _fact(
                  context,
                  l10n.storePublisher,
                  version.publishers.join(' · '),
                ),
              if (version.releasedAt case final date?)
                _fact(
                  context,
                  l10n.released,
                  date.toLocal().toString().split(' ').first,
                ),
              if (version.installDir.isNotEmpty)
                _fact(context, l10n.gameDirectory, version.installDir),
            ],
          ),
        ],
      ),
    );
  }

  Widget _compatibility(BuildContext context) {
    final l10n = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    return ui.Card(
      inert: true,
      padding: const EdgeInsets.all(20),
      radius: ui.AppCorner.lg,
      child: Column(
        spacing: 16,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (label, value) in [
            if (version.reviewPercentage case final percentage?)
              (l10n.gameSteamReviews, percentage),
            if (version.metacritic case final score?)
              (l10n.storeMetacritic, score),
          ])
            Column(
              spacing: 8,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: ui.AppTextStyle.subheadline.of(context),
                      ),
                    ),
                    Text(
                      label == l10n.gameSteamReviews ? '$value%' : '$value',
                      style: ui.AppTextStyle.title2
                          .of(context, emphasized: true)
                          .copyWith(color: colors.onSurface)
                          .toTabular,
                    ),
                  ],
                ),
                ui.LinearProgressIndicator(value: value / 100, minHeight: 6),
              ],
            ),
          if (version.deckRating case final compatibility?)
            Row(
              spacing: 8,
              children: [
                const ui.GlyphIcon(flapp.AppGlyphs.gameStatus, size: 19),
                Expanded(
                  child: Text(
                    l10n.gameSteamDeck,
                    style: ui.AppTextStyle.subheadline.of(context),
                  ),
                ),
                Flexible(
                  child: flapp.DashboardChip(
                    label: l10n.gameDeckSupport(compatibility),
                    dot: true,
                    tone: compatibility == 'verified'
                        ? flapp.DashboardChipTone.ok
                        : flapp.DashboardChipTone.idle,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _launches(BuildContext context) => Column(
    spacing: 12,
    children: [
      for (final launch in version.launches)
        ui.Card(
          inert: true,
          padding: const EdgeInsets.all(18),
          radius: ui.AppCorner.md,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 9,
                runSpacing: 6,
                children: [
                  ui.GlyphIcon(
                    flapp.AppGlyphs.logs,
                    color: ui.Theme.of(context).colorScheme.primary,
                    size: 21,
                  ),
                  if (launch.description.isNotEmpty)
                    Text(
                      launch.description,
                      style: ui.AppTextStyle.headline.of(context),
                    ),
                  for (final part in [
                    launch.type,
                    launch.osList,
                    launch.osArch,
                  ])
                    if (part.isNotEmpty) flapp.DashboardChip(label: part),
                ],
              ),
              if (launch.executable.isNotEmpty || launch.arguments.isNotEmpty)
                ui.Surface(
                  shape: ui.AppShape.sm,
                  color: const Color(0xff19232e),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: ui.SelectionArea(
                      child: Text.rich(
                        TextSpan(
                          text: launch.executable,
                          style: ui.AppTextStyle.footnote
                              .of(context)
                              .copyWith(
                                fontFamily: 'JetBrainsMono',
                                color: ui.Colors.white,
                              ),
                          children: [
                            if (launch.arguments.isNotEmpty)
                              TextSpan(
                                text: '  ${launch.arguments}',
                                style: const TextStyle(
                                  color: Color(0xff90cbff),
                                ),
                              ),
                          ],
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

  Widget _cloud(BuildContext context) {
    final l10n = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    return ui.Card(
      inert: true,
      padding: const EdgeInsets.all(20),
      radius: ui.AppCorner.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 18,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 22,
            runSpacing: 10,
            children: [
              ui.GlyphIcon(
                flapp.AppGlyphs.cloudSync,
                size: 36,
                color: colors.primary,
              ),
              if (version.cloudQuota case final quota?)
                _fact(
                  context,
                  l10n.libraryCloudQuota,
                  formatStorageBytes(quota),
                ),
              if (version.cloudMaxFiles case final count?)
                _fact(context, l10n.libraryCloudMaxFiles, count.toString()),
            ],
          ),
          for (final path in version.cloudPaths) ...[
            const ui.Divider(),
            ui.SelectionArea(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  ui.GlyphIcon(
                    flapp.AppGlyphs.folder,
                    size: 19,
                    color: colors.primary,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        if (path.root.isNotEmpty)
                          Text(
                            l10n.libraryCloudRoot(path.root),
                            style: ui.AppTextStyle.footnote.of(
                              context,
                              emphasized: true,
                            ),
                          ),
                        if (path.path.isNotEmpty)
                          Text(
                            path.path,
                            style: ui.AppTextStyle.subheadline
                                .of(context)
                                .copyWith(color: colors.onSurface),
                          ),
                        Wrap(
                          spacing: 7,
                          runSpacing: 6,
                          children: [
                            if (path.pattern.isNotEmpty)
                              flapp.DashboardChip(label: path.pattern),
                            flapp.DashboardChip(
                              label: path.recursive
                                  ? l10n.libraryCloudRecursive
                                  : l10n.libraryCloudFlat,
                            ),
                            if (path.platforms.isNotEmpty)
                              flapp.DashboardChip(label: path.platforms),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fact(BuildContext context, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Text(label, style: ui.AppTextStyle.caption1.of(context)),
      Text(
        value,
        style: ui.AppTextStyle.subheadline
            .of(context, emphasized: true)
            .copyWith(color: ui.Theme.of(context).colorScheme.onSurface),
      ),
    ],
  );
}
