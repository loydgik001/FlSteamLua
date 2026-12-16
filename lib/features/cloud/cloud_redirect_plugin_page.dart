import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/update_release_sheet.dart'
    as appui;

import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/steam_process_actions.dart';
import '../../core/release_repository.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';
import '../../platform/desktop/folder_launcher.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'cloud_workflows.dart';
import 'cloud_service.dart';
import 'cloud_recovery_sheet.dart';

Future<bool?> showCloudPluginUpdateSheet(
  BuildContext context, {
  required CloudPluginRelease release,
  required CloudPluginStatus status,
  required CloudPluginInstallation? installation,
}) {
  final currentVersion = status.installed
      ? status.managedVersion ?? status.version
      : null;
  String normalizeVersion(String value) =>
      value.trim().replaceFirst(RegExp('^[vV]'), '');
  final isCurrent =
      currentVersion != null &&
      normalizeVersion(currentVersion) == normalizeVersion(release.tag) &&
      (installation == null ||
          installation.repository == release.repository.value);
  return ui.showModalSideSheet<bool>(
    context: context,
    builder: (context) => appui.UpdateReleaseSheet(
      title: context.l10n.cloudRedirectPlugin,
      version: release.tag,
      currentVersion: status.installed
          ? currentVersion ?? context.l10n.unknownVersion
          : null,
      notes: release.notes,
      releaseUrl: release.pageUrl,
      publishedAt: release.publishedAt,
      isCurrent: isCurrent,
      downloadLabel: isCurrent ? context.l10n.updateReinstall : null,
      onDownload: () => Navigator.pop(context, true),
    ),
  );
}

class CloudRedirectPluginPage extends StatefulWidget {
  const CloudRedirectPluginPage({
    super.key,
    required this.service,
    this.tasks,
    this.steamProcess,
  });

  final CloudService service;
  final TaskCenter? tasks;
  final SteamProcessActions? steamProcess;

  @override
  State<CloudRedirectPluginPage> createState() =>
      _CloudRedirectPluginPageState();
}

class _CloudRedirectPluginPageState extends State<CloudRedirectPluginPage> {
  CloudPluginStatus? _status;
  CloudPluginInstallation? _installation;
  CloudPluginSettings? _settings;
  String? _latestVersion;
  bool _loading = true;
  bool _preparing = false;
  bool get _busy => widget.service.pluginBusy;

