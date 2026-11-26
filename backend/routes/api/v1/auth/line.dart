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
    final code = (body['code'] as String?) ?? '';
    final redirectUri = (body['redirectUri'] as String?) ?? '';

    final result = await context.read<AuthService>().lineLogin(
          code: code,
          redirectUri: redirectUri,
        );
    return jsonOk(result.toJson());
  });
}
