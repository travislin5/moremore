import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/middleware/auth_middleware.dart';
import 'package:senior_course_backend/services/course_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(RequestContext context, String id) {
  return handleApiErrors(() async {
    if (context.request.method != HttpMethod.post) {
      return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
    }

    final admin = requireVendorAdmin(context);
    final body = await parseJsonBody(context.request);
    final decision = (body['decision'] as String?)?.trim() ?? 'approved';
    final notes = body['notes'] as String?;

    final updated = await context.read<CourseService>().reviewCourse(
          id,
          reviewerId: admin.id,
          decision: decision,
          notes: notes,
        );
    return jsonOk(updated.toJson());
  });
}
