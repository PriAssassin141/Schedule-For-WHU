import 'dart:convert';

/// Override one displayed occurrence, never the recurring course template.
class CourseTransfer {
  final int courseId;
  final String originalDate;
  final String targetDate;
  final int startPeriod;
  final int endPeriod;
  CourseTransfer({
    required this.courseId,
    required this.originalDate,
    required this.targetDate,
    required this.startPeriod,
    required this.endPeriod,
  }) {
    for (final date in [originalDate, targetDate]) {
      final parsed = DateTime.parse(date);
      if (parsed.toIso8601String().substring(0, 10) != date) {
        throw ArgumentError('无效日期');
      }
    }
    if (startPeriod < 1 || endPeriod > 13 || endPeriod < startPeriod) {
      throw ArgumentError('无效节次');
    }
  }
  Map<String, Object?> toMap() => {
    'course_id': courseId,
    'original_date': originalDate,
    'target_date': targetDate,
    'start_period': startPeriod,
    'end_period': endPeriod,
  };
  factory CourseTransfer.fromMap(Map<String, dynamic> m) => CourseTransfer(
    courseId: m['course_id'] as int,
    originalDate: m['original_date'] as String,
    targetDate: m['target_date'] as String,
    startPeriod: m['start_period'] as int,
    endPeriod: m['end_period'] as int,
  );
  static List<CourseTransfer> decode(Object? raw) {
    try {
      final data = jsonDecode(raw as String? ?? '[]');
      if (data is! List) return [];
      final result = <CourseTransfer>[];
      for (final row in data) {
        try {
          result.add(
            CourseTransfer.fromMap(Map<String, dynamic>.from(row as Map)),
          );
        } catch (_) {
          /* Skip a malformed rule only. */
        }
      }
      return result;
    } catch (_) {
      return [];
    }
  }
}
