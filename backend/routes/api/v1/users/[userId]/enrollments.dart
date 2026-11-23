import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/middleware/auth_middleware.dart';
import 'package:senior_course_backend/services/course_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(RequestContext context, String userId) {
  return handleApiErrors(() async {
    if (context.request.method != HttpMethod.get) {
      return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
    }

    final authUser = requireAuth(context);
    if (!authUser.isVendorAdmin && authUser.id != userId) {
      throw const ApiException(HttpStatus.forbidden, '無權查看其他學員的報名紀錄。');
    }

    final enrollments =
        await context.read<CourseService>().getUserEnrollments(userId);
    return jsonOk(enrollments.map((e) => e.toJson()).toList());
  });
}
