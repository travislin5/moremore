import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/middleware/auth_middleware.dart';
import 'package:senior_course_backend/services/auth_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(RequestContext context) {
  return handleApiErrors(() async {
    if (context.request.method != HttpMethod.post) {
      return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
    }

    final authUser = requireAuth(context);
    final body = await parseJsonBody(context.request);

    final phoneNumber = (body['phoneNumber'] as String?) ?? '';
    final code = (body['code'] as String?) ?? '';
    final firstName = body['firstName'] as String?;
    final lastName = body['lastName'] as String?;
    final displayName = body['displayName'] as String?;

    final updatedUser = await context.read<AuthService>().completeProfile(
          userId: authUser.id,
          rawPhone: phoneNumber,
          code: code,
          firstName: firstName,
          lastName: lastName,
          displayName: displayName,
        );
    return jsonOk({'user': updatedUser.toJson()});
  });
}
