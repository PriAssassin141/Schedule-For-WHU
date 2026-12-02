import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:class_manager/models/agenda_event.dart';
import 'package:class_manager/models/todo_task.dart';
import 'package:class_manager/models/periods.dart';
import 'package:class_manager/screens/agenda_edit_screen.dart';
import 'package:class_manager/services/todo_layout.dart';
import 'package:class_manager/state/app_state.dart';
import 'package:class_manager/theme/palette.dart';
import 'package:class_manager/utils/weeks.dart';
import 'package:class_manager/widgets/agenda_view.dart';
import 'package:class_manager/widgets/glass.dart';
import 'package:class_manager/widgets/glass_dialog.dart';
import 'package:class_manager/widgets/lens_dock.dart';
import 'package:class_manager/widgets/calendar_card_content.dart';
import 'package:class_manager/widgets/course_info_dialog.dart';
import 'package:class_manager/services/schedule_resolver.dart';

Future<void> openTodoEditor(
  BuildContext context, {
  TodoTask? task,
  DateTime? date,
}) async {
  final saved = await Navigator.of(context).push<AgendaEvent>(
    MaterialPageRoute(
      builder: (_) => AgendaEditScreen(
        editingTask: true,
        task: task,
        initialDate: date ?? context.read<AppState>().agendaDate,
      ),
    ),
  );
  if (saved != null && context.mounted) {
    final state = context.read<AppState>();
    if (state.settings.homeViewMode == HomeViewMode.courses) {
      await state.setHomeViewMode(HomeViewMode.combined);
    }
    state.setAgendaDate(saved.startAt);
  }
}

Future<void> showTodoDetails(BuildContext context, TodoTask task) async {
  final action = await showDialog<String>(
    context: context,
    builder: (ctx) => GlassDialog(
      title: Text(task.event.name),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${task.scope.label} · ${task.event.categoryLabel}',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 12),
          Text(
            '${fmtDate(task.event.startAt)} ${agendaTime(task.event.startAt)}\n至 ${fmtDate(task.event.endAt)} ${agendaTime(task.event.endAt)}',
            style: const TextStyle(color: Colors.white, height: 1.7),
          ),
          if (task.event.location.isNotEmpty)
            Text(
              task.event.location,
              style: const TextStyle(color: Colors.white70),
            ),
          if (task.event.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                task.event.description,
                style: const TextStyle(color: Colors.white70, height: 1.6),
              ),
            ),
        ],
      ),
      actions: [
        GlassDialogButton(
          label: '关闭',
          onPressed: () => Navigator.of(ctx).pop(),
        ),
        GlassDialogButton(
          key: const ValueKey('todo_complete'),
          label: task.completed ? '标为未完成' : '完成任务',
          onPressed: () => Navigator.of(ctx).pop('done'),
        ),
        GlassDialogButton(
          key: const ValueKey('todo_edit'),
          label: '编辑',
          primary: true,
          onPressed: () => Navigator.of(ctx).pop('edit'),
        ),
      ],
    ),
  );
  if (!context.mounted) return;
  if (action == 'edit') {
    await openTodoEditor(context, task: task);
    return;
  }
  if (action == 'done') {
    try {
      await context.read<AppState>().saveTodoTask(
        task.copyWith(completed: !task.completed),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存失败，请重试')));
      }
    }
  }
}

class TodoHeader extends StatelessWidget {
  const TodoHeader({super.key});
  @override
  Widget build(BuildContext context) {
    final date = context.watch<AppState>().agendaDate;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '${date.year}年${date.month}月',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          GlassIconButton(
            key: const ValueKey('todo_add'),
            icon: Icons.add_rounded,
            size: 32,
            onTap: () => openTodoEditor(context),
          ),
          const SizedBox(width: 6),
          GlassIconButton(
            icon: Icons.calendar_month_outlined,
            size: 32,
            onTap: () async {
              final picked = await showGlassDatePicker(
                context: context,
                initialDate: date,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100, 12, 31),
              );
              if (picked != null && context.mounted) {
                context.read<AppState>().setAgendaDate(picked);
              }
            },
          ),
          const SizedBox(width: 6),
          const HomeViewSelector(),
        ],
      ),
    );
  }
}

class TodoView extends StatefulWidget {
  final bool includeCourses;
  const TodoView({super.key, this.includeCourses = false});
  @override
  State<TodoView> createState() => _TodoViewState();
}

