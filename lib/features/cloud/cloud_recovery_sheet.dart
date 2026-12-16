import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:flutter/widgets.dart';

import '../../core/steam_process_actions.dart';
import '../../core/storage_manager.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'cloud_migration.dart';
import 'cloud_service.dart';
import 'cloud_workflows.dart';

Future<void> showCloudRecoverySheet(
  BuildContext context, {
  required CloudService service,
  TaskCenter? tasks,
  SteamProcessActions? steam,
}) => ui.showModalSideSheet<void>(
  context: context,
  builder: (context) => flapp.SideSheetScaffold(
    title: context.l10n.cloudRecoveryTitle,
    body: ListView(
      padding: const EdgeInsets.fromLTRB(
        16,
        flapp.SideSheetScaffold.headerHeight + 16,
        16,
        24,
      ),
      children: [
        ui.generateSection(
          items: [
            ui.DecorationListItem(
              leading: const ui.GlyphIcon(flapp.AppGlyphs.cloudSync),
              title: Text(context.l10n.cloudMigrationBackups),
              onPressed: () => showCloudMigrationBackupsSheet(
                context,
                service: service,
                tasks: tasks,
                steam: steam,
              ),
              trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
            ),
            ui.DecorationListItem(
              leading: const ui.GlyphIcon(flapp.AppGlyphs.layers),
              title: Text(context.l10n.cloudPluginBackups),
              onPressed: () => showCloudPluginBackupsSheet(
                context,
                service: service,
                tasks: tasks,
                steam: steam,
              ),
              trailing: const ui.GlyphIcon(flapp.AppGlyphs.chevronForward),
            ),
          ],
        ),
      ],
    ),
  ),
);

Future<void> showCloudMigrationBackupsSheet(
  BuildContext context, {
  required CloudService service,
  TaskCenter? tasks,
  SteamProcessActions? steam,
}) {
  final migration = CloudMigration(
    storeFor: (id) => service.remoteFor(id),
    targetFor: (id) => service.targetFor(id),
    backupRoot: service.paths.file('backups/cloud-migration'),
    coordinator: service.coordinator,
    resourcesFor: service.storageResources,
  );
  return ui.showModalSideSheet<void>(
    context: context,
    builder: (context) => _RecoveryHistory<CloudMigrationBackup>(
      title: context.l10n.cloudMigrationBackups,
      load: migration.backups,
      titleOf: (backup) =>
          backup.createdAt.toLocal().toString().split('.').first,
      subtitleOf: (backup) =>
          '${backup.target.summary}\n${backup.files.length} ${context.l10n.files}',
      restore: (context, backup) async {
        final preview = await migration.previewRestore(backup);
        if (!context.mounted) return false;
        if (!await confirmCloudOperation(
              context,
              title: context.l10n.restoreBackup,
              details: [
                (context.l10n.destinationLabel, preview.backup.target.summary),
                for (final file in preview.backup.files)
                  (
                    file.path,
                    file.file == null
                        ? context.l10n.cloudRecoveryRemoveFile
                        : context.l10n.restore,
                  ),
              ],
              steam: steam,
              stopSteam: true,
              backup: true,
              explanation: context.l10n.cloudMigrationRecoveryScope,
            ) ||
            !context.mounted) {
          return false;
        }
        return runCloudOperation(
          context,
          service,
          title: context.l10n.restoreBackup,
          tasks: tasks,
          activity: ProgressTaskActivity.backup,
          action: (task) async {
            await migration.restore(preview, context: task);
          },
          success: context.l10n.restored,
        );
      },
    ),
  );
}

Future<void> showCloudPluginBackupsSheet(
  BuildContext context, {
  required CloudService service,
  TaskCenter? tasks,
  SteamProcessActions? steam,
}) => ui.showModalSideSheet<void>(
  context: context,
  builder: (context) => _RecoveryHistory<CloudPluginBackup>(
    title: context.l10n.cloudPluginBackups,
    load: service.pluginBackups,
    titleOf: (backup) =>
        backup.version ??
        backup.createdAt.toLocal().toString().split('.').first,
    subtitleOf: (backup) =>
        '${formatStorageBytes(backup.size)} · ${backup.createdAt.toLocal().toString().split('.').first}',
    restore: (context, backup) async {
      final preview = await service.previewPluginRestore(backup);
      if (!context.mounted) return false;
      if (!await confirmCloudOperation(
            context,
            title: context.l10n.restoreBackup,
            details: [
              (context.l10n.destinationLabel, preview.targetPath),
              (context.l10n.backupLocation, backup.path),
              (
                context.l10n.versionLabel,
                backup.version ?? context.l10n.unknownVersion,
              ),
            ],
            steam: steam,
            stopSteam: true,
            backup: true,
            explanation: backup.legacy
                ? '${context.l10n.cloudRecoveryLegacyPlugin}\n\n${context.l10n.cloudPluginRecoveryScope}'
                : context.l10n.cloudPluginRecoveryScope,
          ) ||
          !context.mounted) {
        return false;
      }
      return runCloudOperation(
        context,
        service,
        title: context.l10n.restoreBackup,
        tasks: tasks,
        activity: ProgressTaskActivity.backup,
        action: (task) => service.restorePluginBackup(
          preview,
          allowLegacyTarget: backup.legacy,
          context: task,
        ),
        success: context.l10n.restored,
      );
    },
  ),
);

class _RecoveryHistory<T> extends StatefulWidget {
  const _RecoveryHistory({
    required this.title,
    required this.load,
    required this.titleOf,
    required this.subtitleOf,
    required this.restore,
  });
  final String title;
  final Future<List<T>> Function() load;
  final String Function(T) titleOf, subtitleOf;
  final Future<bool> Function(BuildContext, T) restore;
  @override
  State<_RecoveryHistory<T>> createState() => _RecoveryHistoryState<T>();
}

class _RecoveryHistoryState<T> extends State<_RecoveryHistory<T>> {
  late Future<List<T>> _records = widget.load();
  bool _busy = false;
  void _reload() => setState(() {
    _records = widget.load();
  });
  Future<void> _restore(T item) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (await widget.restore(context, item) && mounted) _reload();
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: widget.title,
    actions: [
      flapp.SideSheetHeaderButton(
        tooltip: context.l10n.refresh,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh, size: 20),
        onPressed: _busy ? null : _reload,
      ),
    ],
    body: FutureBuilder<List<T>>(
      future: _records,
      builder: (context, snapshot) {
        final records = snapshot.data ?? <T>[];
        return ui.NullStatusSwitcher(
          isLoading: snapshot.connectionState != ConnectionState.done,
          isEmpty: records.isEmpty || snapshot.hasError,
          nullStatus: ui.NullStatus(
            label: snapshot.hasError
                ? context.l10n.operationFailedDetails
                : context.l10n.cloudRecoveryEmpty,
            description: snapshot.hasError ? snapshot.error.toString() : null,
            illustration: snapshot.hasError
                ? flapp.AppIllustration.error
                : flapp.AppIllustration.data,
          ),
          child: ui.Scrollbar(
            controller: null,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                16,
                flapp.SideSheetScaffold.headerHeight + 16,
                16,
                24,
              ),
              children: [
                ui.generateSection(
                  items: [
                    for (final record in records)
                      ui.DecorationListItem(
                        leading: const ui.GlyphIcon(flapp.AppGlyphs.undo),
                        title: Text(widget.titleOf(record)),
                        subtitle: Text(widget.subtitleOf(record)),
                        trailing: const ui.GlyphIcon(
                          flapp.AppGlyphs.chevronForward,
                        ),
                        onPressed: _busy ? null : () => _restore(record),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
