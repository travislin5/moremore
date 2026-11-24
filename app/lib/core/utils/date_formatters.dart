import 'package:intl/intl.dart';

class DateFormatters {
  const DateFormatters._();

  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];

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
}
