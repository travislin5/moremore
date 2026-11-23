import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/db/database.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return jsonError(HttpStatus.methodNotAllowed, 'Method not allowed.');
  }

  try {
    final dbOk = await context.read<Database>().ping();
    return jsonOk({
      'status': dbOk ? 'ok' : 'degraded',
      'database': dbOk ? 'connected' : 'unreachable',
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    });
  } catch (e) {
    return Response.json(
      statusCode: HttpStatus.serviceUnavailable,
      body: {
        'error': 'Database connection failed: $e',
      },
    );
  }
}
