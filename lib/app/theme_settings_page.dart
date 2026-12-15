import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/async_setting.dart';
import '../core/settings_store.dart';
import '../core/system_appearance.dart';
import '../core/system_fonts.dart';
import '../features/preferences/settings_controller.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

const defaultThemeColors = <int>[
  0xff007aff,
  0xffcb30e0,
  0xffff2d55,
  0xffff383c,
  0xffff8d28,
  0xffffcc00,
  0xff34c759,
  0xff8e8e93,
];

class ThemeSettingsPage extends StatefulWidget {
  const ThemeSettingsPage({super.key, required this.settings});
  final SettingsStore settings;
  @override
  State<ThemeSettingsPage> createState() => _ThemeSettingsPageState();
}

class _ThemeSettingsPageState extends State<ThemeSettingsPage> {
  double? _scaleDraft;
  SettingsController get settings =>
      SettingsController.forStore(widget.settings);
  @override
  void initState() {
    super.initState();
    settings.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    settings.removeListener(_changed);
    super.dispose();
  }

  Future<void> _save(Future<Object?> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _set<T>(AsyncSetting<T> setting, T value) =>
      _save(() => setting.set(value));

  ui.ColorStyle get _colorStyle => switch (settings.colorStyle.value) {
    'tinted' => ui.ColorStyle.tinted,
    'soft' => ui.ColorStyle.soft,
    'monochrome' => ui.ColorStyle.monochrome,
    _ => ui.ColorStyle.vivid,
  };
  Brightness get _previewBrightness => switch (settings.theme.value) {
    'light' => Brightness.light,
    'dark' => Brightness.dark,
    _ => MediaQuery.platformBrightnessOf(context),
  };
  Color get _themeSeed => Color(
    settings.themeFollowSystem.value
        ? systemAccentColor()
        : settings.themeSeed.value,
  );
  ({ColorScheme colorScheme, Color seed}) _schemeFor(
    Brightness brightness, {
    bool? pureBlack,
    Color? seed,
  }) {
    final color = ui
        .seededColorScheme(
          seedColor: seed ?? _themeSeed,
          brightness: brightness,
          style: _colorStyle,
        )
        .toPureBlack(pureBlack ?? settings.pureBlack.value);
    return (colorScheme: color, seed: seed ?? _themeSeed);
  }

  List<int> get _themeColors => settings.themeColors.value.isEmpty
      ? defaultThemeColors
      : settings.themeColors.value;
  String? get _fontFamily =>
      settings.fontFamily.value.isEmpty ? null : settings.fontFamily.value;
  Future<void> _resetColors() async {
    final accepted = await ui.showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (context) => ui.AlertDialog(
          title: context.l10n.reset,
          destructive: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.reset),
            ),
          ],
          child: Text(context.l10n.resetTip),
        ),
      ),
    );
    if (accepted != true) return;
    await _save(
      () => Future.wait<Object?>([
        settings.themeColors.set(defaultThemeColors),
        settings.themeSeed.set(defaultThemeColor),
        settings.themeFollowSystem.set(true),
        settings.colorStyle.set('vivid'),
      ]),
    );
  }

  Future<void> _addColor() async {
    final color = await _showThemeSheet<int>(
      context,
      (context) => _CustomColorSheet(initialColor: _themeSeed),
    );
    if (color == null) return;
    final colors = [..._themeColors];
    if (!colors.contains(color)) colors.add(color);
    await _save(
      () => Future.wait<Object?>([
        settings.themeColors.set(colors),
        settings.themeSeed.set(color),
        settings.themeFollowSystem.set(false),
      ]),
    );
  }

  Future<void> _editColor(int color) async {
    final edited = await _showThemeSheet<int>(
      context,
      (context) => _CustomColorSheet(initialColor: Color(color)),
    );
    if (edited == null || edited == color) return;
    final colors = [..._themeColors];
    final index = colors.indexOf(color);
    if (index == -1) return;
    if (!colors.contains(edited)) {
      colors[index] = edited;
    } else {
      colors.removeAt(index);
    }
    await _save(
      () => Future.wait<Object?>([
        settings.themeColors.set(colors),
        if (settings.themeSeed.value == color &&
            !settings.themeFollowSystem.value)
          settings.themeSeed.set(edited),
      ]),
    );
  }

  Future<void> _deleteColor(int color) async {
    final accepted = await ui.showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (context) => ui.AlertDialog(
          title: context.l10n.delete,
          destructive: true,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.delete),
            ),
          ],
          child: Text(context.l10n.deleteColorTip),
        ),
      ),
    );
    if (accepted != true) return;
    final colors = [..._themeColors]..remove(color);
    await _save(
      () => Future.wait<Object?>([
        settings.themeColors.set(colors),
        if (settings.themeSeed.value == color &&
            !settings.themeFollowSystem.value)
          settings.themeFollowSystem.set(true),
      ]),
    );
  }

  Future<void> _chooseFont() async {
    final font = await _showThemeSheet<String?>(
      context,
      (context) => _FontFamilySheet(settings: settings),
    );
    if (font == null) return;
    await _set(settings.fontFamily, font);
  }

  @override
  Widget build(BuildContext context) {
    final preview = _schemeFor(_previewBrightness);
    final mode = settings.theme.value;
    final floating = settings.sidebarFloating.value;
    final liquidGlass = settings.liquidGlass.value != 'none';
    return flapp.AppScaffold(
      title: context.l10n.theme,
      backgroundColor: ui.SurfaceLevel.page.colorOf(context.colorScheme),
      body: ListView(
        padding: ui.Scrollbar.pageContentPadding(
          context,
          top: flapp.pageContentTopInset,
          bottom: 32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _ThemeLivePreview(
            key: const ValueKey('theme-preview'),
            colorScheme: preview.colorScheme,
            floatingBar: floating,
            liquidGlass: liquidGlass,
            sidebarBlur: settings.sidebarBlur.value,
            tabAnimation: settings.tabAnimation.value == 'slide'
                ? flapp.MiniTabAnimation.slide
                : flapp.MiniTabAnimation.fade,
          ),
          const SizedBox(height: 16),
          _themeModeItem(mode, floating, liquidGlass),
          const SizedBox(height: 16),
          _pureBlackItem(floating, liquidGlass),
          const SizedBox(height: 16),
          _primaryColorItem(),
          const SizedBox(height: 16),
          _navigationBarItem(floating, liquidGlass),
          const SizedBox(height: 16),
          _tabAnimationItem(floating, liquidGlass),
          const SizedBox(height: 16),
          _liquidGlassItem(),
          const SizedBox(height: 16),
          _sidebarBlurItem(),
          const SizedBox(height: 16),
          _taskPanelStyleItem(),
          const SizedBox(height: 16),
          _modalBackdropItem(),
          const SizedBox(height: 16),
          _liveActivitiesItem(),
          const SizedBox(height: 16),
          _fontFamilyItem(),
          const SizedBox(height: 16),
          _textScaleItem(),
        ],
      ),
    );
  }

  Widget _themeModeItem(String value, bool floating, bool liquidGlass) {
    final light = _schemeFor(Brightness.light).colorScheme;
    final dark = _schemeFor(Brightness.dark).colorScheme;
    return flapp.PreviewChoiceGroup<String>(
      info: ui.Info(label: context.l10n.themeMode, glyph: flapp.AppGlyphs.sun),
      value: value,
      keyBuilder: (value) => ValueKey('theme-mode-$value'),
      choices: [
        flapp.PreviewChoice(
          value: 'system',
          label: context.l10n.auto,
          pictogram: flapp.MiniScreenThumb(
            screen: flapp.MiniSplitScreen(
              light: _MiniScreen(
                colorScheme: light,
                floatingBar: floating,
                liquidGlass: liquidGlass,
              ),
              dark: _MiniScreen(
                colorScheme: dark,
                floatingBar: floating,
                liquidGlass: liquidGlass,
              ),
            ),
          ),
        ),
        flapp.PreviewChoice(
          value: 'light',
          label: context.l10n.light,
          pictogram: flapp.MiniScreenThumb(
            screen: _MiniScreen(
              colorScheme: light,
              floatingBar: floating,
              liquidGlass: liquidGlass,
            ),
          ),
        ),
        flapp.PreviewChoice(
          value: 'dark',
          label: context.l10n.dark,
          pictogram: flapp.MiniScreenThumb(
            screen: _MiniScreen(
              colorScheme: dark,
              floatingBar: floating,
              liquidGlass: liquidGlass,
            ),
          ),
        ),
      ],
      onChanged: (value) => _set(settings.theme, value),
    );
  }

  Widget _pureBlackItem(bool floating, bool liquidGlass) {
    Widget preview(bool pureBlack) => flapp.MiniScreenThumb(
      screen: _MiniScreen(
        colorScheme: _schemeFor(
          Brightness.dark,
          pureBlack: pureBlack,
        ).colorScheme,
        floatingBar: floating,
        liquidGlass: liquidGlass,
      ),
    );
    return flapp.PreviewChoiceGroup<bool>(
      info: ui.Info(
        label: context.l10n.pureBlackMode,
        glyph: flapp.AppGlyphs.pureBlack,
      ),
      value: settings.pureBlack.value,
      keyBuilder: (value) =>
          ValueKey(value ? 'theme-pure-black' : 'theme-pure-black-standard'),
      choices: [
        flapp.PreviewChoice(
          value: false,
          label: context.l10n.standard,
          pictogram: preview(false),
        ),
        flapp.PreviewChoice(
          value: true,
          label: context.l10n.pureBlack,
          pictogram: preview(true),
        ),
      ],
      onChanged: (value) => _set(settings.pureBlack, value),
    );
  }

  Widget _primaryColorItem() {
    final colors = _themeColors;
    final followSystem = settings.themeFollowSystem.value;
    final isDefault =
        followSystem &&
        _sameColors(colors, defaultThemeColors) &&
        _colorStyle == ui.ColorStyle.vivid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ui.InfoHeader(
          info: ui.Info(
            label: context.l10n.themeColor,
            glyph: flapp.AppGlyphs.palette,
          ),
          actions: [
            if (!isDefault)
              ui.IconButton(
                tooltip: context.l10n.reset,
                onPressed: _resetColors,
                icon: const ui.GlyphIcon(flapp.AppGlyphs.reset, size: 20),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              ThemeColorSwatches(
                colors: colors,
                selected: followSystem ? null : settings.themeSeed.value,
                systemColor: Color(systemAccentColor()),
                onSelect: (color) => _save(
                  () => Future.wait<Object?>([
                    settings.themeFollowSystem.set(color == null),
                    settings.themeSeed.set(color ?? defaultThemeColor),
                  ]),
                ),
                onEdit: _editColor,
                onDelete: _deleteColor,
                onAdd: _addColor,
              ),
              ui.generateGroup([
                flapp.ListItem<ui.ColorStyle>.options(
                  key: const ValueKey('theme-color-style'),
                  title: Text(context.l10n.colorStyle),
                  options: ui.ColorStyle.values,
                  value: _colorStyle,
                  textBuilder: _colorStyleLabel,
                  onChanged: (style) => _set(settings.colorStyle, style.name),
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  Widget _navigationBarItem(bool floating, bool liquidGlass) {
    final scheme = _schemeFor(_previewBrightness).colorScheme;
    Widget preview(bool floating) => flapp.MiniScreenThumb(
      screen: _MiniScreen(
        colorScheme: scheme,
        floatingBar: floating,
        liquidGlass: floating && liquidGlass,
      ),
    );
    return flapp.PreviewChoiceGroup<bool>(
      info: ui.Info(
        label: context.l10n.navigationBarStyle,
        glyph: flapp.AppGlyphs.layers,
      ),
      value: floating,
      keyBuilder: (value) =>
          ValueKey(value ? 'navigation-floating' : 'navigation-docked'),
      choices: [
        flapp.PreviewChoice(
          value: true,
          label: context.l10n.floating,
          pictogram: preview(true),
        ),
        flapp.PreviewChoice(
          value: false,
          label: context.l10n.docked,
          pictogram: preview(false),
        ),
      ],
      onChanged: (value) => _set(settings.sidebarFloating, value),
    );
  }

  Widget _tabAnimationItem(bool floating, bool liquidGlass) {
    final scheme = _schemeFor(_previewBrightness).colorScheme;
    Widget preview(flapp.MiniTabAnimation animation) => flapp.MiniScreenThumb(
      screen: _MiniScreen(
        colorScheme: scheme,
        floatingBar: floating,
        liquidGlass: liquidGlass,
        selected: 1,
        previous: 0,
        progress: .55,
        tabAnimation: animation,
      ),
    );
    return flapp.PreviewChoiceGroup<String>(
      info: ui.Info(
        label: context.l10n.tabAnimation,
        glyph: flapp.AppGlyphs.motion,
      ),
      value: settings.tabAnimation.value,
      keyBuilder: (value) => ValueKey('tab-animation-$value'),
      choices: [
        flapp.PreviewChoice(
          value: 'slide',
          label: context.l10n.slide,
          pictogram: preview(flapp.MiniTabAnimation.slide),
        ),
        flapp.PreviewChoice(
          value: 'fade',
          label: context.l10n.fade,
          pictogram: preview(flapp.MiniTabAnimation.fade),
        ),
      ],
      onChanged: (value) => _set(settings.tabAnimation, value),
    );
  }

  Widget _liquidGlassItem() {
    final scheme = _schemeFor(_previewBrightness).colorScheme;
    Widget preview(bool glass) => flapp.MiniScreenThumb(
      screen: _MiniScreen(
        colorScheme: scheme,
        floatingBar: true,
        liquidGlass: glass,
        selected: 1,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        flapp.PreviewChoiceGroup<String>(
          info: ui.Info(
            label: context.l10n.liquidGlass,
            glyph: flapp.AppGlyphs.liquidGlass,
          ),
          value: settings.liquidGlass.value,
          keyBuilder: (value) => ValueKey('liquid-glass-$value'),
          choices: [
            flapp.PreviewChoice(
              value: 'none',
              label: context.l10n.none,
              pictogram: preview(false),
            ),
            flapp.PreviewChoice(
              value: 'standard',
              label: context.l10n.standard,
              pictogram: preview(true),
            ),
            flapp.PreviewChoice(
              value: 'ultra',
              label: context.l10n.ultra,
              pictogram: preview(true),
            ),
          ],
          onChanged: (value) => _set(settings.liquidGlass, value),
        ),
      ],
    );
  }

  Widget _sidebarBlurItem() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ui.InfoHeader(
        info: ui.Info(label: context.l10n.sidebar, glyph: flapp.AppGlyphs.blur),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ui.generateGroup([
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('sidebar-blur'),
                title: Text(context.l10n.backgroundBlur),
                value: settings.sidebarBlur.value,
                onChanged: (value) => _set(settings.sidebarBlur, value),
              ),
            ]),
            ui.ListFooter(text: context.l10n.sidebarBlurDesc),
          ],
        ),
      ),
    ],
  );
  Widget _liveActivitiesItem() {
    final count = settings.expandedActivityCount;
    int? draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ui.InfoHeader(
          info: ui.Info(
            label: context.l10n.liveActivities,
            glyph: flapp.AppGlyphs.clock,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: ui.Card(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: StatefulBuilder(
              builder: (context, update) {
                final value = draft ?? count.value;
                return Row(
                  spacing: 16,
                  children: [
                    Flexible(
                      child: Text(
                        context.l10n.expandedActivityCount,
                        style: context.listTitleStyle,
                      ),
                    ),
                    Expanded(
                      child: ui.Slider(
                        key: const ValueKey('expanded-activity-count'),
                        value: value.toDouble(),
                        label: '$value',
                        max: SettingsStore.maxExpandedActivities.toDouble(),
                        divisions: SettingsStore.maxExpandedActivities,
                        onChanged: (next) => update(() => draft = next.round()),
                        onChangeEnd: (next) {
                          update(() => draft = null);
                          _set(count, next.round());
                        },
                      ),
                    ),
                    Text('$value', style: context.listValueStyle),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _taskPanelStyleItem() {
    final colors = _schemeFor(_previewBrightness).colorScheme;
    return flapp.PreviewChoiceGroup<String>(
      key: const ValueKey('task-panel-style'),
      info: ui.Info(
        label: context.l10n.taskPanelStyle,
        glyph: flapp.AppGlyphs.layers,
      ),
      value: settings.taskPanelStyle.value,
      keyBuilder: (value) => ValueKey('task-panel-style-$value'),
      choices: [
        for (final sidebar in [false, true])
          flapp.PreviewChoice(
            value: sidebar ? 'sidebar' : 'stacked',
            label: sidebar
                ? context.l10n.taskSidebar
                : context.l10n.stackedCards,
            pictogram: flapp.MiniScreenThumb(
              screen: _TaskPanelPreview(colors: colors, sidebar: sidebar),
            ),
          ),
      ],
      onChanged: (value) => _set(settings.taskPanelStyle, value),
    );
  }

  Widget _modalBackdropItem() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ui.InfoHeader(
        info: ui.Info(
          label: context.l10n.modalBackdrop,
          glyph: flapp.AppGlyphs.blur,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ui.generateGroup([
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('modal-backdrop-blur'),
                title: Text(context.l10n.backgroundBlur),
                value: settings.modalBackdropBlur.value,
                onChanged: (value) => _set(settings.modalBackdropBlur, value),
              ),
            ]),
            ui.ListFooter(text: context.l10n.modalBackdropBlurDescription),
          ],
        ),
      ),
    ],
  );

  Widget _fontFamilyItem() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ui.InfoHeader(
        info: ui.Info(
          label: context.l10n.fontFamily,
          glyph: flapp.AppGlyphs.font,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: ui.Card(
          key: const ValueKey('font-family'),
          onPressed: _chooseFont,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              spacing: 12,
              children: [
                Text(
                  'Aa',
                  style: ui.AppTextStyle.headline
                      .of(context)
                      .copyWith(fontFamily: _fontFamily),
                ),
                Expanded(
                  child: Text(
                    _fontFamily ?? context.l10n.defaultText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ui.AppTextStyle.subheadline
                        .of(context)
                        .copyWith(
                          fontFamily: _fontFamily,
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
                ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 20,
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
  Widget _textScaleItem() {
    final scale = settings.textScaleEnabled.value
        ? _scaleDraft ?? settings.textScale.value
        : 1.0;
    final percent = '${(scale * 100).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ui.InfoHeader(
          info: ui.Info(
            label: context.l10n.textScale,
            glyph: flapp.AppGlyphs.textSize,
          ),
          actions: [
            if (settings.textScaleEnabled.value &&
                settings.textScale.value != 1)
              ui.IconButton(
                tooltip: context.l10n.reset,
                onPressed: () {
                  setState(() => _scaleDraft = null);
                  _set(settings.textScale, 1.0);
                },
                icon: const ui.GlyphIcon(flapp.AppGlyphs.reset, size: 20),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            ui.segmentedControlOverhangY,
            16,
            0,
          ),
          child: Column(
            spacing: ui.segmentedControlOverhangY,
            children: [
              ui.SegmentedControl<bool>(
                key: const ValueKey('text-scale-mode'),
                segments: [
                  (false, context.l10n.followSystem),
                  (true, context.l10n.custom),
                ],
                value: settings.textScaleEnabled.value,
                onChanged: (value) => _set(settings.textScaleEnabled, value),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                decoration: ShapeDecoration(
                  color: context.raisedSurfaceLevel.colorOf(
                    context.colorScheme,
                  ),
                  shape: ui.AppShape.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        Expanded(
                          child: AnimatedSize(
                            duration: context.motionDuration(
                              const Duration(milliseconds: 200),
                            ),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topLeft,
                            child: MediaQuery(
                              data: MediaQuery.of(
                                context,
                              ).copyWith(textScaler: TextScaler.linear(scale)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 4,
                                children: [
                                  Text(
                                    'Aa',
                                    style: ui.AppTextStyle.title3.of(context),
                                  ),
                                  Text(
                                    context.l10n.textScalePreview,
                                    style: ui.AppTextStyle.subheadline
                                        .of(context)
                                        .copyWith(
                                          color: context
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: ShapeDecoration(
                            color: context.raisedSurfaceLevel.next.colorOf(
                              context.colorScheme,
                            ),
                            shape: ui.AppShape.full,
                          ),
                          child: Text(
                            percent,
                            style: ui.AppTextStyle.subheadline
                                .of(context, emphasized: true)
                                .copyWith(
                                  color: context.colorScheme.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    MediaQuery.withNoTextScaling(
                      child: Row(
                        spacing: 12,
                        children: [
                          Text(
                            'A',
                            style: ui.AppTextStyle.footnote
                                .of(context)
                                .copyWith(
                                  color: context.colorScheme.onSurfaceVariant,
                                ),
                          ),
                          Expanded(
                            child: Slider(
                              key: const ValueKey('text-scale'),
                              min: .8,
                              max: 1.5,
                              divisions: 14,
                              value: scale.clamp(.8, 1.5),
                              label: percent,
                              onChanged: settings.textScaleEnabled.value
                                  ? (value) =>
                                        setState(() => _scaleDraft = value)
                                  : null,
                              onChangeEnd: (value) {
                                setState(() => _scaleDraft = null);
                                _set(settings.textScale, value);
                              },
                            ),
                          ),
                          Text(
                            'A',
                            style: ui.AppTextStyle.title2
                                .of(context)
                                .copyWith(
                                  color: context.colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _colorStyleLabel(ui.ColorStyle style) => switch (style) {
    ui.ColorStyle.vivid => context.l10n.vivid,
    ui.ColorStyle.tinted => context.l10n.tinted,
    ui.ColorStyle.soft => context.l10n.soft,
    ui.ColorStyle.monochrome => context.l10n.monochrome,
  };
}

typedef _MiniScreen = flapp.MiniScreen;

class _TaskPanelPreview extends StatelessWidget {
  const _TaskPanelPreview({required this.colors, required this.sidebar});

  final ColorScheme colors;
  final bool sidebar;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: _MiniScreen(colorScheme: colors, floatingBar: false),
      ),
      Positioned.fill(child: ColoredBox(color: colors.alertScrim)),
      Positioned(
        top: sidebar ? 0 : 16,
        bottom: sidebar ? 0 : 16,
        right: sidebar ? 0 : 16,
        width: 260,
        child: ColoredBox(
          color: sidebar
              ? ui.SurfaceLevel.page.colorOf(colors)
              : ui.Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Stack(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: ui.Surface(
                    color: ui.SurfaceLevel.floatingOf(colors).colorOf(colors),
                    shape: ui.AppShape.full,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 12,
                        children: [
                          SizedBox(
                            width: 64,
                            height: 10,
                            child: ColoredBox(
                              color: colors.onSurface.withValues(alpha: .2),
                            ),
                          ),
                          ui.GlyphIcon(
                            flapp.AppGlyphs.close,
                            size: 16,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                for (var index = 2; index >= 0; index--)
                  Positioned(
                    top: 60 + index * (sidebar ? 96 : 72),
                    left: !sidebar && index == 2 ? 8 : 0,
                    right: !sidebar && index == 2 ? 8 : 0,
                    child: ui.Surface(
                      color: ui.SurfaceLevel.floatingOf(colors).colorOf(colors),
                      shape: ui.AppShape.lg,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 12,
                          children: [
                            SizedBox(
                              width: 96,
                              height: 10,
                              child: ColoredBox(
                                color: colors.onSurface.withValues(alpha: .2),
                              ),
                            ),
                            SizedBox(
                              width: 160,
                              height: 8,
                              child: ColoredBox(
                                color: colors.onSurface.opacity10,
                              ),
                            ),
                            ui.LinearProgressIndicator(value: .3 + index * .2),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

bool _sameColors(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }
  return true;
}

class _SchemeTween extends Tween<ColorScheme> {
  _SchemeTween({super.end});
  @override
  ColorScheme lerp(double t) => ColorScheme.lerp(begin!, end!, t);
}

class _ThemeLivePreview extends StatefulWidget {
  const _ThemeLivePreview({
    super.key,
    required this.colorScheme,
    required this.floatingBar,
    required this.liquidGlass,
    required this.sidebarBlur,
    required this.tabAnimation,
  });
  final ColorScheme colorScheme;
  final bool floatingBar;
  final bool liquidGlass;
  final bool sidebarBlur;
  final flapp.MiniTabAnimation tabAnimation;
  @override
  State<_ThemeLivePreview> createState() => _ThemeLivePreviewState();
}

class _ThemeLivePreviewState extends State<_ThemeLivePreview>
    with SingleTickerProviderStateMixin {
  static const double _desktopWidth = 560;
  static const _duration = Duration(milliseconds: 300);
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: _duration,
  );
  late final CurvedAnimation _slideCurve = CurvedAnimation(
    parent: _slide,
    curve: Curves.easeOut,
  );
  int _selected = 0;
  int? _previous;
  @override
  void didUpdateWidget(_ThemeLivePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabAnimation != widget.tabAnimation) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(
            _select((_selected + 1) % flapp.MiniScreen.destinationCount),
          );
        }
      });
    }
  }

  Future<void> _select(int index) async {
    if (index == _selected) return;
    final fade = widget.tabAnimation == flapp.MiniTabAnimation.fade;
    _slide.duration = fade ? ui.fadeTabDuration : ui.cardPageTransitionDuration;
    _slideCurve.curve = fade ? ui.fadeTabCurve : ui.cardPageTransitionCurve;
    setState(() {
      _previous = _selected;
      _selected = index;
    });
    await _slide.forward(from: 0).orCancel.catchError((_) {});
    if (mounted && _selected == index) {
      setState(() => _previous = null);
    }
  }

  @override
  void dispose() {
    _slideCurve.dispose();
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: context.raisedSurfaceLevel.colorOf(context.colorScheme),
        shape: ui.AppShape.xxl,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _desktopWidth),
        child: AspectRatio(
          key: const ValueKey('theme-preview-desktop'),
          aspectRatio: flapp.MiniScreen.aspectRatio,
          child: ClipRSuperellipse(
            borderRadius: ui.AppRadius.sm,
            child: TweenAnimationBuilder<ColorScheme>(
              tween: _SchemeTween(end: widget.colorScheme),
              duration: context.motionDuration(_duration),
              builder: (_, colorScheme, _) => AnimatedSwitcher(
                duration: context.motionDuration(_duration),
                child: AnimatedBuilder(
                  key: ValueKey((widget.floatingBar, widget.liquidGlass)),
                  animation: _slideCurve,
                  builder: (_, _) => flapp.MiniScreen(
                    colorScheme: colorScheme,
                    floatingBar: widget.floatingBar,
                    liquidGlass: widget.liquidGlass,
                    sidebarBlur: widget.sidebarBlur,
                    selected: _selected,
                    previous: _previous,
                    progress: _previous == null ? 1 : _slideCurve.value,
                    tabAnimation: widget.tabAnimation,
                    onSelect: _select,
                    destinationLabels: (
                      context.l10n.dashboard,
                      context.l10n.library,
                      context.l10n.achievements,
                      context.l10n.cloudSaves,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<T?> _showThemeSheet<T>(BuildContext context, WidgetBuilder builder) {
  return ui.showModalSideSheet<T>(context: context, builder: builder);
}

class ThemeColorSwatches extends StatelessWidget {
  const ThemeColorSwatches({
    super.key,
    required this.colors,
    required this.selected,
    required this.systemColor,
    required this.onSelect,
    this.onEdit,
    this.onDelete,
    this.onAdd,
  });
  final List<int> colors;
  final int? selected;
  final Color systemColor;
  final ValueChanged<int?> onSelect;
  final ValueChanged<int>? onEdit;
  final ValueChanged<int>? onDelete;
  final VoidCallback? onAdd;
  @override
  Widget build(BuildContext context) {
    final level = context.raisedSurfaceLevel;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: ShapeDecoration(
        color: level.colorOf(context.colorScheme),
        shape: ui.AppShape.xl,
      ),
      child: ui.SurfaceScope(
        level: level,
        child: LayoutBuilder(
          builder: (context, constraints) {
            const cell = 44.0;
            const gap = 6.0;
            final columns = math.max(
              1,
              ((constraints.maxWidth + gap) / (cell + gap)).floor(),
            );
            final spacing = columns > 1
                ? (constraints.maxWidth - columns * cell) / (columns - 1)
                : 0.0;
            return Wrap(
              spacing: spacing,
              runSpacing: gap,
              children: [
                _ColorSwatch(
                  color: null,
                  fill: systemColor,
                  selected: selected == null,
                  label: context.l10n.followSystem,
                  onPressed: () => onSelect(null),
                ),
                for (final color in colors)
                  _ColorSwatch(
                    color: color,
                    fill: Color(color),
                    selected: selected == color,
                    label: Color(color).hex,
                    onPressed: () => onSelect(color),
                    onEdit: onEdit == null ? null : () => onEdit!(color),
                    onDelete: onDelete == null ? null : () => onDelete!(color),
                  ),
                if (onAdd != null)
                  _AddColorButton(
                    key: const ValueKey('theme-color-add'),
                    onPressed: onAdd!,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.color,
    required this.fill,
    required this.selected,
    required this.label,
    required this.onPressed,
    this.onEdit,
    this.onDelete,
  });
  final int? color;
  final Color fill;
  final bool selected;
  final String label;
  final VoidCallback onPressed;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  @override
  Widget build(BuildContext context) {
    final check =
        ui.ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
        ? Colors.white
        : Colors.black;
    final swatch = Semantics(
      button: true,
      selected: selected,
      label: label,
      child: SizedBox.square(
        dimension: 44,
        child: ui.PressSurface(
          fill: ui.Colors.transparent,
          shape: ui.AppShape.circle,
          clipsChild: true,
          onPressed: onPressed,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: context.motionDuration(
                  const Duration(milliseconds: 200),
                ),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: ui.AppShape.circle.copyWith(
                      side: BorderSide(color: fill, width: 2.5),
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              SizedBox.square(
                dimension: 32,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: fill,
                    shape: ui.AppShape.circle,
                  ),
                ),
              ),
              if (color == null)
                const PositionedDirectional(
                  end: 0,
                  bottom: 0,
                  child: _EyedropperBadge(),
                ),
              AnimatedScale(
                scale: selected ? 1 : 0,
                duration: context.motionDuration(
                  const Duration(milliseconds: 200),
                ),
                curve: Curves.easeOutBack,
                child: ui.GlyphIcon(
                  flapp.AppGlyphs.check,
                  size: 18,
                  fill: 1,
                  color: check,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (onEdit == null || onDelete == null) return swatch;
    return ui.ContextMenuRegion(
      menuItems: [
        ui.PopupMenuItem(
          glyph: flapp.AppGlyphs.edit,
          label: context.l10n.edit,
          onPressed: onEdit!,
        ),
        ui.PopupMenuItem(
          glyph: flapp.AppGlyphs.delete,
          label: context.l10n.delete,
          danger: true,
          onPressed: onDelete!,
        ),
      ],
      child: swatch,
    );
  }
}

class _EyedropperBadge extends StatelessWidget {
  const _EyedropperBadge();
  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    decoration: ShapeDecoration(
      color: context.raisedSurfaceLevel.colorOf(context.colorScheme),
      shape: ui.AppShape.circle,
    ),
    child: const Center(
      child: ui.GlyphIcon(flapp.AppGlyphs.eyedropper, size: 12),
    ),
  );
}

class _AddColorButton extends StatelessWidget {
  const _AddColorButton({super.key, required this.onPressed});
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => ui.IconButton(
    tooltip: context.l10n.add,
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    style: ui.ButtonStyle.from(
      minimumSize: const Size.square(44),
      fixedSize: const Size.square(44),
      shape: ui.AppShape.circle,
    ),
    icon: Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: context.raisedSurfaceLevel.colorOf(context.colorScheme),
        shape: ui.AppShape.circle,
      ),
      child: ui.GlyphIcon(
        flapp.AppGlyphs.add,
        size: 20,
        color: context.colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class _CustomColorSheet extends StatefulWidget {
  const _CustomColorSheet({required this.initialColor});
  final Color initialColor;
  @override
  State<_CustomColorSheet> createState() => _CustomColorSheetState();
}

class _CustomColorSheetState extends State<_CustomColorSheet> {
  late final ValueNotifier<Color> _controller = ValueNotifier(
    widget.initialColor,
  );
  void _confirm() {
    Navigator.pop(context, _controller.value.toARGB32());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: context.l10n.customColor,
    actions: [
      flapp.SideSheetHeaderButton(
        tooltip: context.l10n.confirm,
        onPressed: _confirm,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.check, size: 20),
      ),
    ],
    body: ListView(
      padding: const EdgeInsets.fromLTRB(
        16,
        flapp.SideSheetScaffold.headerHeight + 16,
        16,
        20,
      ),
      children: [
        ValueListenableBuilder(
          valueListenable: _controller,
          builder: (_, color, _) => _CustomColorPreview(
            color: color,
            onChanged: (value) => _controller.value = value,
          ),
        ),
        const SizedBox(height: 16),
        flapp.Palette(controller: _controller),
      ],
    ),
  );
}

class _CustomColorPreview extends StatelessWidget {
  const _CustomColorPreview({required this.color, required this.onChanged});
  final Color color;
  final ValueChanged<Color> onChanged;
  @override
  Widget build(BuildContext context) {
    final level = context.raisedSurfaceLevel;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: level.colorOf(context.colorScheme),
        shape: ui.AppShape.xl,
      ),
      child: ui.SurfaceScope(
        level: level,
        child: Row(
          spacing: 12,
          children: [
            for (final brightness in Brightness.values)
              ExcludeSemantics(
                child: SizedBox(
                  width: 72,
                  height: 45,
                  child: ClipRRect(
                    borderRadius: ui.AppRadius.sm,
                    child: FittedBox(
                      child: SizedBox(
                        width: 640,
                        height: 400,
                        child: flapp.MiniScreen(
                          colorScheme: ui.seededColorScheme(
                            seedColor: color,
                            brightness: brightness,
                          ),
                          floatingBar: true,
                          liquidGlass: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: flapp.HexColorField(color: color, onChanged: onChanged),
            ),
          ],
        ),
      ),
    );
  }
}

class _FontFamilySheet extends StatefulWidget {
  const _FontFamilySheet({required this.settings});
  final SettingsController settings;
  @override
  State<_FontFamilySheet> createState() => _FontFamilySheetState();
}

class _FontFamilySheetState extends State<_FontFamilySheet> {
  List<String>? _fonts;
  final _search = TextEditingController();
  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final fonts = await loadSystemFontFamilies();
    if (mounted) setState(() => _fonts = fonts);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fonts = _fonts;
    final query = _search.text.trim().toLowerCase();
    final filtered = fonts
        ?.where((font) => font.toLowerCase().contains(query))
        .toList();
    return flapp.SideSheetScaffold(
      title: context.l10n.fontFamily,
      searchState: flapp.AppBarSearchState(
        onSearch: (query) {
          _search.text = query;
          setState(() {});
        },
      ),
      body: fonts == null
          ? const Center(child: ui.ActivityIndicator.page())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                16,
                flapp.SideSheetScaffold.headerHeight + 16,
                16,
                20,
              ),
              children: [
                ui.generateGroup([
                  _FontRow(
                    family: '',
                    label: context.l10n.defaultText,
                    selected: widget.settings.fontFamily.value.isEmpty,
                  ),
                ]),
                const SizedBox(height: 24),
                ui.ListHeader(title: context.l10n.installedFonts),
                ui.generateGroup([
                  for (final font in filtered!)
                    _FontRow(
                      family: font,
                      label: font,
                      selected: widget.settings.fontFamily.value == font,
                    ),
                ]),
              ],
            ),
    );
  }
}

class _FontRow extends StatelessWidget {
  const _FontRow({
    required this.family,
    required this.label,
    required this.selected,
  });
  final String family;
  final String label;
  final bool selected;
  @override
  Widget build(BuildContext context) => ui.DecorationListItem(
    title: Text(label, style: TextStyle(fontFamily: family)),
    onPressed: () => Navigator.pop(context, family),
    trailing: selected ? const ui.SelectionCheck() : null,
  );
}
