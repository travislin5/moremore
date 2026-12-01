import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/middleware/auth_middleware.dart';
import 'package:senior_course_backend/services/auth_service.dart';
import 'package:senior_course_backend/services/course_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(RequestContext context, String id) {
  return handleApiErrors(() async {
    final service = context.read<CourseService>();

    switch (context.request.method) {
      case HttpMethod.get:
        final authUser = context.read<AuthUser?>();
        final course = await service.getCourseById(id, userId: authUser?.id);
        final isAdmin = authUser?.isVendorAdmin ?? false;
        final isEnrolled = course.myEnrollmentStatus == 'confirmed';
        if (!isAdmin && course.status != 'published' && !isEnrolled) {
          return jsonError(HttpStatus.notFound, '找不到此課程或課程尚未公開。');
        }
        return jsonOk(course.toJson());

      case HttpMethod.put:
        final admin = requireVendorAdmin(context);
        final body = await parseJsonBody(context.request);
        final updated =
            await service.updateCourse(id, body, actorUserId: admin.id);
        return jsonOk(updated.toJson());

      case HttpMethod.delete:
        final admin = requireVendorAdmin(context);
        final cancelled =
            await service.cancelCourse(id, actorUserId: admin.id);
        return jsonOk(cancelled.toJson());

      default:
        return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
    }
  });
}
