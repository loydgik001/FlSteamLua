import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/presentation/game_detail_widgets.dart';
import '../../l10n/localization.dart';
import 'store_illustration.dart';
import 'store_service.dart';

class StoreInfo extends StatelessWidget {
  const StoreInfo({
    super.key,
    required this.store,
    required this.details,
    required this.open,
  });

  final StoreService store;
  final StoreGameDetails details;
  final ValueChanged<Uri> open;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final features = {
      ...details.categories,
      if (details.controllerSupport case final support?)
        switch (support) {
          'full' => labels.storeFullController,
          'partial' => labels.storePartialController,
          _ => support,
        },
    };
    final primary = [
      if (details.contentBlocks.isNotEmpty)
        GameSection(labels.aboutThisGame, child: _article(context)),
      if (details.reviews.isNotEmpty)
        GameSection(labels.storeReviews, child: _quotes(context)),
    ];
    final secondary = [
      if (details.developers.isNotEmpty ||
          details.publishers.isNotEmpty ||
          details.releaseDate.isNotEmpty ||
          details.platforms.isNotEmpty ||
          details.website != null ||
          details.supportUrl != null ||
          details.supportEmail.isNotEmpty ||
          details.metacriticScore != null ||
          details.recommendations != null)
        _credits(context),
      if (details.achievements.isNotEmpty || details.achievementCount > 0)
        GameSection(
          labels.storeAchievementCount(
            details.achievementCount > 0
                ? details.achievementCount
                : details.achievements.length,
          ),
          child: _achievements(context),
        ),
      if (features.isNotEmpty)
        GameSection(
          labels.storeFeatures,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in features) flapp.DashboardChip(label: name),
            ],
          ),
        ),
    ];
    Widget column(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 28,
      children: children,
    );
    if (primary.isEmpty || secondary.isEmpty) {
      return column([...primary, ...secondary]);
    }
    return GameColumns(main: column(primary), side: column(secondary));
  }

  Widget _credits(BuildContext context) {
    final labels = context.l10n;
    final colors = ui.Theme.of(context).colorScheme;
    final credits = [
      if (details.developers.isNotEmpty)
        (labels.developer, details.developers.join(' · ')),
      if (details.publishers.isNotEmpty)
        (labels.storePublisher, details.publishers.join(' · ')),
      if (details.releaseDate.isNotEmpty)
        (labels.released, details.releaseDate),
      if (details.platforms.isNotEmpty)
        (labels.platformLabel, details.platforms.join(' · ')),
    ];
    final external = [
      if (details.website case final uri?) (labels.storeWebsite, uri),
      if (details.supportUrl case final uri?) (labels.storeSupportWebsite, uri),
    ];
    return ui.Card(
      inert: true,
      padding: const EdgeInsets.all(20),
      radius: ui.AppCorner.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          if (details.metacriticScore != null ||
              details.recommendations != null)
            Wrap(
              spacing: 18,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (details.metacriticScore case final score?)
                  ui.Card(
                    onPressed: details.metacriticUrl == null
                        ? null
                        : () => open(details.metacriticUrl!),
                    inert: details.metacriticUrl == null,
                    fill: score >= 75
                        ? colors.successContainer
                        : colors.secondaryContainer,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 7,
                      children: [
                        Text(
                          '$score',
                          style: ui.AppTextStyle.title2
                              .of(context, emphasized: true)
                              .copyWith(
                                color: score >= 75
                                    ? colors.onSuccessContainer
                                    : colors.onSecondaryContainer,
                              ),
                        ),
                        Text(
                          labels.storeMetacritic,
                          style: ui.AppTextStyle.footnote
                              .of(context, emphasized: true)
                              .copyWith(
                                color: score >= 75
                                    ? colors.onSuccessContainer
                                    : colors.onSecondaryContainer,
                              ),
                        ),
                      ],
                    ),
                  ),
                if (details.recommendations case final count?)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 10,
                    children: [
                      ui.GlyphIcon(
                        flapp.AppGlyphs.star,
                        fill: 1,
                        size: 24,
                        color: colors.primary,
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            NumberFormat.decimalPattern().format(count),
                            style: ui.AppTextStyle.title3
                                .of(context, emphasized: true)
                                .copyWith(color: colors.onSurface),
                          ),
                          Text(
                            labels.storeRecommendations,
                            style: ui.AppTextStyle.caption1.of(context),
                          ),
                        ],
                      ),
                    ],
                  ),
              ],
            ),
          if (credits.isNotEmpty)
            ui.SelectionArea(
              child: Column(
                spacing: 10,
                children: [
                  for (final (key, value) in credits)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 14,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            key,
                            style: ui.AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: colors.onSurfaceVariant),
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: Text(
                            value,
                            style: ui.AppTextStyle.footnote
                                .of(context, emphasized: true)
                                .copyWith(color: colors.onSurface),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          if (external.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, uri) in external)
                  ui.OutlinedButton.icon(
                    onPressed: () => open(uri),
                    icon: const ui.GlyphIcon(
                      flapp.AppGlyphs.openExternal,
                      size: 15,
                    ),
                    label: Text(label),
                  ),
              ],
            ),
          if (details.supportEmail.isNotEmpty)
            ui.SelectionArea(
              child: Row(
                spacing: 10,
                children: [
                  Text(
                    labels.storeSupportEmail,
                    style: ui.AppTextStyle.footnote.of(context),
                  ),
                  Expanded(
                    child: Text(
                      details.supportEmail,
                      style: ui.AppTextStyle.footnote.of(
                        context,
                        emphasized: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _article(BuildContext context) => ui.SelectionArea(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        for (final block in details.contentBlocks)
          switch (block) {
            StoreParagraph(:final text, :final heading) => Text(
              text,
              style: heading
                  ? ui.AppTextStyle.headline.of(context)
                  : ui.AppTextStyle.callout.of(context).copyWith(height: 1.65),
            ),
            StoreIllustration() => StoreFigure(
              key: ValueKey(block.url),
              store: store,
              figure: block,
            ),
          },
      ],
    ),
  );

  Widget _quotes(BuildContext context) {
    final colors = ui.Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        for (final review in details.reviews)
          Container(
            decoration: BoxDecoration(
              border: BorderDirectional(
                start: BorderSide(width: 3, color: colors.primary),
              ),
            ),
            padding: const EdgeInsetsDirectional.only(
              start: 18,
              top: 4,
              bottom: 4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  review.quote,
                  style: ui.AppTextStyle.headline
                      .of(context)
                      .copyWith(height: 1.45),
                ),
                if (review.credit.isNotEmpty)
                  Text(
                    review.credit,
                    style: ui.AppTextStyle.footnote
                        .of(context, emphasized: true)
                        .copyWith(color: colors.primary),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _achievements(BuildContext context) {
    final highlights = details.achievements;
    final uri = Uri.https(
      'steamcommunity.com',
      '/stats/${details.appId}/achievements/',
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in highlights)
          ui.Tooltip(
            message: item.name,
            child: Semantics(
              label: item.name,
              child: ui.PressRegion(
                onTap: () => open(uri),
                overlay: ui.PressRegion.pressOverlay,
                shape: ui.AppShape.sm,
                child: flapp.AppImage(
                  url: item.icon,
                  width: 54,
                  height: 54,
                  borderRadius: ui.AppRadius.sm,
                  placeholderGlyph: flapp.AppGlyphs.star,
                ),
              ),
            ),
          ),
        if (highlights.length < details.achievementCount)
          ui.Card(
            radius: ui.AppCorner.sm,
            onPressed: () => open(uri),
            child: SizedBox.square(
              dimension: 54,
              child: Center(
                child: Text(
                  '+${details.achievementCount - highlights.length}',
                  style: ui.AppTextStyle.footnote.of(context, emphasized: true),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class StoreCompatibility extends StatelessWidget {
  const StoreCompatibility(this.details, {super.key});
  final StoreGameDetails details;

  @override
  Widget build(BuildContext context) {
    final requirements = details.requirements.isEmpty
        ? null
        : _SystemRequirements(details.requirements);
    final languages = details.supportedLanguages.isEmpty
        ? null
        : GameLanguages(
            languages: [
              for (final lang in details.supportedLanguages) lang.name,
            ],
            audio: {
              for (final lang in details.supportedLanguages)
                if (lang.fullAudio) lang.name,
            },
          );
    if (requirements == null) return languages!;
    if (languages == null) return requirements;
    return GameColumns(main: requirements, side: languages);
  }
}

class StoreNotices extends StatelessWidget {
  const StoreNotices(this.details, {super.key});
  final StoreGameDetails details;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final notices = [
      if (details.contentNotes.isNotEmpty)
        (labels.storeContentNotes, details.contentNotes),
      if (details.drmNotice.isNotEmpty) (labels.storeDrm, details.drmNotice),
      if (details.extUserAccountNotice.isNotEmpty)
        (labels.storeThirdPartyAccount, details.extUserAccountNotice),
      if (details.legalNotice.isNotEmpty)
        (labels.storeLegalNotice, details.legalNotice),
    ];
    if (notices.isEmpty) return _ratings(context);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 24,
      children: [
        for (final (title, text) in notices)
          GameSection(
            title,
            child: flapp.ExpandableText(
              text: text,
              expandLabel: labels.showMore,
              collapseLabel: labels.showLess,
              collapsedLines: 8,
              style: ui.AppTextStyle.subheadline
                  .of(context)
                  .copyWith(height: 1.6),
            ),
          ),
      ],
    );
    if (details.ratings.isEmpty && details.requiredAge == 0) return body;
    return GameColumns(main: body, side: _ratings(context));
  }

  Widget _ratings(BuildContext context) => GameSection(
    context.l10n.storeRatings,
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (details.requiredAge > 0)
          ui.MetaChip(
            label: context.l10n.storeRequiredAge(details.requiredAge),
          ),
        for (final entry in details.ratings.entries)
          ui.Card(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            radius: ui.AppCorner.sm,
            inert: true,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${entry.key.toUpperCase().replaceAll('_', ' ')}  ',
                    style: ui.AppTextStyle.caption1.of(
                      context,
                      emphasized: true,
                    ),
                  ),
                  TextSpan(
                    text: entry.value,
                    style: ui.AppTextStyle.footnote.of(context),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class _SystemRequirements extends StatefulWidget {
  const _SystemRequirements(this.platforms);
  final List<StoreRequirements> platforms;

  @override
  State<_SystemRequirements> createState() => _SystemRequirementsState();
}

class _SystemRequirementsState extends State<_SystemRequirements> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    final platform = widget.platforms[_index];
    final colors = ui.Theme.of(context).colorScheme;
    final options = [
      if (platform.minimum.isNotEmpty) (labels.storeMinimum, platform.minimum),
      if (platform.recommended.isNotEmpty)
        (labels.storeRecommended, platform.recommended),
    ];
    return GameSection(
      labels.storeSystemRequirements,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          if (widget.platforms.length > 1)
            ui.SegmentedControl<int>(
              segments: [
                for (final (i, p) in widget.platforms.indexed) (i, p.platform),
              ],
              value: _index,
              onChanged: (index) => setState(() => _index = index),
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              final doubleColumn =
                  options.length > 1 && constraints.maxWidth >= 550;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final (title, spec) in options)
                    SizedBox(
                      width: doubleColumn
                          ? (constraints.maxWidth - 16) / 2
                          : constraints.maxWidth,
                      child: ui.Card(
                        padding: const EdgeInsets.all(18),
                        inert: true,
                        child: ui.SelectionArea(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 12,
                            children: [
                              Row(
                                spacing: 8,
                                children: [
                                  ui.GlyphIcon(
                                    flapp.AppGlyphs.cpu,
                                    size: 20,
                                    color: colors.primary,
                                  ),
                                  Expanded(
                                    child: Text(
                                      title,
                                      style: ui.AppTextStyle.headline
                                          .of(context)
                                          .copyWith(color: colors.onSurface),
                                    ),
                                  ),
                                  Text(
                                    platform.platform,
                                    style: ui.AppTextStyle.caption1.of(context),
                                  ),
                                ],
                              ),
                              for (final line in spec.split('\n'))
                                _line(context, line),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, String line) {
    final split = line.indexOf(RegExp('[:：]'));
    final colors = ui.Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        if (split > 0)
          Text(
            line.substring(0, split),
            style: ui.AppTextStyle.caption1
                .of(context)
                .copyWith(color: colors.onSurfaceVariant),
          ),
        Text(
          split <= 0 ? line : line.substring(split + 1).trim(),
          style: ui.AppTextStyle.footnote
              .of(context)
              .copyWith(color: colors.onSurface),
        ),
      ],
    );
  }
}
