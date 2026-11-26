import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:senior_course_app/core/config/app_config.dart';
import 'package:senior_course_app/models/course.dart';
import 'package:senior_course_app/models/enrollment.dart';
import 'package:senior_course_app/models/user.dart';

class ApiClientException implements Exception {
  const ApiClientException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class PhoneCheckResult {
  const PhoneCheckResult({
    required this.phoneNumber,
    required this.exists,
  });

  final String phoneNumber;
  final bool exists;
}

class PhoneOtpRequestResult {
  const PhoneOtpRequestResult({
    required this.phoneNumber,
    required this.expiresInSeconds,
    required this.resendCooldownSeconds,
    required this.isExistingUser,
    this.devCode,
  });

  final String phoneNumber;
  final int expiresInSeconds;
  final int resendCooldownSeconds;
  final bool isExistingUser;
  final String? devCode;
}

class AuthResponse {
  const AuthResponse({
    required this.token,
    required this.user,
  });

  final String token;
  final AppUser user;
}

class ApiClient {
  ApiClient({
    String? baseUrl,
    http.Client? httpClient,
  })  : _baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
        _http = httpClient ?? http.Client();

  final String _baseUrl;
  final http.Client _http;
  String? _token;

  void setToken(String? token) {
    _token = token;
  }

