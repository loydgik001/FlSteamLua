import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../core/steam_process_actions.dart';
import '../../core/task_center.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../steam/steam_close_action.dart';
import 'kernel_service.dart';
import 'kernel_recovery_sheet.dart';

Future<bool?> showKernelResidualSheet({
  required BuildContext context,
  required KernelService service,
  required TaskCenter tasks,
  SteamProcessActions? steamProcess,
}) => ui.showModalSideSheet<bool>(
  context: context,
  builder: (_) => _KernelResidualSheet(
    service: service,
    tasks: tasks,
    steamProcess: steamProcess,
  ),
);

class _KernelResidualSheet extends StatefulWidget {
  const _KernelResidualSheet({
    required this.service,
    required this.tasks,
    this.steamProcess,
  });

  final KernelService service;
  final TaskCenter tasks;
  final SteamProcessActions? steamProcess;

  @override
  State<_KernelResidualSheet> createState() => _KernelResidualSheetState();
}

class _KernelResidualSheetState extends State<_KernelResidualSheet> {
  KernelScanResult? _result;
  final _selected = <String>{};
  var _scanning = true;
  var _cleaning = false;
  Object? _scanError;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    setState(() {
      _scanning = true;
      _scanError = null;
    });
    try {
      final result = await widget.service.scanResiduals();
      if (!mounted) return;
      setState(() {
        _result = result;
        _selected.removeWhere(
          (id) => !result.items.any((item) => item.id == id && item.canClean),
        );
      });
    } catch (error) {
      if (mounted) {
        if (_result == null) {
          setState(() => _scanError = error);
        } else {
          appui.showAppError(context, error);
        }
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  void _toggle(KernelResidualItem item) {
    if (!item.canClean) return;
    setState(() {
      if (!_selected.add(item.id)) {
        _selected.remove(item.id);
      }
    });
  }

  void _selectCleanable() {
    final result = _result;
    if (result == null) return;
    final cleanable = {
      for (final item in result.items)
        if (item.canClean) item.id,
    };
    setState(() {
      if (_selected.containsAll(cleanable)) {
        _selected.clear();
      } else {
        _selected
          ..clear()
          ..addAll(cleanable);
      }
    });
  }

  Future<void> _clean() async {
    if (_selected.isEmpty || _cleaning) return;
    final plan = widget.service.createResidualCleanupPlan(_selected);
    if (plan.isEmpty) return;
    final localeText = context.l10n;
    final steam = widget.steamProcess;
    if (steam != null && !await confirmAndStopSteam(context, steam)) return;
    setState(() {
      _cleaning = true;
    });
    try {
      final result = await widget.tasks.run(
        localeText.kernelResidualBackupAndClean,
        (task) => widget.service.executeResidualCleanup(plan, context: task),
      );
      if (!mounted) return;
      if (!result.success) {
        appui.showAppError(
          context,
          localeText.kernelResidualCleanupPartial(
            result.deletedCount,
            result.failedCount,
          ),
        );
        return;
      }
      appui.showAppSuccess(
        context,
        localeText.kernelResidualCleanupCompleted(result.deletedCount),
      );
      Navigator.of(context).pop(true);
    } on TaskCancelled {
      if (mounted) {
        appui.showAppFeedback(context, localeText.operationCancelled);
      }
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) setState(() => _cleaning = false);
    }
  }

  String _categoryLabel(
    BuildContext context,
    KernelResidualCategory category,
  ) => switch (category) {
    KernelResidualCategory.openSteamTool =>
      context.l10n.kernelResidualOpenSteamTool,
    KernelResidualCategory.steamTools => context.l10n.kernelResidualSteamTools,
    KernelResidualCategory.keySteam => context.l10n.kernelResidualKeySteam,
    KernelResidualCategory.tbBiao => context.l10n.kernelResidualTbBiao,
    KernelResidualCategory.steamConfig =>
      context.l10n.kernelResidualSteamConfig,
  };

  String _severityLabel(
    BuildContext context,
    KernelResidualSeverity severity,
  ) => switch (severity) {
    KernelResidualSeverity.info => context.l10n.kernelResidualInfo,
    KernelResidualSeverity.warning => context.l10n.kernelResidualWarning,
    KernelResidualSeverity.high => context.l10n.kernelResidualHigh,
  };

  ui.Glyph _categoryGlyph(KernelResidualCategory category) =>
      switch (category) {
        KernelResidualCategory.openSteamTool => flapp.AppGlyphs.wrench,
        KernelResidualCategory.steamTools => flapp.AppGlyphs.resources,
        KernelResidualCategory.keySteam => flapp.AppGlyphs.warning,
        KernelResidualCategory.tbBiao => flapp.AppGlyphs.warning,
        KernelResidualCategory.steamConfig => flapp.AppGlyphs.settings,
      };

  String _categoryDescription(
    BuildContext context,
    KernelResidualCategory category,
  ) => switch (category) {
    KernelResidualCategory.openSteamTool =>
      context.l10n.kernelResidualOpenSteamToolDescription,
    KernelResidualCategory.steamTools =>
      context.l10n.kernelResidualSteamToolsDescription,
    KernelResidualCategory.keySteam =>
      context.l10n.kernelResidualKeySteamDescription,
    KernelResidualCategory.tbBiao =>
      context.l10n.kernelResidualTbBiaoDescription,
    KernelResidualCategory.steamConfig =>
      context.l10n.kernelResidualSteamConfigDescription,
  };

  ui.TonalChip _severityChip(
    BuildContext context,
    KernelResidualSeverity severity,
  ) {
    final colors = context.colorScheme;
    final (color, foreground) = switch (severity) {
      KernelResidualSeverity.high => (
        colors.errorContainer,
        colors.onErrorContainer,
      ),
      KernelResidualSeverity.warning => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      KernelResidualSeverity.info => (
        colors.surfaceContainerHighest,
        colors.onSurfaceVariant,
      ),
    };
    return ui.TonalChip(
      label: _severityLabel(context, severity),
      color: color,
      foregroundColor: foreground,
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

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final cleanable = result?.cleanableCount ?? 0;
    return flapp.SideSheetScaffold(
      fadeBottom: false,
      title: context.l10n.kernelScanTitle,
      actions: [
        flapp.SideSheetHeaderButton(
          key: const ValueKey('kernel-residual-recovery'),
          tooltip: context.l10n.kernelRecoveryHistory,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.clock),
          onPressed: _cleaning
              ? null
              : () async {
                  await showKernelRecoverySheet(
                    context: context,
                    service: widget.service,
                    tasks: widget.tasks,
                    steamProcess: widget.steamProcess,
                    kind: KernelRecoveryKind.residual,
                  );
                  if (mounted) await _scan();
                },
        ),
        IconButton(
          tooltip: context.l10n.kernelResidualRescan,
          onPressed: _scanning || _cleaning ? null : _scan,
          icon: const ui.GlyphIcon(flapp.AppGlyphs.refresh),
        ),
      ],
      body: Column(
        children: [
          Expanded(
            child: flapp.FadeEdge(
              side: flapp.FadeEdgeSide.bottom,
              extent: 24,
              child: ui.NullStatusSwitcher(
                isLoading: _scanning && result == null,
                isEmpty: result?.hasResiduals != true,
                nullStatus: ui.NullStatus(
                  label: _scanError == null
                      ? context.l10n.kernelResidualNoResults
                      : context.l10n.operationFailed,
                  description: _scanError?.toString(),
                  illustration: _scanError == null
                      ? flapp.AppIllustration.data
                      : flapp.AppIllustration.error,
                  action: _scanError == null
                      ? null
                      : ui.TonalButton(
                          label: context.l10n.retry,
                          onPressed: _scanning ? null : _scan,
                        ),
                ),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    ui.pageToolbarHeight + 12,
                    16,
                    24,
                  ),
                  children: [
                    if (result != null)
                      ui.ListFooter(
                        text: context.l10n.kernelScanSummary(
                          result.items.length,
                          result.cleanableCount,
                          _size(result.totalBytes),
                        ),
                      ),
                    for (final category in KernelResidualCategory.values)
                      if (result?.items.any(
                            (item) => item.category == category,
                          ) ==
                          true)
                        ui.generateSection(
                          title: _categoryLabel(context, category),
                          items: [
                            for (final item in result!.items)
                              if (item.category == category)
                                ui.DecorationListItem(
                                  leading: ui.GlyphIcon(
                                    _categoryGlyph(category),
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _severityChip(context, item.severity),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(item.relativePath),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${item.isDirectory ? context.l10n.kernelResidualDirectory : context.l10n.kernelResidualFile} · '
                                          '${_size(item.sizeBytes)} · ${item.fileCount} ${context.l10n.files}',
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _categoryDescription(
                                            context,
                                            item.category,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  onPressed: item.canClean
                                      ? () => _toggle(item)
                                      : null,
                                  trailing: item.canClean
                                      ? ui.Checkbox(
                                          value: _selected.contains(item.id),
                                          isCircle: true,
                                          onChanged: (_) => _toggle(item),
                                        )
                                      : Tooltip(
                                          message: context
                                              .l10n
                                              .kernelResidualReportOnly,
                                          child: const ui.GlyphIcon(
                                            flapp.AppGlyphs.lock,
                                            size: 20,
                                          ),
                                        ),
                                ),
                          ],
                        ),
                  ],
                ),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: ui.SurfaceLevel.page.colorOf(context.colorScheme),
              border: Border(
                top: BorderSide(
                  color: context.colorScheme.outlineVariant,
                  width: 0.5,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _cleaning
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: Text(context.l10n.cancel),
                  ),
                  TextButton(
                    onPressed: result != null && cleanable > 0 && !_cleaning
                        ? _selectCleanable
                        : null,
                    child: Text(context.l10n.kernelResidualSelectCleanable),
                  ),
                  FilledButton(
                    onPressed: _selected.isNotEmpty && !_cleaning
                        ? _clean
                        : null,
                    child: _cleaning
                        ? const ui.ActivityIndicator(size: 18)
                        : Text(
                            '${context.l10n.kernelResidualBackupAndClean} '
                            '(${_selected.length})',
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
