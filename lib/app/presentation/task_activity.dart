import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';

import '../../core/task_center.dart';

abstract class TaskActivityPresenter<A extends TaskActivity> {
  const TaskActivityPresenter();

  bool accepts(TaskActivity activity) => activity is A;

  Glyph glyph(A activity);
  Widget hero(BuildContext context, TaskProgress task, A activity);

  Glyph glyphFor(TaskActivity activity) => glyph(activity as A);

  Widget buildHero(BuildContext context, TaskProgress task) =>
      hero(context, task, task.activity as A);
}

class TaskActivityRegistry {
  const TaskActivityRegistry(this.presenters);

  final List<TaskActivityPresenter<TaskActivity>> presenters;

  TaskActivityPresenter<TaskActivity> resolve(TaskActivity activity) =>
      presenters.firstWhere((presenter) => presenter.accepts(activity));
}
