import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart' as ui;
import 'package:prism_ui/prism_ui.dart' as ui;

import '../../app/app_services.dart';
import '../../app/feedback.dart' as appui;
import '../../app/presentation/dialogs.dart' as appui;
import '../../core/task_center.dart';
import '../../l10n/localization.dart';
import '../multiplayer/multiplayer_service.dart';

Future<void> confirmAndPurifySteam(
  BuildContext context,
  AppServices services,
) async {
  final texts = context.l10n;
  try {
    final confirmed = await appui.AppDialogs.confirm(
      context,
      title: texts.steamPurification,
      message: texts.steamPurificationConfirm,
      confirmText: texts.steamPurificationStart,
      destructive: true,
    );
    if (confirmed != true || !context.mounted) return;
    if (services.tools.multiplayer.phase != RoomPhase.idle) {
      appui.showAppFeedback(context, texts.mpEndBeforeMaintenance);
      return;
    }
    final result = await services.tasks.run(
      texts.steamPurification,
      (task) => services.steamPurification.run(context: task),
      exclusive: true,
    );
    if (context.mounted) {
      appui.showAppSuccess(
        context,
        texts.steamPurificationCompleted(
          result.deletedCount,
          result.skippedCount,
        ),
      );
    }
  } on TaskCancelled {
    if (context.mounted) {
      appui.showAppFeedback(context, texts.operationCancelled);
    }
  } catch (error) {
    if (context.mounted) appui.showAppError(context, error);
  }
}

class SteamPurificationRow extends StatefulWidget {
  const SteamPurificationRow({
    super.key,
    required this.services,
    this.enabled = true,
    this.actionBuilder,
  });

  final AppServices services;
  final bool enabled;
  final Widget Function(BuildContext, VoidCallback?, bool)? actionBuilder;

  @override
  State<SteamPurificationRow> createState() => _SteamPurificationRowState();
}

class _SteamPurificationRowState extends State<SteamPurificationRow> {
  bool _confirming = false;

  Future<void> _run() async {
    setState(() => _confirming = true);
    try {
      await confirmAndPurifySteam(context, widget.services);
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.services.steamPurification,
      widget.services.tasks,
      widget.services.settings,
      widget.services.kernelSetup,
      widget.services.tools.multiplayer,
    ]),
    builder: (context, _) {
      final services = widget.services;
      final busy = services.steamPurification.busy;
      final enabled =
          widget.enabled &&
          !_confirming &&
          !busy &&
          !services.kernelSetup.busy &&
          services.tasks.runningCount == 0 &&
          services.tools.multiplayer.phase == RoomPhase.idle &&
          services.settings.steamPath.isNotEmpty;
      if (widget.actionBuilder case final builder?) {
        return builder(context, enabled ? _run : null, busy);
      }
      return ui.DecorationListItem(
        leading: const ui.GlyphIcon(flapp.AppGlyphs.delete),
        title: Text(context.l10n.steamPurification),
        subtitle: Text(
          busy
              ? services.steamPurification.message.isEmpty
                    ? context.l10n.setupRunning
                    : services.steamPurification.message
              : context.l10n.steamPurificationDescription,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        onPressed: enabled ? _run : null,
        trailing: busy
            ? const ui.ActivityIndicator(size: 18)
            : const ui.GlyphIcon(flapp.AppGlyphs.chevronForward, size: 18),
      );
    },
  );
}
