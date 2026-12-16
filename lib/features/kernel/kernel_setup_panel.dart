import 'package:prism_ui/prism_ui.dart' as ui;
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:fl_steam_lua/app/feedback.dart' as appui;
import 'package:fl_steam_lua/app/presentation/dialogs.dart' as appui;
import 'package:flutter/widgets.dart';

import '../../core/steam_process_actions.dart';
import '../../core/task_center.dart';
import '../tasks/progress_task_activity.dart';

import 'package:fl_steam_lua/l10n/localization.dart';

import '../steam/steam_close_action.dart';
import 'kernel_setup_service.dart';

// Business adapter of FlClash ResourcesView's batch and per-item actions.
class KernelSetupPanel extends StatefulWidget {
  const KernelSetupPanel({
    super.key,
    required this.service,
    required this.tasks,
    required this.steamProcess,
    required this.steamAvailable,
  });

  final KernelSetupService service;
  final TaskCenter tasks;
  final SteamProcessActions steamProcess;
  final bool steamAvailable;

  @override
  State<KernelSetupPanel> createState() => _KernelSetupPanelState();
}

class _KernelSetupPanelState extends State<KernelSetupPanel> {
  bool _confirming = false;
  TaskContext? _task;

  String _title(KernelSetupStep step) => switch (step) {
    KernelSetupStep.kernelInstall => context.l10n.openSteamtoolCore,
    KernelSetupStep.kernelEnable => context.l10n.enableKernel,
    KernelSetupStep.cloudInstall => context.l10n.cloudRedirectPlugin,
    KernelSetupStep.steam760 => context.l10n.cloud760Mode,
    KernelSetupStep.cloudEnable => context.l10n.setupCloudEnable,
  };

  ui.Glyph _glyph(KernelSetupStep step) => switch (step) {
    KernelSetupStep.kernelInstall => flapp.AppGlyphs.memory,
    KernelSetupStep.kernelEnable => flapp.AppGlyphs.toggleOn,
    KernelSetupStep.cloudInstall => flapp.AppGlyphs.cloudDownload,
    KernelSetupStep.steam760 => flapp.AppGlyphs.cloudSync,
    KernelSetupStep.cloudEnable => flapp.AppGlyphs.checkCircle,
  };

  Future<void> _run([KernelSetupStep? step]) async {
    setState(() => _confirming = true);
    final texts = context.l10n;
    try {
      if (step == null &&
          await appui.AppDialogs.confirm(
                context,
                title: texts.setupAll,
                message: texts.setupAllConfirm,
                confirmText: texts.continueLabel,
              ) !=
              true) {
        return;
      }
      if (!mounted) return;
      if (step != KernelSetupStep.steam760 &&
          !await confirmAndStopSteam(context, widget.steamProcess)) {
        return;
      }
      if (!mounted) return;
      final installing =
          step == null ||
          step == KernelSetupStep.kernelInstall ||
          step == KernelSetupStep.cloudInstall;
      await widget.tasks.run(step == null ? texts.setupAll : _title(step), (
        task,
      ) async {
        setState(() => _task = task);
        if (step == null) {
          await widget.service.runAll(context: task);
        } else {
          await widget.service.runStep(step, context: task);
        }
      }, activity: installing ? ProgressTaskActivity.update : null);
      if (mounted) appui.showAppSuccess(context, texts.operationCompleted);
    } on TaskCancelled {
      if (mounted) appui.showAppFeedback(context, texts.operationCancelled);
    } catch (error) {
      if (mounted) appui.showAppError(context, error);
    } finally {
      if (mounted) {
        setState(() {
          _task = null;
          _confirming = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.service, widget.tasks]),
    builder: (context, _) {
      final service = widget.service;
      final disabled = _confirming || service.busy || !widget.steamAvailable;
      final texts = context.l10n;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  texts.setupProgress(
                    service.completedCount,
                    service.stepCount,
                  ),
                  style: ui.AppTextStyle.subheadline.of(context),
                ),
              ),
              ui.Tooltip(
                message: widget.steamAvailable
                    ? ''
                    : texts.selectYourSteamFolderInSettingsFirst,
                child: ui.TonalButton(
                  key: const ValueKey('kernel-setup-all'),
                  glyph: service.busy
                      ? flapp.AppGlyphs.close
                      : flapp.AppGlyphs.cloudDownload,
                  label: service.busy ? texts.cancel : texts.setupAll,
                  onPressed: service.busy
                      ? _task == null || _task!.isCancelled
                            ? null
                            : () => widget.tasks.cancel(_task!.task.id)
                      : disabled
                      ? null
                      : () => _run(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ui.LinearProgressIndicator(
            value: service.completedCount / service.stepCount,
          ),
          ui.generateSection(
            items: [
              for (final step in KernelSetupStep.values)
                _row(step, disabled: disabled),
            ],
          ),
        ],
      );
    },
  );

  Widget _row(KernelSetupStep step, {required bool disabled}) {
    final service = widget.service;
    final state = service.statusOf(step);
    final texts = context.l10n;
    final complete = state == KernelSetupStepStatus.complete;
    final version = switch (step) {
      KernelSetupStep.kernelInstall => service.snapshot.kernelVersion,
      KernelSetupStep.cloudInstall => service.snapshot.cloudVersion,
      _ => null,
    };
    final label = switch (state) {
      KernelSetupStepStatus.complete => texts.setupReady,
      KernelSetupStepStatus.running => texts.setupRunning,
      KernelSetupStepStatus.failed => texts.failed,
      KernelSetupStepStatus.pending => texts.setupPending,
      KernelSetupStepStatus.skipped => texts.setupSteam760Skipped,
    };
    return ui.DecorationListItem(
      key: ValueKey('kernel-setup-${step.name}'),
      leading: SizedBox.square(
        dimension: 24,
        child: state == KernelSetupStepStatus.running
            ? const ui.ActivityIndicator(size: 22)
            : ui.GlyphIcon(_glyph(step)),
      ),
      title: Text(_title(step)),
      subtitle: Text(
        state == KernelSetupStepStatus.running &&
                (_task?.task.message.isNotEmpty ?? false)
            ? _task!.task.message
            : [?version, label].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: SizedBox(
        width: 80,
        height: ui.TonalButtonSize.section.button,
        child: Center(
          child: complete
              ? const ui.SelectionCheck()
              : state == KernelSetupStepStatus.skipped
              ? const SizedBox.shrink()
              : ui.TonalButton(
                  label: state == KernelSetupStepStatus.failed
                      ? texts.retry
                      : switch (step) {
                          KernelSetupStep.kernelInstall ||
                          KernelSetupStep.cloudInstall => texts.install,
                          _ => texts.configure,
                        },
                  onPressed: disabled || !service.canRun(step)
                      ? null
                      : () => _run(step),
                ),
        ),
      ),
    );
  }
}
