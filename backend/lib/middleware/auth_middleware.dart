import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/services/auth_service.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';

/// Reads `Authorization: Bearer <token>` if present and provides `AuthUser?`.
Middleware optionalAuthMiddleware() {
  return (handler) {
    return (context) async {
      final authHeader = context.request.headers['authorization'] ??
          context.request.headers['Authorization'];
      AuthUser? user;
      if (authHeader != null && authHeader.startsWith('Bearer ')) {
        final token = authHeader.substring('Bearer '.length).trim();
        if (token.isNotEmpty) {
          user = context.read<AuthService>().verifyToken(token);
        }
      }
      return handler(context.provide<AuthUser?>(() => user));
    };
  };
}

AuthUser requireAuth(RequestContext context) {
  final user = context.read<AuthUser?>();
  if (user == null) {
    throw const ApiException(HttpStatus.unauthorized, '請先登入。');
  }
  return user;
}

AuthUser requireVendorAdmin(RequestContext context) {
  final user = requireAuth(context);
  if (!user.isVendorAdmin) {
    throw const ApiException(HttpStatus.forbidden, '僅限管理員執行此操作。');
  }
  return user;
}
