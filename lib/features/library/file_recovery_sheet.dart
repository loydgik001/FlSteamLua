import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/storage_manager.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../steam/steam_close_action.dart';
import 'file_recovery.dart';
import 'library_service.dart';

Future<bool> showFileRecoverySheet({
  required BuildContext context,
  required LibraryService library,
  TaskCenter? tasks,
  int? appId,
}) async {
  var restored = false;
  await ui.showModalSideSheet<void>(
    context: context,
    builder: (_) => _FileRecoverySheet(
      library: library,
      tasks: tasks,
      appId: appId,
      onRestored: () => restored = true,
    ),
  );
  return restored;
}

String _operation(BuildContext context, String operation) =>
    switch (operation) {
      'luaEdit' => context.l10n.fileRecoveryLuaEdit,
      'contentImport' => context.l10n.fileRecoveryContentImport,
      'beforeRestore' => context.l10n.fileRecoveryBeforeRestore,
      'luaTools' => context.l10n.fileRecoveryLuaTools,
      'dlcAnalysis' => context.l10n.fileRecoveryDlcAnalysis,
      _ => context.l10n.fileRecoveryLegacy,
    };

class _FileRecoverySheet extends StatefulWidget {
  const _FileRecoverySheet({
    required this.library,
    required this.tasks,
    required this.appId,
    required this.onRestored,
  });
  final LibraryService library;
  final TaskCenter? tasks;
  final int? appId;
  final VoidCallback onRestored;

  @override
  State<_FileRecoverySheet> createState() => _FileRecoverySheetState();
}

class _FileRecoverySheetState extends State<_FileRecoverySheet> {
  late Future<List<FileRecoveryBackup>> _records = _load();

  Future<List<FileRecoveryBackup>> _load() =>
      widget.library.fileRecovery.backups(appId: widget.appId);

