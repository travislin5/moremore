import 'dart:convert';
import 'dart:io';

import 'package:dart_frog/dart_frog.dart';

class ApiException implements Exception {
  const ApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

const _noStoreHeaders = <String, Object>{
  'Cache-Control': 'no-store, private',
  'Pragma': 'no-cache',
  'Vary': 'Authorization',
};

Response jsonOk(Object? data, {int statusCode = HttpStatus.ok}) {
  return Response.json(
    statusCode: statusCode,
    headers: _noStoreHeaders,
    body: {'data': data},
  );
}

Response jsonCreated(Object? data) {
  return jsonOk(data, statusCode: HttpStatus.created);
}

Response jsonError(int statusCode, String message) {
  return Response.json(
    statusCode: statusCode,
    headers: _noStoreHeaders,
    body: {'error': message},
  );
}

Future<Map<String, dynamic>> parseJsonBody(Request request) async {
  final raw = await request.body();
  if (raw.trim().isEmpty) {
    return <String, dynamic>{};
  }
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const ApiException(HttpStatus.badRequest, 'JSON body must be an object.');
  } on FormatException {
    throw const ApiException(HttpStatus.badRequest, 'Invalid JSON request body.');
  }
}

Future<Response> handleApiErrors(Future<Response> Function() handler) async {
  try {
    return await handler();
  } on ApiException catch (e) {
    return jsonError(e.statusCode, e.message);
  } catch (e, stack) {
    stderr.writeln('Unhandled API error: $e\n$stack');
    return jsonError(
      HttpStatus.internalServerError,
      'Internal server error.',
    );
  }
}
