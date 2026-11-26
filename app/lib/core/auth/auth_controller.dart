import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:senior_course_app/core/api/api_client.dart';
import 'package:senior_course_app/core/auth/google_sign_in_service.dart';
import 'package:senior_course_app/models/user.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthController extends ChangeNotifier {
  AuthController(this.api);

  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';

  final ApiClient api;

  String? _token;
  AppUser? _user;
  bool _initialized = false;
  bool _didInitialAdminRedirect = false;

  String? get token => _token;
  AppUser? get user => _user;
  bool get isAuthenticated => _token != null && _user != null;
  bool get isInitialized => _initialized;
  bool get didInitialAdminRedirect => _didInitialAdminRedirect;

  void markInitialAdminRedirectDone() {
    _didInitialAdminRedirect = true;
  }

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_tokenKey);
    final savedUserJson = prefs.getString(_userKey);

    if (savedToken != null && savedUserJson != null) {
      try {
        _token = savedToken;
        _user = AppUser.fromJson(
          jsonDecode(savedUserJson) as Map<String, dynamic>,
        );
        api.setToken(_token);
      } catch (_) {
        await prefs.remove(_tokenKey);
        await prefs.remove(_userKey);
      }
    }

    _initialized = true;
    notifyListeners();
  }

  Future<void> devLogin({required String role, String? email}) async {
    final res = await api.devLogin(role: role, email: email);
    await _saveSession(res);
  }

  Future<void> googleLogin({
    String? idToken,
    String? accessToken,
  }) async {
    final res = await api.googleLogin(
      idToken: idToken,
      accessToken: accessToken,
    );
    await _saveSession(res);
  }

  Future<void> lineLogin({
    required String code,
    required String redirectUri,
  }) async {
    final res = await api.lineLogin(
      code: code,
      redirectUri: redirectUri,
    );
    await _saveSession(res);
  }

  Future<PhoneCheckResult> checkPhoneRegistered(String phoneNumber) {
    return api.checkPhoneRegistered(phoneNumber);
  }

  Future<PhoneOtpRequestResult> requestPhoneOtp(String phoneNumber) {
    return api.requestPhoneOtp(phoneNumber);
  }

  Future<void> verifyPhoneOtp({
    required String phoneNumber,
    required String code,
    String? firstName,
    String? lastName,
    String? email,
    String? displayName,
    bool privacyAccepted = false,
    String? privacyPolicyVersion,
  }) async {
    final res = await api.verifyPhoneOtp(
      phoneNumber: phoneNumber,
      code: code,
      firstName: firstName,
      lastName: lastName,
      email: email,
      displayName: displayName,
      privacyAccepted: privacyAccepted,
      privacyPolicyVersion: privacyPolicyVersion,
    );
    await _saveSession(res);
  }

  Future<void> completeProfile({
    required String phoneNumber,
    required String code,
    String? firstName,
    String? lastName,
    String? email,
    String? displayName,
    required bool privacyAccepted,
    required String privacyPolicyVersion,
  }) async {
    final updatedUser = await api.completeProfile(
      phoneNumber: phoneNumber,
      code: code,
      firstName: firstName,
      lastName: lastName,
      email: email,
      displayName: displayName,
      privacyAccepted: privacyAccepted,
      privacyPolicyVersion: privacyPolicyVersion,
    );
    _user = updatedUser;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(updatedUser.toJson()));
    notifyListeners();
  }

  Future<void> logout() async {
    _token = null;
    _user = null;
    _didInitialAdminRedirect = false;
    api.setToken(null);
    await GoogleSignInService.instance.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    notifyListeners();
  }

  Future<void> _saveSession(AuthResponse res) async {
    _token = res.token;
    _user = res.user;
    api.setToken(_token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, res.token);
    await prefs.setString(_userKey, jsonEncode(res.user.toJson()));
    notifyListeners();
  }
}
