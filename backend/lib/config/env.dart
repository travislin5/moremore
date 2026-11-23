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

    return AppEnv._(
      dbHost: read('DB_HOST', '127.0.0.1'),
      dbPort: int.tryParse(read('DB_PORT', '3306')) ?? 3306,
      dbName: read('DB_NAME', 'senior_course_platform'),
      dbUser: read('DB_USER', 'course_app'),
      dbPassword: read('DB_PASSWORD', ''),
      dbSsl: read('DB_SSL', 'false').toLowerCase() == 'true',
      jwtSecret: read(
        'JWT_SECRET',
        'dev_only_insecure_secret_change_me_in_env',
      ),
      googleClientId: read('GOOGLE_CLIENT_ID', ''),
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
}
