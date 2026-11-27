import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/middleware/auth_middleware.dart';
import 'package:senior_course_backend/services/course_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(
  RequestContext context,
  String id,
  String sessionId,
) {
  return handleApiErrors(() async {
    if (context.request.method != HttpMethod.put) {
      return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
    }

    final admin = requireVendorAdmin(context);
    final body = await parseJsonBody(context.request);
    final status = (body['status'] as String?)?.trim() ?? '';
    final note = body['note'] as String?;

    final updatedCourse = await context
        .read<CourseService>()
        .updateSessionStatus(
          courseId: id,
          sessionId: sessionId,
          status: status,
          note: note,
          actorUserId: admin.id,
        );
    return jsonOk(updatedCourse.toJson());
  });
}
