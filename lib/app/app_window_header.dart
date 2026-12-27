import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/window_header.dart' as appui;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../core/settings_store.dart';
import '../core/steam_client_status.dart';
import '../core/task_center.dart';
import '../features/cloud/cloud_models.dart';
import '../features/kernel/kernel_models.dart';
import '../features/multiplayer/multiplayer_activity.dart';
import '../features/preferences/settings_controller.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'app_services.dart';
import 'kernel_setup_sheet.dart';
import 'live_activities.dart';
import 'task_activity_registry.dart';

class AppWindowHeader extends StatefulWidget {
  const AppWindowHeader({
    super.key,
    required this.services,
    required this.onOpenPage,
    this.onOpenMultiplayer,
    this.onCancelTask,
  });
  final AppServices services;
  final ValueChanged<Widget> onOpenPage;
  final VoidCallback? onOpenMultiplayer;
  final ValueChanged<TaskProgress>? onCancelTask;

  @override
  State<AppWindowHeader> createState() => _AppWindowHeaderState();
}

class _AppWindowHeaderState extends State<AppWindowHeader> {
  bool _kernelReading = false, _cloudReading = false;
  bool _kernelReadFailed = false, _cloudReadFailed = false;
  late (String, String) _location;
  late int _expandedCount;
  int _generation = 0;
  MultiplayerActivity? _multiplayer;

  (String, String) get _currentLocation =>
      (widget.services.settings.steamPath, widget.services.kernel.installRoot);

  @override
  void initState() {
    super.initState();
    _location = _currentLocation;
    _expandedCount = widget.services.settings.expandedActivityCount;
    _kernelReadFailed = widget.services.startupErrors.any(
      (error) => error.startsWith('Kernel:'),
    );
    _cloudReadFailed = widget.services.startupErrors.any(
      (error) => error.startsWith('Cloud:'),
    );
    widget.services.settings.addListener(_settingsChanged);
    widget.services.kernel.addListener(_kernelChanged);
    widget.services.cloud.addListener(_cloudChanged);
    if (widget.onOpenMultiplayer != null) {
      final service = widget.services.tools.multiplayer;
      _multiplayer = multiplayerActivity(service);
      service.addListener(_multiplayerChanged);
    }
  }

  void _multiplayerChanged() {
    final activity = multiplayerActivity(widget.services.tools.multiplayer);
    if (activity != _multiplayer) setState(() => _multiplayer = activity);
  }

  void _settingsChanged() {
    final count = widget.services.settings.expandedActivityCount;
    if (_expandedCount != count) setState(() => _expandedCount = count);
    if (_location == _currentLocation) return;
    _location = _currentLocation;
    setState(() {
      _kernelReading = true;
      _cloudReading = true;
    });
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final generation = ++_generation;
    Future<void> read(
      Future<void> Function() action,
      void Function(bool) update,
    ) async {
      var failed = false;
      try {
        await action();
      } catch (_) {
        failed = true;
      }
      if (mounted && generation == _generation) setState(() => update(failed));
    }

    await Future.wait([
      read(widget.services.kernel.refreshInstallation, (failed) {
        _kernelReading = false;
        _kernelReadFailed = failed;
      }),
      read(widget.services.cloud.refreshStatus, (failed) {
        _cloudReading = false;
        _cloudReadFailed = failed;
      }),
    ]);
  }

  void _kernelChanged() => setState(() => _kernelReadFailed = false);
  void _cloudChanged() => setState(() => _cloudReadFailed = false);

