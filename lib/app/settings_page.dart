import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;
import 'package:fl_steam_lua/app/presentation/license_page.dart' as appui;
import 'package:fl_steam_lua/app/presentation/release_notes.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;
import 'package:fl_steam_lua/app/presentation/update_release_sheet.dart'
    as appui;

import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import '../core/app_changelog.dart';
import '../core/app_release.dart';
import '../core/game_launch_mode.dart';
import '../core/release_repository.dart';
import '../core/settings_store.dart';
import '../features/cloud/cloud_redirect_plugin_page.dart';
import '../features/kernel/kernel_install_paths.dart';
import '../features/kernel/kernel_models.dart';
import '../features/kernel/kernel_settings_page.dart';
import '../features/library/game_launch_presentation.dart';
import '../features/library/lua_directories_page.dart';
import '../features/library/library_service.dart';
import '../features/logs/logs_page.dart';
import '../features/network/network_settings_page.dart';
import '../features/preferences/preferences_controller.dart';
import '../features/preferences/preferences_page.dart';
import '../features/preferences/settings_controller.dart';
import '../features/steam/steam_close_action.dart';
import '../features/steam/steam_purification_action.dart';
import '../features/store/steam_store_integration_page.dart';
import '../features/tools/tool_pages.dart';
import '../platform/desktop/update_service.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'app_services.dart';
import 'data_management_page.dart';
import 'kernel_installation_page.dart';
import 'quick_start_page.dart';
import 'support_sheet.dart';
import 'theme_settings_page.dart';
import 'widgets.dart';

String _themeValue(BuildContext context, String theme) => switch (theme) {
  'light' => context.l10n.light,
  'dark' => context.l10n.dark,
  _ => context.l10n.followSystem,
};

final _activeUpdateFlows = <BuildContext>{};

