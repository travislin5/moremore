import 'dart:convert';
import 'dart:io';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:http/http.dart' as http;
import 'package:senior_course_backend/config/env.dart';
import 'package:senior_course_backend/db/database.dart';
import 'package:senior_course_backend/models/user.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';
import 'package:uuid/uuid.dart';

class AuthResult {
  const AuthResult({
    required this.token,
    required this.user,
  });

  final String token;
  final User user;

  Map<String, dynamic> toJson() => {
        'token': token,
        'user': user.toJson(),
      };
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.role,
  });

  final String id;
  final String email;
  final String role;

  bool get isVendorAdmin => role == 'vendor_admin';
}

class AuthService {
  AuthService(this._db, this._env);

  final Database _db;
  final AppEnv _env;
  final _uuid = const Uuid();

  String signToken(User user) {
    final jwt = JWT({
      'sub': user.id,
      'email': user.email,
      'role': user.role,
    });
    return jwt.sign(
      SecretKey(_env.jwtSecret),
      expiresIn: const Duration(days: 7),
    );
  }

  AuthUser? verifyToken(String token) {
    try {
      final jwt = JWT.verify(token, SecretKey(_env.jwtSecret));
      final payload = jwt.payload;
      if (payload is! Map<String, dynamic>) return null;
      final id = payload['sub'] as String?;
      final email = payload['email'] as String?;
      final role = payload['role'] as String?;
      if (id == null || email == null || role == null) return null;
      return AuthUser(id: id, email: email, role: role);
    } on JWTException {
      return null;
    }
  }

  /// 1-click development login by role (`user` or `vendor_admin`) or email.
  Future<AuthResult> devLogin({
    String role = 'user',
    String? email,
  }) async {
    if (role != 'user' && role != 'vendor_admin') {
      throw const ApiException(
        HttpStatus.badRequest,
        'role must be either "user" or "vendor_admin".',
      );
    }

    final targetEmail = email?.trim().isNotEmpty == true
        ? email!.trim().toLowerCase()
        : (role == 'vendor_admin'
            ? 'admin@seniorcourse.local'
            : 'mei.lin@seniorcourse.local');

    final existing = await _db.execute(
      'SELECT * FROM users WHERE email = :email LIMIT 1',
      {'email': targetEmail},
    );

    User user;
    if (existing.rows.isNotEmpty) {
      user = User.fromRow(existing.rows.first.assoc());
    } else {
      final id = _uuid.v4();
      final displayName =
          role == 'vendor_admin' ? '樂齡學堂管理員' : '測試長輩學員';
      await _db.execute(
        '''
        INSERT INTO users (id, email, display_name, role)
        VALUES (:id, :email, :displayName, :role)
        ''',
        {
          'id': id,
          'email': targetEmail,
          'displayName': displayName,
          'role': role,
        },
      );
      final inserted = await _db.execute(
        'SELECT * FROM users WHERE id = :id LIMIT 1',
        {'id': id},
      );
      user = User.fromRow(inserted.rows.first.assoc());
    }

    return AuthResult(token: signToken(user), user: user);
  }

