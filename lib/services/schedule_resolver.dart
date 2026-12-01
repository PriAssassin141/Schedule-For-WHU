import 'package:class_manager/models/app_settings.dart';
import 'package:class_manager/models/course.dart';
import 'package:class_manager/models/course_transfer.dart';
import 'package:class_manager/models/schedule_adjustment.dart';
import 'package:class_manager/services/holiday_calendar.dart';
import 'package:class_manager/utils/weeks.dart';

/// 一次实际授课，保留原课程引用，编辑时不会误改成补课日的星期。
class CourseOccurrence {
  final Course course;
  final DateTime date;
  final DateTime sourceDate;
  final ScheduleAdjustment? adjustment;
  final CourseTransfer? transfer;
  int get startPeriod => transfer?.startPeriod ?? course.startPeriod;
  int get endPeriod => transfer?.endPeriod ?? course.endPeriod;
  int get span => endPeriod - startPeriod + 1;

  const CourseOccurrence({
    required this.course,
    required this.date,
    required this.sourceDate,
    this.adjustment,
    this.transfer,
  });
}

class ScheduleResolver {
  final AppSettings settings;
  late final Map<String, ScheduleAdjustment> _manual = {
    for (final rule in settings.scheduleAdjustments) rule.date: rule,
  };

  ScheduleResolver(this.settings);

  ScheduleAdjustment? adjustmentOn(DateTime date) {
    if (!settings.holidayAdjustmentEnabled) return null;
    final key = fmtDate(date);
    return _manual[key] ??
        (settings.useNationalHolidays ? HolidayCalendar.on(key) : null);
  }

  /// 不使用 weekOf 的边界钳制，避免学期外日期误匹配第 1/22 周。
  int? teachingWeek(DateTime date) {
    final start = parseDate(settings.startDate);
    final monday = DateTime.utc(
      start.year,
      start.month,
      start.day - start.weekday + 1,
    );
    final offset = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(monday).inDays;
    if (offset < 0 || offset >= kMaxWeek * 7) return null;
    return offset ~/ 7 + 1;
  }

  List<CourseOccurrence> _baseOn(DateTime date, List<Course> courses) {
    if (teachingWeek(date) == null) return [];
    final adjustment = adjustmentOn(date);
    if (adjustment?.type == AdjustmentType.rest) return [];
    final source = adjustment?.type == AdjustmentType.makeup
        ? parseDate(adjustment!.sourceDate!)
        : date;
    final sourceWeek = teachingWeek(source);
    if (sourceWeek == null) return [];
    return courses
        .where(
          (c) => c.day == source.weekday && Weeks.contains(c.weeks, sourceWeek),
        )
        .map(
          (c) => CourseOccurrence(
            course: c,
            date: date,
            sourceDate: source,
            adjustment: adjustment,
          ),
        )
        .toList()
      ..sort((a, b) => a.course.startPeriod.compareTo(b.course.startPeriod));
  }

  List<CourseOccurrence> on(DateTime date, List<Course> courses) {
    final key = fmtDate(date);
    final rules = settings.courseTransfers;
    final result = _baseOn(date, courses)
        .where(
          (o) => !rules.any(
            (t) => t.courseId == o.course.id && t.originalDate == key,
          ),
        )
        .toList();
    for (final rule in rules.where((t) => t.targetDate == key)) {
      // Resolve against the source day (including national/manual makeup), not
      // against the destination's weekday or teaching week. Stale rules for
      // deleted courses/changed weeks are ignored rather than inventing classes.
      final sources = _baseOn(
        parseDate(rule.originalDate),
        courses,
      ).where((o) => o.course.id == rule.courseId);
      if (sources.isEmpty) continue;
      final original = sources.first;
      result.add(
        CourseOccurrence(
          course: original.course,
          date: date,
          sourceDate: original.sourceDate,
          adjustment: original.adjustment,
          transfer: rule,
        ),
      );
    }
    result.sort((a, b) => a.startPeriod.compareTo(b.startPeriod));
    return result;
  }
}