Future<void> showApplicationUpdateFlow({
  required BuildContext context,
  required AppServices services,
  required ApplicationRelease release,
}) async {
  final root = Navigator.of(context, rootNavigator: true).overlay!.context;
  if (!_activeUpdateFlows.add(root)) return;
  try {
    final download = await ui.showModalSideSheet<bool>(
      context: root,
      builder: (_) => ReleaseSheet(release: release),
    );
    if (download != true || !root.mounted) return;
    final file = await services.preferences.downloadApplicationUpdate(release);
    if (!root.mounted) return;
    final installer =
        Platform.isWindows && p.extension(file.path).toLowerCase() == '.exe';
    if (installer) {
      final install = await appui.AppDialogs.confirm(
        root,
        title: root.l10n.updateReadyTitle,
        message: root.l10n.updateReadyDescription,
        cancelText: root.l10n.later,
        confirmText: root.l10n.installUpdateNow,
      );
      if (!root.mounted) return;
      if (install == true) {
        await Process.start(
          file.path,
          const [],
          mode: ProcessStartMode.detached,
        );
        return;
      }
    }
    appui.showAppFeedback(
      root,
      root.l10n.updateDownloaded(file.path),
      level: flapp.MessageLevel.success,
      actionState: flapp.MessageActionState(
        actionText: root.l10n.openFolder2,
        action: () => Process.start('explorer.exe', [
          file.parent.path,
        ], mode: ProcessStartMode.detached),
      ),
    );
  } catch (error) {
    if (root.mounted) appui.showAppError(root, error);
  } finally {
    _activeUpdateFlows.remove(root);
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.services,
    required this.onOpenPage,
  });

  final AppServices services;
  final void Function(Widget) onOpenPage;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([services.kernel, services.cloud]),
    builder: (context, _) => _buildSettings(context),
  );

  Widget _buildSettings(BuildContext context) {
    final settings = services.settings;
    final values = SettingsController.forStore(settings);
    final locale = resolveAppLocale(values.setting('language', 'zh').value);
    final kernel = services.kernel.installed;
    return flapp.AppScaffold(
      title: context.l10n.settings,
      body: ListView(
        padding: ui.Scrollbar.pageContentPadding(
          context,
          top: flapp.pageContentTopInset,
          bottom: 20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ui.generateSection(
            title: context.l10n.generalGroup,
            items: [
              _SettingsRow(
                key: const ValueKey('quick-start-settings'),
                glyph: flapp.AppGlyphs.layers,
                title: context.l10n.quickStart,
                onPressed: () => onOpenPage(QuickStartPage(services: services)),
              ),
              flapp.ListItem<Locale>.options(
                key: const ValueKey('language-selector'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.language, size: 20),
                title: Text(context.l10n.displayLanguage),
                options: AppLocalizations.supportedLocales,
                value: locale,
                textBuilder: (option) =>
                    lookupAppLocalizations(option).languageName,
                onChanged: (option) => showAction(context, () async {
                  await values
                      .setting('language', 'zh')
                      .set(option.toLanguageTag());
                }),
              ),
              _SettingsRow(
                key: const ValueKey('theme-settings'),
                glyph: flapp.AppGlyphs.paintbrush,
                title: context.l10n.theme,
                subtitle: Text(_themeValue(context, values.theme.value)),
                onPressed: () =>
                    onOpenPage(ThemeSettingsPage(settings: settings)),
              ),
              flapp.ListItem<GameLaunchMode>.options(
                key: const ValueKey('game-launch-mode-selector'),
                leading: ui.GlyphIcon(flapp.AppGlyphs.playPause(0), size: 20),
                title: Text(context.l10n.defaultGameLaunchMethod),
                subtitle: Text(
                  gameLaunchModeDescription(
                    context.l10n,
                    values.gameLaunchMode.value,
                  ),
                ),
                options: GameLaunchMode.values,
                value: values.gameLaunchMode.value,
                textBuilder: (mode) => gameLaunchModeLabel(context.l10n, mode),
                onChanged: (mode) =>
                    showAction(context, () => values.gameLaunchMode.set(mode)),
              ),
              _SettingsRow(
                key: const ValueKey('steam-file-settings'),
                glyph: flapp.AppGlyphs.resources,
                title: context.l10n.steamClientSettings,
                onPressed: () => onOpenPage(SteamFilesPage(services: services)),
              ),
              _SettingsRow(
                key: const ValueKey('lua-directories-settings'),
                glyph: flapp.AppGlyphs.code,
                title: context.l10n.luaDirectories,
                onPressed: settings.steamPath.isEmpty
                    ? null
                    : () => onOpenPage(
                        LuaDirectoriesPage(
                          steamPath: settings.steamPath,
                          configRoot: kernelInstallRootOf(settings),
                          onSaved: () async {
                            await services.library.scan();
                            await services.lanTransfer.refreshDirectories();
                          },
                        ),
                      ),
              ),
              _SettingsRow(
                key: const ValueKey('steam-store-integration-settings'),
                glyph: flapp.AppGlyphs.link,
                title: context.l10n.steamStoreIntegration,
                onPressed: () => onOpenPage(
                  SteamStoreIntegrationPage(
                    extensions: services.storeExtensions,
                  ),
                ),
              ),
              _SettingsRow(
                key: const ValueKey('data-management-settings'),
                glyph: flapp.AppGlyphs.broom,
                title: context.l10n.dataManagement,
                onPressed: () =>
                    onOpenPage(DataManagementPage(services: services)),
              ),
            ],
          ),
          ui.generateSection(
            title: context.l10n.coreAndPlugins,
            items: [
              _SettingsRow(
                key: const ValueKey('kernel-installation-settings'),
                glyph: flapp.AppGlyphs.layers,
                title: context.l10n.installationMode,
                subtitle: Text(
                  services.kernel.installMode ==
                          KernelInstallMode.dedicatedDirectory
                      ? context.l10n.flSteamLuaDirectoryInstallation
                      : context.l10n.steamDirectoryInstallation,
                ),
                onPressed: () =>
                    onOpenPage(KernelInstallationPage(services: services)),
              ),
              _SettingsRow(
                glyph: flapp.AppGlyphs.memory,
                title: context.l10n.openSteamtoolCore,
                subtitle: Text(
                  kernel.installed
                      ? kernel.version ?? context.l10n.unknownVersion
                      : context.l10n.notInstalled,
                ),
                onPressed: () => onOpenPage(
                  KernelSettingsPage(
                    service: services.kernel,
                    tasks: services.tasks,
                    settings: services.settings,
                    steamProcess: services.library.processActions,
                  ),
                ),
              ),
              _SettingsRow(
                glyph: flapp.AppGlyphs.cloudSync,
                title: context.l10n.cloudRedirectPlugin,
                subtitle: Text(
                  services.cloud.status.enabled
                      ? services.cloud.provider
                      : context.l10n.disabled,
                ),
                onPressed: () => onOpenPage(
                  CloudRedirectPluginPage(
                    service: services.cloud,
                    tasks: services.tasks,
                    steamProcess: services.library.processActions,
                  ),
                ),
              ),
            ],
          ),
          ui.generateSection(
            title: context.l10n.downloadsAndNetwork,
            items: [
              _SettingsRow(
                glyph: flapp.AppGlyphs.vpn,
                title: context.l10n.networkAndDownloadSources,
                onPressed: () => onOpenPage(
                  NetworkSettingsPage(
                    settings: settings,
                    tasks: services.tasks,
                  ),
                ),
              ),
              _SettingsRow(
                key: const ValueKey('background-startup-settings'),
                glyph: flapp.AppGlyphs.sliders,
                title: context.l10n.backgroundAndStartupPreferences,
                onPressed: () => onOpenPage(
                  PreferencesPage(
                    controller: services.preferences,
                    settings: settings,
                  ),
                ),
              ),
            ],
          ),
          ui.generateSection(
            title: context.l10n.other,
            items: [
              _SettingsRow(
                key: const ValueKey('logs-settings'),
                glyph: flapp.AppGlyphs.logs,
                title: context.l10n.logsTitle,
                onPressed: () => onOpenPage(
                  LogsPage(service: services.logs, settings: settings),
                ),
              ),
              _SettingsRow(
                key: const ValueKey('diagnostics-settings'),
                glyph: flapp.AppGlyphs.status,
                title: context.l10n.environmentDiagnostics,
                onPressed: () => onOpenPage(
                  DiagnosticsPage(service: services.tools.service),
                ),
              ),
              _SettingsRow(
                key: const ValueKey('about-settings'),
                glyph: flapp.AppGlyphs.info,
                title: context.l10n.aboutFlsteamlua,
                subtitle: Text('v$appVersion'),
                onPressed: () => onOpenPage(AboutPage(services: services)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    super.key,
    required this.glyph,
    required this.title,
    this.subtitle,
    required this.onPressed,
  });

  final ui.Glyph glyph;
  final String title;
  final Widget? subtitle;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ui.DecorationListItem(
    leading: ui.GlyphIcon(glyph, size: 20),
    title: Text(title),
    subtitle: subtitle,
    onPressed: onPressed,
    trailing: ui.GlyphIcon(
      flapp.AppGlyphs.chevronForward,
      size: 18,
      color: context.colorScheme.onSurfaceVariant,
    ),
  );
}

class SteamFilesPage extends StatefulWidget {
  const SteamFilesPage({super.key, required this.services});

  final AppServices services;

  @override
  State<SteamFilesPage> createState() => _SteamFilesPageState();
}

class _SteamFilesPageState extends State<SteamFilesPage> {
  late final TextEditingController _steamPath;
  bool _saving = false;
  bool _triggeringSteamUpdate = false;

  SettingsStore get settings => widget.services.settings;
  PreferencesController get preferences => widget.services.preferences;
  SteamUpdateControlController get _updates =>
      widget.services.library.steamUpdateControl;

  @override
  void initState() {
    super.initState();
    _steamPath = TextEditingController(text: settings.steamPath);
    preferences.addListener(_preferencesChanged);
    widget.services.library.steamUpdateChanges.addListener(_preferencesChanged);
    unawaited(_loadUpdateControl());
  }

  @override
  void dispose() {
    preferences.removeListener(_preferencesChanged);
    widget.services.library.steamUpdateChanges.removeListener(
      _preferencesChanged,
    );
    _steamPath.dispose();
    super.dispose();
  }

  void _preferencesChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _pickDirectory(TextEditingController controller) async {
    final localeText = context.l10n;
    final selected = await FilePicker.platform.getDirectoryPath(
      dialogTitle: localeText.chooseAFolder,
      initialDirectory:
          controller.text.isNotEmpty &&
              await Directory(controller.text).exists()
          ? controller.text
          : null,
    );
    if (selected != null && mounted) setState(() => controller.text = selected);
  }

  Future<void> _editPath(
    TextEditingController controller,
    String title,
    String hint,
  ) async {
    final value = await ui.showFloatingDialog<String>(
      context: context,
      child: Builder(
        builder: (context) => ui.InputDialog(
          title: title,
          value: controller.text,
          hintText: hint,
        ),
      ),
    );
    if (value != null && mounted) {
      setState(() => controller.text = value.trim());
    }
  }

  Future<void> _savePaths() async {
    final localeText = context.l10n;
    setState(() => _saving = true);
    try {
      final steam = _steamPath.text.trim();
      if (steam.isEmpty || !await File(p.join(steam, 'steam.exe')).exists()) {
        throw FormatException(
          localeText.chooseTheSteamInstallationFolderContainingSteamExe,
        );
      }
      await settings.set('steamPath', p.normalize(p.absolute(steam)));
      await widget.services.tasks.run(
        localeText.refreshGameLibrary,
        (task) => widget.services.library.scan(context: task),
      );
      await widget.services.kernel.syncManifestConfiguration();
      await widget.services.lanTransfer.refreshDirectories();
      if (!await _refreshPreferences()) return;
      await _loadUpdateControl();
      if (mounted) {
        appui.showAppSuccess(
          context,
          localeText.pathsSavedAndGameLibraryRefreshed,
        );
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _loadUpdateControl() async {
    try {
      await widget.services.library.readSteamUpdateControl();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _setUpdateControl({
    bool? disableUpdateCheck,
    bool? disableForcedUpdate,
  }) async {
    final updates = _updates;
    if (updates.confirmed == null) return;
    try {
      if (!await confirmAndStopSteam(
        context,
        widget.services.library.processActions,
      )) {
        return;
      }
      if (!mounted) return;
      if (disableUpdateCheck != null) {
        await updates.disableUpdateCheck.set(disableUpdateCheck);
      } else {
        await updates.disableForcedUpdate.set(disableForcedUpdate!);
      }
      if (!mounted) return;
      appui.showAppSuccess(context, context.l10n.operationCompleted);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<bool> _refreshPreferences() async {
    try {
      await preferences.refreshPlatformState();
      final error = preferences.platformError;
      if (error != null) {
        if (mounted) appui.showAppError(context, error);
        return false;
      }
      return true;
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
      return false;
    }
  }

  Future<void> _setOfflineMode(bool value) async {
    try {
      await preferences.setOfflineMode(value);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _triggerSteamUpdate() async {
    if (_triggeringSteamUpdate) return;
    setState(() => _triggeringSteamUpdate = true);
    try {
      final confirmed = await appui.AppDialogs.confirm(
        context,
        title: context.l10n.triggerSteamUpdate,
        message: context.l10n.triggerSteamUpdateDescription,
        confirmText: context.l10n.continueLabel,
      );
      if (confirmed != true || !mounted) return;
      await widget.services.tasks.run(
        context.l10n.triggerSteamUpdate,
        (_) => widget.services.library.triggerSteamUpdate(),
      );
      await widget.services.steamStatus.refresh();
      if (mounted) {
        appui.showAppSuccess(context, context.l10n.steamUpdateTriggered);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _triggeringSteamUpdate = false);
    }
  }

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: context.l10n.steamClientSettings,
    isLoading: _saving || preferences.isRefreshingPlatform,
    actions: [
      flapp.DashboardIconButton(
        key: const ValueKey('refresh-steam-state'),
        glyph: flapp.AppGlyphs.refresh,
        tooltip: context.l10n.refreshSteamState,
        onPressed: preferences.isRefreshingPlatform
            ? null
            : _refreshPreferences,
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
          title: context.l10n.steamInstallationFolder,
          items: [
            ui.DecorationListItem(
              key: const ValueKey('steam-path-row'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.resources),
              title: Text(context.l10n.steamInstallationFolder),
              subtitle: Text(
                _steamPath.text.isEmpty
                    ? context.l10n.notConfigured
                    : _steamPath.text,
              ),
              onPressed: () =>
                  showAction(context, () => _pickDirectory(_steamPath)),
              trailing: ui.IconButton(
                key: const ValueKey('steam-path-field'),
                tooltip: context.l10n.edit,
                onPressed: () => _editPath(
                  _steamPath,
                  context.l10n.steamInstallationFolder,
                  context.l10n.theFolderContainingSteamExe,
                ),
                icon: const ui.GlyphIcon(flapp.AppGlyphs.edit, size: 18),
              ),
            ),
            ui.DecorationListItem(
              key: const ValueKey('save-paths'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.checkCircle),
              title: Text(context.l10n.saveAndRefreshLibrary),
              onPressed: _saving ? null : _savePaths,
              trailing: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: ui.ActivityIndicator(size: 18),
                    )
                  : const ui.GlyphIcon(
                      flapp.AppGlyphs.chevronForward,
                      size: 18,
                    ),
            ),
          ],
          footer:
              context.l10n.chooseTheSteamInstallationFolderContainingSteamExe,
        ),
        ui.generateSection(
          title: context.l10n.steamState,
          items: [
            ui.DecorationListItem(
              key: const ValueKey('open-steam-console'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.code),
              title: Text(context.l10n.openSteamConsole),
              onPressed: () =>
                  showAction(context, widget.services.library.openSteamConsole),
              trailing: const ui.GlyphIcon(
                flapp.AppGlyphs.chevronForward,
                size: 18,
              ),
            ),
            flapp.ListItem<bool>.toggle(
              key: const ValueKey('steam-offline-switch'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.vpn),
              title: Text(context.l10n.steamOfflineMode),
              value: preferences.offlineSetting.value ?? false,
              onChanged: preferences.offlineEnabled == null
                  ? null
                  : _setOfflineMode,
            ),
            if (preferences.offlineEnabled == null)
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.info),
                title: Text(
                  context
                      .l10n
                      .noRecentSteamAccountWasReadSignInToSteamThenRefreshTheState,
                ),
              ),
          ],
        ),
        ui.generateSection(
          title: context.l10n.steamUpdateControl,
          items: [
            flapp.ListItem<bool>.toggle(
              key: const ValueKey('disable-steam-update-check'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
              title: Text(context.l10n.steamUpdateChecks),
              subtitle: Text(
                (_updates.disableUpdateCheck.value ?? false)
                    ? context.l10n.blockedSetting
                    : context.l10n.allowedSetting,
              ),
              value: !(_updates.disableUpdateCheck.value ?? false),
              onChanged:
                  _triggeringSteamUpdate ||
                      _updates.disableUpdateCheck.confirmed == null
                  ? null
                  : (value) => _setUpdateControl(disableUpdateCheck: !value),
            ),
            flapp.ListItem<bool>.toggle(
              key: const ValueKey('disable-steam-forced-update'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.cloudDownload),
              title: Text(context.l10n.steamForcedUpdates),
              subtitle: Text(
                (_updates.disableForcedUpdate.value ?? false)
                    ? context.l10n.blockedSetting
                    : context.l10n.allowedSetting,
              ),
              value: !(_updates.disableForcedUpdate.value ?? false),
              onChanged:
                  _triggeringSteamUpdate ||
                      _updates.disableForcedUpdate.confirmed == null
                  ? null
                  : (value) => _setUpdateControl(disableForcedUpdate: !value),
            ),
            ui.DecorationListItem(
              key: const ValueKey('trigger-steam-update'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.cloudDownload),
              title: Text(context.l10n.triggerSteamUpdate),
              subtitle: Text(context.l10n.triggerSteamUpdateHint),
              onPressed: _triggeringSteamUpdate || _saving
                  ? null
                  : _triggerSteamUpdate,
              trailing: _triggeringSteamUpdate
                  ? const ui.ActivityIndicator(size: 18)
                  : const ui.GlyphIcon(
                      flapp.AppGlyphs.chevronForward,
                      size: 18,
                    ),
            ),
          ],
          footer: context.l10n.steamUpdateControlDescription,
        ),
        ui.generateSection(
          items: [
            SteamPurificationRow(
              key: const ValueKey('steam-client-purification'),
              services: widget.services,
              enabled: !_saving && !preferences.isRefreshingPlatform,
            ),
          ],
        ),
      ],
    ),
  );
}

class AboutPage extends StatefulWidget {
  const AboutPage({super.key, required this.services});

  final AppServices services;

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  bool _checking = false;
  List<AppChangelog> _changelogs = const [];

  PreferencesController get preferences => widget.services.preferences;
  SettingsStore get settings => widget.services.settings;

  @override
  void initState() {
    super.initState();
    preferences.addListener(_changed);
    _loadChangelogs();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _loadChangelogs() async {
    try {
      final data = await rootBundle.loadString('CHANGELOG.md');
      final changelogs = parseAppChangelogs(data);
      if (mounted) setState(() => _changelogs = changelogs);
    } on Object catch (error) {
      debugPrint('Could not load CHANGELOG.md: $error');
    }
  }

  @override
  void dispose() {
    preferences.removeListener(_changed);
    super.dispose();
  }

  Future<void> _checkUpdate() async {
    setState(() => _checking = true);
    try {
      final release = await preferences.checkUpdates();
      if (!mounted) return;
      if (release == null) {
        appui.showAppFeedback(
          context,
          context.l10n.youAreUsingTheLatestPublishedVersion,
          level: flapp.MessageLevel.success,
        );
      } else {
        await _showRelease(release);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _showRelease(ApplicationRelease release) async {
    await showApplicationUpdateFlow(
      context: context,
      services: widget.services,
      release: release,
    );
  }

  Future<void> _showChangelogHistory() async {
    await ui.showModalSideSheet<void>(
      context: context,
      builder: (sheetContext) => ChangelogHistorySheet(changelogs: _changelogs),
    );
  }

  @override
  Widget build(BuildContext context) => flapp.AppScaffold(
    title: context.l10n.aboutFlsteamlua,
    isLoading: _checking || preferences.isCheckingUpdate,
    body: ListView(
      padding: ui.Scrollbar.pageContentPadding(
        context,
        top: flapp.pageContentTopInset,
        bottom: 20 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
          child: Column(
            children: [
              Image.asset(
                'assets/branding/app.png',
                width: 96,
                height: 96,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.square(
                  dimension: 96,
                  child: ui.GlyphIcon(flapp.AppGlyphs.appsList, size: 40),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'FlSteamLua',
                style: ui.AppTextStyle.title2.of(context, emphasized: true),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  flapp.DashboardChip(
                    label: 'v$appVersion',
                    tone: flapp.DashboardChipTone.ok,
                  ),
                  const flapp.DashboardChip(label: 'GPL-3.0'),
                ],
              ),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  context
                      .l10n
                      .anOpenSourceDesktopCompanionForYourLibraryAchievementsAndSaves,
                  textAlign: TextAlign.center,
                  style: ui.AppTextStyle.subheadline
                      .of(context)
                      .copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                ),
              ),
            ],
          ),
        ),
        ui.generateSection(
          title: context.l10n.applicationUpdates,
          items: [
            flapp.ListItem<RepositoryHost>.options(
              key: const ValueKey('app-update-source'),
              leading: const _AboutGlyphBadge(glyph: flapp.AppGlyphs.link),
              title: Text(context.l10n.appUpdateSource),
              options: RepositoryHost.values,
              value: settings.appUpdateSource,
              textBuilder: (source) => source == RepositoryHost.gitee
                  ? context.l10n.giteeSource
                  : context.l10n.githubSource,
              onChanged: _checking || preferences.isCheckingUpdate
                  ? null
                  : (source) => showAction(
                      context,
                      () => settings.set('appUpdateSource', source.name),
                    ),
            ),
            ui.DecorationListItem(
              key: const ValueKey('check-update'),
              leading: const _AboutGlyphBadge(
                glyph: flapp.AppGlyphs.cloudDownload,
              ),
              title: Text(context.l10n.checkForUpdates),
              subtitle: Text('v$appVersion'),
              onPressed: _checking || preferences.isCheckingUpdate
                  ? null
                  : _checkUpdate,
              trailing: _checking || preferences.isCheckingUpdate
                  ? const SizedBox.square(
                      dimension: 18,
                      child: ui.ActivityIndicator(size: 18),
                    )
                  : const ui.GlyphIcon(flapp.AppGlyphs.refresh, size: 18),
            ),
            ui.DecorationListItem(
              key: const ValueKey('view-changelog-history'),
              leading: const _AboutGlyphBadge(glyph: flapp.AppGlyphs.clock),
              title: Text(context.l10n.viewChangelogHistory),
              onPressed: _changelogs.isEmpty ? null : _showChangelogHistory,
              trailing: const ui.GlyphIcon(
                flapp.AppGlyphs.chevronForward,
                size: 18,
              ),
            ),
          ],
        ),
        ui.generateSection(
          title: context.l10n.projectThanks,
          items: [
            _AboutLinkRow(
              key: const ValueKey('project-thanks-flclash'),
              glyph: flapp.AppGlyphs.code,
              title: 'FlClash',
              url: 'https://github.com/chen08209/FlClash',
            ),
          ],
        ),
        ui.generateSection(
          title: context.l10n.other,
          items: [
            ui.DecorationListItem(
              key: const ValueKey('feedback-group-entry'),
              leading: const _AboutGlyphBadge(glyph: flapp.AppGlyphs.send),
              title: Text(context.l10n.feedbackGroup),
              subtitle: const Text('QQ $feedbackGroupNumber'),
              onPressed: () => showFeedbackGroupSheet(context),
              trailing: const ui.GlyphIcon(
                flapp.AppGlyphs.chevronForward,
                size: 18,
              ),
            ),
            ui.DecorationListItem(
              key: const ValueKey('support-author-entry'),
              leading: const _AboutGlyphBadge(glyph: flapp.AppGlyphs.coffee),
              title: Text(context.l10n.supportAuthor),
              onPressed: () => showSupportAuthorSheet(context),
              trailing: const ui.GlyphIcon(
                flapp.AppGlyphs.chevronForward,
                size: 18,
              ),
            ),
            ui.DecorationListItem(
              key: const ValueKey('open-licenses'),
              leading: const _AboutGlyphBadge(glyph: flapp.AppGlyphs.resources),
              title: Text(context.l10n.openSourceLicenses),
              onPressed: () => Navigator.of(context).push(
                appui.buildAppPageRoute<void>(
                  context: context,
                  builder: (_) => const appui.AppLicensePage(),
                ),
              ),
              trailing: const ui.GlyphIcon(
                flapp.AppGlyphs.chevronForward,
                size: 18,
              ),
            ),
            _AboutLinkRow(
              key: const ValueKey('project-github-entry'),
              glyph: flapp.AppGlyphs.code,
              title: 'GitHub',
              url: 'https://github.com/$appRepository',
            ),
            _AboutLinkRow(
              key: const ValueKey('project-gitee-entry'),
              glyph: flapp.AppGlyphs.link,
              title: 'Gitee',
              url: appGiteeRepository,
            ),
          ],
        ),
      ],
    ),
  );
}

class _AboutLinkRow extends StatelessWidget {
  const _AboutLinkRow({
    super.key,
    required this.glyph,
    required this.title,
    required this.url,
  });

  final ui.Glyph glyph;
  final String title;
  final String url;

  @override
  Widget build(BuildContext context) {
    final uri = Uri.parse(url);
    return ui.DecorationListItem(
      leading: _AboutGlyphBadge(glyph: glyph),
      title: Text(title),
      subtitle: Text(
        '${uri.host}${uri.path}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onPressed: () => showAction(context, () async {
        if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          throw StateError('Cannot open $title');
        }
      }),
      trailing: const ui.GlyphIcon(flapp.AppGlyphs.openExternal, size: 18),
    );
  }
}

class _AboutGlyphBadge extends StatelessWidget {
  const _AboutGlyphBadge({required this.glyph});

  final ui.Glyph glyph;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: context.raisedSurfaceLevel.colorOf(context.colorScheme),
      shape: ui.AppShape.md,
    ),
    child: SizedBox.square(
      dimension: 40,
      child: Center(
        child: ui.GlyphIcon(
          glyph,
          size: 20,
          color: context.colorScheme.onSurfaceVariant,
        ),
      ),
    ),
  );
}

class ChangelogHistorySheet extends StatelessWidget {
  const ChangelogHistorySheet({super.key, required this.changelogs});

  final List<AppChangelog> changelogs;

  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: context.l10n.viewChangelogHistory,
    body: ListView.separated(
      padding: EdgeInsets.fromLTRB(
        24,
        flapp.SideSheetScaffold.headerHeight + 16,
        24,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: changelogs.length,
      separatorBuilder: (_, _) => const ui.Divider(height: 28),
      itemBuilder: (context, index) {
        final changelog = changelogs[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'v${changelog.version}',
                  style: ui.AppTextStyle.headline.of(context),
                ),
                if (changelog.date case final date?) ui.MetaChip(label: date),
              ],
            ),
            const SizedBox(height: 12),
            LocalReleaseNotes(changelog: changelog),
          ],
        );
      },
    ),
  );
}

class ReleaseSheet extends StatelessWidget {
  const ReleaseSheet({super.key, required this.release});

  final ApplicationRelease release;

  @override
  Widget build(BuildContext context) => appui.UpdateReleaseSheet(
    title: 'FlSteamLua',
    version: release.version,
    currentVersion: appVersion,
    notes: release.notes,
    releaseUrl: release.url,
    publishedAt: release.publishedAt,
    onDownload: release.windowsAsset == null
        ? null
        : () => Navigator.pop(context, true),
  );
}

class LocalReleaseNotes extends StatelessWidget {
  const LocalReleaseNotes({super.key, required this.changelog});

  final AppChangelog changelog;

  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    final displayMarkdown = language == 'zh'
        ? _localizedSection(changelog.markdown, '中文', 'English')
        : _localizedSection(changelog.markdown, 'English');
    return appui.ReleaseNotes(
      data: displayMarkdown,
      baseUrl: Uri.https(
        'github.com',
        '/$appRepository/releases/tag/v${changelog.version}',
      ),
    );
  }

  String _localizedSection(
    String markdown,
    String language, [
    String? nextLanguage,
  ]) {
    final heading = '### $language';
    final start = markdown.indexOf(heading);
    if (start < 0) return markdown;
    final contentStart = start + heading.length;
    final next = nextLanguage == null
        ? markdown.length
        : markdown.indexOf('### $nextLanguage', contentStart);
    return markdown
        .substring(contentStart, next < 0 ? markdown.length : next)
        .trim();
  }
}
