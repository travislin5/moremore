import 'package:senior_course_app/core/utils/date_formatters.dart';
import 'package:senior_course_app/core/utils/share_helper_stub.dart'
    if (dart.library.js_interop) 'package:senior_course_app/core/utils/share_helper_web.dart'
    as platform;
import 'package:senior_course_app/models/course.dart';

class ShareHelper {
  const ShareHelper._();

  /// Direct hash deep link to a specific course (works on localhost & any deployed domain).
  static String courseDirectUrl(String courseId) {
    final origin = platform.currentAppOrigin();
    if (origin.isNotEmpty) {
      return '$origin/#/courses/$courseId';
    }
    return '/#/courses/$courseId';
  }

  /// Warm, clear Traditional Chinese invitation text for LINE / Messenger / SMS.
  static String buildInviteText(Course course) {
    final url = courseDirectUrl(course.id);
    final schedule = course.isRecurring
        ? '${DateFormatters.primaryCourseSchedule(course)}（${DateFormatters.recurringRangeLine(course) ?? ""}）'
        : DateFormatters.courseSchedule(course.startTime, course.endTime);
    final place = course.isOnline ? '線上視訊上課' : course.locationOrLink;
    final price = course.isFree ? '免費參加' : course.priceLabel;

    return '推薦您一堂樂齡學堂好課！\n'
        '《${course.title}》\n'
        '時間：$schedule\n'
        '地點：$place\n'
        '費用：$price\n'
        '點這裡看詳情與報名：\n'
        '$url';
  }

  /// Opens LINE's official share chooser with the pre-filled course invitation & direct link.
  static bool openLineShare(Course course) {
    final text = buildInviteText(course);
    final lineShareUrl =
        'https://line.me/R/share?text=${Uri.encodeComponent(text)}';
    return platform.openExternalUrl(lineShareUrl);
  }
}
