import 'package:dart_frog/dart_frog.dart';
import 'package:senior_course_backend/config/env.dart';
import 'package:senior_course_backend/db/database.dart';
import 'package:senior_course_backend/middleware/auth_middleware.dart';
import 'package:senior_course_backend/middleware/cors_middleware.dart';
import 'package:senior_course_backend/services/auth_service.dart';
import 'package:senior_course_backend/services/course_service.dart';

final _env = AppEnv.load();
final _db = Database.instance;
final _authService = AuthService(_db, _env);
final _courseService = CourseService(_db);

Handler middleware(Handler handler) {
  return handler
      .use(optionalAuthMiddleware())
      .use(provider<CourseService>((_) => _courseService))
      .use(provider<AuthService>((_) => _authService))
      .use(provider<Database>((_) => _db))
      .use(corsMiddleware())
      .use(requestLogger());
}
