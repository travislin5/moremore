import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/middleware/auth_middleware.dart';
import 'package:senior_course_backend/services/auth_service.dart';
import 'package:senior_course_backend/services/course_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(RequestContext context) {
  return handleApiErrors(() async {
    final service = context.read<CourseService>();

    switch (context.request.method) {
      case HttpMethod.get:
        final query = context.request.uri.queryParameters;
        final category = query['category'];
        final sort = query['sort'] ?? 'recommended';
        final wantsAll = query['includeAll'] == 'true';
        final authUser = context.read<AuthUser?>();
        final includeAll = wantsAll && (authUser?.isVendorAdmin ?? false);

        final courses = await service.listCourses(
          category: category,
          userId: authUser?.id,
          includeAll: includeAll,
          sort: sort,
        );
        return jsonOk(courses.map((c) => c.toJson()).toList());

      case HttpMethod.post:
        final admin = requireVendorAdmin(context);
        final body = await parseJsonBody(context.request);
        final created = await service.createCourse(body, createdBy: admin.id);
        return jsonCreated(created.toJson());

      default:
        return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
    }
  });
}
