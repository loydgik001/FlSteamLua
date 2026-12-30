import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;
import 'package:fl_steam_lua/app/presentation/release_notes.dart' as appui;
import 'package:fl_steam_lua/app/presentation/routes.dart' as appui;
import 'package:fl_steam_lua/app/presentation/update_release_sheet.dart'
    as appui;

import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/release_repository.dart';

import '../../core/settings_store.dart';
import '../../core/steam_process_actions.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../preferences/friend_presence_controller.dart';
import '../preferences/friend_presence_settings.dart';
import '../steam/steam_close_action.dart';
import 'kernel_backup_sheet.dart';
import 'kernel_residual_sheet.dart';
import 'kernel_manifest_settings_page.dart';
import 'kernel_toml_channel_page.dart';
import 'kernel_service.dart';

Future<void> showKernelPackagesSheet({
  required BuildContext context,
  required KernelService service,
  required TaskCenter tasks,
  SteamProcessActions? steamProcess,
}) => ui.showModalSideSheet<void>(
  context: context,
  builder: (_) => _KernelPackagesSheet(
    service: service,
    tasks: tasks,
    steamProcess: steamProcess,
  ),
);

Future<bool?> showKernelUpdateSheet(
  BuildContext context,
  KernelUpdateInfo info,
) {
  final package = info.package;
  String normalized(String version) =>
      version.trim().replaceFirst(RegExp(r'^[vV]'), '');
  final isCurrent =
      info.localVersion != null &&
      normalized(info.localVersion!) == normalized(package.version);
  return ui.showModalSideSheet<bool>(
    context: context,
    builder: (sheetContext) => appui.UpdateReleaseSheet(
      title: sheetContext.l10n.openSteamtoolCore,
      version: package.version,
      currentVersion: info.localVersion,
      notes: package.releaseNotes,
      releaseUrl: package.releaseUrl == null
          ? null
          : Uri.tryParse(package.releaseUrl!),
      publishedAt: package.publishedAt,
      isCurrent: isCurrent,
      downloadLabel: isCurrent
          ? sheetContext.l10n.updateReinstall
          : sheetContext.l10n.downloadUpdate,
      onDownload: () => Navigator.pop(sheetContext, true),
    ),
  );
}

