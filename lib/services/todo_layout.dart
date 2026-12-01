import 'dart:math' as math;
import 'package:class_manager/models/todo_task.dart';

class TaskSpan {
  final TodoTask task;
  final int firstDay, lastDay, lane;
  const TaskSpan(this.task, this.firstDay, this.lastDay, this.lane);
}

class TimedTaskPlacement {
  final TodoTask task;
  final int day, lane, laneCount;
  final double startMinute, endMinute;
  const TimedTaskPlacement(
    this.task,
    this.day,
    this.lane,
    this.laneCount,
    this.startMinute,
    this.endMinute,
  );
}

class TodoLayout {
  static int daysBetween(DateTime a, DateTime b) => DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  static DateTime addDays(DateTime day, int count) =>
      DateTime(day.year, day.month, day.day + count);
  static List<TodoTask> inRange(
    Iterable<TodoTask> tasks,
    DateTime start,
    DateTime end,
  ) =>
      tasks
          .where(
            (t) =>
                t.event.startAt.isBefore(end) && t.event.endAt.isAfter(start),
          )
          .toList()
        ..sort((a, b) {
          final c = a.event.startAt.compareTo(b.event.startAt);
          return c != 0 ? c : (a.id ?? 0).compareTo(b.id ?? 0);
        });
  static List<TaskSpan> spans(
    Iterable<TodoTask> tasks,
    DateTime start,
    int days,
  ) {
    final laneEnds = <int>[];
    final result = <TaskSpan>[];
    for (final task in inRange(tasks, start, addDays(start, days))) {
      final first = math.max(0, daysBetween(start, task.event.startAt));
      final last = math.min(
        days - 1,
        daysBetween(
          start,
          task.event.endAt.subtract(const Duration(microseconds: 1)),
        ),
      );
      var lane = laneEnds.indexWhere((end) => end < first);
      if (lane < 0) {
        lane = laneEnds.length;
        laneEnds.add(last);
      } else {
        laneEnds[lane] = last;
      }
      result.add(TaskSpan(task, first, last, lane));
    }
    return result;
  }

  static List<TimedTaskPlacement> timed(
    Iterable<TodoTask> tasks,
    DateTime start,
    int days,
  ) {
    final result = <TimedTaskPlacement>[];
    for (var day = 0; day < days; day++) {
      final date = addDays(start, day), end = addDays(start, day + 1);
      final laneEnds = <double>[];
      final pending = <(TodoTask, int, double, double)>[];
      for (final task in inRange(tasks.where((t) => !t.multiDay), date, end)) {
        final a = task.event.startAt
            .difference(date)
            .inMinutes
            .toDouble()
            .clamp(0.0, 1440.0);
        final b = task.event.endAt
            .difference(date)
            .inMinutes
            .toDouble()
            .clamp(0.0, 1440.0);
        var lane = laneEnds.indexWhere((end) => end <= a);
        if (lane < 0) {
          lane = laneEnds.length;
          laneEnds.add(math.max(b, a + 30));
        } else {
          laneEnds[lane] = math.max(b, a + 30);
        }
        pending.add((task, lane, a, b));
      }
      for (final p in pending) {
        result.add(
          TimedTaskPlacement(p.$1, day, p.$2, laneEnds.length, p.$3, p.$4),
        );
      }
    }
    return result;
  }
}