  @override
  void initState() {
    super.initState();
    widget.service.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    widget.service.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {
      _status = widget.service.pluginStatus;
      _installation = widget.service.pluginInstallation;
      _settings = widget.service.pluginPreferences;
    });
  }

  Future<void> _load({bool checkRelease = true, bool refresh = true}) async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      if (refresh) await widget.service.refresh(includeRemote: false);
      _changed();
      if (mounted && checkRelease) unawaited(_loadLatestVersion());
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadLatestVersion() async {
    final repository = widget.service.pluginRepository;
    try {
      final release = await widget.service.cachedPluginRelease();
      if (mounted && widget.service.pluginRepository == repository) {
        setState(() {
          _latestVersion = release.tag;
        });
      }
    } catch (_) {
      if (mounted && widget.service.pluginRepository == repository) {
        setState(() {
          _latestVersion = null;
        });
      }
    }
  }

  Future<void> _editRepository() async {
    final selected = await ui.showFormSheet<String>(
      context: context,
      builder: (_) => _CloudPluginRepositoryForm(
        initialValue: widget.service.pluginRepository,
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _preparing = true;
      _latestVersion = null;
    });
    try {
      final release = await widget.service.setPluginRepository(selected);
      if (mounted) {
        setState(() {
          _latestVersion = release.tag;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _latestVersion = null;
        });
        appui.showAppError(context, error);
      }
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
  }

  Future<void> _run(
    String title,
    Future<void> Function(TaskContext? task) action, {
    TaskActivity? activity,
    bool announce = true,
    bool requiresStoppedSteam = false,
    String? explanation,
    bool backup = false,
  }) async {
    try {
      if (requiresStoppedSteam &&
          !await confirmCloudOperation(
            context,
            title: title,
            details: [(context.l10n.path, _status?.path ?? '')],
            steam: widget.steamProcess,
            stopSteam: true,
            backup: backup,
            explanation: explanation,
          )) {
        return;
      }
      if (!mounted) return;
      final tasks = widget.tasks;
      if (tasks == null) {
        await action(null);
      } else {
        await tasks.run(title, action, activity: activity);
      }
      if (mounted && announce) {
        appui.showAppSuccess(
          context,
          context.l10n.cloudConfigurationSavedRestart,
        );
      }
    } on TaskCancelled {
      if (mounted) {
        appui.showAppFeedback(context, context.l10n.operationCancelled);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _installOrUpdate() async {
    setState(() => _preparing = true);
    late CloudPluginRelease release;
    late CloudPluginStatus status;
    CloudPluginInstallation? installation;
    try {
      release = await widget.service.refreshPluginRelease();
      await widget.service.settings.set(
        'cloudPluginUpdateLastCheckAt',
        DateTime.now().toUtc().toIso8601String(),
      );
      status = await widget.service.inspectPlugin();
      installation = await widget.service.installedPluginMetadata();
      if (mounted) {
        setState(() {
          _latestVersion = release.tag;
          _status = status;
          _installation = installation;
        });
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
      return;
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
    if (!mounted) return;
    final download = await showCloudPluginUpdateSheet(
      context,
      release: release,
      status: status,
      installation: installation,
    );
    if (download != true || !mounted) return;
    await _run(
      context.l10n.installOrUpdatePlugin,
      (task) => widget.service.installPlugin(context: task, release: release),
      activity: ProgressTaskActivity.update,
      requiresStoppedSteam: true,
      backup: status.installed,
    );
  }

  Future<void> _toggle(bool enabled) async {
    if (enabled) {
      await _run(context.l10n.enableKernel, (_) async {
        await widget.service.redirectEnabled.set(true);
      }, requiresStoppedSteam: true);
    } else {
      await _run(context.l10n.disableKernel, (_) async {
        await widget.service.redirectEnabled.set(false);
      }, requiresStoppedSteam: true);
    }
  }

  Future<void> _remove() => _run(
    context.l10n.removeCloudRedirectPlugin,
    (task) => widget.service.removePlugin(context: task),
    requiresStoppedSteam: true,
    explanation: context.l10n.removeCloudRedirectPluginDescription,
    backup: true,
  );

  Future<void> _resetLocalCache() async {
    try {
      final plan = await widget.service.previewLocalCacheReset();
      if (!mounted) return;
      final confirmed = await confirmCloudOperation(
        context,
        title: context.l10n.cloudCacheReset,
        explanation: context.l10n.cloudCacheResetConfirm,
        details: [
          for (final directory in plan.directories)
            (context.l10n.cloudPluginCache, directory),
        ],
        steam: widget.steamProcess,
        stopSteam: true,
      );
      if (!confirmed || !mounted) return;
      final reset = await runCloudOperation(
        context,
        widget.service,
        title: context.l10n.cloudCacheReset,
        tasks: widget.tasks,
        action: (task) => widget.service.resetLocalCache(plan, context: task),
        success: context.l10n.cloudCacheResetComplete,
      );
      if (reset && mounted) _changed();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
  }

  Future<void> _showBackups() async {
    await showCloudPluginBackupsSheet(
      context,
      service: widget.service,
      tasks: widget.tasks,
      steam: widget.steamProcess,
    );
    _changed();
  }

  void _details() {
    final status = _status!;
    ui.showModalSideSheet<void>(
      context: context,
      builder: (_) => flapp.SideSheetScaffold(
        title: context.l10n.details,
        body: ListView(
          padding: ui.Scrollbar.pageContentPadding(
            context,
            top: flapp.SideSheetScaffold.headerHeight + 16,
            bottom: 24,
          ),
          children: [
            ui.generateSection(
              items: [
                ui.DecorationListItem(
                  title: Text(context.l10n.path),
                  subtitle: SelectableText(status.path),
                ),
                ui.DecorationListItem(
                  title: Text(context.l10n.fileSizeLabel),
                  subtitle: Text(_size(status.size)),
                ),
                if (_installation != null) ...[
                  ui.DecorationListItem(
                    title: Text(context.l10n.cloudPluginSource),
                    subtitle: SelectableText(_installation!.repository),
                  ),
                  ui.DecorationListItem(
                    title: Text(context.l10n.cloudPluginHash),
                    subtitle: SelectableText(_installation!.sha256Digest),
                  ),
                ],
                if (status.modifiedAt != null)
                  ui.DecorationListItem(
                    title: Text(context.l10n.updatedLabel),
                    subtitle: Text('${status.modifiedAt!.toLocal()}'),
                  ),
                ui.DecorationListItem(
                  title: Text(context.l10n.openFolder),
                  onPressed: _openFolder,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFolder() async {
    final path = _status?.path;
    if (path == null || path.isEmpty) return;
    try {
      final directory = Directory(p.dirname(path));
      await directory.create(recursive: true);
      await openFolder(directory.path);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    }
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

  ui.TonalChip _stateChip(BuildContext context, CloudPluginStatus status) {
    final scheme = context.colorScheme;
    final (label, background, foreground) = !status.installed
        ? (
            context.l10n.notInstalled,
            scheme.surfaceContainerHighest,
            scheme.onSurfaceVariant,
          )
        : !widget.service.redirectAvailable
        ? (
            context.l10n.cloudProviderUnavailable,
            scheme.tertiaryContainer,
            scheme.onTertiaryContainer,
          )
        : status.enabled
        ? (
            context.l10n.configurationEnabled,
            scheme.primaryContainer,
            scheme.onPrimaryContainer,
          )
        : (
            context.l10n.disabled,
            scheme.tertiaryContainer,
            scheme.onTertiaryContainer,
          );
    return ui.TonalChip(
      label: label,
      color: background,
      foregroundColor: foreground,
    );
  }

  Widget _info(String id, String message) => ui.Tooltip(
    key: ValueKey(id),
    message: message,
    triggerMode: TooltipTriggerMode.tap,
    preferBelow: false,
    child: const Padding(
      padding: EdgeInsets.all(10),
      child: ui.GlyphIcon(flapp.AppGlyphs.info, size: 18),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final settings = _settings;
    final redirectAvailable =
        status != null && widget.service.redirectAvailable;
    final metadataEnabled =
        status != null &&
        (widget.service.provider != 'steam760' ||
            widget.service.supportsSteam760);
    return flapp.AppScaffold(
      title: context.l10n.cloudRedirectPlugin,
      isLoading: _preparing,
      actionGroups: [
        [
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-plugin-check-update'),
            tooltip: _latestVersion == null
                ? context.l10n.installOrUpdatePlugin
                : '${context.l10n.installOrUpdatePlugin}\n'
                      '${context.l10n.cloudRedirectVersion(_latestVersion!)}',
            onPressed: _preparing ? null : _installOrUpdate,
            glyph: flapp.AppGlyphs.cloudDownload,
          ),
        ],
        [
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-plugin-backups-shortcut'),
            glyph: flapp.AppGlyphs.clock,
            tooltip: context.l10n.cloudPluginBackups,
            onPressed: _busy ? null : _showBackups,
          ),
          flapp.DashboardIconButton(
            key: const ValueKey('cloud-plugin-refresh'),
            glyph: flapp.AppGlyphs.refresh,
            tooltip: context.l10n.refresh,
            onPressed: _busy || _loading
                ? null
                : () => _load(checkRelease: false),
          ),
        ],
      ],
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          flapp.pageContentTopInset,
          16,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ui.generateSection(
            title: context.l10n.cloudPluginOverview,
            items: [
              ui.DecorationListItem(
                key: const ValueKey('cloud-plugin-status'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.layers),
                title: Text(context.l10n.cloudRedirectPlugin),
                subtitle: Text(
                  status?.managedVersion ??
                      status?.version ??
                      context.l10n.cloudNotRuntimeVerified,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: status?.installed == true ? _details : null,
                trailing: status != null
                    ? _stateChip(context, status)
                    : _loading
                    ? const ui.ActivityIndicator(size: 18)
                    : ui.TonalChip(
                        label: context.l10n.failed,
                        color: context.colorScheme.errorContainer,
                        foregroundColor: context.colorScheme.onErrorContainer,
                      ),
              ),
            ],
          ),
          ui.generateSection(
            title: context.l10n.pluginManagement,
            items: [
              ui.DecorationListItem(
                key: const ValueKey('cloud-plugin-repository'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.link),
                title: Text(context.l10n.cloudPluginRepository),
                subtitle: Text(widget.service.pluginRepository),
                onPressed: _preparing ? null : _editRepository,
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
              ui.DecorationListItem(
                key: const ValueKey('cloud-plugin-install-update'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.cloudDownload),
                title: Text(context.l10n.installOrUpdatePlugin),
                subtitle: Text(
                  _latestVersion == null
                      ? context.l10n.checkForUpdates
                      : context.l10n.cloudRedirectVersion(_latestVersion!),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: _preparing ? null : _installOrUpdate,
                trailing: const ui.GlyphIcon(
                  flapp.AppGlyphs.chevronForward,
                  size: 18,
                ),
              ),
            ],
          ),
          ui.generateSection(
            title: context.l10n.installAndRuntime,
            items: [
              ui.DecorationListItem(
                key: const ValueKey('cloud-plugin-redirection'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.settings),
                title: Text(context.l10n.localSaveRedirection),
                subtitle: status != null && !redirectAvailable
                    ? Text(
                        status.installed
                            ? context.l10n.cloudSwitchProviderHint
                            : context.l10n.cloudInstallPluginFirst,
                      )
                    : null,
                onPressed: _busy || !redirectAvailable
                    ? null
                    : () => _toggle(!widget.service.redirectEnabled.value),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _info(
                      'cloud-plugin-redirection-info',
                      context.l10n.cloudConfigurationRestartDescription,
                    ),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Visibility(
                          visible: status != null || !_loading,
                          maintainState: true,
                          maintainAnimation: true,
                          maintainSize: true,
                          child: ui.Switch(
                            value: widget.service.redirectEnabled.value,
                            onChanged: _busy || !redirectAvailable
                                ? null
                                : _toggle,
                          ),
                        ),
                        if (status == null && _loading)
                          const ui.SkeletonPill(
                            width: ui.Switch.trackWidth,
                            height: ui.Switch.trackHeight,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          Column(
            children: [
              ui.ListHeader(
                title: context.l10n.cloudMetadataSync,
                trailing: _info(
                  'cloud-plugin-sync-info',
                  [
                    switch (widget.service.status.achievementSyncMode) {
                      CloudAchievementSyncMode.json =>
                        context.l10n.cloudAchievementSyncJsonDescription,
                      CloudAchievementSyncMode.binary =>
                        context.l10n.cloudAchievementSyncBinaryDescription,
                    },
                    context.l10n.cloudAchievementSyncModeDescription,
                  ].join('\n\n'),
                ),
              ),
              ui.generateGroup([
                flapp.FormRowSwitch(
                  title: context.l10n.cloudSyncAchievements,
                  value: widget.service.syncAchievements.value,
                  onChanged: !metadataEnabled
                      ? null
                      : (value) => _run(context.l10n.save, (_) async {
                          await widget.service.syncAchievements.set(value);
                        }),
                ),
                flapp.FormRowSelect<CloudAchievementSyncMode>(
                  key: const ValueKey('cloud-achievement-sync-mode'),
                  title: context.l10n.cloudAchievementSyncMode,
                  value: widget.service.achievementSyncMode.value,
                  options: [
                    (
                      CloudAchievementSyncMode.json,
                      context.l10n.cloudAchievementSyncJson,
                    ),
                    (
                      CloudAchievementSyncMode.binary,
                      context.l10n.cloudAchievementSyncBinary,
                    ),
                  ],
                  enabled: metadataEnabled,
                  onChanged: (mode) {
                    if (mode == null) return;
                    unawaited(
                      _run(context.l10n.save, (_) async {
                        await widget.service.achievementSyncMode.set(mode);
                      }),
                    );
                  },
                ),
                flapp.FormRowSwitch(
                  title: context.l10n.cloudSyncPlaytime,
                  value: widget.service.syncPlaytime.value,
                  onChanged: !metadataEnabled
                      ? null
                      : (value) => _run(context.l10n.save, (_) async {
                          await widget.service.syncPlaytime.set(value);
                        }),
                ),
              ]),
            ],
          ),
          Column(
            children: [
              ui.ListHeader(
                title: context.l10n.cloudParentalSettings,
                trailing: _info(
                  'cloud-plugin-family-info',
                  context.l10n.cloudConfigurationRestartDescription,
                ),
              ),
              ui.generateGroup([
                flapp.FormRowSwitch(
                  key: const ValueKey('cloud-parental-ignore'),
                  title: context.l10n.cloudParentalIgnore,
                  value: widget.service.parentalIgnorePlaytime.value,
                  onChanged: settings == null
                      ? null
                      : (value) => _run(context.l10n.save, (_) async {
                          await widget.service.parentalIgnorePlaytime.set(
                            value,
                          );
                        }),
                ),
                flapp.FormRowSwitch(
                  key: const ValueKey('cloud-parental-bypass'),
                  title: context.l10n.cloudParentalBypass,
                  value: widget.service.parentalBypassPlaytime.value,
                  onChanged: settings == null
                      ? null
                      : (value) => _run(context.l10n.save, (_) async {
                          await widget.service.parentalBypassPlaytime.set(
                            value,
                          );
                        }),
                ),
              ]),
            ],
          ),
          ui.generateSection(
            title: context.l10n.maintenance,
            items: [
              ui.DecorationListItem(
                key: const ValueKey('cloud-plugin-backups'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.undo),
                title: Text(context.l10n.cloudPluginBackups),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _info(
                      'cloud-plugin-backups-info',
                      context.l10n.cloudPluginRecoveryScope,
                    ),
                    const ui.GlyphIcon(
                      flapp.AppGlyphs.chevronForward,
                      size: 18,
                    ),
                  ],
                ),
                onPressed: _busy ? null : _showBackups,
              ),
              ui.DecorationListItem(
                key: const ValueKey('cloud-plugin-reset-cache'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.reset),
                title: Text(
                  context.l10n.cloudCacheReset,
                  style: TextStyle(color: context.colorScheme.error),
                ),
                onPressed: _busy ? null : _resetLocalCache,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _info(
                      'cloud-plugin-cache-info',
                      context.l10n.cloudCacheResetDescription,
                    ),
                    ui.TonalButton(
                      label: context.l10n.reset,
                      onPressed: _busy ? null : _resetLocalCache,
                    ),
                  ],
                ),
              ),
              ui.DecorationListItem(
                key: const ValueKey('cloud-plugin-remove'),
                leading: const ui.GlyphIcon(flapp.AppGlyphs.delete),
                title: Text(
                  context.l10n.removeCloudRedirectPlugin,
                  style: TextStyle(color: context.colorScheme.error),
                ),
                trailing: _info(
                  'cloud-plugin-remove-info',
                  context.l10n.removeCloudRedirectPluginDescription,
                ),
                onPressed: _busy || !(status?.installed ?? false)
                    ? null
                    : _remove,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Adapts KernelSettingsPage's repository form to the cloud plugin source.
class _CloudPluginRepositoryForm extends StatefulWidget {
  const _CloudPluginRepositoryForm({required this.initialValue});

  final String initialValue;

  @override
  State<_CloudPluginRepositoryForm> createState() =>
      _CloudPluginRepositoryFormState();
}

class _CloudPluginRepositoryFormState
    extends State<_CloudPluginRepositoryForm> {
  late final _controller = TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final repository = ReleaseRepository.tryParse(_controller.text);
    if (repository == null) {
      appui.showAppError(context, context.l10n.cloudPluginRepositoryHint);
      return;
    }
    Navigator.of(context).pop(repository.value);
  }

  void _fill(String value) {
    final text = ReleaseRepository.parse(value).webUrl.toString();
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  Widget build(BuildContext context) => flapp.FormPage(
    title: context.l10n.cloudPluginRepository,
    onSave: _save,
    children: [
      ui.generateSection(
        footer: context.l10n.cloudPluginRepositoryHint,
        items: [
          flapp.FormRow(
            title: context.l10n.cloudPluginRepository,
            trailing: flapp.FormRowTextField(
              key: const ValueKey('cloud-plugin-repository-input'),
              controller: _controller,
              autofocus: true,
              hintText: context.l10n.cloudPluginRepositoryHint,
            ),
          ),
        ],
      ),
      ui.generateSection(
        title: context.l10n.repositoryShortcuts,
        items: [
          for (final entry in [
            (cloudPluginUpstreamRepository, context.l10n.cloudPluginUpstream),
            (cloudPluginCommunityRepository, context.l10n.cloudPluginCommunity),
          ])
            ui.DecorationListItem(
              key: ValueKey('cloud-plugin-source-${entry.$1}'),
              leading: const ui.GlyphIcon(flapp.AppGlyphs.link),
              title: Text(entry.$1),
              subtitle: Text(entry.$2),
              onPressed: () => _fill(entry.$1),
              trailing: ui.TonalButton(
                size: ui.TonalButtonSize.compact,
                label: context.l10n.fillRepository,
                onPressed: () => _fill(entry.$1),
              ),
            ),
        ],
      ),
    ],
  );
}
