import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:senior_course_app/core/config/app_config.dart';

class GoogleSignInService {
  GoogleSignInService._();

  static final GoogleSignInService instance = GoogleSignInService._();

  Future<void>? _initFuture;
  bool _initialized = false;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _eventSub;
  final _idTokenController = StreamController<String>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  bool get isInitialized => _initialized;
  Stream<String> get idTokens => _idTokenController.stream;
  Stream<String> get errors => _errorController.stream;

  bool get supportsAuthenticate =>
      _initialized && GoogleSignIn.instance.supportsAuthenticate();

  Future<void> ensureInitialized() {
    _initFuture ??= _init();
    return _initFuture!;
  }

  Future<void> _init() async {
    // On Web, we use the native Flutter button + Google Identity Services OAuth2
    // popup (window.startGoogleWebLogin) so mobile browsers and DevTools touch
    // mode work reliably without cross-origin iframe click issues.
    if (kIsWeb) {
      _initialized = true;
      return;
    }

    final clientId =
        AppConfig.googleClientId.isNotEmpty ? AppConfig.googleClientId : null;

    await GoogleSignIn.instance.initialize(
      clientId: clientId,
    );

    _eventSub = GoogleSignIn.instance.authenticationEvents.listen(
      (event) {
        if (event is GoogleSignInAuthenticationEventSignIn) {
          final idToken = event.user.authentication.idToken;
          if (idToken != null && idToken.isNotEmpty) {
            _idTokenController.add(idToken);
          } else {
            _errorController.add('無法取得 Google 驗證憑證 (idToken)，請再試一次。');
          }
        }
      },
      onError: (Object error) {
        if (kDebugMode) {
          debugPrint('GoogleSignIn error: $error');
        }
        _errorController.add('Google 登入失敗：$error');
      },
    );

    _initialized = true;
  }

  /// Triggers native Google Sign-In sheet on Android / iOS.
  Future<void> authenticate() async {
    await ensureInitialized();
    await GoogleSignIn.instance.authenticate();
  }

  Future<void> signOut() async {
    if (!_initialized || kIsWeb) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Ignore sign-out errors when user logged in via dev-login.
    }
  }

  Future<void> dispose() async {
    await _eventSub?.cancel();
  }
}
