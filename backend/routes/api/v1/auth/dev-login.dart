import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/services/auth_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(RequestContext context) {
  return handleApiErrors(() async {
    if (context.request.method != HttpMethod.post) {
      return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
    }

    final body = await parseJsonBody(context.request);
    final role = (body['role'] as String?)?.trim() ?? 'senior';
    final email = body['email'] as String?;

    final result = await context.read<AuthService>().devLogin(
          role: role,
          email: email,
        );
    return jsonOk(result.toJson());
  });
}
