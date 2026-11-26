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
  static const String currentPrivacyPolicyVersion = '2026-11-v1';

  String _providerLabel(String? method) {
    return switch (method) {
      'google' => 'Google 帳號',
      'line' => 'LINE 帳號',
      'phone' => '手機號碼',
      _ => '其他登入方式',
    };
  }

  /// Records or refreshes a verified identity in `user_identities`.
  Future<void> _recordIdentity({
    required String userId,
    required String provider,
    required String providerUserId,
    String? providerEmail,
  }) async {
    await _db.execute(
      '''
      INSERT INTO user_identities (
        id, user_id, provider, provider_user_id, provider_email, last_login_at
      )
      VALUES (
        :id, :userId, :provider, :providerUserId, :providerEmail, UTC_TIMESTAMP()
      )
      ON DUPLICATE KEY UPDATE
        provider_email = COALESCE(VALUES(provider_email), provider_email),
        last_login_at = UTC_TIMESTAMP()
      ''',
      {
        'id': _uuid.v4(),
        'userId': userId,
        'provider': provider,
        'providerUserId': providerUserId,
        'providerEmail': providerEmail,
      },
    );
  }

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
        INSERT INTO users (id, email, display_name, role, signup_method)
        VALUES (:id, :email, :displayName, :role, 'dev')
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

    // Strict Enterprise rule: match strictly by Google identity (no silent email merge).
    final existing = await _db.execute(
      '''
      SELECT u.*
      FROM users u
      LEFT JOIN user_identities ui
        ON ui.user_id = u.id
       AND ui.provider = 'google'
       AND ui.provider_user_id = :googleId
      WHERE ui.id IS NOT NULL OR u.google_id = :googleId
      LIMIT 1
      ''',
      {'googleId': googleId},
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
      await _recordIdentity(
        userId: userId,
        provider: 'google',
        providerUserId: googleId,
        providerEmail: email,
      );
      final refreshed = await _db.execute(
        'SELECT * FROM users WHERE id = :id LIMIT 1',
        {'id': userId},
      );
      user = User.fromRow(refreshed.rows.first.assoc());
    } else {
      // Prevent silent takeover/data mismatch if email belongs to another provider.
      final emailOwner = await _db.execute(
        'SELECT id, signup_method FROM users WHERE email = :email LIMIT 1',
        {'email': email},
      );
      if (emailOwner.rows.isNotEmpty) {
        final method = emailOwner.rows.first.assoc()['signup_method'];
        throw ApiException(
          HttpStatus.conflict,
          '此電子信箱（$email）已透過「${_providerLabel(method)}」註冊過，請改用原本的方式登入。',
        );
      }

      final userId = _uuid.v4();
      final initialRole = isAllowlistedAdmin ? 'vendor_admin' : 'user';
      await _db.execute(
        '''
        INSERT INTO users (
          id, google_id, email, display_name, first_name, last_name,
          avatar_url, role, signup_method
        )
        VALUES (
          :id, :googleId, :email, :displayName, :firstName, :lastName,
          :avatarUrl, :role, 'google'
        )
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
      await _recordIdentity(
        userId: userId,
        provider: 'google',
        providerUserId: googleId,
        providerEmail: email,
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
    bool privacyAccepted = false,
    String? privacyPolicyVersion,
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
        'SELECT id, signup_method FROM users WHERE email = :email LIMIT 1',
        {'email': trimmedEmail},
      );
      if (emailConflict.rows.isNotEmpty) {
        final method = emailConflict.rows.first.assoc()['signup_method'];
        throw ApiException(
          HttpStatus.conflict,
          '此電子信箱已透過「${_providerLabel(method)}」註冊過，請改用原本的方式登入或更換其他電子信箱。',
        );
      }
      if (!privacyAccepted) {
        throw const ApiException(
          HttpStatus.badRequest,
          '請先詳閱並勾選同意《個人資料蒐集告知暨隱私權聲明》。',
        );
      }

      resolvedEmail = trimmedEmail;
    }

    final resolvedPolicyVersion =
        (privacyPolicyVersion != null && privacyPolicyVersion.trim().isNotEmpty)
            ? privacyPolicyVersion.trim()
            : currentPrivacyPolicyVersion;

    // Consume OTP only after all validations pass.
    await _db.execute(
      'UPDATE phone_otp_codes SET consumed_at = UTC_TIMESTAMP() WHERE id = :id',
      {'id': otpId},
    );

    User user;
    if (existing.rows.isNotEmpty) {
      user = User.fromRow(existing.rows.first.assoc());
      await _recordIdentity(
        userId: user.id,
        provider: 'phone',
        providerUserId: phone,
        providerEmail: user.email.isNotEmpty ? user.email : null,
      );
    } else {
      final userId = _uuid.v4();
      await _db.execute(
        '''
        INSERT INTO users (
          id, email, display_name, first_name, last_name, phone_number, role,
          signup_method, privacy_accepted_at, privacy_policy_version
        )
        VALUES (
          :id, :email, :displayName, :firstName, :lastName, :phone, 'user',
          'phone', UTC_TIMESTAMP(), :policyVersion
        )
        ''',
        {
          'id': userId,
          'email': resolvedEmail,
          'displayName': resolvedDisplayName,
          'firstName': resolvedFirstName,
          'lastName': resolvedLastName,
          'phone': phone,
          'policyVersion': resolvedPolicyVersion,
        },
      );
      await _recordIdentity(
        userId: userId,
        provider: 'phone',
        providerUserId: phone,
        providerEmail: resolvedEmail,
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

  /// Exchanges a LINE Login OAuth2 authorization code for tokens, verifies
  /// the ID token / profile, and upserts the user.
  Future<AuthResult> lineLogin({
    required String code,
    required String redirectUri,
  }) async {
    final trimmedCode = code.trim();
    final trimmedRedirect = redirectUri.trim();
    if (trimmedCode.isEmpty || trimmedRedirect.isEmpty) {
      throw const ApiException(
        HttpStatus.badRequest,
        'LINE 登入授權碼無效，請重新登入。',
      );
    }

    if (_env.lineChannelId.isEmpty ||
        _env.lineChannelSecret.isEmpty ||
        _env.lineChannelSecret.startsWith('paste_your_')) {
      throw const ApiException(
        HttpStatus.internalServerError,
        '後端尚未設定 LINE_CHANNEL_SECRET，請填入 backend/.env 後重啟後端。',
      );
    }

    // 1. Exchange authorization code for access_token & id_token.
    final tokenRes = await http.post(
      Uri.https('api.line.me', '/oauth2/v2.1/token'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'grant_type': 'authorization_code',
        'code': trimmedCode,
        'redirect_uri': trimmedRedirect,
        'client_id': _env.lineChannelId,
        'client_secret': _env.lineChannelSecret,
      },
    );
    if (tokenRes.statusCode != HttpStatus.ok) {
      throw const ApiException(
        HttpStatus.unauthorized,
        'LINE 登入驗證失敗，請確認 Callback URL 與 Channel Secret 設定是否正確。',
      );
    }

    final tokenPayload = jsonDecode(tokenRes.body) as Map<String, dynamic>;
    final accessToken = tokenPayload['access_token'] as String?;
    final idToken = tokenPayload['id_token'] as String?;

    String? lineId;
    String? name;
    String? picture;
    String? email;

    // 2. Verify id_token with LINE's official verify endpoint (extracts sub, name, picture, email).
    if (idToken != null && idToken.isNotEmpty) {
      final verifyRes = await http.post(
        Uri.https('api.line.me', '/oauth2/v2.1/verify'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'id_token': idToken,
          'client_id': _env.lineChannelId,
        },
      );
      if (verifyRes.statusCode != HttpStatus.ok) {
        throw const ApiException(
          HttpStatus.unauthorized,
          'LINE 身分憑證驗證失敗，請重新登入。',
        );
      }
      final verified = jsonDecode(verifyRes.body) as Map<String, dynamic>;
      lineId = verified['sub'] as String?;
      name = (verified['name'] as String?)?.trim();
      picture = verified['picture'] as String?;
      final rawEmail = (verified['email'] as String?)?.trim().toLowerCase();
      if (rawEmail != null && rawEmail.isNotEmpty) {
        email = rawEmail;
      }
    }

    // 3. Fallback / enrich profile via LINE Social API if needed.
    if ((lineId == null || name == null || name.isEmpty) &&
        accessToken != null &&
        accessToken.isNotEmpty) {
      final profileRes = await http.get(
        Uri.https('api.line.me', '/v2/profile'),
        headers: {'Authorization': 'Bearer $accessToken'},
      );
      if (profileRes.statusCode == HttpStatus.ok) {
        final profile = jsonDecode(profileRes.body) as Map<String, dynamic>;
        lineId ??= profile['userId'] as String?;
        final displayName = (profile['displayName'] as String?)?.trim();
        if (name == null || name.isEmpty) {
          name = displayName;
        }
        picture ??= profile['pictureUrl'] as String?;
      }
    }

    if (lineId == null || lineId.isEmpty) {
      throw const ApiException(
        HttpStatus.unauthorized,
        '無法取得 LINE 帳號識別碼，請再試一次。',
      );
    }

    final isAllowlistedAdmin =
        email != null && _env.adminEmails.contains(email);

    // Strict Enterprise rule: match strictly by LINE identity (no silent email merge).
    final existing = await _db.execute(
      '''
      SELECT u.*
      FROM users u
      LEFT JOIN user_identities ui
        ON ui.user_id = u.id
       AND ui.provider = 'line'
       AND ui.provider_user_id = :lineId
      WHERE ui.id IS NOT NULL OR u.line_id = :lineId
      LIMIT 1
      ''',
      {'lineId': lineId},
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
        SET line_id = :lineId,
            email = COALESCE(email, :email),
            display_name = CASE
              WHEN display_name IS NULL OR display_name = '' THEN COALESCE(:displayName, display_name)
              ELSE display_name
            END,
            avatar_url = COALESCE(:avatarUrl, avatar_url),
            role = :role
        WHERE id = :id
        ''',
        {
          'id': userId,
          'lineId': lineId,
          'email': email,
          'displayName': (name != null && name.isNotEmpty) ? name : null,
          'avatarUrl': picture,
          'role': nextRole,
        },
      );
      await _recordIdentity(
        userId: userId,
        provider: 'line',
        providerUserId: lineId,
        providerEmail: email,
      );
      final refreshed = await _db.execute(
        'SELECT * FROM users WHERE id = :id LIMIT 1',
        {'id': userId},
      );
      user = User.fromRow(refreshed.rows.first.assoc());
    } else {
      // Prevent silent takeover/data mismatch if email belongs to another provider.
      if (email != null) {
        final emailOwner = await _db.execute(
          'SELECT id, signup_method FROM users WHERE email = :email LIMIT 1',
          {'email': email},
        );
        if (emailOwner.rows.isNotEmpty) {
          final method = emailOwner.rows.first.assoc()['signup_method'];
          throw ApiException(
            HttpStatus.conflict,
            '此電子信箱（$email）已透過「${_providerLabel(method)}」註冊過，請改用原本的方式登入。',
          );
        }
      }

      final userId = _uuid.v4();
      final initialRole = isAllowlistedAdmin ? 'vendor_admin' : 'user';
      await _db.execute(
        '''
        INSERT INTO users (id, line_id, email, display_name, avatar_url, role, signup_method)
        VALUES (:id, :lineId, :email, :displayName, :avatarUrl, :role, 'line')
        ''',
        {
          'id': userId,
          'lineId': lineId,
          'email': email,
          'displayName':
              (name != null && name.isNotEmpty) ? name : 'LINE 學員',
          'avatarUrl': picture,
          'role': initialRole,
        },
      );
      await _recordIdentity(
        userId: userId,
        provider: 'line',
        providerUserId: lineId,
        providerEmail: email,
      );
      final inserted = await _db.execute(
        'SELECT * FROM users WHERE id = :id LIMIT 1',
        {'id': userId},
      );
      user = User.fromRow(inserted.rows.first.assoc());
    }

    return AuthResult(
      token: signToken(user, expiresIn: const Duration(days: 30)),
      user: user,
    );
  }

  /// Completes a signed-in Google/LINE user's contact profile (name + email if
  /// missing + SMS-verified phone number + PDPA consent) so organizers can
  /// reliably reach them.
  Future<User> completeProfile({
    required String userId,
    required String rawPhone,
    required String code,
    String? firstName,
    String? lastName,
    String? email,
    String? displayName,
    bool privacyAccepted = false,
    String? privacyPolicyVersion,
  }) async {
    if (!privacyAccepted) {
      throw const ApiException(
        HttpStatus.badRequest,
        '請先詳閱並勾選同意《個人資料蒐集告知暨隱私權聲明》。',
      );
    }

    final resolvedPolicyVersion =
        (privacyPolicyVersion != null && privacyPolicyVersion.trim().isNotEmpty)
            ? privacyPolicyVersion.trim()
            : currentPrivacyPolicyVersion;

    final currentUserRes = await _db.execute(
      'SELECT * FROM users WHERE id = :id LIMIT 1',
      {'id': userId},
    );
    if (currentUserRes.rows.isEmpty) {
      throw const ApiException(HttpStatus.notFound, '找不到使用者帳號。');
    }
    final currentRow = currentUserRes.rows.first.assoc();
    final existingEmail = (currentRow['email'] ?? '').trim().toLowerCase();
    final existingPhone = (currentRow['phone_number'] ?? '').trim();

    String? emailToSave;
    if (existingEmail.isEmpty) {
      final trimmedEmail = email?.trim().toLowerCase() ?? '';
      if (trimmedEmail.isEmpty ||
          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmedEmail)) {
        throw const ApiException(
          HttpStatus.badRequest,
          '請填寫正確的電子信箱格式。',
        );
      }
      final emailConflict = await _db.execute(
        'SELECT id, signup_method FROM users WHERE email = :email AND id <> :userId LIMIT 1',
        {'email': trimmedEmail, 'userId': userId},
      );
      if (emailConflict.rows.isNotEmpty) {
        final method = emailConflict.rows.first.assoc()['signup_method'];
        throw ApiException(
          HttpStatus.conflict,
          '此電子信箱已透過「${_providerLabel(method)}」註冊過，請更換電子信箱或改用原本的方式登入。',
        );
      }
      emailToSave = trimmedEmail;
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

    String phoneToSave = existingPhone;
    var linkedNewPhone = false;

    // Only require SMS OTP when the user does not already have a verified phone.
    if (existingPhone.isEmpty) {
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
        'SELECT id, signup_method FROM users WHERE phone_number = :phone AND id <> :userId LIMIT 1',
        {'phone': phone, 'userId': userId},
      );
      if (conflict.rows.isNotEmpty) {
        final method = conflict.rows.first.assoc()['signup_method'];
        throw ApiException(
          HttpStatus.conflict,
          '此手機號碼已透過「${_providerLabel(method)}」綁定其他帳號，請確認號碼或改用原本的方式登入。',
        );
      }

      await _db.execute(
        'UPDATE phone_otp_codes SET consumed_at = UTC_TIMESTAMP() WHERE id = :id',
        {'id': otpId},
      );

      phoneToSave = phone;
      linkedNewPhone = true;
    }

    await _db.execute(
      '''
      UPDATE users
      SET display_name = :displayName,
          first_name = COALESCE(:firstName, first_name),
          last_name = COALESCE(:lastName, last_name),
          email = COALESCE(email, :email),
          phone_number = :phone,
          privacy_accepted_at = UTC_TIMESTAMP(),
          privacy_policy_version = :policyVersion
      WHERE id = :userId
      ''',
      {
        'userId': userId,
        'displayName': resolvedDisplayName,
        'firstName': resolvedFirstName,
        'lastName': resolvedLastName,
        'email': emailToSave,
        'phone': phoneToSave,
        'policyVersion': resolvedPolicyVersion,
      },
    );

    if (linkedNewPhone) {
      await _recordIdentity(
        userId: userId,
        provider: 'phone',
        providerUserId: phoneToSave,
        providerEmail: emailToSave ?? (existingEmail.isNotEmpty ? existingEmail : null),
      );
    }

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
