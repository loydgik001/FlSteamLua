import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import 'kernel_service.dart';

Future<KernelBackup?> showKernelBackupSheet({
  required BuildContext context,
  required KernelService service,
}) => ui.showModalSideSheet<KernelBackup>(
  context: context,
  builder: (_) => _KernelBackupSheet(service: service),
);

class _KernelBackupSheet extends StatefulWidget {
  const _KernelBackupSheet({required this.service});

  final KernelService service;

  @override
  State<_KernelBackupSheet> createState() => _KernelBackupSheetState();
}

class _KernelBackupSheetState extends State<_KernelBackupSheet> {
  bool _busy = false;

  KernelService get service => widget.service;

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final message = await action();
      if (mounted && message != null) appui.showAppSuccess(context, message);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setRetention(int count) => _run(() async {
    await service.setBackupRetentionCount(count);
    return mounted ? context.l10n.kernelBackupRetentionSaved : null;
  });

  Future<void> _prune() => _run(() async {
    final accepted = await appui.AppDialogs.confirm(
      context,
      title: context.l10n.kernelBackupPrune,
      message: context.l10n.kernelBackupPruneConfirmation(
        service.backupRetentionCount,
      ),
      destructive: true,
    );
    if (accepted != true || !mounted) return null;
    final removed = await service.pruneBackups();
    return mounted ? context.l10n.kernelBackupPruned(removed) : null;
  });

  Future<void> _delete(KernelBackup backup) => _run(() async {
    final accepted = await appui.AppDialogs.confirm(
      context,
      title: context.l10n.delete,
      message:
          '${context.l10n.kernelBackupDeleteConfirmation}\n\n'
          '${backup.reason}\n${_date(backup)}',
      destructive: true,
    );
    if (accepted != true || !mounted) return null;
    await service.deleteBackup(backup.id);
    return null;
  });

  String _date(KernelBackup backup) =>
      backup.createdAt.toLocal().toString().split('.').first;

  Widget _backupRow(KernelBackup backup) => ui.DecorationListItem(
    key: ValueKey('kernel-backup-${backup.id}'),
    leading: const ui.GlyphIcon(flapp.AppGlyphs.undo),
    title: Text(backup.reason),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('${_date(backup)} · ${backup.files.length} ${context.l10n.files}'),
        if (backup.protectedFromCleanup)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ui.MetaChip(label: context.l10n.kernelBackupProtected),
          ),
      ],
    ),
    onPressed: _busy ? null : () => Navigator.of(context).pop(backup),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: ValueKey('delete-kernel-backup-${backup.id}'),
          tooltip: context.l10n.delete,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.delete, size: 18),
          onPressed: _busy ? null : () => _delete(backup),
        ),
        const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service,
    builder: (context, _) {
      final backups = service.backups;
      final count = service.backupRetentionCount;
      final choices = {5, 10, 20, 50, count}.toList()..sort();
      final canPrune =
          backups.where((backup) => !backup.protectedFromCleanup).length >
          count;
      return flapp.SideSheetScaffold(
        title: context.l10n.switchAndRecoveryBackups,
        actions: [
          ui.PopupAnchor(
            popupBuilder: (_) => ui.PopupMenu(
              items: [
                for (final choice in choices)
                  ui.PopupMenuItem(
                    label: context.l10n.kernelBackupKeepCount(choice),
                    checked: count == choice,
                    onPressed: () => _setRetention(choice),
                  ),
              ],
            ),
            targetBuilder: (open) => flapp.SideSheetHeaderButton(
              key: const ValueKey('kernel-backup-retention'),
              tooltip: context.l10n.kernelBackupRetention,
              icon: const ui.GlyphIcon(flapp.AppGlyphs.settings, size: 20),
              onPressed: _busy ? null : open,
            ),
          ),
          flapp.SideSheetHeaderButton(
            key: const ValueKey('prune-kernel-backups'),
            tooltip: context.l10n.kernelBackupPrune,
            icon: const ui.GlyphIcon(flapp.AppGlyphs.broom, size: 20),
            onPressed: _busy || !canPrune ? null : _prune,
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
                  backups.isEmpty
                      ? 0
                      : 20 + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: SliverList.list(
                  children: [
                    ui.ListHeader(
                      title: context.l10n.kernelBackupKeepCount(count),
                    ),
                    if (backups.isEmpty)
                      ui.ListFooter(
                        text: context.l10n.kernelBackupRetentionDescription,
                      ),
                    if (backups.isNotEmpty) ...[
                      ui.AnimatedEntries(
                        grouped: true,
                        children: [
                          for (final backup in backups) _backupRow(backup),
                        ],
                      ),
                      ui.ListFooter(
                        text: context.l10n.kernelBackupRetentionDescription,
                      ),
                    ],
                  ],
                ),
              ),
              if (backups.isEmpty)
                flapp.RemainingContentSliver(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    20 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: ui.NullStatus(
                    scrollable: false,
                    label: context.l10n.switchAndRecoveryBackups,
                    description: context
                        .l10n
                        .aRecoverableSnapshotIsSavedBeforeSwitchingOrUninstalling,
                    illustration: flapp.AppIllustration.data,
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
