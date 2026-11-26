import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig._();

  static const String _envBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// Optional Google OAuth Client ID (on Web, can also be set via
  /// `<meta name="google-signin-client_id" ...>` in `web/index.html`).
  static const String googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
    defaultValue: '',
  );

  /// Optional LINE Login Channel ID (on Web, also set via
  /// `<meta name="line-channel-id" ...>` in `web/index.html`).
  static const String lineChannelId = String.fromEnvironment(
    'LINE_CHANNEL_ID',
    defaultValue: '',
  );

  /// Resolves the backend URL safely across Web, Android Emulator, and iOS/macOS.
  /// For physical phones over Wi-Fi, pass `--dart-define=API_BASE_URL=http://<LAN_IP>:8080`.
  static String get apiBaseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.endsWith('/')
          ? _envBaseUrl.substring(0, _envBaseUrl.length - 1)
          : _envBaseUrl;
    }
    if (kIsWeb) {
      return 'http://localhost:8080';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }
}
