import '../../../core/task_center.dart';
import '../../steam_protocol/steam_extraction_progress.dart';

enum ExtractionStage { waiting, connecting, reading, extracting, writing }

enum ExtractionContent { lua, tickets }

class ExtractionActivity implements TaskActivity {
  ExtractionActivity(this.content);

  final ExtractionContent content;
  ExtractionStage stage = ExtractionStage.waiting;

  void report(
    TaskContext task,
    ExtractionStage stage,
    String message, [
    double? progress,
  ]) {
    this.stage = stage;
    task.report(message, progress);
  }

  void updateSteamPhase(SteamExtractionPhase phase) {
    stage = switch (phase) {
      SteamExtractionPhase.reading => ExtractionStage.reading,
      SteamExtractionPhase.extracting => ExtractionStage.extracting,
      SteamExtractionPhase.writing => ExtractionStage.writing,
    };
  }
}