class _TodoViewState extends State<TodoView> {
  bool _hideDone = false;
  bool _checklist = false;
  final Map<int, CourseOccurrence> _courseEntries = {};

  Future<void> _details(TodoTask task) => _courseEntries.containsKey(task.id)
      ? showCourseInfoDialog(context, _courseEntries[task.id]!)
      : showTodoDetails(context, task);
  Future<void> _setView(TodoCalendarView view) async {
    final state = context.read<AppState>();
    try {
      await state.updateSettings(
        state.settings.copyWith(todoCalendarView: view),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('切换失败，请重试')));
      }
    }
  }

  void _step(int delta) {
    final state = context.read<AppState>(),
        date = context.read<AppState>().agendaDate;
    final next = switch (state.settings.todoCalendarView) {
      TodoCalendarView.day => TodoLayout.addDays(date, delta),
      TodoCalendarView.week => TodoLayout.addDays(date, delta * 7),
      TodoCalendarView.month => DateTime(date.year, date.month + delta, 1),
      TodoCalendarView.year => DateTime(date.year + delta, date.month, 1),
    };
    state.setAgendaDate(next);
  }

  void _openDate(DateTime date, TodoCalendarView view) {
    context.read<AppState>().setAgendaDate(date);
    _setView(view);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final date = state.agendaDate, view = state.settings.todoCalendarView;
    final tasks = state.todoTasks
        .where((t) => !_hideDone || !t.completed)
        .toList();
    _courseEntries.clear();
    if (widget.includeCourses) {
      final start = switch (view) {
        TodoCalendarView.day => calendarDate(date),
        TodoCalendarView.week => calendarMonday(date),
        TodoCalendarView.month => calendarMonday(
          DateTime(date.year, date.month),
        ),
        TodoCalendarView.year => DateTime(date.year),
      };
      final end = switch (view) {
        TodoCalendarView.day => TodoLayout.addDays(start, 1),
        TodoCalendarView.week => TodoLayout.addDays(start, 7),
        TodoCalendarView.month => TodoLayout.addDays(
          calendarMonday(DateTime(date.year, date.month + 1, 0)),
          7,
        ),
        TodoCalendarView.year => DateTime(date.year + 1),
      };
      for (var d = start; d.isBefore(end); d = TodoLayout.addDays(d, 1)) {
        for (final occurrence in state.occurrencesOn(d)) {
          final course = occurrence.course;
          final key =
              -((TodoLayout.daysBetween(DateTime(1900), d) + 1) * 100000000 +
                  (course.id ?? state.courses.indexOf(course)));
          _courseEntries[key] = occurrence;
          DateTime at(String time) {
            final p = time.split(':');
            return DateTime(
              d.year,
              d.month,
              d.day,
              int.parse(p[0]),
              int.parse(p[1]),
            );
          }

          tasks.add(
            TodoTask(
              event: AgendaEvent(
                id: key,
                name: course.name,
                startAt: at(periodOf(occurrence.startPeriod).start),
                endAt: at(periodOf(occurrence.endPeriod).end),
                location: course.location,
                description: course.note,
                customCategory: occurrence.transfer == null ? '课程' : '课程 · 已调课',
                customColorValue: course.colorValue,
              ),
            ),
          );
        }
      }
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            key: const ValueKey('todo_toolbar'),
            children: [
              Expanded(
                child: LensDock(
                  key: const ValueKey('todo_calendar_dock'),
                  semanticLabel: '日期视图',
                  items: [
                    for (final option in TodoCalendarView.values)
                      LensDockItem.text(
                        option.label,
                        key: ValueKey('todo_view_${option.name}'),
                      ),
                  ],
                  selectedIndex: view.index,
                  onChanged: (index) =>
                      _setView(TodoCalendarView.values[index]),
                ),
              ),
              const SizedBox(width: 6),
              _TodoToolButton(
                key: const ValueKey('todo_list'),
                label: _checklist ? '时间表' : '清单',
                tooltip: _checklist ? '查看时间表' : '查看任务清单',
                icon: _checklist
                    ? Icons.calendar_view_week
                    : Icons.checklist_rounded,
                active: _checklist,
                onTap: () => setState(() => _checklist = !_checklist),
              ),
              const SizedBox(width: 4),
              _TodoToolButton(
                key: const ValueKey('todo_hide_done'),
                label: _hideDone ? '显示完成' : '隐藏完成',
                tooltip: _hideDone ? '显示已完成任务' : '隐藏已完成任务',
                icon: _hideDone ? Icons.check_box : Icons.check_box_outlined,
                active: _hideDone,
                onTap: () => setState(() => _hideDone = !_hideDone),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            key: const ValueKey('todo_date_navigation'),
            children: [
              IconButton(
                key: const ValueKey('todo_previous'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(36, 36),
                ),
                iconSize: 20,
                tooltip: '上一页',
                onPressed: () => _step(-1),
                icon: const Icon(Icons.chevron_left, color: Colors.white70),
              ),
              Expanded(
                child: Text(
                  view == TodoCalendarView.year
                      ? '${date.year}年'
                      : view == TodoCalendarView.month
                      ? '${date.year}年${date.month}月'
                      : view == TodoCalendarView.week
                      ? '${fmtDate(calendarMonday(date))} 起'
                      : '${fmtDate(date)} ${weekdayName(date.weekday)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('todo_next'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(36, 36),
                ),
                iconSize: 20,
                tooltip: '下一页',
                onPressed: () => _step(1),
                icon: const Icon(Icons.chevron_right, color: Colors.white70),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  textStyle: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontSize: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(44, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => state.setAgendaDate(DateTime.now()),
                child: const Text('今天'),
              ),
            ],
          ),
        ),
        Expanded(
          child: GestureDetector(
            onHorizontalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0).abs() > 200) {
                _step(details.primaryVelocity! < 0 ? 1 : -1);
              }
            },
            child: _checklist
                ? _taskList(tasks, date, view)
                : switch (view) {
                    TodoCalendarView.day => _timeline(
                      tasks,
                      calendarDate(date),
                      1,
                    ),
                    TodoCalendarView.week => _timeline(
                      tasks,
                      calendarMonday(date),
                      7,
                    ),
                    TodoCalendarView.month => _month(
                      tasks,
                      DateTime(date.year, date.month),
                    ),
                    TodoCalendarView.year => _year(tasks, date.year),
                  },
          ),
        ),
      ],
    );
  }

  Widget _cardContent(TodoTask task, {bool small = false, bool list = false}) {
    final event = task.event;
    final course = _courseEntries[task.id]?.course;
    final time = list
        ? '${fmtDate(event.startAt)} ${agendaTime(event.startAt)}\n至 ${fmtDate(event.endAt)} ${agendaTime(event.endAt)}'
        : task.multiDay
        ? '${event.startAt.month}/${event.startAt.day} ${agendaTime(event.startAt)}—${event.endAt.month}/${event.endAt.day} ${agendaTime(event.endAt)}'
        : '${agendaTime(event.startAt)}—${agendaTime(event.endAt)}';
    return CalendarCardContent(
      title: event.name,
      time: time,
      duration: event.endAt.difference(event.startAt),
      display: context.read<AppState>().settings.cardDisplay,
      location: event.location,
      teacher: course?.teacher ?? '',
      category: event.categoryLabel,
      description: event.description,
      completed: task.completed,
      compact: small,
      list: list,
    );
  }

  Widget _bar(TodoTask task, {bool small = false}) => LiquidGlass(
    key: ValueKey('todo_task_${task.id}'),
    showShadow: false,
    tintColor: Color(task.event.colorValue),
    tintAlphaOverride: task.completed ? 0.16 : 0.65,
    backgroundColor: const Color(0x44121A22),
    radius: BorderRadius.circular(small ? 6 : 10),
    padding: EdgeInsets.symmetric(
      horizontal: small ? 5 : 8,
      vertical: small ? 3 : 6,
    ),
    onTap: () => _details(task),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 3,
          margin: const EdgeInsets.only(right: 5),
          color: Color(task.event.colorValue),
        ),
        Expanded(child: _cardContent(task, small: small)),
      ],
    ),
  );

  Widget _spanRows(
    List<TodoTask> tasks,
    DateTime start,
    int days, {
    bool mini = false,
  }) {
    final spans = TodoLayout.spans(tasks, start, days);
    final lanes = spans.isEmpty
        ? 0
        : spans.map((s) => s.lane).reduce(math.max) + 1;
    final height = mini ? 5.0 : 30.0;
    return BackdropGroup(
      child: SizedBox(
        height: lanes * height,
        child: LayoutBuilder(
          builder: (ctx, box) => Stack(
            children: [
              for (final span in spans)
                Positioned(
                  left: span.firstDay * box.maxWidth / days + 1,
                  width:
                      (span.lastDay - span.firstDay + 1) * box.maxWidth / days -
                      2,
                  top: span.lane * height,
                  height: height - 2,
                  child: mini
                      ? ColoredBox(
                          color: Color(
                            span.task.event.colorValue,
                          ).withValues(alpha: span.task.completed ? 0.25 : 0.8),
                        )
                      : _bar(span.task, small: true),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _taskList(List<TodoTask> tasks, DateTime date, TodoCalendarView view) {
    final start = switch (view) {
      TodoCalendarView.day => calendarDate(date),
      TodoCalendarView.week => calendarMonday(date),
      TodoCalendarView.month => DateTime(date.year, date.month),
      TodoCalendarView.year => DateTime(date.year),
    };
    final end = switch (view) {
      TodoCalendarView.day => TodoLayout.addDays(start, 1),
      TodoCalendarView.week => TodoLayout.addDays(start, 7),
      TodoCalendarView.month => DateTime(date.year, date.month + 1),
      TodoCalendarView.year => DateTime(date.year + 1),
    };
    final values = TodoLayout.inRange(tasks, start, end);
    final actionable = values
        .where((t) => !_courseEntries.containsKey(t.id))
        .toList();
    return BackdropGroup(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '待办已完成 ${actionable.where((t) => t.completed).length} / ${actionable.length}${widget.includeCourses ? ' · ${values.length - actionable.length}门课' : ''}',
              style: const TextStyle(color: Colors.white70),
            ),
          ),
          if (values.isEmpty)
            LiquidGlass(
              child: const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  '暂无任务，点击右上角 ＋ 制定计划',
                  style: TextStyle(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          for (final scope in PlanScope.values)
            if (values.any((t) => t.scope == scope)) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  scope.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final task in values.where((t) => t.scope == scope))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: LiquidGlass(
                    showShadow: false,
                    tintColor: Color(task.event.colorValue),
                    tintAlphaOverride: 0.28,
                    onTap: () => _details(task),
                    child: Row(
                      children: [
                        if (_courseEntries.containsKey(task.id))
                          const Padding(
                            padding: EdgeInsets.all(12),
                            child: Icon(
                              Icons.school_outlined,
                              color: Colors.white70,
                              size: 22,
                            ),
                          )
                        else
                          Checkbox(
                            key: ValueKey('todo_check_${task.id}'),
                            value: task.completed,
                            onChanged: (v) async {
                              try {
                                await context.read<AppState>().saveTodoTask(
                                  task.copyWith(completed: v),
                                );
                              } catch (_) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('保存失败，请重试')),
                                  );
                                }
                              }
                            },
                          ),
                        Expanded(child: _cardContent(task, list: true)),
                        const Icon(Icons.chevron_right, color: Colors.white60),
                      ],
                    ),
                  ),
                ),
            ],
        ],
      ),
    );
  }

  Future<void> _toggleMultiDay() async {
    final state = context.read<AppState>();
    try {
      await state.updateSettings(
        state.settings.copyWith(
          todoMultiDayCollapsed: !state.settings.todoMultiDayCollapsed,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存失败，请重试')));
      }
    }
  }

  Widget _multiDayHeader(List<TodoTask> tasks, bool collapsed) {
    final completed = tasks.where((task) => task.completed).length;
    final summary =
        '${tasks.length}项活动${completed > 0 ? ' · 已完成$completed项' : ''}';
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 32,
      child: Semantics(
        expanded: !collapsed,
        child: Tooltip(
          message: collapsed ? '展开跨天活动' : '收起跨天活动',
          child: TextButton(
            key: const ValueKey('todo_multiday_toggle'),
            onPressed: _toggleMultiDay,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.only(right: 10),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: Colors.white70,
            ),
            child: Row(
              children: [
                const SizedBox(
                  key: ValueKey('todo_multiday_label_box'),
                  width: 42,
                  height: 32,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '跨天',
                        key: ValueKey('todo_multiday_label'),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    summary,
                    key: const ValueKey('todo_multiday_summary'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: collapsed ? 0 : 0.5,
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  child: const Icon(Icons.expand_more_rounded, size: 20),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _timeline(List<TodoTask> tasks, DateTime start, int days) {
    final placements = TodoLayout.timed(tasks, start, days);
    final range = TodoLayout.inRange(
      tasks,
      start,
      TodoLayout.addDays(start, days),
    );
    final multi = range.where((t) => t.multiDay).toList();
    final collapsed = context.read<AppState>().settings.todoMultiDayCollapsed;
    return LayoutBuilder(
      builder: (ctx, box) {
        final lanes = placements.isEmpty
            ? 1
            : placements.map((p) => p.laneCount).reduce(math.max);
        final minimumWidth = days == 1
            ? lanes * 100.0 + 42
            : math.max(686.0, lanes * 68.0 * days + 42);
        final width = math.max(box.maxWidth, minimumWidth);
        final contentHeight = math.max(
          0.0,
          box.maxHeight - (multi.isEmpty ? 0 : 32),
        );
        return Column(
          children: [
            // Keep the count and fold button visible while the week pans sideways.
            if (multi.isNotEmpty) _multiDayHeader(multi, collapsed),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width,
                  height: contentHeight,
                  child: Column(
                    children: [
                      Row(
                        key: const ValueKey('todo_date_headers'),
                        children: [
                          const SizedBox(width: 42),
                          for (var i = 0; i < days; i++)
                            Expanded(
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                    vertical: 3,
                                  ),
                                  minimumSize: const Size(0, 30),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () => _openDate(
                                  TodoLayout.addDays(start, i),
                                  TodoCalendarView.day,
                                ),
                                child: Text(
                                  '${weekdayName(TodoLayout.addDays(start, i).weekday)} ${TodoLayout.addDays(start, i).month}/${TodoLayout.addDays(start, i).day}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10.5,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (multi.isNotEmpty)
                        TweenAnimationBuilder<double>(
                          tween: Tween(end: collapsed ? 0 : 1),
                          curve: Curves.easeInOutCubic,
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          builder: (context, fraction, child) => fraction <= 0
                              ? const SizedBox.shrink()
                              : ClipRect(
                                  child: Align(
                                    alignment: Alignment.topCenter,
                                    heightFactor: fraction,
                                    child: child,
                                  ),
                                ),
                          child: ConstrainedBox(
                            key: const ValueKey('todo_multiday_expanded'),
                            constraints: BoxConstraints(
                              maxHeight: math.min(
                                120,
                                math.max(30, contentHeight * 0.25),
                              ),
                            ),
                            child: SingleChildScrollView(
                              key: const ValueKey('todo_multiday_list'),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(width: 42),
                                  Expanded(
                                    child: _spanRows(multi, start, days),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (range.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(8),
                          child: Text(
                            '暂无任务，点击右上角 ＋ 制定计划',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      Expanded(
                        child: _TaskHours(
                          key: ValueKey(
                            'todo_timeline_${fmtDate(start)}_$days',
                          ),
                          initialHour: placements.isEmpty
                              ? 7
                              : math.max(
                                  0,
                                  placements
                                          .map((p) => p.startMinute / 60)
                                          .reduce(math.min) -
                                      1,
                                ),
                          child: SizedBox(
                            height: 24 * 64,
                            child: Stack(
                              children: [
                                for (var hour = 0; hour < 24; hour++)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    top: hour * 64,
                                    child: Row(
                                      children: [
                                        SizedBox(
                                          width: 42,
                                          child: Text(
                                            '${hour.toString().padLeft(2, '0')}:00',
                                            style: const TextStyle(
                                              color: Colors.white60,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                        const Expanded(
                                          child: Divider(
                                            color: Colors.white12,
                                            height: 1,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                for (var day = 0; day <= days; day++)
                                  Positioned(
                                    left: 42 + day * (width - 42) / days,
                                    top: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 0.5,
                                      color: Colors.white12,
                                    ),
                                  ),
                                for (final p in placements)
                                  Positioned(
                                    left:
                                        42 +
                                        (p.day + p.lane / p.laneCount) *
                                            (width - 42) /
                                            days +
                                        2,
                                    top: p.startMinute / 60 * 64,
                                    width:
                                        (width - 42) / days / p.laneCount - 4,
                                    height:
                                        math.max(
                                          32,
                                          (p.endMinute - p.startMinute) /
                                              60 *
                                              64,
                                        ) -
                                        2,
                                    child: ClipRect(child: _bar(p.task)),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _month(List<TodoTask> tasks, DateTime month) {
    final first = calendarMonday(month);
    final last = DateTime(month.year, month.month + 1, 0);
    final weeks = (TodoLayout.daysBetween(first, last) + 1 + 6) ~/ 7;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      children: [
        Row(
          children: [
            for (final name in kWeekdayNames)
              Expanded(
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                ),
              ),
          ],
        ),
        for (var week = 0; week < weeks; week++)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: LiquidGlass(
              showShadow: false,
              padding: const EdgeInsets.all(4),
              child: Column(
                children: [
                  Row(
                    children: [
                      for (var d = 0; d < 7; d++)
                        Expanded(
                          child: TextButton(
                            onPressed: () => _openDate(
                              TodoLayout.addDays(first, week * 7 + d),
                              TodoCalendarView.day,
                            ),
                            child: Text(
                              '${TodoLayout.addDays(first, week * 7 + d).day}',
                              style: TextStyle(
                                color:
                                    TodoLayout.addDays(
                                          first,
                                          week * 7 + d,
                                        ).month ==
                                        month.month
                                    ? Colors.white
                                    : Colors.white38,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  _spanRows(tasks, TodoLayout.addDays(first, week * 7), 7),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _year(List<TodoTask> tasks, int year) => LayoutBuilder(
    builder: (ctx, box) => GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: box.maxWidth >= 700 ? 4 : 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.92,
      ),
      itemCount: 12,
      itemBuilder: (ctx, index) {
        final month = DateTime(year, index + 1),
            first = calendarMonday(DateTime(year, index + 1));
        final count = TodoLayout.inRange(
          tasks,
          month,
          DateTime(year, index + 2),
        ).length;
        return LiquidGlass(
          key: ValueKey('todo_month_${index + 1}'),
          showShadow: false,
          onTap: () => _openDate(month, TodoCalendarView.month),
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${index + 1}月 · $count项',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Column(
                  children: [
                    for (var week = 0; week < 6; week++)
                      Expanded(
                        child: Column(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  for (var d = 0; d < 7; d++)
                                    Expanded(
                                      child: Center(
                                        child: Text(
                                          TodoLayout.addDays(
                                                    first,
                                                    week * 7 + d,
                                                  ).month ==
                                                  index + 1
                                              ? '${TodoLayout.addDays(first, week * 7 + d).day}'
                                              : '',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 9,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(
                              height: 5,
                              child: ClipRect(
                                child: OverflowBox(
                                  alignment: Alignment.topCenter,
                                  minHeight: 5,
                                  maxHeight: 200,
                                  child: _spanRows(
                                    tasks,
                                    TodoLayout.addDays(first, week * 7),
                                    7,
                                    mini: true,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// These actions share the date-view row instead of consuming a toolbar row.
class _TodoToolButton extends StatelessWidget {
  const _TodoToolButton({
    super.key,
    required this.label,
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final String tooltip;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = themeColorOf(context.watch<AppState>().settings);
    return Semantics(
      button: true,
      toggled: active,
      child: Tooltip(
        message: tooltip,
        child: LiquidGlass(
          showShadow: false,
          radius: BorderRadius.circular(12),
          padding: EdgeInsets.zero,
          tintColor: color,
          tintAlphaOverride: active ? 0.3 : 0.08,
          onTap: onTap,
          child: SizedBox(
            width: 56,
            height: 40,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: active ? color : Colors.white70),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskHours extends StatefulWidget {
  final double initialHour;
  final Widget child;
  const _TaskHours({super.key, required this.initialHour, required this.child});
  @override
  State<_TaskHours> createState() => _TaskHoursState();
}

class _TaskHoursState extends State<_TaskHours> {
  late final _scroll = ScrollController(
    initialScrollOffset: widget.initialHour.clamp(0.0, 20.0) * 64,
  );
  @override
  void didUpdateWidget(covariant _TaskHours oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialHour != oldWidget.initialHour) {
      final target = widget.initialHour;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.initialHour == target && _scroll.hasClients) {
          _scroll.jumpTo(
            (target.clamp(0.0, 20.0) * 64).clamp(
              0.0,
              _scroll.position.maxScrollExtent,
            ),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BackdropGroup(
    child: SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: 12),
      child: widget.child,
    ),
  );
}