  Map<String, String> _headers() => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_token != null && _token!.isNotEmpty)
          'Authorization': 'Bearer $_token',
      };

  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse('$_baseUrl/api/v1$path').replace(queryParameters: query);
  }

  dynamic _decode(http.Response response) {
    Map<String, dynamic>? body;
    if (response.body.isNotEmpty) {
      try {
        final parsed = jsonDecode(utf8.decode(response.bodyBytes));
        if (parsed is Map<String, dynamic>) {
          body = parsed;
        }
      } catch (_) {}
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body?['data'];
    }

    final errorMsg =
        body?['error'] as String? ?? '連線發生錯誤（狀態碼 ${response.statusCode}）';
    throw ApiClientException(errorMsg, statusCode: response.statusCode);
  }

  Future<T> _safeCall<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on ApiClientException {
      rethrow;
    } catch (_) {
      throw const ApiClientException(
        '無法連線到課程伺服器，請確認網路與後端服務是否已啟動。',
      );
    }
  }

  Future<AuthResponse> devLogin({
    required String role,
    String? email,
  }) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/auth/dev-login'),
        headers: _headers(),
        body: jsonEncode({
          'role': role,
          if (email != null) 'email': email,
        }),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return AuthResponse(
        token: data['token'] as String,
        user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
      );
    });
  }

  Future<AuthResponse> googleLogin({
    String? idToken,
    String? accessToken,
  }) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/auth/google'),
        headers: _headers(),
        body: jsonEncode({
          if (idToken != null && idToken.isNotEmpty) 'idToken': idToken,
          if (accessToken != null && accessToken.isNotEmpty)
            'accessToken': accessToken,
        }),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return AuthResponse(
        token: data['token'] as String,
        user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
      );
    });
  }

  Future<AuthResponse> lineLogin({
    required String code,
    required String redirectUri,
  }) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/auth/line'),
        headers: _headers(),
        body: jsonEncode({
          'code': code,
          'redirectUri': redirectUri,
        }),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return AuthResponse(
        token: data['token'] as String,
        user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
      );
    });
  }

  Future<PhoneCheckResult> checkPhoneRegistered(String phoneNumber) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/auth/phone/check'),
        headers: _headers(),
        body: jsonEncode({'phoneNumber': phoneNumber}),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return PhoneCheckResult(
        phoneNumber: data['phoneNumber'] as String? ?? phoneNumber,
        exists: data['exists'] as bool? ?? false,
      );
    });
  }

  Future<PhoneOtpRequestResult> requestPhoneOtp(String phoneNumber) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/auth/phone/request-otp'),
        headers: _headers(),
        body: jsonEncode({'phoneNumber': phoneNumber}),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return PhoneOtpRequestResult(
        phoneNumber: data['phoneNumber'] as String? ?? phoneNumber,
        expiresInSeconds: (data['expiresInSeconds'] as num?)?.toInt() ?? 300,
        resendCooldownSeconds:
            (data['resendCooldownSeconds'] as num?)?.toInt() ?? 30,
        isExistingUser: data['isExistingUser'] as bool? ?? false,
        devCode: data['devCode'] as String?,
      );
    });
  }

  Future<AuthResponse> verifyPhoneOtp({
    required String phoneNumber,
    required String code,
    String? firstName,
    String? lastName,
    String? email,
    String? displayName,
    bool privacyAccepted = false,
    String? privacyPolicyVersion,
  }) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/auth/phone/verify-otp'),
        headers: _headers(),
        body: jsonEncode({
          'phoneNumber': phoneNumber,
          'code': code,
          if (firstName != null && firstName.trim().isNotEmpty)
            'firstName': firstName.trim(),
          if (lastName != null && lastName.trim().isNotEmpty)
            'lastName': lastName.trim(),
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
          if (displayName != null && displayName.trim().isNotEmpty)
            'displayName': displayName.trim(),
          if (privacyAccepted) 'privacyAccepted': true,
          if (privacyPolicyVersion != null && privacyPolicyVersion.isNotEmpty)
            'privacyPolicyVersion': privacyPolicyVersion,
        }),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return AuthResponse(
        token: data['token'] as String,
        user: AppUser.fromJson(data['user'] as Map<String, dynamic>),
      );
    });
  }

  Future<AppUser> completeProfile({
    required String phoneNumber,
    required String code,
    String? firstName,
    String? lastName,
    String? email,
    String? displayName,
    required bool privacyAccepted,
    required String privacyPolicyVersion,
  }) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/me/complete-profile'),
        headers: _headers(),
        body: jsonEncode({
          'phoneNumber': phoneNumber,
          'code': code,
          if (firstName != null && firstName.trim().isNotEmpty)
            'firstName': firstName.trim(),
          if (lastName != null && lastName.trim().isNotEmpty)
            'lastName': lastName.trim(),
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
          if (displayName != null && displayName.trim().isNotEmpty)
            'displayName': displayName.trim(),
          'privacyAccepted': privacyAccepted,
          'privacyPolicyVersion': privacyPolicyVersion,
        }),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return AppUser.fromJson(data['user'] as Map<String, dynamic>);
    });
  }

  Future<List<Course>> fetchCourses({
    String? category,
    bool includeAll = false,
  }) {
    return _safeCall(() async {
      final query = <String, String>{};
      if (category != null && category.isNotEmpty && category != '全部') {
        query['category'] = category;
      }
      if (includeAll) {
        query['includeAll'] = 'true';
      }

      final res = await _http.get(
        _uri('/courses', query.isEmpty ? null : query),
        headers: _headers(),
      );
      final list = _decode(res) as List<dynamic>;
      return list
          .map((e) => Course.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<Course> fetchCourseDetail(String courseId) {
    return _safeCall(() async {
      final res = await _http.get(
        _uri('/courses/$courseId'),
        headers: _headers(),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return Course.fromJson(data);
    });
  }

  Future<Course> createCourse(Map<String, dynamic> payload) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/courses'),
        headers: _headers(),
        body: jsonEncode(payload),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return Course.fromJson(data);
    });
  }

  Future<Course> updateCourse(String courseId, Map<String, dynamic> payload) {
    return _safeCall(() async {
      final res = await _http.put(
        _uri('/courses/$courseId'),
        headers: _headers(),
        body: jsonEncode(payload),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return Course.fromJson(data);
    });
  }

  Future<Course> cancelCourse(String courseId) {
    return _safeCall(() async {
      final res = await _http.delete(
        _uri('/courses/$courseId'),
        headers: _headers(),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return Course.fromJson(data);
    });
  }

  Future<Course> reviewCourse(
    String courseId, {
    required String decision,
    String? notes,
  }) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/courses/$courseId/verify'),
        headers: _headers(),
        body: jsonEncode({
          'decision': decision,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        }),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return Course.fromJson(data);
    });
  }

  Future<Course> enroll(String courseId) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/courses/$courseId/enroll'),
        headers: _headers(),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return Course.fromJson(data);
    });
  }

  Future<Course> unenroll(String courseId) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/courses/$courseId/unenroll'),
        headers: _headers(),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return Course.fromJson(data);
    });
  }

  Future<List<UserEnrollment>> fetchMyEnrollments() {
    return _safeCall(() async {
      final res = await _http.get(
        _uri('/me/enrollments'),
        headers: _headers(),
      );
      final list = _decode(res) as List<dynamic>;
      return list
          .map((e) => UserEnrollment.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }

  Future<CourseRoster> fetchCourseRoster(
    String courseId, {
    String status = 'all',
    int limit = 100,
    int offset = 0,
  }) {
    return _safeCall(() async {
      final res = await _http.get(
        _uri('/courses/$courseId/roster', {
          'status': status,
          'limit': '$limit',
          'offset': '$offset',
        }),
        headers: _headers(),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return CourseRoster.fromJson(data);
    });
  }

  Future<RosterEntry> updateAttendance({
    required String courseId,
    required String enrollmentId,
    required String attendanceStatus,
  }) {
    return _safeCall(() async {
      final res = await _http.post(
        _uri('/courses/$courseId/enrollments/$enrollmentId/attendance'),
        headers: _headers(),
        body: jsonEncode({'attendanceStatus': attendanceStatus}),
      );
      final data = _decode(res) as Map<String, dynamic>;
      return RosterEntry.fromJson(data);
    });
  }

  Future<List<CourseHistoryEvent>> fetchCourseHistory(String courseId) {
    return _safeCall(() async {
      final res = await _http.get(
        _uri('/courses/$courseId/history'),
        headers: _headers(),
      );
      final list = _decode(res) as List<dynamic>;
      return list
          .map((e) => CourseHistoryEvent.fromJson(e as Map<String, dynamic>))
          .toList();
    });
  }
}