Future<bool> showKernelSwitchConfirmation(
  BuildContext context,
  KernelPackage package,
  String title,
) async =>
    await ui.showFloatingDialog<bool>(
      context: context,
      child: Builder(
        builder: (context) => ui.AlertDialog(
          title: title,
          actions: [
            ui.TextButton(
              child: Text(context.l10n.cancel),
              onPressed: () => Navigator.pop(context, false),
            ),
            ui.TextButton(
              child: Text(context.l10n.continueLabel),
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n
                      .currentKernelFilesWillBeBackedUpBeforeInstallingCloseSteamFirst(
                        package.displayName,
                      ),
                ),
                if (package.releaseNotes.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    context.l10n.releaseAnnouncement,
                    style: ui.AppTextStyle.headline.of(context),
                  ),
                  const SizedBox(height: 12),
                  appui.ReleaseNotes(
                    data: package.releaseNotes,
                    baseUrl: package.releaseUrl == null
                        ? null
                        : Uri.tryParse(package.releaseUrl!),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ) ??
    false;

class KernelSettingsPage extends StatefulWidget {
  const KernelSettingsPage({
    super.key,
    required this.service,
    required this.tasks,
    required this.settings,
    this.steamProcess,
    this.friendPresenceSettings,
  });

  final KernelService service;
  final TaskCenter tasks;
  final SettingsStore settings;
  final SteamProcessActions? steamProcess;
  final FriendPresenceSettings? friendPresenceSettings;

  @override
  State<KernelSettingsPage> createState() => _KernelSettingsPageState();
}

class _KernelSettingsPageState extends State<KernelSettingsPage> {
  bool _busy = false;
  late final FriendPresenceController _friendPresence;
  late int _configurationRevision;
  Object? _reportedPresenceError;

  KernelService get service => widget.service;

  @override
  void initState() {
    super.initState();
    _friendPresence = FriendPresenceController(
      widget.friendPresenceSettings ?? FriendPresenceSettings(),
    )..addListener(_presenceChanged);
    _configurationRevision = service.configurationRevision;
    service.addListener(_changed);
    widget.settings.addListener(_changed);
    unawaited(_friendPresence.load(service.installRoot));
    _load();
  }

  Future<void> _load() async {
    try {
      await service.loadLocal();
    } catch (error) {
      _showError(error);
    }
    if (mounted) setState(() {});
  }

  void _changed() {
    final revision = service.configurationRevision;
    final configurationChanged = revision != _configurationRevision;
    _configurationRevision = revision;
    unawaited(
      _friendPresence.load(service.installRoot, force: configurationChanged),
    );
    if (mounted) setState(() {});
  }

  void _presenceChanged() {
    if (!mounted) return;
    setState(() {});
    final error = _friendPresence.error;
    if (error != null && !identical(error, _reportedPresenceError)) {
      appui.showAppFeedback(
        context,
        appui.appErrorText(context, error),
        level: flapp.MessageLevel.error,
        actionState: flapp.MessageActionState(
          actionText: context.l10n.retry,
          action: () =>
              unawaited(_friendPresence.load(service.installRoot, force: true)),
        ),
      );
    }
    _reportedPresenceError = error;
  }

  @override
  void dispose() {
    service.removeListener(_changed);
    widget.settings.removeListener(_changed);
    _friendPresence.dispose();
    super.dispose();
  }

  Future<T?> _run<T>(
    String title,
    Future<T> Function(TaskContext task) action, {
    TaskActivity? activity,
    bool announce = true,
    bool requiresStoppedSteam = false,
  }) async {
    final localeText = context.l10n;
    final steam = widget.steamProcess;
    if (requiresStoppedSteam &&
        steam != null &&
        !await confirmAndStopSteam(context, steam)) {
      return null;
    }
    setState(() => _busy = true);
    Future<T> invoke() => widget.tasks.run(title, action, activity: activity);
    try {
      final result = await invoke();
      if (mounted && announce) {
        appui.showAppSuccess(context, localeText.operationCompleted);
      }
      return result;
    } on SteamRunningException {
      final steam = widget.steamProcess;
      if (steam == null || !mounted) {
        _showError(const SteamRunningException());
        return null;
      }
      try {
        if (!await confirmAndStopSteam(context, steam)) return null;
        final result = await invoke();
        if (mounted && announce) {
          appui.showAppSuccess(context, localeText.operationCompleted);
        }
        return result;
      } on TaskCancelled {
        if (mounted) {
          appui.showAppFeedback(context, localeText.operationCancelled);
        }
      } catch (error) {
        _showError(error);
      }
    } on TaskCancelled {
      if (mounted) {
        appui.showAppFeedback(context, localeText.operationCancelled);
      }
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return null;
  }

  Future<bool> _confirm(String title, String message) async =>
      await appui.AppDialogs.confirm(
        context,
        title: title,
        message: message,
        confirmText: context.l10n.continueLabel,
      ) ??
      false;

  Future<void> _refresh() async {
    if (service.sourceMode == KernelSourceMode.local) {
      await _run(
        context.l10n.refresh,
        (_) => service.loadLocal(),
        announce: false,
      );
    } else {
      await _checkForUpdate();
    }
  }

  Future<void> _showAvailablePackages() async {
    await showKernelPackagesSheet(
      context: context,
      service: service,
      tasks: widget.tasks,
      steamProcess: widget.steamProcess,
    );
    if (mounted) setState(() {});
  }

  Future<void> _setSourceMode(KernelSourceMode mode) async {
    if (service.sourceMode == mode || _busy) return;
    await service.setSourceMode(mode);
    if (mounted) setState(() {});
  }

  Future<void> _editRepository() async {
    final result = await ui.showFormSheet<String>(
      context: context,
      builder: (_) =>
          _KernelRepositoryForm(initialValue: service.repositorySlug),
    );
    if (result == null || !mounted) return;
    await service.setRepository(result);
    await _refresh();
    if (mounted) setState(() {});
  }

  Future<void> _import() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    final path = picked?.files.single.path;
    if (path == null || !mounted) return;
    await _run(
      context.l10n.importKernelPackage,
      (task) => service.importLocal(path, context: task),
    );
  }

  Future<void> _checkForUpdate() async {
    if (service.sourceMode == KernelSourceMode.local) {
      appui.showAppFeedback(context, context.l10n.kernelLocalNoUpdates);
      return;
    }
    final info = await _run(
      context.l10n.checkKernelUpdate,
      (task) => service.checkForUpdate(context: task),
      announce: false,
    );
    if (!mounted || info == null) return;
    await _markUpdateChecked();
    if (!mounted) return;
    final download = await showKernelUpdateSheet(context, info);
    if (download != true || !mounted) return;
    await _switch(info.package, confirm: false);
  }

  Future<void> _installOrUpdate() async {
    if (service.sourceMode == KernelSourceMode.local) {
      await _import();
      return;
    }
    await _checkForUpdate();
  }

  Future<void> _switch(KernelPackage package, {bool confirm = true}) async {
    final localeText = context.l10n;
    if (confirm &&
        !await showKernelSwitchConfirmation(
          context,
          package,
          localeText.switchKernel,
        )) {
      return;
    }
    final result = await _run(
      localeText.switchKernel,
      (task) => service.switchTo(package, context: task),
      activity: ProgressTaskActivity.update,
      announce: false,
      requiresStoppedSteam: true,
    );
    if (!mounted || result == null) return;
    if (result.success) {
      appui.showAppSuccess(context, result.message);
      await _load();
    } else {
      _showError(result.message);
    }
  }

  Future<void> _toggleKernel() async {
    final localeText = context.l10n;
    final installed = service.installed;
    final enabling = !installed.enabled;
    if (!await _confirm(
      enabling ? localeText.enableKernel : localeText.disableKernel,
      localeText.kernelFilesWillBeRenamedAfterSavingABackupCloseSteamFirst,
    )) {
      return;
    }
    await _run(
      enabling ? localeText.enableKernel : localeText.disableKernel,
      (_) => service.setEnabled(enabling),
      requiresStoppedSteam: true,
    );
  }

  Future<void> _setInjectionEntry(InjectionEntry entry) async {
    final localeText = context.l10n;
    if (!await _confirm(
      localeText.changeInjectionEntry,
      localeText.onlyTheSelectedEntryWillRemainActiveCloseSteamFirst,
    )) {
      return;
    }
    await _run(
      localeText.changeInjectionEntry,
      (_) => service.setInjectionEntry(entry),
      requiresStoppedSteam: true,
    );
  }

  Future<void> _setBackupEntryEnabled(bool enabled) async {
    final localeText = context.l10n;
    if (!await _confirm(
      localeText.backupInjectionEntry,
      localeText.kernelFilesWillBeRenamedAfterSavingABackupCloseSteamFirst,
    )) {
      return;
    }
    await _run(
      localeText.backupInjectionEntry,
      (_) => service.setBackupEntryEnabled(enabled),
      requiresStoppedSteam: true,
    );
  }

  Future<void> _scanResiduals() async {
    final changed = await showKernelResidualSheet(
      context: context,
      service: service,
      tasks: widget.tasks,
      steamProcess: widget.steamProcess,
    );
    if (changed == true && mounted) {
      await service.loadLocal();
    }
  }

  Future<void> _showRecoveryBackups() async {
    final localeText = context.l10n;
    final backup = await showKernelBackupSheet(
      context: context,
      service: service,
    );
    if (!mounted || backup == null) return;
    if (!await _confirm(
      localeText.restoreKernelBackup,
      '${localeText.restoreTheseFilesAndRemoveKernelFilesAbsentFromThisSnapshotCloseSteamFirst}\n\n${backup.files.join('\n')}',
    )) {
      return;
    }
    await _run(
      localeText.restoreKernelBackup,
      (task) => service.restore(backup.id, context: task),
      activity: ProgressTaskActivity.backup,
      requiresStoppedSteam: true,
    );
    if (mounted) setState(() {});
  }

  Future<void> _uninstall() async {
    final localeText = context.l10n;
    try {
      final files = await service.previewUninstall();
      if (!mounted) return;
      if (files.isEmpty) {
        appui.showAppError(context, localeText.noInstalledKernelFilesFound);
        return;
      }
      if (!await _confirm(
        localeText.uninstallKernel,
        '${localeText.onlyTheseFilesWillBeRemovedAfterSavingABackupCloseSteamFirst}\n\n${files.join('\n')}',
      )) {
        return;
      }
      await _run(
        localeText.uninstallKernel,
        (_) => service.uninstall(),
        requiresStoppedSteam: true,
      );
    } catch (error) {
      _showError(error);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) appui.showAppError(context, error);
    });
  }

  Future<void> _markUpdateChecked() => widget.settings.set(
    'kernelUpdateLastCheckAt',
    DateTime.now().toUtc().toIso8601String(),
  );

  String _stateLabel(BuildContext context) {
    final installed = service.installed;
    if (!installed.installed) return context.l10n.kernelStateNotInstalled;
    if (installed.disabled) return context.l10n.kernelStateDisabled;
    return switch (installed.entryState) {
      InjectionEntryState.none => context.l10n.kernelStateMissingEntry,
      InjectionEntryState.conflict => context.l10n.kernelStateConflict,
      _ =>
        installed.enabled
            ? context.l10n.configurationEnabled
            : context.l10n.kernelStateDisabled,
    };
  }

  ui.TonalChip _stateChip(BuildContext context) {
    final colors = context.colorScheme;
    final installed = service.installed;
    final healthy =
        installed.installed &&
        installed.enabled &&
        installed.entryState != InjectionEntryState.none &&
        installed.entryState != InjectionEntryState.conflict;
    final warning =
        installed.installed &&
        (!installed.enabled ||
            installed.entryState == InjectionEntryState.none ||
            installed.entryState == InjectionEntryState.conflict);
    final (background, foreground) = healthy
        ? (colors.primaryContainer, colors.onPrimaryContainer)
        : warning
        ? (colors.tertiaryContainer, colors.onTertiaryContainer)
        : (colors.surfaceContainerHighest, colors.onSurfaceVariant);
    return ui.TonalChip(
      label: _stateLabel(context),
      color: background,
      foregroundColor: foreground,
    );
  }

  Widget _repositoryKindChip(BuildContext context) {
    final info = service.repositoryInfo;
    final fork = info?.fork == true;
    final archived = info?.archived == true;
    final colors = context.colorScheme;
    return ui.TonalChip(
      label: archived
          ? context.l10n.repositoryArchived
          : fork
          ? context.l10n.repositoryFork
          : context.l10n.repositoryMainline,
      color: archived
          ? colors.errorContainer
          : fork
          ? colors.tertiaryContainer
          : colors.primaryContainer,
      foregroundColor: archived
          ? colors.onErrorContainer
          : fork
          ? colors.onTertiaryContainer
          : colors.onPrimaryContainer,
    );
  }

  String _entryLabel(BuildContext context) {
    final installed = service.installed;
    if (installed.entryState == InjectionEntryState.external) {
      return context.l10n.flSteamLuaDedicatedLaunch;
    }
    if (installed.entryState == InjectionEntryState.conflict) {
      return context.l10n.kernelStateConflict;
    }
    if (installed.injectionEntry case final entry?) return entry.fileName;
    if (installed.backupEntryEnabled) {
      return InjectionEntry.xinput1_4.fileName;
    }
    return context.l10n.none;
  }

  String _manifestSummary(BuildContext context) {
    final modeName = widget.settings.get<String>(
      'kernelManifestMode',
      KernelManifestMode.builtIn.name,
    );
    final mode = KernelManifestMode.values
        .where((value) => value.name == modeName)
        .firstOrNull;
    return switch (mode) {
      KernelManifestMode.custom =>
        '${context.l10n.manifestModeCustom} · '
            '${widget.settings.get<String>('kernelManifestCustomUrl', '')}',
      KernelManifestMode.localProxy =>
        '${context.l10n.manifestModeLocalProxy} · '
            '${widget.settings.get<List<dynamic>>('kernelManifestSourceIds', const []).length}',
      _ =>
        '${context.l10n.manifestModeBuiltIn} · '
            '${widget.settings.get<String>('kernelManifestProvider', '20770407')}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final localeText = context.l10n;
    final installed = service.installed;
    final canChangeEntry =
        installed.installed &&
        !installed.disabled &&
        !_busy &&
        service.installMode == KernelInstallMode.steamDirectory;
    final primaryEntries = installed.availableInjectionEntries
        .where((entry) => !entry.isBackup)
        .toList();
    final hasBackup = installed.availableInjectionEntries.contains(
      InjectionEntry.xinput1_4,
    );
    final currentPrimary =
        installed.injectionEntry != null &&
            primaryEntries.contains(installed.injectionEntry)
        ? installed.injectionEntry!
        : primaryEntries.firstOrNull;
    return flapp.AppScaffold(
      title: localeText.kernelManagement,
      isLoading: _busy,
      actionGroups: [
        [
          flapp.DashboardIconButton(
            glyph: service.sourceMode == KernelSourceMode.repository
                ? flapp.AppGlyphs.cloudDownload
                : flapp.AppGlyphs.upload,
            tooltip: service.sourceMode == KernelSourceMode.repository
                ? localeText.installOrUpdateKernel
                : localeText.importKernelPackage,
            onPressed: _busy ? null : _installOrUpdate,
          ),
          flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.appsList,
            tooltip: localeText.availablePackages,
            onPressed: _busy ? null : _showAvailablePackages,
          ),
        ],
        [
          flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.undo,
            tooltip: localeText.switchAndRecoveryBackups,
            onPressed: _busy ? null : _showRecoveryBackups,
          ),
          flapp.DashboardIconButton(
            glyph: flapp.AppGlyphs.refresh,
            tooltip: service.sourceMode == KernelSourceMode.repository
                ? localeText.refreshKernelReleases
                : localeText.refresh,
            onPressed: _busy ? null : _refresh,
          ),
        ],
      ],
      body: ListView(
        padding: ui.Scrollbar.pageContentPadding(
          context,
          top: flapp.pageContentTopInset,
          bottom: 28,
        ),
        children: [
          ui.generateSection(
            title: localeText.kernelOverview,
            items: [
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.wrench),
                title: Text(localeText.currentKernel),
                trailing: _stateChip(context),
              ),
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.verified),
                title: Text(localeText.kernelVersion),
                subtitle: Text(installed.version ?? localeText.unknownVersion),
              ),
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.target),
                title: Text(localeText.injectionEntry),
                subtitle: Text(_entryLabel(context)),
              ),
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.profiles),
                title: Text(localeText.localFolder),
                subtitle: SelectableText(
                  service.installRoot.isEmpty
                      ? localeText.selectYourSteamFolderInSettingsFirst
                      : service.installRoot,
                ),
              ),
            ],
          ),
          ui.generateSection(
            footer: localeText.luaPresenceDescription,
            items: [
              flapp.ListItem<bool>.toggle(
                key: const ValueKey('friend-broadcast-switch'),
                title: Text(localeText.broadcastPlayStatusToFriends),
                value: _friendPresence.enabled ?? false,
                onChanged:
                    _friendPresence.enabled == null ||
                        _friendPresence.busy ||
                        _busy ||
                        service.repositorySlug ==
                            kernelArchivedOfficialRepository
                    ? null
                    : _friendPresence.save,
              ),
            ],
          ),
          if (service.installMode == KernelInstallMode.steamDirectory)
            ui.generateSection(
              title: localeText.injectionEntry,
              items: [
                if (primaryEntries.isNotEmpty)
                  flapp.ListItem<InjectionEntry>.options(
                    key: const ValueKey('primary-injection-entry'),
                    leading: const ui.GlyphIcon(
                      flapp.AppGlyphs.target,
                      size: 20,
                    ),
                    title: Text(localeText.primaryInjectionEntry),
                    options: primaryEntries,
                    value: currentPrimary!,
                    textBuilder: (entry) => entry.fileName,
                    onChanged: canChangeEntry ? _setInjectionEntry : null,
                  )
                else if (!hasBackup)
                  ui.DecorationListItem(
                    key: const ValueKey('primary-injection-entry'),
                    leading: const ui.GlyphIcon(
                      flapp.AppGlyphs.target,
                      size: 20,
                    ),
                    title: Text(localeText.primaryInjectionEntry),
                    trailing: Text(localeText.none),
                  ),
                if (hasBackup)
                  flapp.ListItem<bool>.toggle(
                    key: const ValueKey('backup-injection-entry'),
                    leading: const ui.GlyphIcon(
                      flapp.AppGlyphs.target,
                      size: 20,
                    ),
                    title: Text(localeText.backupInjectionEntry),
                    value: installed.backupEntryEnabled,
                    onChanged: canChangeEntry ? _setBackupEntryEnabled : null,
                  ),
              ],
            )
          else
            ui.generateSection(
              title: localeText.injectionEntry,
              items: [
                ui.DecorationListItem(
                  leading: const ui.GlyphIcon(flapp.AppGlyphs.target),
                  title: Text(localeText.flSteamLuaDedicatedLaunch),
                  subtitle: Text(
                    localeText.flSteamLuaDedicatedLaunchDescription,
                  ),
                  trailing: const ui.SelectionCheck(),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: ui.segmentedControlOverhangY,
            ),
            child: ui.SegmentedControl<KernelSourceMode>(
              segments: [
                (
                  KernelSourceMode.repository,
                  localeText.repositorySubscription,
                ),
                (KernelSourceMode.local, localeText.localKernelPackage),
              ],
              value: service.sourceMode,
              onChanged: _busy ? (_) {} : _setSourceMode,
            ),
          ),
          AnimatedSize(
            duration: context.motionDuration(const Duration(milliseconds: 260)),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: ui.FadeBox(
              child: KeyedSubtree(
                key: ValueKey(service.sourceMode),
                child: ui.generateSection(
                  title: localeText.kernelActions,
                  items: [
                    if (service.sourceMode == KernelSourceMode.repository) ...[
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(flapp.AppGlyphs.code),
                        title: Text(localeText.kernelRepository),
                        subtitle: Text(service.repositorySlug),
                        onPressed: _busy ? null : _editRepository,
                        trailing: service.repositoryInfo == null
                            ? const ui.GlyphIcon(
                                flapp.AppGlyphs.chevronForward,
                                size: 18,
                              )
                            : _repositoryKindChip(context),
                      ),
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(
                          flapp.AppGlyphs.connections,
                        ),
                        title: Text(localeText.defaultBranch),
                        subtitle: Text(
                          [
                            service.repositoryInfo?.defaultBranch ??
                                localeText.notRecorded,
                            if (service.repositoryInfo?.parent != null)
                              '${localeText.repositoryFork}: '
                                  '${service.repositoryInfo!.parent}',
                            if (service.repositoryInfo?.pushedAt != null)
                              '${localeText.lastPush}: '
                                  '${service.repositoryInfo!.pushedAt!.toLocal().toString().split('.').first}',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(
                          flapp.AppGlyphs.cloudDownload,
                        ),
                        title: Text(localeText.installOrUpdateKernel),
                        subtitle: Text(localeText.checkKernelUpdate),
                        onPressed: _busy ? null : _installOrUpdate,
                        trailing: const ui.GlyphIcon(
                          flapp.AppGlyphs.chevronForward,
                          size: 18,
                        ),
                      ),
                    ] else
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(flapp.AppGlyphs.upload),
                        title: Text(localeText.importKernelPackage),
                        subtitle: Text(localeText.kernelLocalNoUpdates),
                        onPressed: _busy ? null : _import,
                        trailing: const ui.GlyphIcon(
                          flapp.AppGlyphs.chevronForward,
                          size: 18,
                        ),
                      ),
                    ui.DecorationListItem(
                      leading: const ui.GlyphIcon(flapp.AppGlyphs.appsList),
                      title: Text(localeText.availablePackages),
                      subtitle: Text(
                        service.sourceMode == KernelSourceMode.repository
                            ? service.repositorySlug
                            : '${localeText.localKernelPackage} · '
                                  '${service.visiblePackages.length}',
                      ),
                      onPressed: _busy ? null : _showAvailablePackages,
                      trailing: const ui.GlyphIcon(
                        flapp.AppGlyphs.chevronForward,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ui.generateSection(
            title: localeText.installAndRuntime,
            items: [
              flapp.ListItem<bool>.toggle(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.settings),
                title: Text(
                  installed.enabled
                      ? localeText.disableKernel
                      : localeText.enableKernel,
                ),
                value: installed.installed && installed.enabled,
                onChanged: _busy || !installed.installed
                    ? null
                    : (_) => _toggleKernel(),
              ),
            ],
          ),
          ui.generateSection(
            title: localeText.maintenance,
            items: [
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.cloudDownload),
                title: Text(localeText.manifestSettings),
                subtitle: Text(_manifestSummary(context)),
                onPressed: _busy
                    ? null
                    : () async {
                        await Navigator.of(context).push(
                          appui.buildAppPageRoute<void>(
                            context: context,
                            builder: (_) =>
                                KernelManifestSettingsPage(service: service),
                          ),
                        );
                        if (mounted) setState(() {});
                      },
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
              ui.DecorationListItem(
                key: const ValueKey('steam-compatibility'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.connections),
                title: Text(localeText.steamClientDataChannel),
                subtitle: Text(
                  '${service.tomlChannelSettings.repository} · '
                  '${service.tomlChannelSettings.channel}',
                ),
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).push(
                        appui.buildAppPageRoute<void>(
                          context: context,
                          builder: (_) => KernelTomlChannelPage(
                            service: service,
                            tasks: widget.tasks,
                            steamProcess: widget.steamProcess,
                          ),
                        ),
                      ),
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.search),
                title: Text(localeText.kernelResidualScan),
                subtitle: Text(localeText.kernelResidualScanDescription),
                onPressed: _busy ? null : _scanResiduals,
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.undo),
                title: Text(localeText.switchAndRecoveryBackups),
                subtitle: Text(
                  '${service.backups.length} · ${localeText.backups}',
                ),
                onPressed: _busy ? null : _showRecoveryBackups,
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
              ui.DecorationListItem(
                leading: const ui.GlyphIcon(flapp.AppGlyphs.delete),
                title: Text(
                  localeText.uninstallKernel,
                  style: TextStyle(color: context.colorScheme.error),
                ),
                subtitle: Text(
                  localeText
                      .onlyTheseFilesWillBeRemovedAfterSavingABackupCloseSteamFirst,
                ),
                onPressed: _busy || service.installed.files.isEmpty
                    ? null
                    : _uninstall,
              ),
            ],
          ),
          ui.ListFooter(
            text: '${localeText.repository}: ${service.repositoryRoot}',
          ),
        ],
      ),
    );
  }
}

