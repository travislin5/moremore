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
  bool _viewingPublicAsAdmin = false;

  String? get token => _token;
  AppUser? get user => _user;
  bool get isAuthenticated => _token != null && _user != null;
  bool get isInitialized => _initialized;
  bool get viewingPublicAsAdmin => _viewingPublicAsAdmin;

  void setViewingPublicAsAdmin(bool value) {
    if (_viewingPublicAsAdmin != value) {
      _viewingPublicAsAdmin = value;
      notifyListeners();
    }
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

  Future<void> googleLogin(String idToken) async {
    final res = await api.googleLogin(idToken);
    await _saveSession(res);
  }

  Future<void> logout() async {
    _token = null;
    _user = null;
    _viewingPublicAsAdmin = false;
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
    _viewingPublicAsAdmin = false;
    api.setToken(_token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, res.token);
    await prefs.setString(_userKey, jsonEncode(res.user.toJson()));
    notifyListeners();
  }
}
