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
    final idToken = (body['idToken'] as String?)?.trim();
    final accessToken = (body['accessToken'] as String?)?.trim();

    final result = await context.read<AuthService>().googleLogin(
          idToken: idToken,
          accessToken: accessToken,
        );
    return jsonOk(result.toJson());
  });
}
