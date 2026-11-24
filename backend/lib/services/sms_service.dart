import 'dart:io';

import 'package:senior_course_backend/config/env.dart';

/// Abstraction for sending SMS verification codes.
///
/// In `dev` mode (default), OTP codes are logged to the backend console with
/// zero external SMS cost. To enable real SMS delivery in Taiwan, plug in
/// Mitake (三竹簡訊), Every8D, or Twilio here and set `SMS_PROVIDER` in `.env`.
class SmsService {
  const SmsService(this._env);

  final AppEnv _env;

  Future<void> sendOtp({
    required String phoneNumber,
    required String code,
  }) async {
    if (_env.isDevSms) {
      stdout.writeln(
        '====================================================\n'
        '[SMS DEV] 樂齡學堂簡訊驗證碼\n'
        '手機號碼：$phoneNumber\n'
        '驗證碼：$code（5 分鐘內有效）\n'
        '====================================================',
      );
      return;
    }

    // Production SMS provider hook (Mitake / Every8D / Twilio).
    throw UnsupportedError(
      'SMS provider "${_env.smsProvider}" is not configured yet.',
    );
  }
}