  @override
  void dispose() {
    widget.services.settings.removeListener(_settingsChanged);
    widget.services.kernel.removeListener(_kernelChanged);
    widget.services.cloud.removeListener(_cloudChanged);
    if (widget.onOpenMultiplayer != null) {
      widget.services.tools.multiplayer.removeListener(_multiplayerChanged);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => appui.WindowHeader(
    actions: [ThemeModeButton(settings: widget.services.settings)],
    leading: KernelPluginStatusIndicator(
      kernel: widget.services.kernel.installed,
      cloud: widget.services.cloud.status,
      kernelReading: _kernelReading,
      cloudReading: _cloudReading,
      kernelReadFailed: _kernelReadFailed,
      cloudReadFailed: _cloudReadFailed,
      steamStatus: widget.services.steamStatus,
      multiplayer: _multiplayer?.component(context, widget.onOpenMultiplayer!),
      expandedCount: _expandedCount,
      tasks: widget.services.tasks,
      onCancelTask: widget.onCancelTask,
      onSetup: () => showKernelSetupSheet(
        context,
        services: widget.services,
        onOpenPage: widget.onOpenPage,
      ),
    ),
  );
}

class ThemeModeButton extends StatefulWidget {
  const ThemeModeButton({super.key, required this.settings});

  final SettingsStore settings;

  @override
  State<ThemeModeButton> createState() => _ThemeModeButtonState();
}

class _ThemeModeButtonState extends State<ThemeModeButton> {
  final _buttonKey = GlobalKey();
  Offset? _pointerOrigin;
  bool _switching = false;

  Future<void> _toggle() async {
    final box = _buttonKey.currentContext!.findRenderObject()! as RenderBox;
    final origin =
        _pointerOrigin ?? box.localToGlobal(box.size.center(Offset.zero));
    _pointerOrigin = null;
    final mode = Theme.of(context).brightness == Brightness.dark
        ? 'light'
        : 'dark';
    setState(() => _switching = true);
    try {
      await flapp.ThemeTransition.revealFrom(
        context,
        origin: origin,
        change: () async => unawaited(_saveTheme(mode)),
      );
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  Future<void> _saveTheme(String mode) async {
    try {
      await SettingsController.forStore(widget.settings).theme.set(mode);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Listener(
      onPointerDown: (event) => _pointerOrigin = event.position,
      onPointerUp: (_) => scheduleMicrotask(() => _pointerOrigin = null),
      onPointerCancel: (_) => _pointerOrigin = null,
      child: appui.WindowHeaderButton(
        key: _buttonKey,
        tooltip: dark
            ? context.l10n.switchToLightTheme
            : context.l10n.switchToDarkTheme,
        onPressed: _switching ? null : _toggle,
        icon: ui.GlyphIcon(
          dark ? flapp.AppGlyphs.sun : flapp.AppGlyphs.moon,
          key: const ValueKey('caption-theme-icon'),
          size: 16,
        ),
      ),
    );
  }
}

class KernelPluginStatusIndicator extends StatelessWidget {
  const KernelPluginStatusIndicator({
    super.key,
    required this.kernel,
    required this.cloud,
    this.kernelReading = false,
    this.cloudReading = false,
    this.kernelReadFailed = false,
    this.cloudReadFailed = false,
    this.steamStatus,
    this.multiplayer,
    this.onSetup,
    this.expandedCount = 3,
    this.tasks,
    this.onCancelTask,
  });

  final KernelInstallation kernel;
  final CloudStatus cloud;
  final bool kernelReading, cloudReading, kernelReadFailed, cloudReadFailed;
  final SteamClientStatus? steamStatus;
  final ComponentActivity? multiplayer;
  final VoidCallback? onSetup;
  final int expandedCount;
  final TaskCenter? tasks;
  final ValueChanged<TaskProgress>? onCancelTask;

  @override
  Widget build(BuildContext context) {
    final texts = context.l10n;
    final colors = Theme.of(context).colorScheme;
    final kernelState = !kernel.installed
        ? texts.kernelStateNotInstalled
        : kernel.disabled
        ? texts.kernelStateDisabled
        : switch (kernel.entryState) {
            InjectionEntryState.none => texts.kernelStateMissingEntry,
            InjectionEntryState.conflict => texts.kernelStateConflict,
            _ =>
              kernel.enabled
                  ? texts.configurationEnabled
                  : texts.kernelStateDisabled,
          };
    final pluginState = !cloud.pluginInstalled
        ? texts.notInstalled
        : cloud.enabled
        ? texts.configurationEnabled
        : texts.disabled;
    final kernelColor = kernelReading
        ? colors.onSurfaceVariant
        : kernelReadFailed
        ? colors.warning
        : !kernel.installed
        ? colors.error
        : !kernel.enabled
        ? colors.warning
        : colors.success;
    final cloudColor = cloudReading
        ? colors.onSurfaceVariant
        : cloudReadFailed
        ? colors.warning
        : !cloud.pluginInstalled
        ? colors.error
        : !cloud.enabled
        ? colors.warning
        : colors.success;
    final kernelDescription = kernelReading
        ? texts.captionStatusChecking
        : kernelReadFailed
        ? texts.captionStatusReadFailed
        : '${kernel.version == null ? '' : '${kernel.version} · '}$kernelState';
    final cloudDescription = cloudReading
        ? texts.captionStatusChecking
        : cloudReadFailed
        ? texts.captionStatusReadFailed
        : pluginState;
    final kernelActivity = ComponentActivity(
      id: 'kernel',
      title: texts.kernel,
      description: kernelDescription,
      tooltip: texts.captionKernelDetails(kernelDescription),
      glyph: flapp.AppGlyphs.memory,
      color: kernelColor,
      actionLabel: texts.setupTitle,
      onAction: onSetup,
    );
    final cloudActivity = ComponentActivity(
      id: 'cloud',
      title: texts.cloudRedirectPlugin,
      description: cloudDescription,
      tooltip: texts.captionCloudDetails(cloudDescription),
      glyph: flapp.AppGlyphs.cloudSync,
      color: cloudColor,
      actionLabel: texts.setupTitle,
      onAction: onSetup,
    );
    return ListenableBuilder(
      listenable: Listenable.merge([steamStatus]),
      builder: (context, _) => LiveActivityBar(
        registry: applicationTaskActivities,
        components: [
          ?multiplayer,
          kernelActivity,
          cloudActivity,
          if (steamStatus case final status?) _steamActivity(context, status),
        ],
        expandedCount: expandedCount,
        tasks: tasks,
        onCancelTask: onCancelTask,
      ),
    );
  }

  ComponentActivity _steamActivity(
    BuildContext context,
    SteamClientStatus status,
  ) {
    final texts = context.l10n;
    final colors = context.colorScheme;
    final description = status.busy
        ? texts.captionSteamBusy
        : status.error != null
        ? texts.captionSteamStatusFailed
        : switch (status.running) {
            null => texts.captionStatusChecking,
            true => texts.steamActive,
            false => texts.steamInactive,
          };
    return ComponentActivity(
      id: 'steam',
      title: texts.steamClient,
      description: description,
      tooltip: status.busy || status.error != null || status.running == null
          ? description
          : status.running!
          ? texts.captionSteamRunning
          : texts.captionSteamStopped,
      color: switch (status.running) {
        null => colors.onSurfaceVariant,
        true => colors.success,
        false => colors.error,
      },
      actionLabel: status.running == true
          ? texts.restartSteam
          : texts.startSteam,
      onAction: status.busy
          ? null
          : () async {
              try {
                await status.activate();
              } catch (error) {
                if (context.mounted) appui.showAppError(context, error);
              }
            },
    );
  }
}
