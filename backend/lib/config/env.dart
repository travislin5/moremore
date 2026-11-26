import 'dart:io';

import 'package:dotenv/dotenv.dart';

class AppEnv {
  AppEnv._({
    required this.dbHost,
    required this.dbPort,
    required this.dbName,
    required this.dbUser,
    required this.dbPassword,
    required this.dbSsl,
    required this.jwtSecret,
    required this.googleClientId,
    required this.adminEmails,
    required this.smsProvider,
    required this.lineChannelId,
    required this.lineChannelSecret,
  });

  factory AppEnv.load() {
    final env = DotEnv(includePlatformEnvironment: true);
    if (File('.env').existsSync()) {
      env.load(['.env']);
    }

    String read(String key, [String fallback = '']) {
      final value = env[key];
      if (value == null || value.trim().isEmpty) return fallback;
      return value.trim();
    }

    final rawAdmins = read('ADMIN_EMAILS', '');
    final adminEmails = rawAdmins
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet();

    return AppEnv._(
      dbHost: read('DB_HOST', '127.0.0.1'),
      dbPort: int.tryParse(read('DB_PORT', '3306')) ?? 3306,
      dbName: read('DB_NAME', 'senior_course_platform'),
      dbUser: read('DB_USER', 'course_app'),
      dbPassword: read('DB_PASSWORD', ''),
      dbSsl: read('DB_SSL', 'true').toLowerCase() == 'true',
      jwtSecret: read(
        'JWT_SECRET',
        'dev_only_insecure_secret_change_me_in_env',
      ),
      googleClientId: read('GOOGLE_CLIENT_ID', ''),
      adminEmails: adminEmails,
      smsProvider: read('SMS_PROVIDER', 'dev').toLowerCase(),
      lineChannelId: read('LINE_CHANNEL_ID', ''),
      lineChannelSecret: read('LINE_CHANNEL_SECRET', ''),
    );
  }

  final String dbHost;
  final int dbPort;
  final String dbName;
  final String dbUser;
  final String dbPassword;
  final bool dbSsl;
  final String jwtSecret;
  final String googleClientId;
  final Set<String> adminEmails;

  /// `'dev'` prints OTP to console & returns devCode for local testing.
  /// Swap to `'mitake'` or `'twilio'` in production.
  final String smsProvider;

  final String lineChannelId;
  final String lineChannelSecret;

  bool get isDevSms => smsProvider == 'dev';
}