  Future<void> _open(FileRecoveryBackup backup) async {
    final restored = await ui.showModalSideSheet<bool>(
      context: context,
      builder: (_) => _FileRecoveryDetail(
        library: widget.library,
        tasks: widget.tasks,
        backup: backup,
      ),
    );
    if (restored == true) {
      widget.onRestored();
      if (mounted) {
        setState(() {
          _records = _load();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: context.l10n.fileRecoveryTitle,
    actions: [
      flapp.SideSheetHeaderButton(
        tooltip: context.l10n.refresh,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh, size: 20),
        onPressed: () => setState(() {
          _records = _load();
        }),
      ),
    ],
    body: FutureBuilder<List<FileRecoveryBackup>>(
      future: _records,
      builder: (context, snapshot) {
        final records = snapshot.data ?? const [];
        return Padding(
          padding: const EdgeInsets.only(
            top: flapp.SideSheetScaffold.headerHeight + 16,
          ),
          child: snapshot.connectionState != ConnectionState.done
              ? const Center(child: ui.ActivityIndicator.page())
              : snapshot.hasError
              ? ui.NullStatus(
                  label: context.l10n.operationFailedDetails,
                  description: '${snapshot.error}',
                  illustration: flapp.AppIllustration.data,
                )
              : records.isEmpty
              ? ui.NullStatus(
                  label: context.l10n.fileRecoveryEmpty,
                  illustration: flapp.AppIllustration.data,
                )
              : ui.Scrollbar(
                  controller: null,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      ui.generateSection(
                        items: [
                          for (final backup in records)
                            ui.DecorationListItem(
                              key: ValueKey('file-recovery-${backup.path}'),
                              leading: const ui.GlyphIcon(flapp.AppGlyphs.undo),
                              title: Text(backup.fileName),
                              subtitle: Text(
                                '${backup.createdAt.toLocal().toString().split('.').first}\n${_operation(context, backup.operation)} · ${formatStorageBytes(backup.bytes)}',
                              ),
                              onPressed: () => _open(backup),
                              trailing: const ui.GlyphIcon(
                                flapp.AppGlyphs.chevronForward,
                                size: 18,
                              ),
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

class _FileRecoveryDetail extends StatefulWidget {
  const _FileRecoveryDetail({
    required this.library,
    required this.tasks,
    required this.backup,
  });
  final LibraryService library;
  final TaskCenter? tasks;
  final FileRecoveryBackup backup;

  @override
  State<_FileRecoveryDetail> createState() => _FileRecoveryDetailState();
}

class _FileRecoveryDetailState extends State<_FileRecoveryDetail> {
  List<String> _roots = [];
  String? _target;
  FileRecoveryPreview? _preview;
  Object? _loadError;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _loadError = null;
    });
    try {
      final roots = await widget.library.fileRecoveryRoots(
        widget.backup.fileName,
      );
      if (!mounted) return;
      _roots = roots;
      final recorded = widget.backup.targetPath;
      if (recorded != null &&
          _roots.any((root) => p.isWithin(root, recorded))) {
        _target = recorded;
        await _prepare();
      }
    } catch (error) {
      if (!mounted) return;
      if (_preview == null) {
        _loadError = error;
      } else {
        appui.showAppError(context, error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _prepare({String? targetPath}) async {
    try {
      final preview = await widget.library.fileRecovery.preview(
        widget.backup,
        allowedRoots: _roots,
        targetPath: targetPath ?? _target,
      );
      if (!mounted) return;
      _preview = preview;
      _target = preview.targetPath;
      _loadError = null;
    } catch (error) {
      if (!mounted) return;
      if (targetPath == null && _preview == null) {
        _loadError = error;
      } else {
        appui.showAppError(context, error);
      }
    }
  }

  Future<void> _chooseTarget() async {
    final targets = <String>{
      for (final root in _roots) p.join(root, widget.backup.fileName),
      if (p.extension(widget.backup.fileName) == '.lua')
        for (final root in _roots)
          p.join(root, 'Disable', widget.backup.fileName),
    };
    final selected = await ui.showModalSideSheet<String>(
      context: context,
      builder: (sheet) => flapp.SideSheetScaffold(
        title: context.l10n.fileRecoveryChooseTarget,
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
                for (final target in targets)
                  ui.DecorationListItem(
                    title: Text(p.basename(target)),
                    subtitle: Text(target),
                    onPressed: () => Navigator.pop(sheet, target),
                    trailing: const ui.GlyphIcon(
                      flapp.AppGlyphs.chevronForward,
                      size: 18,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => _busy = true);
    await _prepare(targetPath: selected);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _restore() async {
    final preview = _preview!;
    final accepted = await appui.AppDialogs.confirm(
      context,
      title: context.l10n.fileRecoveryRestore,
      message:
          '${context.l10n.fileRecoveryRestoreConfirmation}\n\n${preview.targetPath}',
      destructive: preview.overwrites,
    );
    if (accepted != true || !mounted) return;
    setState(() => _busy = true);
    try {
      if (!await confirmAndStopSteam(context, widget.library.processActions) ||
          !mounted) {
        return;
      }
      final tasks = widget.tasks;
      if (tasks == null) {
        await widget.library.restoreContentBackup(preview);
      } else {
        await tasks.run(
          context.l10n.fileRecoveryRestore,
          (task) => widget.library.restoreContentBackup(preview, context: task),
          appId: widget.backup.appId,
          activity: ProgressTaskActivity.backup,
        );
      }
      if (!mounted) return;
      appui.showAppSuccess(context, context.l10n.fileRecoveryRestored);
      Navigator.pop(context, true);
    } on TaskCancelled {
      if (mounted) {
        appui.showAppFeedback(context, context.l10n.operationCancelled);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => flapp.SideSheetScaffold(
    title: widget.backup.fileName,
    actions: [
      flapp.SideSheetHeaderButton(
        key: const ValueKey('restore-content-backup'),
        tooltip: context.l10n.fileRecoveryRestore,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.undo, size: 20),
        selected: true,
        onPressed: _busy || _preview == null ? null : _restore,
      ),
    ],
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
              title: Text(context.l10n.fileRecoverySource),
              subtitle: SelectableText(widget.backup.path),
            ),
            ui.DecorationListItem(
              key: const ValueKey('file-recovery-target'),
              title: Text(context.l10n.fileRecoveryTarget),
              subtitle: Text(_target ?? context.l10n.fileRecoveryMissingTarget),
              onPressed: _busy || _roots.isEmpty ? null : _chooseTarget,
              trailing: const ui.GlyphIcon(flapp.AppGlyphs.edit, size: 18),
            ),
          ],
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: ui.ActivityIndicator()),
          ),
        if (_loadError != null && _preview == null && !_busy)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 280),
            child: ui.NullStatus(
              key: const ValueKey('file-recovery-preview-error'),
              scrollable: false,
              label: context.l10n.failed,
              description: appui.appErrorText(context, _loadError!),
              illustration: flapp.AppIllustration.error,
              action: Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  ui.TonalButton(label: context.l10n.retry, onPressed: _load),
                  ui.TonalButton(
                    label: context.l10n.details,
                    onPressed: () => appui.AppDialogs.alert(
                      context,
                      title: context.l10n.fileRecoveryTitle,
                      message: '$_loadError',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ui.ListFooter(text: context.l10n.fileRecoveryRestoreConfirmation),
      ],
    ),
  );
}
