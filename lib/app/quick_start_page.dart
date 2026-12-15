import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flapp_ui/content_transition.dart';
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/presentation/routes.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:path/path.dart' as p;

import '../features/content_sources/content_sources_page.dart';
import '../features/kernel/kernel_install_paths.dart';
import '../features/kernel/kernel_models.dart';
import '../features/kernel/kernel_settings_page.dart';
import '../features/kernel/kernel_setup_panel.dart';
import '../features/library/lua_directories.dart';
import '../features/library/lua_directories_page.dart';
import '../features/network/network_preferences.dart';
import '../features/network/network_settings_page.dart';
import '../l10n/localization.dart';
import 'feedback.dart' as appui;
import 'app_services.dart';
import 'quick_start_illustration.dart';
import 'app_window_header.dart';
import 'kernel_installation_page.dart';
import 'library_page.dart' show importLibraryFiles;
import 'settings_page.dart' show SteamFilesPage;
import 'widgets.dart';

/// Owns the desktop caption and setup routes before the main shell is mounted.
class QuickStartWindow extends StatefulWidget {
  const QuickStartWindow({super.key, required this.services});

  final AppServices services;

  @override
  State<QuickStartWindow> createState() => _QuickStartWindowState();
}

class _QuickStartWindowState extends State<QuickStartWindow> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => Surface(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: Column(
      children: [
        AppWindowHeader(
          services: widget.services,
          onOpenPage: (page) => _navigator.currentState!.push(
            buildAppPageRoute<void>(
              context: context,
              builder: (_) => page,
              reduceMotion: MediaQuery.disableAnimationsOf(context),
            ),
          ),
        ),
        Expanded(
          child: Navigator(
            key: _navigator,
            onGenerateRoute: (_) => FadePageRoute<void>(
              builder: (_) =>
                  QuickStartPage(services: widget.services, firstRun: true),
              reduceMotion: MediaQuery.disableAnimationsOf(context),
            ),
          ),
        ),
      ],
    ),
  );
}

class QuickStartPage extends StatefulWidget {
  const QuickStartPage({
    super.key,
    required this.services,
    this.firstRun = false,
  });

  final AppServices services;
  final bool firstRun;

  @override
  State<QuickStartPage> createState() => _QuickStartPageState();
}

// The setup flow composes FlClash ToolsView groups and ResourcesView actions.
class _QuickStartPageState extends State<QuickStartPage> {
  int _step = 0;
  bool _reverse = false;
  bool _leaving = false;
  bool _reading = true;
  bool _steamAvailable = false;
  String? _luaDirectory;