class _KernelPackagesSheet extends StatefulWidget {
  const _KernelPackagesSheet({
    required this.service,
    required this.tasks,
    this.steamProcess,
  });

  final KernelService service;
  final TaskCenter tasks;
  final SteamProcessActions? steamProcess;

  @override
  State<_KernelPackagesSheet> createState() => _KernelPackagesSheetState();
}

class _KernelPackagesSheetState extends State<_KernelPackagesSheet> {
  bool _busy = false;
  String? _error;

  KernelService get service => widget.service;

  @override
  void initState() {
    super.initState();
    service.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_pull());
    });
  }

  @override
  void dispose() {
    service.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _pull() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (service.sourceMode == KernelSourceMode.repository) {
        await widget.tasks.run(
          context.l10n.refreshKernelReleases,
          (task) => service.refresh(context: task),
        );
      } else {
        await service.loadLocal();
      }
    } on TaskCancelled {
      // The task panel owns cancellation feedback.
    } catch (error) {
      if (mounted) {
        setState(() => _error = appui.appErrorText(context, error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run(
    String title,
    Future<void> Function(TaskContext task) action, {
    TaskActivity? activity,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.tasks.run(title, action, activity: activity);
    } on TaskCancelled {
      // The task panel owns cancellation feedback.
    } catch (error) {
      if (mounted) {
        setState(() => _error = appui.appErrorText(context, error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _switch(KernelPackage package) async {
    if (service.activePackageId == package.id || _busy) return;
    final confirmed = await showKernelSwitchConfirmation(
      context,
      package,
      context.l10n.switchKernel,
    );
    if (confirmed != true || !mounted) return;
    final steam = widget.steamProcess;
    if (steam != null) {
      if (!await confirmAndStopSteam(context, steam) || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.tasks.run(
        context.l10n.switchKernel,
        (task) => service.switchTo(package, context: task),
        activity: ProgressTaskActivity.update,
      );
      if (!mounted) return;
      if (result.success) {
        appui.showAppSuccess(context, result.message);
      } else {
        setState(() => _error = result.message);
      }
    } on TaskCancelled {
      // The task panel owns cancellation feedback.
    } catch (error) {
      if (mounted) {
        setState(() => _error = appui.appErrorText(context, error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download(KernelPackage package) => _run(
    context.l10n.downloadKernel,
    (task) => service.download(package, context: task),
    activity: ProgressTaskActivity.download,
  );

  Future<void> _delete(KernelPackage package) async {
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: context.l10n.deleteCache,
      message: context.l10n.deleteTheCachedPackageBackupsArePreserved(
        package.displayName,
      ),
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    await _run(context.l10n.deleteCache, (_) => service.deletePackage(package));
  }

  Future<void> _import() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    final path = picked?.files.single.path;
    if (path == null || !mounted) return;
    await _run(
      context.l10n.importKernelPackage,
      (task) => service.importLocal(path, context: task),
    );
  }

  String _size(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB'];
    var value = bytes.toDouble();
    var unit = 0;
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    return '${value.toStringAsFixed(value >= 10 || unit == 0 ? 0 : 1)} '
        '${units[unit]}';
  }

  ui.TonalChip _badge(
    BuildContext context,
    String label, {
    bool primary = false,
  }) {
    final colors = context.colorScheme;
    return ui.TonalChip(
      label: label,
      color: primary ? colors.primaryContainer : colors.surfaceContainerHighest,
      foregroundColor: primary
          ? colors.onPrimaryContainer
          : colors.onSurfaceVariant,
    );
  }

  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: context.l10n.availablePackages,
    actions: [
      flapp.SideSheetHeaderButton(
        tooltip: context.l10n.refresh,
        onPressed: _busy ? null : _pull,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh, size: 22),
      ),
      flapp.SideSheetHeaderButton(
        tooltip: context.l10n.importKernelPackage,
        onPressed: _busy ? null : _import,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.upload, size: 22),
      ),
    ],
    body: _error != null
        ? ui.NullStatus(
            label: context.l10n.operationFailed,
            description: _error!,
            illustration: flapp.AppIllustration.error,
            action: ui.TonalButton(
              glyph: flapp.AppGlyphs.refresh,
              label: context.l10n.refresh,
              onPressed: _pull,
            ),
          )
        : _busy && service.visiblePackages.isEmpty
        ? const Center(child: ui.ActivityIndicator.page())
        : ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              flapp.SideSheetScaffold.headerHeight + 16,
              16,
              20 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              if (service.visiblePackages.isEmpty)
                ui.NullStatus(
                  scrollable: false,
                  label: context.l10n.availablePackages,
                  description: service.sourceMode == KernelSourceMode.local
                      ? context.l10n.kernelLocalNoUpdates
                      : context
                            .l10n
                            .refreshToLoadOfficialReleasesOrImportALocalKernelZip,
                  illustration: flapp.AppIllustration.lua,
                  action: ui.TonalButton(
                    glyph: flapp.AppGlyphs.upload,
                    label: context.l10n.importKernelPackage,
                    onPressed: _import,
                  ),
                )
              else
                ui.generateSection(
                  title: context.l10n.availablePackages,
                  items: [
                    for (final package in service.visiblePackages)
                      ui.DecorationListItem(
                        leading: ui.GlyphIcon(
                          package.source == KernelSource.local
                              ? flapp.AppGlyphs.resources
                              : flapp.AppGlyphs.cloudDownload,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                package.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (service.activePackageId == package.id) ...[
                              const SizedBox(width: 8),
                              _badge(
                                context,
                                context.l10n.active,
                                primary: true,
                              ),
                            ],
                            if (service.isCached(package)) ...[
                              const SizedBox(width: 6),
                              _badge(context, context.l10n.cached),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          '${package.version} · '
                          '${package.source == KernelSource.local ? context.l10n.local2 : context.l10n.repositoryPackage} · '
                          '${_size(package.sizeBytes)}',
                        ),
                        onPressed:
                            _busy || service.activePackageId == package.id
                            ? null
                            : () => _switch(package),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!service.isCached(package))
                              IconButton(
                                tooltip: context.l10n.downloadOnly,
                                onPressed: _busy
                                    ? null
                                    : () => _download(package),
                                icon: const ui.GlyphIcon(
                                  flapp.AppGlyphs.cloudDownload,
                                  size: 20,
                                ),
                              ),
                            if (service.isCached(package) &&
                                service.activePackageId != package.id)
                              IconButton(
                                tooltip: context.l10n.deleteCache,
                                onPressed: _busy
                                    ? null
                                    : () => _delete(package),
                                icon: const ui.GlyphIcon(
                                  flapp.AppGlyphs.delete,
                                  size: 20,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),
  );
}

class _KernelRepositoryForm extends StatefulWidget {
  const _KernelRepositoryForm({required this.initialValue});

  final String initialValue;

  @override
  State<_KernelRepositoryForm> createState() => _KernelRepositoryFormState();
}

class _KernelRepositoryFormState extends State<_KernelRepositoryForm> {
  late final TextEditingController _controller;

  String _repositorySubtitle(
    BuildContext context,
    String repository,
    String description,
  ) => repository == kernelDefaultRepository
      ? '$description · ${context.l10n.defaultRepository}'
      : description;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final value = _controller.text.trim();
    if (ReleaseRepository.tryParse(value) == null) {
      appui.showAppError(context, context.l10n.kernelRepositoryHint);
      return;
    }
    Navigator.of(context).pop(value);
  }

  void _fillRepository(String repository) {
    final value = ReleaseRepository.parse(repository).webUrl.toString();
    _controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.kernelRepository,
    onSave: _save,
    children: [
      ui.generateSection(
        items: [
          flapp.FormRow(
            title: context.l10n.kernelRepository,
            trailing: flapp.FormRowTextField(
              controller: _controller,
              autofocus: true,
              hintText: context.l10n.kernelRepositoryHint,
            ),
          ),
        ],
        footer: context.l10n.kernelRepositoryHint,
      ),
      ui.generateSection(
        title: context.l10n.repositoryShortcuts,
        items: [
          ui.DecorationListItem(
            leading: const ui.GlyphIcon(flapp.AppGlyphs.resources),
            title: const Text(kernelMaintainedRepository),
            subtitle: Text(
              _repositorySubtitle(
                context,
                kernelMaintainedRepository,
                context.l10n.repositorySelfMaintained,
              ),
            ),
            onPressed: () => _fillRepository(kernelMaintainedRepository),
            trailing: ui.TonalButton(
              size: ui.TonalButtonSize.compact,
              label: context.l10n.fillRepository,
              onPressed: () => _fillRepository(kernelMaintainedRepository),
            ),
          ),
          ui.DecorationListItem(
            leading: const ui.GlyphIcon(flapp.AppGlyphs.link),
            title: const Text(kernelCommunityRepository),
            subtitle: Text(
              _repositorySubtitle(
                context,
                kernelCommunityRepository,
                context.l10n.repositoryCommunityActive,
              ),
            ),
            onPressed: () => _fillRepository(kernelCommunityRepository),
            trailing: ui.TonalButton(
              size: ui.TonalButtonSize.compact,
              label: context.l10n.fillRepository,
              onPressed: () => _fillRepository(kernelCommunityRepository),
            ),
          ),
          ui.DecorationListItem(
            leading: const ui.GlyphIcon(flapp.AppGlyphs.verified),
            title: const Text(kernelArchivedOfficialRepository),
            subtitle: Text(
              _repositorySubtitle(
                context,
                kernelArchivedOfficialRepository,
                context.l10n.repositoryOfficialArchived,
              ),
            ),
            onPressed: () => _fillRepository(kernelArchivedOfficialRepository),
            trailing: ui.TonalButton(
              size: ui.TonalButtonSize.compact,
              label: context.l10n.fillRepository,
              onPressed: () =>
                  _fillRepository(kernelArchivedOfficialRepository),
            ),
          ),
        ],
        footer: context.l10n.repositoryShortcutsDescription,
      ),
    ],
  );
}
