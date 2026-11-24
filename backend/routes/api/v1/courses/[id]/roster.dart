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
    final query = context.request.uri.queryParameters;
    final status = query['status'] ?? 'all';
    final limit = int.tryParse(query['limit'] ?? '') ?? 50;
    final offset = int.tryParse(query['offset'] ?? '') ?? 0;

    final roster = await context.read<CourseService>().getCourseRoster(
          id,
          status: status,
          limit: limit,
          offset: offset,
        );
    return jsonOk(roster.toJson());
  });
}
