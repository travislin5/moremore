import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/middleware/auth_middleware.dart';
import 'package:senior_course_backend/services/course_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(RequestContext context, String id) {
  return handleApiErrors(() async {
    if (context.request.method != HttpMethod.get) {
      return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
    }

    requireVendorAdmin(context);
    final history = await context.read<CourseService>().getCourseHistory(id);
    return jsonOk(history.map((e) => e.toJson()).toList());
  });
}
