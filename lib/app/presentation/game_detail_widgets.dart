import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../l10n/localization.dart';

class GameDetailTabs<T> extends StatelessWidget {
  const GameDetailTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onChanged,
  });

  static const height =
      ui.viewSwitcherHeight + 2 * ui.segmentedControlOverhangY;

  final List<(T, ui.Glyph, String)> tabs;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        vertical: ui.segmentedControlOverhangY,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showIcons =
              constraints.maxWidth / tabs.length >=
              132 * MediaQuery.textScalerOf(context).scale(1);
          return ui.ConnectedButtonGroup(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, (tab, icon, label)) in tabs.indexed)
                Expanded(
                  child: ui.ConnectedButton(
                    key: ValueKey(tab),
                    selected: selected == tab,
                    first: index == 0,
                    last: index == tabs.length - 1,
                    outer: ui.viewSwitcherHeight / 2,
                    inner: ui.AppCorner.sm,
                    background: ui.Colors.transparent,
                    semanticLabel: label,
                    onTap: () {
                      if (selected != tab) onChanged(tab);
                    },
                    builder: (color) => Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 8,
                            children: [
                              if (showIcons)
                                ui.GlyphIcon(icon, size: 18, color: color),
                              Text(
                                label,
                                style: ui.AppTextStyle.subheadline
                                    .of(context, emphasized: selected == tab)
                                    .copyWith(color: color),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

/// Keeps game media and its sidebar in the same reading order at narrow widths.
class GameColumns extends StatelessWidget {
  const GameColumns({super.key, required this.main, required this.side});

  final Widget main;
  final Widget side;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      if (constraints.maxWidth < 810 * scale) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 26,
          children: [main, side],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 26,
        children: [
          Expanded(flex: 17, child: main),
          Expanded(flex: 10, child: side),
        ],
      );
    },
  );
}

class GameSection extends StatelessWidget {
  const GameSection(
    this.title, {
    super.key,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: Text(
              title,
              style: ui.AppTextStyle.title3.of(context, emphasized: true),
            ),
          ),
          ?trailing,
        ],
      ),
      child,
    ],
  );
}

class GameLanguages extends StatefulWidget {
  const GameLanguages({
    super.key,
    required this.languages,
    required this.audio,
    this.subtitles,
  });

  final List<String> languages;
  final Set<String> audio;
  final Set<String>? subtitles;

  @override
  State<GameLanguages> createState() => _GameLanguagesState();
}

class _GameLanguagesState extends State<GameLanguages> {
  static const _preview = 6;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final colors = ui.Theme.of(context).colorScheme;
    final labels = context.l10n;
    final headings = [
      if (widget.subtitles != null) labels.libraryInterface,
      labels.libraryFullAudio,
      if (widget.subtitles != null) labels.librarySubtitles,
    ];
    final languages = {
      ...widget.languages,
      ...widget.audio,
      ...?widget.subtitles,
    };
    final headingStyle = ui.AppTextStyle.caption1
        .of(context, emphasized: true)
        .copyWith(color: colors.onSurfaceVariant);
    final supported = widget.languages.toSet();
    return GameSection(
      labels.supportedLanguages,
      child: ui.Card(
        inert: true,
        radius: ui.AppCorner.md,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(labels.storeLanguageName, style: headingStyle),
                ),
                for (final label in headings)
                  Expanded(
                    child: Text(
                      label,
                      style: headingStyle,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            for (final language in _all ? languages : languages.take(_preview))
              Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: colors.outlineVariant.withValues(alpha: .55),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        language,
                        style: ui.AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colors.onSurface),
                      ),
                    ),
                    for (final has in [
                      if (widget.subtitles != null)
                        supported.contains(language),
                      widget.audio.contains(language),
                      if (widget.subtitles case final subs?)
                        subs.contains(language),
                    ])
                      Expanded(
                        child: Semantics(
                          checked: has,
                          child: ui.GlyphIcon(
                            has
                                ? flapp.AppGlyphs.check
                                : flapp.AppGlyphs.remove,
                            color: has
                                ? flapp.DashboardColors.of(context).ok
                                : colors.outlineVariant,
                            size: 16,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (languages.length > _preview)
              ui.TextButton.icon(
                onPressed: () => setState(() => _all = !_all),
                icon: ui.GlyphIcon(
                  _all
                      ? flapp.AppGlyphs.chevronUp
                      : flapp.AppGlyphs.chevronDown,
                  size: 16,
                ),
                label: Text(
                  _all
                      ? labels.showLess
                      : '${labels.showMore} · ${languages.length}',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
