import 'dart:async';
import 'dart:io';

import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/licenses.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;
import 'package:fl_steam_lua/app/presentation/theme.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;
import 'package:fl_steam_lua/l10n/localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart' as ui;

import 'app/app_services.dart';
import 'app/app_shell.dart';
import 'app/quick_start_page.dart';
import 'core/app_paths.dart';
import 'core/system_appearance.dart';
import 'features/library/local_game_picker.dart';
import 'features/logs/app_log_hooks.dart';
import 'features/logs/log_entry.dart';
import 'platform/desktop/desktop_integration.dart';
import 'platform/desktop/app_binding.dart';

Future<void> main() async {
  FlSteamLuaBinding();
  appui.registerAppLicenses();
  final services = AppServices(AppPaths.platform());
  installAppLogHooks(services.applicationLog);
  services.applicationLog.record(
    LogLevel.info,
    'application',
    'Starting FlSteamLua',
  );

  try {
    await services.initializeCore();
  } catch (error, stack) {
    services.reportStartupError('Startup: $error');
    services.applicationLog.record(
      LogLevel.error,
      'startup',
      '$error',
      stack: stack,
    );
  }

  if (Platform.isWindows) {
    final desktop = DesktopIntegration(
      settings: services.settings,
      onExitRequested: services.shutdown,
      onVisibilityChanged: services.setDesktopForeground,
      onRestartSteam: services.library.processActions.restart,
      onError: (error) {
        services.reportStartupError('Desktop: $error');
        services.applicationLog.record(LogLevel.error, 'desktop', '$error');
      },
    );
    try {
      await desktop.initialize();
    } catch (error, stack) {
      services.reportStartupError('Desktop: $error');
      services.applicationLog.record(
        LogLevel.error,
        'desktop',
        '$error',
        stack: stack,
      );
    }
  }

  runApp(
    ProviderScope(
      overrides: [appServicesProvider.overrideWithValue(services)],
      child: FlSteamLuaApp(startupInitialization: services.initializeRemaining),
    ),
  );
}

class FlSteamLuaApp extends ConsumerStatefulWidget {
  const FlSteamLuaApp({super.key, this.startupInitialization});

  final Future<void> Function()? startupInitialization;

  @override
  ConsumerState<FlSteamLuaApp> createState() => _FlSteamLuaAppState();
}

class _FlSteamLuaAppState extends ConsumerState<FlSteamLuaApp>
    with WidgetsBindingObserver {
  var _startupStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    scheduleMicrotask(() {
      if (mounted) _updateVisibility(WidgetsBinding.instance.lifecycleState);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.startupInitialization case final initialize?) {
        unawaited(_initialize(initialize));
      }
    });
  }

  Future<void> _initialize(Future<void> Function() initialize) async {
    if (_startupStarted) return;
    _startupStarted = true;
    try {
      await initialize();
    } catch (error, stack) {
      _reportStartupFailure('Startup: $error', error, stack);
    }
  }

  void _reportStartupFailure(String message, Object error, StackTrace stack) {
    final services = ref.read(appServicesProvider);
    services.reportStartupError(message);
    services.applicationLog.record(
      LogLevel.error,
      'startup',
      '$error',
      stack: stack,
    );
  }

  void _updateVisibility(AppLifecycleState? state) {
    ref.read(appServicesProvider).setLifecycleForeground(switch (state) {
      null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
      AppLifecycleState.hidden ||
      AppLifecycleState.paused ||
      AppLifecycleState.detached => false,
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _updateVisibility(state);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = ref.watch(appServicesProvider);
    return ListenableBuilder(
      listenable: Listenable.merge([
        services,
        services.settings,
        services.settingsController,
      ]),
      builder: (context, _) {
        final settings = services.settings;
        final appearance = services.settingsController;
        final fontFamily = appearance.fontFamily.value;
        final colorStyle = switch (appearance.colorStyle.value) {
          'tinted' => ui.ColorStyle.tinted,
          'soft' => ui.ColorStyle.soft,
          'monochrome' => ui.ColorStyle.monochrome,
          _ => ui.ColorStyle.vivid,
        };
        final seed = Color(
          appearance.themeFollowSystem.value
              ? systemAccentColor()
              : appearance.themeSeed.value,
        );
        return ui.PrismApp(
          title: 'FlSteamLua',
          debugShowCheckedModeBanner: false,
          theme: appui.buildAppTheme(
            modalBackdropBlur: appearance.modalBackdropBlur.value,
            seedColor: seed,
            colorStyle: colorStyle,
            fontFamily: fontFamily.isEmpty ? null : fontFamily,
          ),
          darkTheme: appui.buildAppTheme(
            modalBackdropBlur: appearance.modalBackdropBlur.value,
            brightness: Brightness.dark,
            seedColor: seed,
            colorStyle: colorStyle,
            pureBlack: appearance.pureBlack.value,
            fontFamily: fontFamily.isEmpty ? null : fontFamily,
          ),
          themeMode: switch (appearance.theme.value) {
            'light' => ui.ThemeMode.light,
            'dark' => ui.ThemeMode.dark,
            _ => ui.ThemeMode.system,
          },
          locale: resolveAppLocale(appearance.setting('language', 'zh').value),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationsDelegates,
          textScale: appearance.textScaleEnabled.value
              ? appearance.textScale.value
              : null,
          liquidGlass: appearance.liquidGlass.value == 'none'
              ? null
              : appearance.liquidGlass.value == 'standard'
              ? ui.LiquidGlassQuality.standard
              : ui.LiquidGlassQuality.ultra,
          themeTransitionBuilder: (context, child) => flapp.ThemeTransition(
            reduceMotion: MediaQuery.disableAnimationsOf(context),
            suspended: services.backgroundIdle,
            child: child!,
          ),
          builder: (context, child) => LayoutBuilder(
            builder: (context, constraints) => ui.ViewScope(
              size: constraints.biggest,
              isMobile: false,
              windowControls: Size.zero,
              child: appui.AppPageMotionScope(
                motion: switch (appearance.tabAnimation.value) {
                  'slide' => appui.AppPageMotion.slide,
                  'none' => appui.AppPageMotion.none,
                  _ => appui.AppPageMotion.fade,
                },
                child: ValueListenableBuilder<bool>(
                  valueListenable: services.backgroundIdle,
                  builder: (context, idle, _) => TickerMode(
                    enabled: !idle,
                    child: flapp.StatusManager(
                      key: appui.appFeedbackKey,
                      topOffset:
                          appui.windowHeaderHeight + ui.pageToolbarHeight,
                      child: ListenableBuilder(
                        listenable: services.library,
                        builder: (context, _) => LocalGameCatalog(
                          games: services.library.games,
                          child: child!,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          home: Builder(
            builder: (context) => settings.quickStartDismissed
                ? AppShell(services: services)
                : QuickStartWindow(services: services),
          ),
        );
      },
    );
  }
}
