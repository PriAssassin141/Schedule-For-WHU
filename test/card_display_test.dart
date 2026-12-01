import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:class_manager/db/app_database.dart';
import 'package:class_manager/main.dart';
import 'package:class_manager/models/agenda_event.dart';
import 'package:class_manager/models/app_settings.dart';
import 'package:class_manager/models/card_display_settings.dart';
import 'package:class_manager/models/course.dart';
import 'package:class_manager/models/todo_task.dart';
import 'package:class_manager/screens/personalization_screen.dart';
import 'package:class_manager/state/app_state.dart';
import 'package:class_manager/widgets/calendar_card_content.dart';

void main() {
  test('旧设置安全采用默认字段，全部关闭及新字段重新打开数据库后保留', () async {
    const defaults = CardDisplaySettings();
    expect(
      AppSettings(
        cardDisplay: null,
      ).copyWith(liquidGlass: false).cardDisplay.toMap(),
      defaults.toMap(),
    );
    for (final stored in [null, '', 'null', 'broken', '[]']) {
      expect(CardDisplaySettings.fromStored(stored).toMap(), defaults.toMap());
    }
    expect(
      CardDisplaySettings.fromStored(
        '{"location":false,"teacher":"bad"}',
      ).showLocation,
      isFalse,
    );
    expect(
      CardDisplaySettings.fromStored('{"teacher":"bad"}').showTeacher,
      isTrue,
    );
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final root = await Directory('.packaging').createTemp('card-display-');
    final db = AppDatabase(databasePath: '${root.absolute.path}/test.db');
    addTearDown(() async {
      await db.close();
      await root.delete(recursive: true);
    });
    const disabled = CardDisplaySettings(
      showTime: false,
      showLocation: false,
      showTeacher: false,
      showCategory: false,
    );
    final saved = AppSettings(
      userName: '保留用户',
      cardBlur: 0,
      cardDisplay: disabled,
    );
    await db.saveSettings(saved);
    await db.close();
    final loaded = await db.loadSettings();
    expect(loaded.cardDisplay.toMap(), disabled.toMap());
    final next = loaded.copyWith(
      liquidGlass: false,
      cardDisplay: loaded.cardDisplay.copyWith(
        showDuration: true,
        showDescription: true,
      ),
    );
    await db.saveSettings(next);
    await db.close();
    final reopened = await db.loadSettings();
    expect(reopened.cardDisplay.toMap(), next.cardDisplay.toMap());
    expect(reopened.cardBlur, 0);
    expect(reopened.userName, '保留用户');
    expect(reopened.liquidGlass, isFalse);
  });

  testWidgets('设置六个开关即时更新课程与待办卡片，不隐藏详情中的原始信息', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    for (final liquid in [true, false]) {
      final state = AppState.memory()
        ..courses = [
          Course(
            id: 1,
            name: '系统安全',
            teacher: '张老师',
            location: '新珈楼 B106',
            note: '课前阅读第三章',
            day: 1,
            startPeriod: 6,
            endPeriod: 9,
          ),
        ];
      await state.setHomeViewMode(HomeViewMode.combined);
      await state.updateSettings(
        state.settings.copyWith(
          liquidGlass: liquid,
          todoCalendarView: TodoCalendarView.day,
        ),
      );
      state.setAgendaDate(DateTime(2026, 9, 7));
      await state.saveTodoTask(
        TodoTask(
          event: AgendaEvent(
            name: '项目讨论',
            startAt: DateTime(2026, 9, 7, 14),
            endAt: DateTime(2026, 9, 7, 18),
            location: '实验室 C201',
            description: '整理实验记录',
            category: AgendaCategory.meeting,
          ),
        ),
      );
      await tester.pumpWidget(ClassManagerApp(state: state));
      await tester.pumpAndSettle();
      expect(find.text('张老师'), findsOneWidget);
      expect(find.text('新珈楼 B106'), findsOneWidget);
      expect(find.text('实验室 C201'), findsOneWidget);
      expect(find.text('会议'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dock_tab_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('个性化设置'));
      await tester.pumpAndSettle();
      final scrollable = find
          .descendant(
            of: find.byType(PersonalizationScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      for (final field in [
        'time',
        'location',
        'teacher',
        'category',
        'duration',
        'description',
      ]) {
        final row = find.byKey(ValueKey('card_display_$field'));
        await tester.scrollUntilVisible(row, 200, scrollable: scrollable);
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(of: row, matching: find.byType(Switch)),
        );
        await tester.pumpAndSettle();
      }
      expect(state.settings.cardDisplay.showLocation, isFalse);
      expect(state.settings.cardDisplay.showTeacher, isFalse);
      expect(state.settings.cardDisplay.showTime, isFalse);
      expect(state.settings.cardDisplay.showCategory, isFalse);
      expect(state.settings.cardDisplay.showDuration, isTrue);
      expect(state.settings.cardDisplay.showDescription, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dock_tab_0')));
      await tester.pumpAndSettle();
      expect(find.text('张老师'), findsNothing);
      expect(find.text('新珈楼 B106'), findsNothing);
      expect(find.text('实验室 C201'), findsNothing);
      expect(find.text('会议'), findsNothing);
      expect(find.text('3小时20分钟'), findsOneWidget);
      expect(find.text('课前阅读第三章'), findsOneWidget);
      expect(find.text('整理实验记录'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('todo_list')));
      await tester.pumpAndSettle();
      expect(find.text('整理实验记录'), findsOneWidget);
      await tester.tap(find.text('系统安全'));
      await tester.pumpAndSettle();
      expect(find.text('张老师'), findsOneWidget);
      expect(find.text('新珈楼 B106'), findsOneWidget);
      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('短时卡片窄列和大字号仍不溢出，空信息不占行', (tester) async {
    for (final width in [38.0, 150.0]) {
      for (final height in [18.0, 36.0, 70.0, 180.0]) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
              child: Center(
                child: SizedBox(
                  width: width,
                  height: height,
                  child: CalendarCardContent(
                    title: '很长的课程与任务名称',
                    time: '08:17—09:03',
                    duration: const Duration(minutes: 46),
                    display: const CardDisplaySettings(
                      showDuration: true,
                      showDescription: true,
                    ),
                    location: ' ',
                    teacher: '',
                    category: '学习',
                    description: '第一行\n第二行',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('card_info_location')), findsNothing);
        expect(find.byKey(const ValueKey('card_info_teacher')), findsNothing);
        expect(tester.takeException(), isNull);
      }
    }
    expect(
      CalendarCardContent.durationLabel(
        const Duration(days: 2, hours: 3, minutes: 17),
      ),
      '2天3小时17分钟',
    );
  });
}
