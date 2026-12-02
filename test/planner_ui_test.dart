import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:class_manager/main.dart';
import 'package:class_manager/models/agenda_event.dart';
import 'package:class_manager/models/course.dart';
import 'package:class_manager/models/todo_task.dart';
import 'package:class_manager/state/app_state.dart';
import 'package:class_manager/widgets/todo_view.dart';
import 'package:class_manager/widgets/glass.dart';

void main() {
  Future<AppState> boot(WidgetTester tester, {bool liquid = true}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final state = AppState.memory()
      ..browseWeek = 1
      ..courses = [
        Course(
          id: 1,
          name: '数理统计',
          day: 1,
          startPeriod: 6,
          endPeriod: 7,
          weeks: '1-16',
        ),
      ];
    await state.updateSettings(state.settings.copyWith(liquidGlass: liquid));
    await tester.pumpWidget(ClassManagerApp(state: state));
    await tester.pumpAndSettle();
    return state;
  }

  testWidgets('日期dock连续移动并回弹，高斯只有一个选中背景且工具同排', (tester) async {
    final state = await boot(tester);
    await state.setHomeViewMode(HomeViewMode.todo);
    await state.updateSettings(
      state.settings.copyWith(todoCalendarView: TodoCalendarView.day),
    );
    state.setAgendaDate(DateTime(2026, 12, 1));
    await tester.pumpAndSettle();
    final dock = find.byKey(const ValueKey('todo_calendar_dock'));
    final lens = find.descendant(
      of: dock,
      matching: find.byKey(const ValueKey('dock_glass_indicator')),
    );
    final deformation = find.descendant(
      of: dock,
      matching: find.byKey(const ValueKey('dock_lens_deformation')),
    );
    Rect indicator() => tester.getRect(lens);
    final start = indicator();
    final year = find.byKey(const ValueKey('todo_view_year'));
    final week = find.byKey(const ValueKey('todo_view_week'));
    await tester.tap(year);
    await tester.pump();
    expect(indicator().left, closeTo(start.left, 0.01));
    await tester.pump(const Duration(milliseconds: 80));
    final mid = indicator();
    expect(mid.left, greaterThan(start.left + 5));
    expect(mid.center.dx, lessThan(tester.getCenter(year).dx));
    await tester.tap(week);
    await tester.pump();
    expect(indicator().left, closeTo(mid.left, 0.01));
    await tester.pumpAndSettle();
    expect(indicator().center.dx, closeTo(tester.getCenter(week).dx, 1));
    await tester.tap(year);
    await tester.pump();
    final scales = <double>[];
    var arrived = false;
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      arrived |= (indicator().center.dx - tester.getCenter(year).dx).abs() < 8;
      if (arrived) {
        scales.add(tester.widget<Transform>(deformation).transform.storage[0]);
      }
    }
    expect(scales.any((scale) => scale < 0.97), isTrue);
    final compressed = scales.indexWhere((scale) => scale < 0.97);
    expect(scales.skip(compressed).any((scale) => scale > 1.008), isTrue);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await state.updateSettings(state.settings.copyWith(jellyEffect: false));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('todo_view_day')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.widget<Transform>(deformation).transform.storage[0], 1);
    await state.updateSettings(state.settings.copyWith(liquidGlass: false));
    await tester.pumpAndSettle();
    expect(lens, findsNothing);
    expect(
      find.descendant(
        of: dock,
        matching: find.byKey(const ValueKey('dock_static_indicator')),
      ),
      findsOneWidget,
    );
    // Unselected dates have no individual glass surface or capsule border.
    expect(
      find.descendant(of: dock, matching: find.byType(LiquidGlass)),
      findsOneWidget,
    );
    for (final key in ['todo_list', 'todo_hide_done']) {
      expect(
        tester.getCenter(find.byKey(ValueKey(key))).dy,
        closeTo(tester.getCenter(dock).dy, 1),
      );
    }
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await state.updateSettings(state.settings.copyWith(liquidGlass: true));
    await tester.pumpAndSettle();
    await tester.tap(year);
    await tester.pump();
    expect(indicator().center.dx, closeTo(tester.getCenter(year).dx, 1));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('清单连续延伸到dock，滚动到底后最后一张卡片完整可见', (tester) async {
    for (final liquid in [true, false]) {
      final state = await boot(tester, liquid: liquid);
      tester.view.padding = FakeViewPadding(bottom: liquid ? 72 : 0);
      await state.setHomeViewMode(
        liquid ? HomeViewMode.todo : HomeViewMode.combined,
      );
      state.setAgendaDate(DateTime(2026, 12, 1));
      TodoTask? last;
      for (var i = 0; i < 10; i++) {
        last = await state.saveTodoTask(
          TodoTask(
            event: AgendaEvent(
              name: '计划 $i',
              startAt: DateTime(2026, 12, 1, 8 + i),
              endAt: DateTime(2026, 12, 1, 9 + i),
            ),
            scope: i < 8 ? PlanScope.day : PlanScope.week,
          ),
        );
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('todo_list')));
      await tester.pumpAndSettle();
      final list = find.descendant(
        of: find.byType(TodoView),
        matching: find.byType(ListView),
      );
      final dockTop = tester
          .getTopLeft(find.byKey(const ValueKey('bottom_nav')))
          .dy;
      expect(tester.getBottomRight(list).dy, closeTo(dockTop, 1));
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)),
      );
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      for (var i = 0; i < 3 && scroll.position.extentAfter > 0; i++) {
        await tester.drag(list, const Offset(0, -800));
        await tester.pumpAndSettle();
      }
      expect(scroll.position.extentAfter, closeTo(0, 1));
      final lastCard = find
          .ancestor(
            of: find.byKey(ValueKey('todo_check_${last!.id}')),
            matching: find.byType(LiquidGlass),
          )
          .first;
      final bounds = tester.getRect(lastCard);
      expect(bounds.top, greaterThan(tester.getTopLeft(list).dy));
      expect(dockTop - bounds.bottom, inInclusiveRange(12, 20));
      await tester.tap(find.byKey(ValueKey('todo_check_${last.id}')));
      await tester.pumpAndSettle();
      expect(state.todoTasks.last.completed, isTrue);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('大量跨天活动可折叠腾出时间轴，标签居中且横向拖动仍可操作', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final liquid in [true, false]) {
      final state = await boot(tester, liquid: liquid);
      tester.view.physicalSize = const Size(960, 2220);
      await state.setHomeViewMode(HomeViewMode.combined);
      state.setAgendaDate(DateTime(2026, 12, 1));
      final events = <TodoTask>[];
      for (var i = 0; i < 8; i++) {
        events.add(
          await state.saveTodoTask(
            TodoTask(
              event: AgendaEvent(
                name: '跨天活动$i',
                startAt: DateTime(2026, 12, 1, 9),
                endAt: DateTime(2026, 12, 10 + i, 18),
              ),
              completed: i == 0,
            ),
          ),
        );
      }
      await state.saveTodoTask(
        TodoTask(
          event: AgendaEvent(
            name: '当日安排',
            startAt: DateTime(2026, 12, 1, 15),
            endAt: DateTime(2026, 12, 1, 16),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final toggle = find.byKey(const ValueKey('todo_multiday_toggle'));
      final summary = find.byKey(const ValueKey('todo_multiday_summary'));
      final expanded = find.byKey(const ValueKey('todo_multiday_expanded'));
      final timeline = find.byKey(const ValueKey('todo_timeline_2026-11-30_7'));
      expect(find.text('8项活动 · 已完成1项'), findsOneWidget);
      expect(tester.getSize(expanded).height, lessThanOrEqualTo(120));
      final labelBox = tester.getRect(
        find.byKey(const ValueKey('todo_multiday_label_box')),
      );
      final label = tester.getRect(
        find.byKey(const ValueKey('todo_multiday_label')),
      );
      expect(label.center.dx, closeTo(labelBox.center.dx, 1));
      expect(label.center.dy, closeTo(labelBox.center.dy, 1));
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: timeline, matching: find.byType(Scrollable)),
      );
      scroll.position.jumpTo(600);
      await tester.pumpAndSettle();
      final oldHeight = tester.getSize(timeline).height;
      await tester.tap(toggle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(expanded, findsOneWidget);
      expect(tester.getSize(timeline).height, greaterThan(oldHeight));
      await tester.pumpAndSettle();
      expect(state.settings.todoMultiDayCollapsed, isTrue);
      expect(expanded, findsNothing);
      expect(
        find.byKey(ValueKey('todo_task_${events.first.id}')),
        findsNothing,
      );
      expect(summary, findsOneWidget);
      expect(tester.getSize(timeline).height, greaterThan(oldHeight + 60));
      expect(scroll.position.pixels, closeTo(600, 0.1));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(state.settings.todoMultiDayCollapsed, isFalse);
      final last = find.byKey(ValueKey('todo_task_${events.last.id}'));
      final multiScroll = find.descendant(
        of: find.byKey(const ValueKey('todo_multiday_list')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(last, 60, scrollable: multiScroll);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(last) + const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('todo_edit')), findsOneWidget);
      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();
      final oldHeaderX = tester.getTopLeft(toggle).dx;
      await tester.drag(
        find.byKey(const ValueKey('todo_date_headers')),
        const Offset(-220, 0),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(toggle).dx, closeTo(oldHeaderX, 0.1));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('todo_hide_done')));
      await tester.pumpAndSettle();
      expect(find.text('7项活动'), findsOneWidget);
      for (final task in events) {
        await state.saveTodoTask(task.copyWith(completed: true));
      }
      await tester.pumpAndSettle();
      expect(toggle, findsNothing);
      await tester.tap(find.byKey(const ValueKey('todo_hide_done')));
      await tester.pumpAndSettle();
      expect(find.text('8项活动 · 已完成8项'), findsOneWidget);
      expect(state.settings.todoMultiDayCollapsed, isTrue);
      await tester.tap(find.byKey(const ValueKey('todo_view_day')));
      await tester.pumpAndSettle();
      expect(state.settings.todoMultiDayCollapsed, isTrue);
      expect(expanded, findsNothing);
      expect(tester.takeException(), isNull);
      if (!liquid) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pump();
        expect(expanded, findsOneWidget);
        await tester.pumpAndSettle();
        expect(tester.binding.hasScheduledFrame, isFalse);
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('课程卡片调课入口仅改变本次，混合视图显示新时间并可恢复', (tester) async {
    final state = await boot(tester);
    await tester.tap(find.text('数理统计'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('course_info_transfer')));
    await tester.pumpAndSettle();
    expect(find.text('调课 · 仅本次'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('transfer_date')));
    await tester.pumpAndSettle();
    tester
        .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
        .onDateChanged(DateTime(2026, 9, 8));
    await tester.pump();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('第3节 09:50'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_end')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('第4节 11:25'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transfer_save')));
    await tester.pumpAndSettle();
    expect(state.occurrencesOn(DateTime(2026, 9, 7)), isEmpty);
    expect(state.occurrencesOn(DateTime(2026, 9, 8)).single.startPeriod, 3);
    expect(state.occurrencesOn(DateTime(2026, 9, 14)).single.startPeriod, 6);
    await state.setHomeViewMode(HomeViewMode.combined);
    await state.saveTodoTask(
      TodoTask(
        event: AgendaEvent(
          name: '实验计划',
          startAt: DateTime(2026, 9, 8, 10),
          endAt: DateTime(2026, 9, 8, 11),
        ),
      ),
    );
    state.setAgendaDate(DateTime(2026, 9, 8));
    await tester.pumpAndSettle();
    expect(find.textContaining('09:50'), findsOneWidget);
    expect(find.text('实验计划'), findsOneWidget);
    await tester.tap(find.text('数理统计'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('course_info_transfer')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('恢复原安排'));
    await tester.pumpAndSettle();
    expect(state.occurrencesOn(DateTime(2026, 9, 7)).single.startPeriod, 6);
    expect(state.todoTasks.single.event.startAt, DateTime(2026, 9, 8, 10));
    expect(tester.takeException(), isNull);
  });

  testWidgets('视图菜单仅课程混合待办，四种周期与跨日横条可切换完成再撤销', (tester) async {
    for (final liquid in [true, false]) {
      final state = await boot(tester, liquid: liquid);
      final multi = await state.saveTodoTask(
        TodoTask(
          event: AgendaEvent(
            name: '跨天项目',
            startAt: DateTime(2026, 12, 1, 9, 17),
            endAt: DateTime(2026, 12, 4, 18, 43),
          ),
          scope: PlanScope.week,
        ),
      );
      await state.saveTodoTask(
        TodoTask(
          event: AgendaEvent(
            name: '完成报告',
            startAt: DateTime(2026, 12, 1, 10, 7),
            endAt: DateTime(2026, 12, 1, 11, 23),
          ),
          scope: PlanScope.day,
        ),
      );
      await tester.tap(find.byKey(const ValueKey('home_view_selector')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home_mode_agenda')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('home_mode_todo')));
      await tester.pumpAndSettle();
      state.setAgendaDate(DateTime(2026, 12, 1));
      await tester.pumpAndSettle();
      expect(find.byType(TodoView), findsOneWidget);
      final bar = find.byKey(ValueKey('todo_task_${multi.id}'));
      expect(tester.getSize(bar).width, greaterThan(300));
      await tester.tap(bar);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('todo_complete')));
      await tester.pumpAndSettle();
      expect(state.todoTasks.first.completed, isTrue);
      await tester.tap(bar);
      await tester.pumpAndSettle();
      await tester.tap(find.text('标为未完成'));
      await tester.pumpAndSettle();
      expect(state.todoTasks.first.completed, isFalse);
      for (final view in [
        TodoCalendarView.month,
        TodoCalendarView.year,
        TodoCalendarView.day,
        TodoCalendarView.week,
      ]) {
        await tester.tap(find.byKey(ValueKey('todo_view_${view.name}')));
        await tester.pumpAndSettle();
        expect(state.settings.todoCalendarView, view);
        expect(tester.takeException(), isNull);
      }
      expect(find.byKey(const ValueKey('todo_filter')), findsNothing);
      expect(find.text('全部计划'), findsNothing);
      expect(find.text('清单'), findsOneWidget);
      expect(find.text('隐藏完成'), findsOneWidget);
      expect(bar, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('todo_list')));
      await tester.pumpAndSettle();
      expect(find.text('时间表'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('todo_check_${multi.id}')));
      await tester.pumpAndSettle();
      expect(state.todoTasks.first.completed, isTrue);
      await tester.tap(find.byKey(const ValueKey('todo_hide_done')));
      await tester.pumpAndSettle();
      expect(find.text('显示完成'), findsOneWidget);
      expect(find.byKey(ValueKey('todo_check_${multi.id}')), findsNothing);
      expect(state.agendaEvents, isEmpty);
      expect(state.courses.single.startPeriod, 6);
    }
  });
  testWidgets('新任务可自定义时分、日周月归属并保存，编辑删除与日程独立', (tester) async {
    final state = await boot(tester);
    await state.setHomeViewMode(HomeViewMode.todo);
    state.setAgendaDate(DateTime(2026, 12, 1));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('todo_add')));
    await tester.pumpAndSettle();
    expect(find.text('添加任务'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('agenda_name')),
      '12月学习计划',
    );
    await tester.tap(find.byKey(const ValueKey('todo_scope')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('月计划'));
    await tester.pumpAndSettle();
    for (final which in ['start', 'end']) {
      final date = find.byKey(ValueKey('agenda_${which}_date'));
      await tester.ensureVisible(date);
      await tester.tap(date);
      await tester.pumpAndSettle();
      tester
          .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
          .onDateChanged(DateTime(2026, 12, which == 'start' ? 1 : 31));
      await tester.pump();
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      final time = find.byKey(ValueKey('agenda_${which}_time'));
      await tester.ensureVisible(time);
      await tester.tap(time);
      await tester.pumpAndSettle();
      tester
          .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
          .onDateTimeChanged(
            DateTime(
              2026,
              12,
              1,
              which == 'start' ? 8 : 21,
              which == 'start' ? 17 : 47,
            ),
          );
      await tester.pump();
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
    }
    tester.testTextInput.hide();
    await tester.tap(find.byKey(const ValueKey('save_agenda')));
    await tester.pumpAndSettle();
    expect(state.todoTasks.single.scope, PlanScope.month);
    expect(state.todoTasks.single.event.startAt.minute, 17);
    expect(state.todoTasks.single.event.endAt, DateTime(2026, 12, 31, 21, 47));
    expect(state.agendaEvents, isEmpty);
    await tester.tapAt(
      tester.getTopLeft(find.byKey(const ValueKey('todo_task_1'))) +
          const Offset(12, 12),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('todo_edit')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('删除任务'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('删除任务'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(state.todoTasks, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏与较大字号、短任务和重叠任务不溢出，年视图仍可进入月份', (tester) async {
    final state = await boot(tester);
    tester.view.physicalSize = const Size(960, 1920);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (var i = 0; i < 5; i++) {
      await state.saveTodoTask(
        TodoTask(
          event: AgendaEvent(
            name: '任务$i',
            startAt: DateTime(2026, 12, 1, 9, 17),
            endAt: DateTime(2026, 12, 1, 9, 18),
          ),
        ),
      );
    }
    await state.setHomeViewMode(HomeViewMode.todo);
    state.setAgendaDate(DateTime(2026, 12, 1));
    for (final view in TodoCalendarView.values) {
      await state.updateSettings(
        state.settings.copyWith(todoCalendarView: view),
      );
      await tester.pumpAndSettle();
      if (view == TodoCalendarView.day || view == TodoCalendarView.week) {
        expect(
          tester
              .getSize(find.byKey(const ValueKey('todo_date_headers')))
              .height,
          lessThanOrEqualTo(32),
        );
        expect(
          tester
              .getSize(find.byKey(const ValueKey('todo_date_navigation')))
              .height,
          lessThanOrEqualTo(40),
        );
      }
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byKey(const ValueKey('todo_month_1')));
    await tester.pumpAndSettle();
    expect(state.settings.todoCalendarView, TodoCalendarView.month);
    expect(state.agendaDate, DateTime(2026, 1, 1));
    expect(tester.takeException(), isNull);
  });
}
