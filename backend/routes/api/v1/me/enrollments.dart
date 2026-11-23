import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/middleware/auth_middleware.dart';
import 'package:senior_course_backend/services/course_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(RequestContext context) {
  return handleApiErrors(() async {
    if (context.request.method != HttpMethod.get) {
      return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
    }

    final user = requireAuth(context);
    final enrollments =
        await context.read<CourseService>().getUserEnrollments(user.id);
    return jsonOk(enrollments.map((e) => e.toJson()).toList());
  });
}
