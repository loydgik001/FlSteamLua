import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/settings_store.dart';
import 'preferences_controller.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

class PreferencesPage extends StatefulWidget {
  const PreferencesPage({
    super.key,
    required this.controller,
    required this.settings,
  });

  final PreferencesController controller;
  final SettingsStore settings;

  @override
  State<PreferencesPage> createState() => _PreferencesPageState();
}

class _PreferencesPageState extends State<PreferencesPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    widget.settings.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    widget.settings.removeListener(_changed);
    super.dispose();
  }

  Future<void> _save(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final minimizeToTray = controller.values.setting('minimizeToTray', true);
    return flapp.AppScaffold(
      title: context.l10n.backgroundAndStartupPreferences,
      isLoading: controller.isRefreshingPlatform,
      actions: [
        flapp.DashboardIconButton(
          key: const ValueKey('refresh-preference-state'),
          glyph: flapp.AppGlyphs.refresh,
          tooltip: context.l10n.refreshStartupState,
          onPressed: controller.isRefreshingPlatform
              ? null
              : () => _save(controller.refreshPlatformState),
        ),
      ],
      body: ListView(
        padding: ui.Scrollbar.pageContentPadding(
          context,
          top: flapp.pageContentTopInset,
          bottom: 20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ui.generateSection(
            title: context.l10n.automaticTasks,
            items: [
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('auto-library-refresh'),
                title: Text(context.l10n.refreshTheLibraryAutomatically),
                value: controller.autoRefreshSetting.value,
                onChanged: (value) =>
                    _save(() => controller.setAutoRefresh(value)),
              ),
              _intervalRow(controller),
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('auto-update-check'),
                title: Text(
                  context.l10n.checkForApplicationUpdatesAutomatically,
                ),
                value: controller.autoUpdateSetting.value,
                onChanged: (value) =>
                    _save(() => controller.setAutoUpdateCheck(value)),
              ),
              _updateIntervalRow(
                key: const ValueKey('app-update-interval'),
                title: context.l10n.applicationUpdateCheckInterval,
                enabled: controller.autoUpdateSetting.value,
                value: controller.appUpdateIntervalSetting.value,
                onChanged: (seconds) => _save(
                  () => controller.setAppUpdateIntervalSeconds(seconds),
                ),
              ),
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('auto-kernel-update-check'),
                title: Text(context.l10n.checkForKernelUpdatesAutomatically),
                value: controller.autoKernelUpdateSetting.value,
                onChanged: (value) =>
                    _save(() => controller.setAutoKernelUpdateCheck(value)),
              ),
              _updateIntervalRow(
                key: const ValueKey('kernel-update-interval'),
                title: context.l10n.kernelUpdateCheckInterval,
                enabled: controller.autoKernelUpdateSetting.value,
                value: controller.kernelUpdateIntervalSetting.value,
                onChanged: (seconds) => _save(
                  () => controller.setKernelUpdateIntervalSeconds(seconds),
                ),
              ),
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('auto-steam-signature-update-check'),
                title: Text(context.l10n.checkSteamSignaturesAtStartup),
                value: controller.autoSteamSignatureUpdateSetting.value,
                onChanged: (value) => _save(
                  () => controller.setAutoSteamSignatureUpdateCheck(value),
                ),
              ),
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('auto-cloud-plugin-update-check'),
                title: Text(
                  context.l10n.checkForCloudPluginUpdatesAutomatically,
                ),
                value: controller.autoCloudPluginUpdateSetting.value,
                onChanged: (value) => _save(
                  () => controller.setAutoCloudPluginUpdateCheck(value),
                ),
              ),
              _updateIntervalRow(
                key: const ValueKey('cloud-plugin-update-interval'),
                title: context.l10n.cloudPluginUpdateCheckInterval,
                enabled: controller.autoCloudPluginUpdateSetting.value,
                value: controller.cloudPluginUpdateIntervalSetting.value,
                onChanged: (seconds) => _save(
                  () => controller.setCloudPluginUpdateIntervalSeconds(seconds),
                ),
              ),
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('auto-key-cache-update'),
                title: Text(context.l10n.updateKeySubscriptionsAutomatically),
                value: controller.autoKeyCacheSetting.value,
                onChanged: (value) =>
                    _save(() => controller.setAutoKeyCacheUpdate(value)),
              ),
            ],
          ),
          if (controller.updateError != null)
            _errorCard('${controller.updateError}'),
          ui.generateSection(
            title: context.l10n.startup,
            items: [
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('tray-switch'),
                title: Text(context.l10n.keepRunningInTheTray),
                value: minimizeToTray.value,
                onChanged: (value) => _save(() => minimizeToTray.set(value)),
              ),
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('startup-switch'),
                title: Text(context.l10n.launchFlsteamluaAtSignIn),
                value: controller.startupSetting.value ?? false,
                onChanged: !controller.supportsStartup
                    ? null
                    : (value) =>
                          _save(() => controller.setStartupEnabled(value)),
              ),
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('remember-last-tab'),
                title: Text(context.l10n.rememberLastTab),
                value: controller.rememberLastTabSetting.value,
                onChanged: (value) =>
                    _save(() => controller.setRememberLastTab(value)),
              ),
            ],
          ),
          if (controller.platformError != null)
            _errorCard('${controller.platformError}'),
          if (controller.backgroundError != null)
            _errorCard(
              context.l10n.lastBackgroundTaskFailure(
                (controller.backgroundError).toString(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _intervalRow(PreferencesController controller) {
    final enabled = controller.autoRefreshSetting.value;
    return flapp.ListItem<int>.options(
      key: const ValueKey('library-refresh-interval'),
      title: Text(context.l10n.refreshInterval),
      options: const [15, 30, 60, 300],
      value: controller.refreshSecondsSetting.value,
      textBuilder: (seconds) => context.l10n.seconds('$seconds'),
      onChanged: enabled
          ? (seconds) => _save(() => controller.setRefreshSeconds(seconds))
          : null,
    );
  }

  Widget _updateIntervalRow({
    required Key key,
    required String title,
    required bool enabled,
    required int value,
    required ValueChanged<int> onChanged,
  }) => flapp.ListItem<int>.options(
    key: key,
    title: Text(title),
    options: const [3600, 21600, 86400, 604800],
    value: value,
    textBuilder: (seconds) => switch (seconds) {
      3600 => context.l10n.everyHour,
      86400 => context.l10n.everyDay,
      >= 86400 => context.l10n.everyDays('${seconds ~/ 86400}'),
      _ => context.l10n.everyHours('${seconds ~/ 3600}'),
    },
    onChanged: enabled ? onChanged : null,
  );

  Widget _errorCard(String error) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: ui.Card(
      isError: true,
      inert: true,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SelectableText(error),
      ),
    ),
  );
}
