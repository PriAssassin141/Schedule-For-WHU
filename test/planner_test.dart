import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:class_manager/db/app_database.dart';
import 'package:class_manager/models/agenda_event.dart';
import 'package:class_manager/models/course.dart';
import 'package:class_manager/models/app_settings.dart';
import 'package:class_manager/models/schedule_adjustment.dart';
import 'package:class_manager/models/todo_task.dart';
import 'package:class_manager/services/todo_layout.dart';
import 'package:class_manager/state/app_state.dart';

TodoTask task(
  String name,
  DateTime a,
  DateTime b, {
  PlanScope scope = PlanScope.day,
}) => TodoTask(
  event: AgendaEvent(name: name, startAt: a, endAt: b),
  scope: scope,
);

void main() {
  test('旧日程视图迁移为混合模式，待办视图与周期可序列化', () {
    expect(
      AppSettings.fromMap({'home_view_mode': 'agenda'}).homeViewMode,
      HomeViewMode.combined,
    );
    expect(HomeViewMode.values.map((m) => m.name), [
      'courses',
      'combined',
      'todo',
    ]);
    final settings = AppSettings(
      homeViewMode: HomeViewMode.todo,
      todoCalendarView: TodoCalendarView.year,
    );
    expect(
      AppSettings.fromMap(settings.toMap()).todoCalendarView,
      TodoCalendarView.year,
    );
  });
  test('仅移动指定日期的一次课程，原引用、其他周次和其他课程不变', () async {
    final c = Course(
      id: 1,
      name: '数理统计',
      day: 1,
      startPeriod: 1,
      endPeriod: 2,
      weeks: '1-16',
    );
    final state = AppState.memory()
      ..courses = [
        c,
        c.copyWith(id: 2, name: '另一门课', startPeriod: 5, endPeriod: 6),
      ];
    final occurrence = state.occurrencesOn(DateTime(2026, 9, 7)).first;
    await state.saveCourseTransfer(occurrence, DateTime(2026, 9, 9), 8, 9);
    expect(state.occurrencesOn(DateTime(2026, 9, 7)).single.course.id, 2);
    final moved = state.occurrencesOn(DateTime(2026, 9, 9)).single;
    expect(identical(moved.course, c), isTrue);
    expect(moved.startPeriod, 8);
    expect(moved.endPeriod, 9);
    expect(
      state
          .agendaItemsOn(DateTime(2026, 9, 9), includeCourses: true)
          .single
          .startLabel,
      '15:45',
    );
    expect(state.occurrencesOn(DateTime(2026, 9, 14)).first.startPeriod, 1);
    await state.saveCourseTransfer(moved, DateTime(2026, 9, 10), 3, 4);
    expect(state.settings.courseTransfers.length, 1);
    expect(state.occurrencesOn(DateTime(2026, 9, 9)), isEmpty);
    expect(
      state.occurrencesOn(DateTime(2026, 9, 10)).single.transfer!.originalDate,
      '2026-09-07',
    );
    await state.restoreCourseTransfer(state.settings.courseTransfers.single);
    expect(state.occurrencesOn(DateTime(2026, 9, 7)).length, 2);
    expect(state.occurrencesOn(DateTime(2026, 9, 10)), isEmpty);
  });
  test('节假日补课后单次调课可跨学期，恢复仍按国家调休，旧课程删除后不复活', () async {
    final state = AppState.memory()
      ..courses = [
        Course(
          id: 1,
          name: '补课',
          day: 2,
          startPeriod: 6,
          endPeriod: 7,
          weeks: '5',
        ),
      ];
    await state.updateSettings(
      state.settings.copyWith(
        holidayAdjustmentEnabled: true,
        useNationalHolidays: false,
        scheduleAdjustments: [
          ScheduleAdjustment(
            date: '2026-09-20',
            type: AdjustmentType.makeup,
            sourceDate: '2026-10-06',
          ),
        ],
      ),
    );
    final source = state.occurrencesOn(DateTime(2026, 9, 20)).single;
    await state.saveCourseTransfer(source, DateTime(2027, 8, 1), 1, 2);
    expect(state.occurrencesOn(DateTime(2026, 9, 20)), isEmpty);
    final target = state.occurrencesOn(DateTime(2027, 8, 1)).single;
    expect(target.sourceDate, DateTime(2026, 10, 6));
    expect(state.occurrencesOn(DateTime(2026, 10, 6)).single.course.name, '补课');
    await state.deleteCourse(state.courses.single);
    expect(state.occurrencesOn(DateTime(2027, 8, 1)), isEmpty);
  });
  test('跨周跨月连续任务按半开区间分段，重叠任务占独立行', () {
    final a = task('跨月', DateTime(2026, 11, 29, 9, 17), DateTime(2026, 12, 3));
    final b = task('重叠', DateTime(2026, 12, 1, 8), DateTime(2026, 12, 2, 18));
    final spans = TodoLayout.spans([a, b], DateTime(2026, 11, 30), 7);
    expect(spans.first.firstDay, 0);
    expect(spans.first.lastDay, 2);
    expect(spans[1].lane, isNot(spans.first.lane));
    expect(a.event.overlapsDay(DateTime(2026, 12, 3)), isFalse);
    final previous = TodoLayout.spans([a], DateTime(2026, 11, 23), 7).single;
    expect(previous.firstDay, 6);
    expect(previous.lastDay, 6);
    expect(
      TodoLayout.inRange([a], DateTime(2026, 12, 3), DateTime(2026, 12, 4)),
      isEmpty,
    );
  });
  test('自由分钟定位、相邻任务不重叠，短任务也可点击且同名任务独立', () async {
    final values = [
      task('a', DateTime(2026, 12, 1, 9, 17), DateTime(2026, 12, 1, 10, 3)),
      task('b', DateTime(2026, 12, 1, 9, 40), DateTime(2026, 12, 1, 10, 30)),
      task('c', DateTime(2026, 12, 1, 10, 30), DateTime(2026, 12, 1, 10, 31)),
    ];
    final p = TodoLayout.timed(values, DateTime(2026, 12, 1), 1);
    expect(p.first.startMinute, 557);
    expect(p.first.endMinute, 603);
    expect(p[0].lane, isNot(p[1].lane));
    expect(p[2].lane, p[0].lane);
    final state = AppState.memory();
    final saved = await state.saveTodoTask(values.first);
    await state.saveTodoTask(saved.copyWith(completed: true));
    expect(state.todoTasks.single.completed, isTrue);
    expect(state.agendaEvents, isEmpty);
  });
  test('v3数据库升级新增待办，保留日程课程设置，重启恢复任务完成与调课', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final root = await Directory('.packaging').createTemp('todo-migration-');
    final db = AppDatabase(databasePath: '${root.absolute.path}/test.db');
    addTearDown(() async {
      await db.close();
      await root.delete(recursive: true);
    });
    await db.insertCourse(
      Course(id: 1, name: '旧课', day: 1, startPeriod: 1, endPeriod: 2),
    );
    await db.insertAgendaEvent(
      AgendaEvent(
        name: '旧日程',
        customCategory: '已存类型',
        customColorValue: 0xFF123456,
        startAt: DateTime(2026, 9, 7, 9),
        endAt: DateTime(2026, 9, 7, 10),
      ),
    );
    await db.saveSettings(AppSettings(userName: '保留用户', cardBlur: 0));
    final raw = await db.database;
    await raw.execute('DROP TABLE todo_tasks');
    await raw.execute('PRAGMA user_version = 3');
    await db.close();
    final state = AppState(db);
    await state.reload();
    expect(state.settings.cardBlur, 0);
    expect(state.settings.userName, '保留用户');
    expect(state.agendaEvents.single.name, '旧日程');
    expect(state.todoTasks.single.event.name, '旧日程');
    expect(state.todoTasks.single.event.categoryLabel, '已存类型');
    expect(state.todoTasks.single.event.colorValue, 0xFF123456);
    // Delete the migrated copy and reopen: migration must not resurrect it.
    await state.deleteTodoTask(state.todoTasks.single);
    await db.close();
    await state.reload();
    expect(state.todoTasks, isEmpty);
    final saved = await state.saveTodoTask(
      task(
        '月计划',
        DateTime(2026, 12, 1, 8, 17),
        DateTime(2026, 12, 31, 21, 47),
        scope: PlanScope.month,
      ),
    );
    await state.saveTodoTask(saved.copyWith(completed: true));
    await state.saveCourseTransfer(
      state.occurrencesOn(DateTime(2026, 9, 7)).single,
      DateTime(2026, 9, 8),
      3,
      4,
    );
    await state.setHomeViewMode(HomeViewMode.todo);
    await state.updateSettings(
      state.settings.copyWith(todoCalendarView: TodoCalendarView.month),
    );
    await db.close();
    await state.reload();
    expect(state.todoTasks.single.completed, isTrue);
    expect(state.todoTasks.single.scope, PlanScope.month);
    expect(state.todoTasks.single.event.startAt.minute, 17);
    expect(state.todoTasks.single.event.endAt.minute, 47);
    expect(state.settings.homeViewMode, HomeViewMode.todo);
    expect(state.settings.todoCalendarView, TodoCalendarView.month);
    expect(state.occurrencesOn(DateTime(2026, 9, 7)), isEmpty);
    expect(state.occurrencesOn(DateTime(2026, 9, 8)).single.startPeriod, 3);
    await state.deleteTodoTask(state.todoTasks.single);
    await db.close();
    await state.reload();
    expect(state.todoTasks, isEmpty);
    expect(state.agendaEvents.length, 1);
    expect(state.courses.length, 1);
  });
}
