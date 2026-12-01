import 'package:class_manager/models/agenda_event.dart';

enum PlanScope {
  day('当日计划'),
  week('周计划'),
  month('月计划');

  final String label;
  const PlanScope(this.label);
  static PlanScope fromStored(Object? value) =>
      values.firstWhere((s) => s.name == value, orElse: () => day);
}

enum TodoCalendarView {
  day('日'),
  week('周'),
  month('月'),
  year('年');

  final String label;
  const TodoCalendarView(this.label);
  static TodoCalendarView fromStored(Object? value) =>
      values.firstWhere((s) => s.name == value, orElse: () => week);
}

/// Tasks are independent from agenda events; completing a task never deletes it.
class TodoTask {
  final AgendaEvent event;
  final PlanScope scope;
  final bool completed;
  const TodoTask({
    required this.event,
    this.scope = PlanScope.day,
    this.completed = false,
  });
  int? get id => event.id;
  TodoTask copyWith({AgendaEvent? event, PlanScope? scope, bool? completed}) =>
      TodoTask(
        event: event ?? this.event,
        scope: scope ?? this.scope,
        completed: completed ?? this.completed,
      );
  Map<String, Object?> toMap() => {
    ...event.toMap(),
    'plan_scope': scope.name,
    'completed': completed ? 1 : 0,
  };
  factory TodoTask.fromMap(Map<String, Object?> map) => TodoTask(
    event: AgendaEvent.fromMap(map),
    scope: PlanScope.fromStored(map['plan_scope']),
    completed: map['completed'] == 1,
  );
  bool get multiDay =>
      calendarDate(event.startAt) !=
      calendarDate(event.endAt.subtract(const Duration(microseconds: 1)));
}
