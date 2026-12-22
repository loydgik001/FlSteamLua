import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/steam_process_actions.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../steam/steam_close_action.dart';
import 'kernel_service.dart';

Future<void> showKernelRecoverySheet({
  required BuildContext context,
  required KernelService service,
  required TaskCenter tasks,
  SteamProcessActions? steamProcess,
  KernelRecoveryKind? kind,
}) => ui.showModalSideSheet<void>(
  context: context,
  builder: (_) => _KernelRecoverySheet(
    service: service,
    tasks: tasks,
    steamProcess: steamProcess,
    kind: kind,
  ),
);

class _KernelRecoverySheet extends StatefulWidget {
  const _KernelRecoverySheet({
    required this.service,
    required this.tasks,
    this.steamProcess,
    this.kind,
  });
  final KernelService service;
  final TaskCenter tasks;
  final SteamProcessActions? steamProcess;
  final KernelRecoveryKind? kind;
  @override
  State<_KernelRecoverySheet> createState() => _KernelRecoverySheetState();
}

class _KernelRecoverySheetState extends State<_KernelRecoverySheet> {
  List<KernelRecoveryBackup> _backups = [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final backups = await widget.service.recoveryBackups();
      if (mounted) {
        setState(
          () => _backups = backups
              .where(
                (backup) => widget.kind == null || backup.kind == widget.kind,
              )
              .toList(),
        );
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _title(KernelRecoveryBackup backup) => backup.beforeRecovery
      ? context.l10n.kernelRecoveryBeforeRestore
      : backup.kind == KernelRecoveryKind.residual
      ? context.l10n.kernelRecoveryResidual
      : context.l10n.kernelRecoveryInstallation;

  Future<void> _restore(KernelRecoveryBackup backup) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      String? target;
      if (backup.targetRoot == null) {
        target = await ui.showModalSideSheet<String>(
          context: context,
          builder: (sheet) => flapp.SideSheetScaffold(
            title: sheet.l10n.kernelRecoveryChooseTarget,
            body: ListView(
              padding: const EdgeInsets.fromLTRB(
                16,
                flapp.SideSheetScaffold.headerHeight + 16,
                16,
                24,
              ),
              children: [
                ui.ListFooter(text: sheet.l10n.kernelRecoveryOldBackup),
                ui.generateSection(
                  items: [
                    ui.DecorationListItem(
                      key: const ValueKey('kernel-recovery-select-target'),
                      title: Text(sheet.l10n.steamInstallationFolder),
                      subtitle: SelectableText(widget.service.steamRoot),
                      onPressed: widget.service.steamRoot.isEmpty
                          ? null
                          : () =>
                                Navigator.pop(sheet, widget.service.steamRoot),
                      trailing: const ui.GlyphIcon(
                        flapp.AppGlyphs.chevronForward,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        if (target == null || !mounted) return;
      }
      final preview = await widget.service.previewRecovery(
        backup,
        targetRoot: target,
      );
      if (!mounted) return;
      final accepted = await ui.showModalSideSheet<bool>(
        context: context,
        builder: (sheet) => flapp.SideSheetScaffold(
          title: sheet.l10n.kernelRecoveryRestore,
          actions: [
            flapp.SideSheetHeaderButton(
              key: const ValueKey('kernel-recovery-confirm'),
              tooltip: sheet.l10n.confirm,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.undo),
              onPressed: () => Navigator.pop(sheet, true),
            ),
          ],
          body: ui.Scrollbar(
            controller: null,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                16,
                flapp.SideSheetScaffold.headerHeight + 16,
                16,
                24,
              ),
              children: [
                ui.ListFooter(text: sheet.l10n.kernelRecoveryConfirmation),
                ui.generateSection(
                  items: [
                    ui.DecorationListItem(
                      title: Text(sheet.l10n.path),
                      subtitle: SelectableText(preview.targetRoot),
                    ),
                  ],
                ),
                ui.generateSection(
                  title: sheet.l10n.kernelRecoveryAffectedFiles,
                  items: [
                    for (final path in preview.paths)
                      ui.DecorationListItem(title: Text(path)),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      if (accepted != true || !mounted) return;
      final steam = widget.steamProcess;
      if (steam != null && !await confirmAndStopSteam(context, steam)) return;
      if (!mounted) return;
      await widget.tasks.run(
        context.l10n.kernelRecoveryRestore,
        (task) => widget.service.restoreRecovery(preview, context: task),
        activity: ProgressTaskActivity.backup,
      );
      if (mounted) {
        appui.showAppSuccess(context, context.l10n.operationCompleted);
        await _load();
      }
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
    title: context.l10n.kernelRecoveryHistory,
    actions: [
      flapp.SideSheetHeaderButton(
        tooltip: context.l10n.refresh,
        icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
        onPressed: _busy || _loading ? null : _load,
      ),
    ],
    body: ui.Scrollbar(
      controller: null,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              16,
              flapp.SideSheetScaffold.headerHeight + 16,
              16,
              !_loading && _backups.isEmpty ? 0 : 24,
            ),
            sliver: SliverList.list(
              children: [
                if (_loading) const Center(child: ui.ActivityIndicator()),
                if (_backups.isNotEmpty)
                  ui.generateSection(
                    items: [
                      for (final backup in _backups)
                        ui.DecorationListItem(
                          key: ValueKey('kernel-recovery-${backup.path}'),
                          leading: const ui.GlyphIcon(flapp.AppGlyphs.undo),
                          title: Text(_title(backup)),
                          subtitle: Text(
                            '${backup.createdAt.toLocal().toString().split('.').first}\n${backup.targetRoot ?? context.l10n.kernelRecoveryChooseTarget}',
                          ),
                          onPressed: _busy ? null : () => _restore(backup),
                          trailing: const ui.GlyphIcon(
                            flapp.AppGlyphs.chevronForward,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (!_loading && _backups.isEmpty)
            flapp.RemainingContentSliver(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: ui.NullStatus(
                scrollable: false,
                label: context.l10n.kernelRecoveryHistory,
                illustration: flapp.AppIllustration.data,
              ),
            ),
        ],
      ),
    ),
  );
}
