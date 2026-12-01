import 'package:intl/intl.dart';
import 'package:senior_course_app/models/course.dart';

class DateFormatters {
  const DateFormatters._();

  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

  static String weekdayChar(int isoWeekday) =>
      _weekdays[(isoWeekday - 1).clamp(0, 6)];

  /// Example: `[2]` -> `每週二`, `[2, 4]` -> `每週二、四`
  static String recurrenceDaysLabel(List<int> days) {
    if (days.isEmpty) return '每週固定';
    final sorted = [...days]..sort();
    return '每週${sorted.map(weekdayChar).join("、")}';
  }

  /// Example: `09:30–11:30`
  static String timeRange(DateTime startUtc, DateTime endUtc) {
    final start = startUtc.toLocal();
    final end = endUtc.toLocal();
    return '${DateFormat('HH:mm').format(start)}–${DateFormat('HH:mm').format(end)}';
  }

  /// Primary schedule line for cards & headers:
  /// - Single: `12/05 (六) 09:30–11:30`
  /// - Recurring: `每週二 09:30–11:30`
  static String primaryCourseSchedule(Course course) {
    if (course.isRecurring) {
      return '${recurrenceDaysLabel(course.recurrenceDays)} '
          '${timeRange(course.startTime, course.endTime)}';
    }
    return seniorCompactSchedule(course.startTime, course.endTime);
  }

  /// Secondary range line for recurring courses:
  /// Example: `2027/03/02 – 2027/05/25（共 13 堂）`
  static String? recurringRangeLine(Course course) {
    if (!course.isRecurring) return null;
    final startLocal = course.startTime.toLocal();
    final startStr = DateFormat('yyyy/MM/dd').format(startLocal);
    final endStr = (course.seriesEndDate ?? '').trim().replaceAll('-', '/');
    if (endStr.isEmpty) {
      return '$startStr 起（共 ${course.totalSessions} 堂）';
    }
    return '$startStr – $endStr（共 ${course.totalSessions} 堂）';
  }

  /// Full date & time for detail views: `2026/12/05 (六) 09:30–11:30`
  static String courseSchedule(DateTime startUtc, DateTime endUtc) {
    final start = startUtc.toLocal();
    final end = endUtc.toLocal();
    final wd = _weekdays[start.weekday - 1];
    final datePart = DateFormat('yyyy/MM/dd').format(start);
    final startTime = DateFormat('HH:mm').format(start);
    final endTime = DateFormat('HH:mm').format(end);
    return '$datePart ($wd) $startTime–$endTime';
  }

  /// Concise 1-line schedule for large-print cards: `12/05 (六) 09:30–11:30`
  static String seniorCompactSchedule(DateTime startUtc, DateTime endUtc) {
    final start = startUtc.toLocal();
    final end = endUtc.toLocal();
    final wd = _weekdays[start.weekday - 1];
    return '${DateFormat('MM/dd').format(start)} ($wd) '
        '${DateFormat('HH:mm').format(start)}–${DateFormat('HH:mm').format(end)}';
  }

  static String shortDateTime(DateTime dtUtc) {
    final local = dtUtc.toLocal();
    final wd = _weekdays[local.weekday - 1];
    return '${DateFormat('MM/dd').format(local)} ($wd) ${DateFormat('HH:mm').format(local)}';
  }

  static String fullDateTime(DateTime dtUtc) {
    final local = dtUtc.toLocal();
    return DateFormat('yyyy/MM/dd HH:mm').format(local);
  }

  static String formatDateSlash(DateTime local) {
    return DateFormat('yyyy/MM/dd').format(local);
  }

  static String formatIsoDate(DateTime local) {
    return DateFormat('yyyy-MM-dd').format(local);
  }
}
