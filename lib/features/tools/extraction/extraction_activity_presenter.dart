import 'package:flapp_ui/flapp_ui.dart' as flapp;
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../../../app/presentation/steam_logo.dart';
import '../../../app/presentation/task_activity.dart';
import '../../../core/task_center.dart';
import '../../../l10n/localization.dart';
import 'extraction_activity.dart';
import 'extraction_flow.dart';

class ExtractionActivityPresenter
    extends TaskActivityPresenter<ExtractionActivity> {
  const ExtractionActivityPresenter();

  @override
  Glyph glyph(ExtractionActivity activity) => flapp.AppGlyphs.export;

  @override
  Widget hero(
    BuildContext context,
    TaskProgress task,
    ExtractionActivity activity,
  ) {
    final texts = context.l10n;
    final colors = context.colorScheme;
    final cancelling = task.cancellationRequested;
    return ExtractionFlowHero(
      stage: activity.stage,
      source: SteamLogo(size: 36, color: colors.onPrimary),
      sourceLabel: 'Steam',
      destinationLabel: texts.extractionOutputFolder,
      stageLabel: cancelling
          ? texts.cancelling
          : switch (activity.stage) {
              ExtractionStage.waiting => texts.extractionStageWaiting,
              ExtractionStage.connecting => texts.extractionStageConnecting,
              ExtractionStage.reading => texts.extractionStageReading,
              ExtractionStage.extracting => texts.extractionStageExtracting,
              ExtractionStage.writing => texts.extractionStageWriting,
            },
      fileGlyph: switch (activity.content) {
        ExtractionContent.lua => flapp.AppGlyphs.code,
        ExtractionContent.tickets => flapp.AppGlyphs.key,
      },
      paused: cancelling || task.status != TaskStatus.running,
    );
  }
}
