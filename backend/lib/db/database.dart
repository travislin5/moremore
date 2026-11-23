import 'package:mysql_client/mysql_client.dart';
import 'package:senior_course_backend/config/env.dart';

class Database {
  Database._(this._pool);

  static Database? _instance;

  static Database get instance {
    if (_instance == null) {
      final env = AppEnv.load();
      final pool = MySQLConnectionPool(
        host: env.dbHost,
        port: env.dbPort,
        userName: env.dbUser,
        password: env.dbPassword,
        databaseName: env.dbName,
        maxConnections: 10,
        secure: env.dbSsl,
        collation: 'utf8mb4_unicode_ci',
      );
      _instance = Database._(pool);
    }
    return _instance!;
  }

  final MySQLConnectionPool _pool;

  Future<IResultSet> execute(
    String query, [
    Map<String, dynamic>? params,
  ]) {
    return _pool.execute(query, params);
  }

  Future<T> transactional<T>(
    Future<T> Function(MySQLConnection conn) action,
  ) {
    return _pool.transactional<T>(action);
  }

  Future<bool> ping() async {
    final result = await _pool.execute('SELECT 1 AS ok');
    return result.rows.isNotEmpty;
  }

  Future<void> close() => _pool.close();
}

/// Formats any [DateTime] into MySQL UTC `DATETIME` format (`YYYY-MM-DD HH:MM:SS`).
String toMySqlUtcDateTime(DateTime dt) {
  final utc = dt.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${utc.year.toString().padLeft(4, '0')}-'
      '${two(utc.month)}-${two(utc.day)} '
      '${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}';
}

/// Parses a MySQL `DATETIME` or ISO-8601 string as UTC.
DateTime parseUtcDateTime(String raw) {
  final normalized = raw.trim().replaceFirst(' ', 'T');
  final hasZone = normalized.endsWith('Z') ||
      RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(normalized);
  return DateTime.parse(hasZone ? normalized : '${normalized}Z').toUtc();
}

bool parseMySqlBool(String? value) {
  if (value == null) return false;
  final v = value.toLowerCase();
  return v == '1' || v == 'true';
}
