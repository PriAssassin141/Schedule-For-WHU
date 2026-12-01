import 'package:flutter_test/flutter_test.dart';
import 'package:class_manager/models/course.dart';
import 'package:class_manager/models/schedule_adjustment.dart';
import 'package:class_manager/services/holiday_calendar.dart';
import 'package:class_manager/state/app_state.dart';

void main() {
  test('2027官方七个假期共29天、五个补班日，边界不多算少算', () {
    expect(HolidayCalendar.hasPublishedSchedule(2027), isTrue);
    const ranges = [
      ['2027-01-01', '2027-01-03'],
      ['2027-02-05', '2027-02-13'],
      ['2027-04-03', '2027-04-05'],
      ['2027-05-01', '2027-05-05'],
      ['2027-06-09', '2027-06-09'],
      ['2027-09-15', '2027-09-15'],
      ['2027-10-01', '2027-10-07'],
    ];
    for (final range in ranges) {
      for (
        var d = DateTime.parse(range[0]);
        !d.isAfter(DateTime.parse(range[1]));
        d = DateTime(d.year, d.month, d.day + 1)
      ) {
        expect(
          HolidayCalendar.on(d.toIso8601String().substring(0, 10))!.type,
          AdjustmentType.rest,
        );
      }
    }
    final rules = HolidayCalendar.forYear(2027);
    expect(rules.where((r) => r.type == AdjustmentType.rest).length, 29);
    expect(
      rules
          .where((r) => r.type == AdjustmentType.makeup)
          .map((r) => r.date)
          .toList(),
      ['2027-01-31', '2027-02-14', '2027-05-08', '2027-09-26', '2027-10-09'],
    );
    for (final date in [
      '2027-01-04',
      '2027-02-04',
      '2027-02-15',
      '2027-04-06',
      '2027-05-06',
      '2027-06-10',
      '2027-09-16',
      '2027-10-08',
    ]) {
      expect(HolidayCalendar.on(date), isNull);
    }
  });
  test('2027官方补班建议按源日周次，手动覆盖优先且不改变其他课程', () async {
    final state = AppState.memory();
    await state.updateSettings(
      state.settings.copyWith(
        startDate: '2027-09-06',
        holidayAdjustmentEnabled: true,
      ),
    );
    state.courses = [
      Course(
        id: 1,
        name: '第五周周三',
        day: 3,
        startPeriod: 1,
        endPeriod: 2,
        weeks: '5',
      ),
    ];
    expect(state.occurrencesOn(DateTime(2027, 10, 6)), isEmpty);
    expect(
      state.occurrencesOn(DateTime(2027, 9, 26)).single.course.name,
      '第五周周三',
    );
    await state.saveAdjustment(
      ScheduleAdjustment(date: '2027-09-26', type: AdjustmentType.rest),
    );
    expect(state.occurrencesOn(DateTime(2027, 9, 26)), isEmpty);
    await state.saveAdjustment(
      ScheduleAdjustment(date: '2027-10-06', type: AdjustmentType.normal),
    );
    expect(
      state.occurrencesOn(DateTime(2027, 10, 6)).single.course.name,
      '第五周周三',
    );
  });
}
