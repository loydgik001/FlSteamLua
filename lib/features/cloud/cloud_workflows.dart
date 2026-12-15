import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/steam_process_actions.dart';
import '../../core/storage_manager.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'cloud_service.dart';

String cloudProviderName(BuildContext context, String provider) =>
    switch (provider) {
      'folder' => context.l10n.localFolder,
      'gdrive' => 'Google Drive',
      'onedrive' => 'OneDrive',
      'r2' => 'Cloudflare R2',
      's3' => 'S3',
      'webdav' => 'WebDAV',
      _ => provider,
    };

String cloudLocationName(BuildContext context, String kind) => switch (kind) {
  'sync' || 'folder' => context.l10n.cloudFolderRepository,
  'cache' || 'legacy-cache' => context.l10n.cloudPluginCache,
  'userdata' => context.l10n.steamLocalSave,
  'remote' => context.l10n.remote,
  _ => kind,
};

String cloudBackupReason(BuildContext context, String reason) =>
    switch (reason) {
      'beforeDelete' => context.l10n.cloudBackupBeforeDelete,
      'beforeRestore' => context.l10n.cloudBackupBeforeRestore,
      'beforeUpload' => context.l10n.cloudBackupBeforeUpload,
      'beforeSync' => context.l10n.cloudBackupBeforeSync,
      _ => context.l10n.cloudBackupManual,
    };

/// One business confirmation using the shared side-sheet presentation.
Future<bool> confirmCloudOperation(
  BuildContext context, {
  required String title,
  required List<(String, String)> details,
  SteamProcessActions? steam,
  bool stopSteam = false,
  bool backup = false,
  String? explanation,
}) async {
  final running = stopSteam && steam != null && await steam.isRunning();
  if (!context.mounted) return false;
  final accepted = await ui.showModalSideSheet<bool>(
    context: context,
    builder: (sheet) => flapp.SideSheetScaffold(
      fadeBottom: false,
      title: title,
      body: Column(
        children: [
          Expanded(
            child: flapp.FadeEdge(
              side: flapp.FadeEdgeSide.bottom,
              extent: 24,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  16,
                  flapp.SideSheetScaffold.headerHeight + 16,
                  16,
                  24,
                ),
                children: [
                  if (explanation != null) ui.ListFooter(text: explanation),
                  ui.generateSection(
                    items: [
                      for (final (label, value) in details)
                        ui.DecorationListItem(
                          title: Text(label),
                          subtitle: SelectableText(value),
                        ),
                      if (backup)
                        ui.DecorationListItem(
                          leading: const ui.GlyphIcon(flapp.AppGlyphs.layers),
                          title: Text(sheet.l10n.cloudPreOperationBackup),
                        ),
                      if (stopSteam)
                        ui.DecorationListItem(
                          leading: const ui.GlyphIcon(flapp.AppGlyphs.info),
                          title: Text(sheet.l10n.cloudSteamMustStop),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              spacing: 12,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ui.TonalButton(
                  label: sheet.l10n.cancel,
                  onPressed: () => Navigator.of(sheet).pop(false),
                ),
                Flexible(
                  child: ui.TonalButton(
                    key: const ValueKey('cloud-confirm-operation'),
                    label: running
                        ? sheet.l10n.cloudStopAndContinue
                        : sheet.l10n.confirm,
                    onPressed: () => Navigator.of(sheet).pop(true),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  if (accepted != true) return false;
  if (stopSteam && steam != null && await steam.isRunning()) {
    await steam.stop();
    if (await steam.isRunning()) throw const SteamRunningException();
  }
  return true;
}

Future<bool> runCloudOperation(
  BuildContext context,
  CloudService service, {
  required String title,
  required Future<void> Function(TaskContext?) action,
  TaskCenter? tasks,
  TaskActivity? activity,
  int? appId,
  bool mutation = true,
  bool announce = true,
  bool Function()? showErrorFeedback,
  String? success,
}) async {
  try {
    Future<void> execute(TaskContext? task) =>
        mutation ? service.runMutation(() => action(task)) : action(task);
    if (tasks != null) {
      await tasks.run(title, execute, appId: appId, activity: activity);
    } else {
      await execute(null);
    }
    if (announce && context.mounted) {
      appui.showAppSuccess(context, success ?? context.l10n.completed2);
    }
    return true;
  } on TaskCancelled {
    if (context.mounted) {
      appui.showAppFeedback(context, context.l10n.operationCancelled);
    }
  } catch (error) {
    if (context.mounted && (showErrorFeedback?.call() ?? true)) {
      appui.showAppError(context, error);
    }
  }
  return false;
}

class CloudFilesSheet extends StatefulWidget {
  const CloudFilesSheet({super.key, required this.title, required this.load});
  final String title;
  final Future<List<CloudFileInfo>> Function() load;
  @override
  State<CloudFilesSheet> createState() => _CloudFilesSheetState();
}

class _CloudFilesSheetState extends State<CloudFilesSheet> {
  late Future<List<CloudFileInfo>> _files = widget.load();
  String _query = '';
  late final _search = flapp.AppBarSearchState(
    onSearch: (v) => setState(() => _query = v.toLowerCase()),
  );
  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: widget.title,
    searchState: _search,
    actions: [
      flapp.SideSheetHeaderButton(
        tooltip: context.l10n.refresh,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
        onPressed: () => setState(() => _files = widget.load()),
      ),
    ],
    body: FutureBuilder(
      future: _files,
      builder: (context, snapshot) {
        final files = (snapshot.data ?? <CloudFileInfo>[])
            .where((v) => v.path.toLowerCase().contains(_query))
            .toList();
        return ui.NullStatusSwitcher(
          isLoading: snapshot.connectionState == ConnectionState.waiting,
          isEmpty: snapshot.hasError || files.isEmpty,
          nullStatus: ui.NullStatus(
            label: snapshot.hasError
                ? context.l10n.failed
                : context.l10n.cloudNoFiles,
            description: snapshot.hasError ? '${snapshot.error}' : null,
            illustration: flapp.AppIllustration.data,
          ),
          child: ui.Scrollbar(
            controller: null,
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    flapp.SideSheetScaffold.headerHeight + 16,
                    16,
                    24,
                  ),
                  sliver: ui.generateSliverSection<CloudFileInfo>(
                    items: files,
                    atTop: true,
                    itemBuilder: (file) => ui.DecorationListItem(
                      title: SelectableText(file.path),
                      subtitle: Text(
                        '${formatStorageBytes(file.size)}${file.modifiedAt == null ? '' : ' · ${file.modifiedAt!.toLocal()}'}',
                      ),
                      onPressed: file.sha256 == null
                          ? null
                          : () => ui.showModalSideSheet<void>(
                              context: context,
                              builder: (_) => flapp.SideSheetScaffold(
                                title: file.path,
                                body: ListView(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    flapp.SideSheetScaffold.headerHeight + 16,
                                    16,
                                    16,
                                  ),
                                  children: [
                                    SelectableText('SHA256\n${file.sha256}'),
                                  ],
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