  /// Verifies a Google ID token (native) or OAuth2 access token (web popup)
  /// and upserts the user.
  Future<AuthResult> googleLogin({
    String? idToken,
    String? accessToken,
  }) async {
    final trimmedIdToken = idToken?.trim() ?? '';
    final trimmedAccessToken = accessToken?.trim() ?? '';

    if (trimmedIdToken.isEmpty && trimmedAccessToken.isEmpty) {
      throw const ApiException(
        HttpStatus.badRequest,
        'idToken or accessToken is required.',
      );
    }

    String? googleId;
    String? email;
    String? name;
    String? picture;

    if (trimmedIdToken.isNotEmpty) {
      final uri = Uri.https(
        'oauth2.googleapis.com',
        '/tokeninfo',
        {'id_token': trimmedIdToken},
      );
      final res = await http.get(uri);
      if (res.statusCode != HttpStatus.ok) {
        throw const ApiException(
          HttpStatus.unauthorized,
          'Google token verification failed.',
        );
      }

      final payload = jsonDecode(res.body) as Map<String, dynamic>;
      final aud = payload['aud'] as String?;
      if (_env.googleClientId.isNotEmpty && aud != _env.googleClientId) {
        throw const ApiException(
          HttpStatus.unauthorized,
          'Google token audience mismatch.',
        );
      }

      final emailVerified = payload['email_verified'];
      if (emailVerified != true && emailVerified != 'true') {
        throw const ApiException(
          HttpStatus.unauthorized,
          'Google 帳號的 Email 尚未完成驗證。',
        );
      }

      googleId = payload['sub'] as String?;
      email = (payload['email'] as String?)?.toLowerCase();
      name = (payload['name'] as String?)?.trim();
      picture = payload['picture'] as String?;
    } else {
      // 1. Verify token audience belongs to this app.
      final infoUri = Uri.https(
        'oauth2.googleapis.com',
        '/tokeninfo',
        {'access_token': trimmedAccessToken},
      );
      final infoRes = await http.get(infoUri);
      if (infoRes.statusCode != HttpStatus.ok) {
        throw const ApiException(
          HttpStatus.unauthorized,
          'Google access token verification failed.',
        );
      }
      final tokenInfo = jsonDecode(infoRes.body) as Map<String, dynamic>;
      final aud = (tokenInfo['aud'] ?? tokenInfo['azp']) as String?;
      if (_env.googleClientId.isNotEmpty && aud != _env.googleClientId) {
        throw const ApiException(
          HttpStatus.unauthorized,
          'Google token audience mismatch.',
        );
      }

      // 2. Fetch verified user profile (sub, email, name, picture).
      final userInfoUri = Uri.https(
        'www.googleapis.com',
        '/oauth2/v3/userinfo',
      );
      final profileRes = await http.get(
        userInfoUri,
        headers: {'Authorization': 'Bearer $trimmedAccessToken'},
      );
      if (profileRes.statusCode != HttpStatus.ok) {
        throw const ApiException(
          HttpStatus.unauthorized,
          'Unable to fetch Google account profile.',
        );
      }
      final profile = jsonDecode(profileRes.body) as Map<String, dynamic>;
      final emailVerified = profile['email_verified'];
      if (emailVerified != true && emailVerified != 'true') {
        throw const ApiException(
          HttpStatus.unauthorized,
          'Google 帳號的 Email 尚未完成驗證。',
        );
      }

      googleId = profile['sub'] as String?;
      email = (profile['email'] as String?)?.toLowerCase();
      name = (profile['name'] as String?)?.trim();
      picture = profile['picture'] as String?;
    }

    if (googleId == null || email == null) {
      throw const ApiException(
        HttpStatus.unauthorized,
        'Incomplete Google account profile.',
      );
    }

    final isAllowlistedAdmin = _env.adminEmails.contains(email);

    final existing = await _db.execute(
      '''
      SELECT * FROM users
      WHERE google_id = :googleId OR email = :email
      LIMIT 1
      ''',
      {'googleId': googleId, 'email': email},
    );

    User user;
    if (existing.rows.isNotEmpty) {
      final row = existing.rows.first.assoc();
      final userId = row['id']!;
      final currentRole = row['role'] ?? 'user';
      final nextRole = isAllowlistedAdmin ? 'vendor_admin' : currentRole;

      await _db.execute(
        '''
        UPDATE users
        SET google_id = :googleId,
            display_name = COALESCE(:displayName, display_name),
            avatar_url = COALESCE(:avatarUrl, avatar_url),
            role = :role
        WHERE id = :id
        ''',
        {
          'id': userId,
          'googleId': googleId,
          'displayName': (name != null && name.isNotEmpty) ? name : null,
          'avatarUrl': picture,
          'role': nextRole,
        },
      );
      final refreshed = await _db.execute(
        'SELECT * FROM users WHERE id = :id LIMIT 1',
        {'id': userId},
      );
      user = User.fromRow(refreshed.rows.first.assoc());
    } else {
      final userId = _uuid.v4();
      final initialRole = isAllowlistedAdmin ? 'vendor_admin' : 'user';
      await _db.execute(
        '''
        INSERT INTO users (id, google_id, email, display_name, avatar_url, role)
        VALUES (:id, :googleId, :email, :displayName, :avatarUrl, :role)
        ''',
        {
          'id': userId,
          'googleId': googleId,
          'email': email,
          'displayName': (name != null && name.isNotEmpty)
              ? name
              : email.split('@').first,
          'avatarUrl': picture,
          'role': initialRole,
        },
      );
      final inserted = await _db.execute(
        'SELECT * FROM users WHERE id = :id LIMIT 1',
        {'id': userId},
      );
      user = User.fromRow(inserted.rows.first.assoc());
    }

    return AuthResult(token: signToken(user), user: user);
  }
}
