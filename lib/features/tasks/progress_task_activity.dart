import '../../core/task_activity.dart';

enum ProgressTaskActivity implements TaskActivity {
  download,
  update,
  transfer,
  backup,
}
