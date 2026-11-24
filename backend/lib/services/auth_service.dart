import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:http/http.dart' as http;
import 'package:senior_course_backend/config/env.dart';
import 'package:senior_course_backend/db/database.dart';
import 'package:senior_course_backend/models/user.dart';
import 'package:senior_course_backend/services/sms_service.dart';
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
  AuthService(this._db, this._env) : _sms = SmsService(_env);

  final Database _db;
  final AppEnv _env;
  final SmsService _sms;
  final _uuid = const Uuid();
  final _secureRandom = Random.secure();

  static const int _otpTtlSeconds = 300;
  static const int _otpCooldownSeconds = 30;
  static const int _otpMaxAttempts = 5;

  String signToken(User user, {Duration expiresIn = const Duration(days: 7)}) {
    final jwt = JWT({
      'sub': user.id,
      'email': user.email,
      'role': user.role,
    });
    return jwt.sign(
      SecretKey(_env.jwtSecret),
      expiresIn: expiresIn,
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
    String? givenName;
    String? familyName;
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
      givenName = (payload['given_name'] as String?)?.trim();
      familyName = (payload['family_name'] as String?)?.trim();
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

      // 2. Fetch verified user profile (sub, email, name, given_name, family_name, picture).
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
      givenName = (profile['given_name'] as String?)?.trim();
      familyName = (profile['family_name'] as String?)?.trim();
      picture = profile['picture'] as String?;
    }

    if (googleId == null || email == null) {
      throw const ApiException(
        HttpStatus.unauthorized,
        'Incomplete Google account profile.',
      );
    }

    final isAllowlistedAdmin = _env.adminEmails.contains(email);
    final normalizedFirst =
        (givenName != null && givenName.isNotEmpty) ? givenName : null;
    final normalizedLast =
        (familyName != null && familyName.isNotEmpty) ? familyName : null;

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

      // Preserve user's confirmed name if already set; backfill Google names if empty.
      await _db.execute(
        '''
        UPDATE users
        SET google_id = :googleId,
            display_name = CASE
              WHEN display_name IS NULL OR display_name = '' THEN COALESCE(:displayName, display_name)
              ELSE display_name
            END,
            first_name = COALESCE(first_name, :firstName),
            last_name = COALESCE(last_name, :lastName),
            avatar_url = COALESCE(:avatarUrl, avatar_url),
            role = :role
        WHERE id = :id
        ''',
        {
          'id': userId,
          'googleId': googleId,
          'displayName': (name != null && name.isNotEmpty) ? name : null,
          'firstName': normalizedFirst,
          'lastName': normalizedLast,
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
        INSERT INTO users (id, google_id, email, display_name, first_name, last_name, avatar_url, role)
        VALUES (:id, :googleId, :email, :displayName, :firstName, :lastName, :avatarUrl, :role)
        ''',
        {
          'id': userId,
          'googleId': googleId,
          'email': email,
          'displayName': (name != null && name.isNotEmpty)
              ? name
              : email.split('@').first,
          'firstName': normalizedFirst,
          'lastName': normalizedLast,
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

  /// Normalizes Taiwan mobile numbers (`0912-345-678`, `+886 912345678`) to `0912345678`.
  String _normalizeTaiwanPhone(String raw) {
    var cleaned = raw.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.startsWith('+886')) {
      cleaned = '0${cleaned.substring(4)}';
    } else if (cleaned.startsWith('886') && cleaned.length == 12) {
      cleaned = '0${cleaned.substring(3)}';
    }
    if (!RegExp(r'^09\d{8}$').hasMatch(cleaned)) {
      throw const ApiException(
        HttpStatus.badRequest,
        '請輸入正確的台灣手機號碼（例如 0912-345-678）。',
      );
    }
    return cleaned;
  }

  /// Checks whether a normalized Taiwan mobile number already has an account.
  Future<Map<String, dynamic>> checkPhoneRegistered(String rawPhone) async {
    final phone = _normalizeTaiwanPhone(rawPhone);
    final existing = await _db.execute(
      'SELECT id FROM users WHERE phone_number = :phone LIMIT 1',
      {'phone': phone},
    );
    return {
      'phoneNumber': phone,
      'exists': existing.rows.isNotEmpty,
    };
  }

  /// Generates a 6-digit SMS OTP, stores its SHA-256 hash, and dispatches via SmsService.
  Future<Map<String, dynamic>> requestPhoneOtp(String rawPhone) async {
    final phone = _normalizeTaiwanPhone(rawPhone);

    // Rate-limit: 1 OTP per 30 seconds per phone number.
    final recent = await _db.execute(
      '''
      SELECT TIMESTAMPDIFF(SECOND, created_at, CURRENT_TIMESTAMP) AS elapsed_sec
      FROM phone_otp_codes
      WHERE phone_number = :phone
      ORDER BY created_at DESC
      LIMIT 1
      ''',
      {'phone': phone},
    );
    if (recent.rows.isNotEmpty) {
      final elapsed =
          int.tryParse(recent.rows.first.assoc()['elapsed_sec'] ?? '');
      if (elapsed != null && elapsed >= 0 && elapsed < _otpCooldownSeconds) {
        final wait = _otpCooldownSeconds - elapsed;
        throw ApiException(
          HttpStatus.tooManyRequests,
          '請稍候 $wait 秒後再重新寄送驗證碼。',
        );
      }
    }

    final code = _secureRandom.nextInt(1000000).toString().padLeft(6, '0');
    final otpId = _uuid.v4();

    // Invalidate any prior unused codes for this phone number.
    await _db.execute(
      '''
      UPDATE phone_otp_codes
      SET consumed_at = UTC_TIMESTAMP()
      WHERE phone_number = :phone AND consumed_at IS NULL
      ''',
      {'phone': phone},
    );

    await _db.execute(
      '''
      INSERT INTO phone_otp_codes (id, phone_number, code_hash, expires_at)
      VALUES (
        :id,
        :phone,
        SHA2(CONCAT(:pepper, ':', :code), 256),
        DATE_ADD(UTC_TIMESTAMP(), INTERVAL $_otpTtlSeconds SECOND)
      )
      ''',
      {
        'id': otpId,
        'phone': phone,
        'pepper': _env.jwtSecret,
        'code': code,
      },
    );

    await _sms.sendOtp(phoneNumber: phone, code: code);

    final existingUser = await _db.execute(
      'SELECT id FROM users WHERE phone_number = :phone LIMIT 1',
      {'phone': phone},
    );

    return {
      'phoneNumber': phone,
      'expiresInSeconds': _otpTtlSeconds,
      'resendCooldownSeconds': _otpCooldownSeconds,
      'isExistingUser': existingUser.rows.isNotEmpty,
      if (_env.isDevSms) 'devCode': code,
    };
  }

  /// Verifies a 6-digit SMS OTP and logs in or creates the senior's account.
  Future<AuthResult> verifyPhoneOtp({
    required String rawPhone,
    required String code,
    String? firstName,
    String? lastName,
    String? email,
    String? displayName,
  }) async {
    final phone = _normalizeTaiwanPhone(rawPhone);
    final cleanedCode = code.trim().replaceAll(RegExp(r'\s+'), '');
    if (!RegExp(r'^\d{6}$').hasMatch(cleanedCode)) {
      throw const ApiException(
        HttpStatus.badRequest,
        '請輸入 6 位數字簡訊驗證碼。',
      );
    }

    final otpResult = await _db.execute(
      '''
      SELECT id,
             attempts,
             (expires_at < UTC_TIMESTAMP()) AS is_expired,
             (code_hash = SHA2(CONCAT(:pepper, ':', :code), 256)) AS is_match
      FROM phone_otp_codes
      WHERE phone_number = :phone AND consumed_at IS NULL
      ORDER BY created_at DESC
      LIMIT 1
      ''',
      {
        'phone': phone,
        'pepper': _env.jwtSecret,
        'code': cleanedCode,
      },
    );

    if (otpResult.rows.isEmpty) {
      throw const ApiException(
        HttpStatus.unauthorized,
        '請先點擊「取得簡訊驗證碼」。',
      );
    }

    final row = otpResult.rows.first.assoc();
    final otpId = row['id']!;
    final attempts = int.tryParse(row['attempts'] ?? '0') ?? 0;
    final isExpired = row['is_expired'] == '1';
    final isMatch = row['is_match'] == '1';

    if (isExpired) {
      throw const ApiException(
        HttpStatus.unauthorized,
        '驗證碼已過期，請重新取得驗證碼。',
      );
    }

    if (attempts >= _otpMaxAttempts) {
      throw const ApiException(
        HttpStatus.unauthorized,
        '驗證碼錯誤次數過多，請重新取得驗證碼。',
      );
    }

    if (!isMatch) {
      final nextAttempts = attempts + 1;
      await _db.execute(
        'UPDATE phone_otp_codes SET attempts = :attempts WHERE id = :id',
        {'attempts': nextAttempts, 'id': otpId},
      );
      final remaining = _otpMaxAttempts - nextAttempts;
      throw ApiException(
        HttpStatus.unauthorized,
        remaining > 0
            ? '驗證碼不正確，請再試一次（剩餘 $remaining 次機會）。'
            : '驗證碼錯誤次數過多，請重新取得驗證碼。',
      );
    }

    final existing = await _db.execute(
      'SELECT * FROM users WHERE phone_number = :phone LIMIT 1',
      {'phone': phone},
    );

    String resolvedDisplayName = '';
    String? resolvedFirstName;
    String? resolvedLastName;
    String? resolvedEmail;

    if (existing.rows.isEmpty) {
      final fName = firstName?.trim() ?? '';
      final lName = lastName?.trim() ?? '';
      final fallbackName = displayName?.trim() ?? '';

      if (fName.isNotEmpty && lName.isNotEmpty) {
        final hasCjk = RegExp(r'[\u4E00-\u9FFF]').hasMatch('$lName$fName');
        resolvedDisplayName = hasCjk ? '$lName$fName' : '$fName $lName';
        resolvedFirstName = fName;
        resolvedLastName = lName;
      } else if (fallbackName.isNotEmpty) {
        resolvedDisplayName = fallbackName;
      } else {
        throw const ApiException(
          HttpStatus.badRequest,
          '請填寫您的姓氏與名字。',
        );
      }

      final trimmedEmail = email?.trim().toLowerCase() ?? '';
      if (trimmedEmail.isEmpty ||
          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmedEmail)) {
        throw const ApiException(
          HttpStatus.badRequest,
          '請填寫正確的電子信箱格式。',
        );
      }

      final emailConflict = await _db.execute(
        'SELECT id FROM users WHERE email = :email LIMIT 1',
        {'email': trimmedEmail},
      );
      if (emailConflict.rows.isNotEmpty) {
        throw const ApiException(
          HttpStatus.conflict,
          '此電子信箱已被註冊，請改用 Google 登入或更換其他電子信箱。',
        );
      }
      resolvedEmail = trimmedEmail;
    }

    // Consume OTP only after all validations pass.
    await _db.execute(
      'UPDATE phone_otp_codes SET consumed_at = UTC_TIMESTAMP() WHERE id = :id',
      {'id': otpId},
    );

    User user;
    if (existing.rows.isNotEmpty) {
      user = User.fromRow(existing.rows.first.assoc());
    } else {
      final userId = _uuid.v4();
      await _db.execute(
        '''
        INSERT INTO users (id, email, display_name, first_name, last_name, phone_number, role)
        VALUES (:id, :email, :displayName, :firstName, :lastName, :phone, 'user')
        ''',
        {
          'id': userId,
          'email': resolvedEmail,
          'displayName': resolvedDisplayName,
          'firstName': resolvedFirstName,
          'lastName': resolvedLastName,
          'phone': phone,
        },
      );
      final inserted = await _db.execute(
        'SELECT * FROM users WHERE id = :id LIMIT 1',
        {'id': userId},
      );
      user = User.fromRow(inserted.rows.first.assoc());
    }

    // 30-day session so seniors rarely need to re-verify via SMS.
    return AuthResult(
      token: signToken(user, expiresIn: const Duration(days: 30)),
      user: user,
    );
  }

  /// Completes a signed-in Google user's contact profile (name + SMS-verified
  /// phone number) so organizers can reliably reach them.
  Future<User> completeProfile({
    required String userId,
    required String rawPhone,
    required String code,
    String? firstName,
    String? lastName,
    String? displayName,
  }) async {
    final phone = _normalizeTaiwanPhone(rawPhone);
    final cleanedCode = code.trim().replaceAll(RegExp(r'\s+'), '');
    if (!RegExp(r'^\d{6}$').hasMatch(cleanedCode)) {
      throw const ApiException(
        HttpStatus.badRequest,
        '請輸入 6 位數字簡訊驗證碼。',
      );
    }

    final fName = firstName?.trim() ?? '';
    final lName = lastName?.trim() ?? '';
    final fallbackName = displayName?.trim() ?? '';
    String resolvedDisplayName;
    String? resolvedFirstName;
    String? resolvedLastName;
    if (fName.isNotEmpty && lName.isNotEmpty) {
      final hasCjk = RegExp(r'[\u4E00-\u9FFF]').hasMatch('$lName$fName');
      resolvedDisplayName = hasCjk ? '$lName$fName' : '$fName $lName';
      resolvedFirstName = fName;
      resolvedLastName = lName;
    } else if (fallbackName.isNotEmpty) {
      resolvedDisplayName = fallbackName;
    } else {
      throw const ApiException(
        HttpStatus.badRequest,
        '請填寫您的姓氏與名字。',
      );
    }

    final otpResult = await _db.execute(
      '''
      SELECT id,
             attempts,
             (expires_at < UTC_TIMESTAMP()) AS is_expired,
             (code_hash = SHA2(CONCAT(:pepper, ':', :code), 256)) AS is_match
      FROM phone_otp_codes
      WHERE phone_number = :phone AND consumed_at IS NULL
      ORDER BY created_at DESC
      LIMIT 1
      ''',
      {
        'phone': phone,
        'pepper': _env.jwtSecret,
        'code': cleanedCode,
      },
    );

    if (otpResult.rows.isEmpty) {
      throw const ApiException(
        HttpStatus.unauthorized,
        '請先點擊「發送簡訊驗證碼」。',
      );
    }

    final row = otpResult.rows.first.assoc();
    final otpId = row['id']!;
    final attempts = int.tryParse(row['attempts'] ?? '0') ?? 0;
    final isExpired = row['is_expired'] == '1';
    final isMatch = row['is_match'] == '1';

    if (isExpired) {
      throw const ApiException(
        HttpStatus.unauthorized,
        '驗證碼已過期，請重新發送驗證碼。',
      );
    }

    if (attempts >= _otpMaxAttempts) {
      throw const ApiException(
        HttpStatus.unauthorized,
        '驗證碼錯誤次數過多，請重新發送驗證碼。',
      );
    }

    if (!isMatch) {
      final nextAttempts = attempts + 1;
      await _db.execute(
        'UPDATE phone_otp_codes SET attempts = :attempts WHERE id = :id',
        {'attempts': nextAttempts, 'id': otpId},
      );
      final remaining = _otpMaxAttempts - nextAttempts;
      throw ApiException(
        HttpStatus.unauthorized,
        remaining > 0
            ? '驗證碼不正確，請再試一次（剩餘 $remaining 次機會）。'
            : '驗證碼錯誤次數過多，請重新發送驗證碼。',
      );
    }

    // Ensure phone is not already claimed by a different account.
    final conflict = await _db.execute(
      'SELECT id FROM users WHERE phone_number = :phone AND id <> :userId LIMIT 1',
      {'phone': phone, 'userId': userId},
    );
    if (conflict.rows.isNotEmpty) {
      throw const ApiException(
        HttpStatus.conflict,
        '此手機號碼已被其他帳號綁定，請確認號碼或改用手機號碼登入。',
      );
    }

    await _db.execute(
      'UPDATE phone_otp_codes SET consumed_at = UTC_TIMESTAMP() WHERE id = :id',
      {'id': otpId},
    );

    await _db.execute(
      '''
      UPDATE users
      SET display_name = :displayName,
          first_name = COALESCE(:firstName, first_name),
          last_name = COALESCE(:lastName, last_name),
          phone_number = :phone
      WHERE id = :userId
      ''',
      {
        'userId': userId,
        'displayName': resolvedDisplayName,
        'firstName': resolvedFirstName,
        'lastName': resolvedLastName,
        'phone': phone,
      },
    );

    final refreshed = await _db.execute(
      'SELECT * FROM users WHERE id = :id LIMIT 1',
      {'id': userId},
    );
    if (refreshed.rows.isEmpty) {
      throw const ApiException(HttpStatus.notFound, '找不到使用者帳號。');
    }

    return User.fromRow(refreshed.rows.first.assoc());
  }
}