  AppServices get services => widget.services;
  bool get _busy => _leaving || services.kernelSetup.busy;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshConfiguration());
  }

  Future<void> _refreshConfiguration() async {
    setState(() => _reading = true);
    try {
      final steamPath = services.settings.steamPath;
      final available =
          steamPath.isNotEmpty &&
          await File(p.join(steamPath, 'steam.exe')).exists();
      final lua = available
          ? LuaDirectories(
              steamPath,
              configRoot: kernelInstallRootOf(services.settings),
            ).read().first
          : null;
      if (mounted) setState(() => _luaDirectory = lua);
      await services.kernelSetup.refresh();
      if (!mounted) return;
      setState(() {
        _steamAvailable = available;
      });
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(
      buildAppPageRoute<void>(
        context: context,
        builder: (_) => page,
        reduceMotion: MediaQuery.disableAnimationsOf(context),
      ),
    );
    if (mounted) await _refreshConfiguration();
  }

  void _set(String key, Object value) =>
      unawaited(showAction(context, () => services.settings.set(key, value)));

  void _goToStep(int value) {
    if (_busy || value == _step) return;
    setState(() {
      _reverse = value < _step;
      _step = value;
    });
  }

  Future<void> _finish() async {
    if (_busy) return;
    setState(() => _leaving = true);
    try {
      await services.settings.set('quickStartDismissed', true);
      if (mounted && !widget.firstRun) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _leaving = false);
    }
  }

  Widget _basics() {
    final texts = context.l10n;
    final settings = services.settings;
    return ui.generateSection(
      items: [
        ui.DecorationListItem(
          title: Text(texts.displayLanguage),
          subtitle: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: ui.segmentedControlOverhangY,
            ),
            child: ui.SegmentedControl<Locale>(
              key: const ValueKey('quick-start-language'),
              segments: [
                for (final locale in AppLocalizations.supportedLocales)
                  (locale, lookupAppLocalizations(locale).languageName),
              ],
              value: resolveAppLocale(settings.language),
              onChanged: (locale) => _set('language', locale.toLanguageTag()),
            ),
          ),
        ),
        ui.DecorationListItem(
          title: Text(texts.themeMode),
          subtitle: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: ui.segmentedControlOverhangY,
            ),
            child: ui.SegmentedControl<String>(
              key: const ValueKey('quick-start-theme-mode'),
              segments: [
                ('system', texts.followSystem),
                ('light', texts.light),
                ('dark', texts.dark),
              ],
              value: settings.theme,
              onChanged: (value) => _set('theme', value),
            ),
          ),
        ),
      ],
    );
  }

  Widget _connection() {
    final texts = context.l10n;
    final network = services.network;
    final mirror = switch (network.mirrorSelection) {
      NetworkPreferences.smartMirrorId => texts.githubMirrorSmart,
      'direct' => texts.directGithub,
      NetworkPreferences.customMirrorId =>
        network.customMirror.isEmpty
            ? texts.customGithubMirror
            : network.customMirror,
      final host => host,
    };
    return ui.generateSection(
      items: [
        _link(
          id: 'steam',
          title: texts.steamInstallationFolder,
          subtitle: services.settings.steamPath.isEmpty
              ? texts.notConfigured
              : services.settings.steamPath,
          glyph: flapp.AppGlyphs.resources,
          onPressed: () => _open(SteamFilesPage(services: services)),
        ),
        _link(
          id: 'installation',
          title: texts.installationMode,
          subtitle:
              services.kernel.installMode == KernelInstallMode.steamDirectory
              ? texts.steamDirectoryInstallation
              : texts.flSteamLuaDirectoryInstallation,
          glyph: flapp.AppGlyphs.memory,
          onPressed: !_steamAvailable
              ? null
              : () => _open(KernelInstallationPage(services: services)),
        ),
        _link(
          id: 'lua',
          title: texts.luaDirectories,
          subtitle: _luaDirectory ?? texts.notConfigured,
          glyph: flapp.AppGlyphs.code,
          onPressed: !_steamAvailable
              ? null
              : () => _open(
                  LuaDirectoriesPage(
                    steamPath: services.settings.steamPath,
                    configRoot: kernelInstallRootOf(services.settings),
                    onSaved: () async {
                      await services.library.scan();
                      await services.lanTransfer.refreshDirectories();
                    },
                  ),
                ),
        ),
        _link(
          id: 'network',
          title: texts.githubDownloads,
          subtitle: mirror,
          glyph: flapp.AppGlyphs.cloudDownload,
          onPressed: () => _open(
            NetworkSettingsPage(
              settings: services.settings,
              tasks: services.tasks,
            ),
          ),
        ),
      ],
    );
  }

  Widget _components() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KernelSetupPanel(
        service: services.kernelSetup,
        tasks: services.tasks,
        steamProcess: services.library.processActions,
        steamAvailable: _steamAvailable && !_reading,
      ),
      ui.generateSection(
        items: [
          _link(
            id: 'kernel',
            title: context.l10n.kernelManagement,
            glyph: flapp.AppGlyphs.wrench,
            onPressed: () => _open(
              KernelSettingsPage(
                service: services.kernel,
                tasks: services.tasks,
                settings: services.settings,
                steamProcess: services.library.processActions,
              ),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _content() {
    final texts = context.l10n;
    final sourceCount = services.contentSources.sources
        .where((source) => source.enabled && source.configurationComplete)
        .length;
    return ui.generateSection(
      items: [
        _link(
          id: 'sources',
          title: texts.contentSources,
          subtitle: texts.quickStartSources(sourceCount),
          glyph: flapp.AppGlyphs.link,
          onPressed: () => _open(
            ContentSourcesPage(
              registry: services.contentSources,
              tasks: services.tasks,
              onImportLocal: () => importLibraryFiles(context, services),
            ),
          ),
        ),
        _link(
          id: 'import',
          title: texts.importLuaAndManifests,
          glyph: flapp.AppGlyphs.upload,
          onPressed: !_steamAvailable
              ? null
              : () => importLibraryFiles(context, services),
        ),
        _link(
          id: 'progress',
          title: texts.setupTitle,
          subtitle: texts.setupProgress(
            services.kernelSetup.completedCount,
            services.kernelSetup.stepCount,
          ),
          glyph: services.kernelSetup.complete
              ? flapp.AppGlyphs.checkCircle
              : flapp.AppGlyphs.layers,
          onPressed: () => _goToStep(2),
        ),
      ],
    );
  }

  Widget _link({
    required String id,
    required String title,
    required ui.Glyph glyph,
    String? subtitle,
    VoidCallback? onPressed,
  }) => ui.DecorationListItem(
    key: ValueKey('quick-start-$id'),
    leading: ui.GlyphIcon(glyph),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    onPressed: _busy ? null : onPressed,
    trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
  );

  Widget _stepProgress(List<String> titles) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var index = 0; index < titles.length; index++)
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                end: index == titles.length - 1 ? 0 : 12,
              ),
              child: Semantics(
                button: true,
                enabled: !_busy && index < _step,
                label: titles[index],
                child: PressRegion(
                  key: ValueKey('quick-start-progress-action-$index'),
                  shape: AppShape.sm,
                  canRequestFocus: !_busy && index < _step,
                  onTap: !_busy && index < _step
                      ? () => _goToStep(index)
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titles[index],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ui.AppTextStyle.caption1
                              .of(context)
                              .copyWith(
                                color: index == _step
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                                fontWeight: index == _step
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                        ),
                        const SizedBox(height: 8),
                        TweenAnimationBuilder<double>(
                          key: ValueKey('quick-start-progress-$index'),
                          tween: Tween(end: index <= _step ? 1.0 : 0.0),
                          duration: context.motionDuration(ui.commonDuration),
                          builder: (context, value, _) =>
                              ui.LinearProgressIndicator(
                                backgroundColor: colors.primary.opacity15,
                                value: value,
                              ),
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
  }

  Widget _quickStartToolbarTitle(
    AppLocalizations texts, {
    required VoidCallback? onBack,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ui.TonalButtonGroup(
        children: [
          flapp.DashboardIconButton(
            key: const ValueKey('quick-start-back'),
            glyph: flapp.AppGlyphs.chevronBack,
            tooltip: texts.quickStartBack,
            onPressed: onBack,
          ),
        ],
      ),
      const SizedBox(width: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Image.asset('assets/branding/app.png', width: 30, height: 30),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          texts.quickStartBrand,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ui.AppTextStyle.pageTitle.of(context),
        ),
      ),
    ],
  );

  Widget _stepBody(int step) => switch (step) {
    0 => _basics(),
    1 => _connection(),
    2 => _components(),
    _ => _content(),
  };

  Widget _illustration({
    required int step,
    required double width,
    required double height,
  }) => SizedBox(
    width: width,
    height: height,
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 280,
        height: 280,
        child: QuickStartIllustration(
          key: ValueKey('quick-start-illustration-$step'),
          step: step,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      services.settings,
      services.contentSources,
      services.kernelSetup,
    ]),
    builder: (context, _) {
      final texts = context.l10n;
      final step = _step;
      final titles = [
        texts.quickStartBasics,
        texts.quickStartConnection,
        texts.quickStartComponents,
        texts.quickStartContent,
      ];
      return PopScope(
        canPop: !services.kernelSetup.busy,
        child: flapp.AppScaffold(
          titleWidget: _quickStartToolbarTitle(
            texts,
            onBack: _busy || _step == 0 ? null : () => _goToStep(_step - 1),
          ),
          isLoading: _reading,
          actions: [
            flapp.DashboardIconButton(
              key: ValueKey(
                _step == 3 ? 'quick-start-finish' : 'quick-start-next',
              ),
              glyph: _step == 3
                  ? flapp.AppGlyphs.check
                  : flapp.AppGlyphs.chevronForward,
              tooltip: _step == 3
                  ? (widget.firstRun ? texts.quickStartEnter : texts.done)
                  : texts.quickStartNext,
              onPressed: _busy
                  ? null
                  : _step == 3
                  ? _finish
                  : () => _goToStep(_step + 1),
            ),
            flapp.DashboardIconButton(
              key: const ValueKey('quick-start-skip'),
              glyph: flapp.AppGlyphs.skipForward,
              tooltip: texts.quickStartSkip,
              onPressed: _busy ? null : _finish,
            ),
          ],
          body: Padding(
            padding: EdgeInsets.only(top: context.contentTopPadding),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1160),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: PageTransitionSwitcher(
                        reverse: _reverse,
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : commonDuration,
                        layoutBuilder: (entries) =>
                            Stack(fit: StackFit.expand, children: entries),
                        transitionBuilder: (child, animation, secondary) =>
                            SharedXContentTransition(
                              animation: animation,
                              secondaryAnimation: secondary,
                              child: child,
                            ),
                        child: LayoutBuilder(
                          key: ValueKey('quick-start-step-$_step'),
                          builder: (context, constraints) {
                            final textScale =
                                MediaQuery.textScalerOf(context).scale(14) / 14;
                            final wide =
                                constraints.maxWidth >=
                                math.max(1000, 600 * textScale + 384);
                            return ui.Scrollbar(
                              controller: null,
                              child: SingleChildScrollView(
                                primary: true,
                                padding: ui.Scrollbar.pageContentPadding(
                                  context,
                                  horizontal: 32,
                                  top: 8,
                                  bottom: 24,
                                ),
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight: math.max(
                                      0,
                                      constraints.maxHeight - 32,
                                    ),
                                  ),
                                  child: Align(
                                    alignment: wide
                                        ? Alignment.center
                                        : Alignment.topCenter,
                                    child: wide
                                        ? Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              _illustration(
                                                step: step,
                                                width: 280,
                                                height: 320,
                                              ),
                                              const SizedBox(width: 40),
                                              Expanded(
                                                child: KeyedSubtree(
                                                  key: ValueKey(
                                                    'quick-start-content-$step',
                                                  ),
                                                  child: _stepBody(step),
                                                ),
                                              ),
                                            ],
                                          )
                                        : Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Align(
                                                alignment: Alignment.center,
                                                child: _illustration(
                                                  step: step,
                                                  width: 240,
                                                  height: 180,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              _stepBody(step),
                                            ],
                                          ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    Padding(
                      key: const ValueKey('quick-start-progress-footer'),
                      padding: const EdgeInsets.fromLTRB(32, 8, 32, 16),
                      child: _stepProgress(titles),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
