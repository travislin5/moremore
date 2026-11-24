import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/middleware/auth_middleware.dart';
import 'package:senior_course_backend/services/course_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(
  RequestContext context,
  String id,
  String enrollmentId,
) {
  return handleApiErrors(() async {
    if (context.request.method != HttpMethod.post) {
      return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
    }

    final admin = requireVendorAdmin(context);
    final body = await parseJsonBody(context.request);
    final attendanceStatus =
        (body['attendanceStatus'] as String?)?.trim() ?? 'attended';

    final updated = await context.read<CourseService>().updateAttendance(
          courseId: id,
          enrollmentId: enrollmentId,
          attendanceStatus: attendanceStatus,
          actorUserId: admin.id,
        );
    return jsonOk(updated.toJson());
  });
}
