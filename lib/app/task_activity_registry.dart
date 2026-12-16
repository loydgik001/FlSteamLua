import '../features/tasks/progress_task_activity_presenter.dart';
import '../features/tools/extraction/extraction_activity_presenter.dart';
import 'presentation/task_activity.dart';

const applicationTaskActivities = TaskActivityRegistry([
  ProgressTaskActivityPresenter(),
  ExtractionActivityPresenter(),
]);
