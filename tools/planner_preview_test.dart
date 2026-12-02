// Explicit visual QA: flutter test --enable-impeller tools/planner_preview_test.dart
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:class_manager/main.dart';
import 'package:class_manager/models/agenda_event.dart';
import 'package:class_manager/models/course.dart';
import 'package:class_manager/models/card_display_settings.dart';
import 'package:class_manager/models/todo_task.dart';
import 'package:class_manager/state/app_state.dart';
import 'package:class_manager/widgets/app_background.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

void main() {
  _Binding();
  testWidgets('待办日周年月、清单与单次调课实际玻璃渲染预览', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final bytes = ByteData.sublistView(
        await File('C:/Windows/Fonts/msyh.ttc').readAsBytes(),
      );
      for (final font in ['Ahem', 'Roboto', 'Microsoft YaHei']) {
        await (FontLoader(font)..addFont(Future.value(bytes))).load();
      }
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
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
          teacher: '张老师',
          location: '新珈楼 B201',
          note: '课前完成习题第三章',
        ),
      ];
    for (final task in [
      TodoTask(
        event: AgendaEvent(
          name: '毕业课题 · 数据整理',
          startAt: DateTime(2026, 12, 1, 9, 17),
          endAt: DateTime(2026, 12, 4, 18, 43),
          category: AgendaCategory.study,
        ),
        scope: PlanScope.week,
      ),
      TodoTask(
        event: AgendaEvent(
          name: '十二月阅读计划',
          startAt: DateTime(2026, 12, 1, 8),
          endAt: DateTime(2026, 12, 31, 21),
          category: AgendaCategory.life,
        ),
        scope: PlanScope.month,
      ),
      TodoTask(
        event: AgendaEvent(
          name: '晨间运动',
          startAt: DateTime(2026, 12, 1, 8, 17),
          endAt: DateTime(2026, 12, 1, 9, 3),
          category: AgendaCategory.exercise,
          location: '桂园操场',
        ),
      ),
      TodoTask(
        event: AgendaEvent(
          name: '整理研究笔记',
          startAt: DateTime(2026, 12, 1, 9, 7),
          endAt: DateTime(2026, 12, 1, 10, 23),
          category: AgendaCategory.study,
        ),
      ),
      TodoTask(
        event: AgendaEvent(
          name: '组会讨论',
          startAt: DateTime(2026, 12, 2, 10, 4),
          endAt: DateTime(2026, 12, 2, 11, 45),
          category: AgendaCategory.meeting,
        ),
      ),
      TodoTask(
        event: AgendaEvent(
          name: '实验记录',
          startAt: DateTime(2026, 12, 1, 10),
          endAt: DateTime(2026, 12, 1, 11, 17),
          category: AgendaCategory.work,
        ),
      ),
    ]) {
      await state.saveTodoTask(task);
    }
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: ClassManagerApp(state: state),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(AppBackground.defaultWallpaperAsset),
        tester.element(find.byType(Scaffold).first),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('artifacts/planner-preview/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await tester.tap(find.text('数理统计'));
    await tester.pumpAndSettle();
    await capture('course-info-transfer');
    await tester.tap(find.byKey(const ValueKey('course_info_transfer')));
    await tester.pumpAndSettle();
    await capture('course-transfer');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    await state.setHomeViewMode(HomeViewMode.todo);
    state.setAgendaDate(DateTime(2026, 12, 1));
    await tester.pumpAndSettle();
    for (final liquid in [true, false]) {
      await state.updateSettings(state.settings.copyWith(liquidGlass: liquid));
      for (final view in TodoCalendarView.values) {
        await state.updateSettings(
          state.settings.copyWith(todoCalendarView: view),
        );
        await tester.pumpAndSettle();
        await capture('${view.name}-${liquid ? 'liquid' : 'gaussian'}');
      }
    }
    await state.setHomeViewMode(HomeViewMode.combined);
    state.setAgendaDate(DateTime(2026, 9, 7));
    await state.saveTodoTask(
      TodoTask(
        event: AgendaEvent(
          name: '课后阅读',
          location: '图书馆 A301',
          description: '整理重点与讨论问题',
          startAt: DateTime(2026, 9, 7, 13, 17),
          endAt: DateTime(2026, 9, 7, 14, 23),
        ),
        scope: PlanScope.day,
      ),
    );
    await state.updateSettings(
      state.settings.copyWith(
        liquidGlass: true,
        todoCalendarView: TodoCalendarView.day,
      ),
    );
    await tester.pumpAndSettle();
    await capture('courses-and-tasks');
    await state.updateSettings(
      state.settings.copyWith(
        cardDisplay: const CardDisplaySettings(
          showDuration: true,
          showDescription: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await capture('courses-and-tasks-all-info');
    await state.updateSettings(
      state.settings.copyWith(cardDisplay: const CardDisplaySettings()),
    );
    await state.setHomeViewMode(HomeViewMode.todo);
    state.setAgendaDate(DateTime(2026, 12, 1));
    await state.updateSettings(
      state.settings.copyWith(
        liquidGlass: true,
        todoCalendarView: TodoCalendarView.week,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('todo_list')));
    await tester.pumpAndSettle();
    await capture('task-list');
    final listScroll = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      ),
    );
    listScroll.position.jumpTo(listScroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    await capture('task-list-end');
    await tester.tap(find.byKey(const ValueKey('todo_add')));
    await tester.pumpAndSettle();
    await capture('task-editor');
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('todo_list')));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(2400, 1800);
    tester.view.devicePixelRatio = 2;
    await tester.pumpAndSettle();
    await capture('week-tablet');
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    await tester.pumpAndSettle();
    await state.setHomeViewMode(HomeViewMode.combined);
    state.setAgendaDate(DateTime(2026, 12, 1));
    const names = ['UI界面设计', '记忆机制实验', '人工智能作业', '工程伦理刷课', '数学作业', '期末项目整理'];
    for (var i = 0; i < names.length; i++) {
      await state.saveTodoTask(
        TodoTask(
          event: AgendaEvent(
            name: names[i],
            startAt: DateTime(2026, 12, 1, 9 + i),
            endAt: DateTime(2026, 12, 10 + i, 18),
            category: AgendaCategory.values[i % AgendaCategory.values.length],
          ),
          completed: i == 1,
        ),
      );
    }
    for (final liquid in [true, false]) {
      await state.updateSettings(
        state.settings.copyWith(
          liquidGlass: liquid,
          todoCalendarView: TodoCalendarView.week,
          todoMultiDayCollapsed: false,
        ),
      );
      await tester.pumpAndSettle();
      await capture('multiday-expanded-${liquid ? 'liquid' : 'gaussian'}');
      await tester.tap(find.byKey(const ValueKey('todo_multiday_toggle')));
      await tester.pumpAndSettle();
      await capture('multiday-collapsed-${liquid ? 'liquid' : 'gaussian'}');
    }
    await state.updateSettings(state.settings.copyWith(liquidGlass: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dock_tab_2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('个性化设置'));
    await tester.pumpAndSettle();
    await capture('card-info-settings');
  });
}
