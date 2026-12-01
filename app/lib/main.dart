import 'package:flutter/material.dart';
import 'package:senior_course_app/core/api/api_client.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/login_screen.dart';
import 'package:senior_course_app/features/senior_catalog/senior_home_shell.dart';
import 'package:senior_course_app/features/senior_detail/senior_course_detail_screen.dart';
import 'package:senior_course_app/features/vendor_admin/vendor_dashboard_screen.dart';
import 'package:senior_course_app/models/course.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final authController = AuthController(ApiClient())..restoreSession();
  final fontScaleController = FontScaleController()..load();
  runApp(
    SeniorCourseApp(
      auth: authController,
      fontScale: fontScaleController,
    ),
  );
}

class SeniorCourseApp extends StatelessWidget {
  const SeniorCourseApp({
    required this.auth,
    this.fontScale,
    super.key,
  });

  final AuthController auth;
  final FontScaleController? fontScale;

  Route<dynamic> _buildRoute(
    RouteSettings settings,
    FontScaleController scaleCtrl,
  ) {
    final name = settings.name ?? '/';
    final uri = Uri.tryParse(name);
    final path = uri?.path ?? name;

    if (path == '/admin' || path.startsWith('/admin/')) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => _AdminRouteGate(
          auth: auth,
          fontScale: scaleCtrl,
        ),
      );
    }

    if (path.startsWith('/courses/')) {
      final rawId = path.substring('/courses/'.length);
      final courseId = rawId.split('/').first.trim();
      if (courseId.isNotEmpty) {
        final initialCourse =
            settings.arguments is Course ? settings.arguments as Course : null;
        return MaterialPageRoute<bool>(
          settings: settings,
          builder: (_) => _CourseDetailRouteGate(
            auth: auth,
            courseId: courseId,
            initialCourse: initialCourse,
          ),
        );
      }
    }

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => _PublicRouteGate(
        auth: auth,
        fontScale: scaleCtrl,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaleCtrl = fontScale ?? FontScaleController();

    return ListenableBuilder(
      listenable: scaleCtrl,
      builder: (context, _) {
        return MaterialApp(
          title: '樂齡學堂',
          debugShowCheckedModeBanner: false,
          theme: SeniorTheme.build(),
          builder: (context, child) {
            // Respect OS accessibility font size AND in-app font toggle,
            // while safely capping extreme scaling so words never clip or break.
            final media = MediaQuery.of(context);
            final osScale = media.textScaler.scale(1.0);
            final effective = (osScale * scaleCtrl.scale).clamp(1.0, 1.45);
            return MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(effective),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          // Build only the exact deep-linked route on startup so Flutter does NOT
          // silently mount `/` (and trigger admin auto-redirect) underneath `/courses/:id`.
          onGenerateInitialRoutes: (initialRoute) => [
            _buildRoute(RouteSettings(name: initialRoute), scaleCtrl),
          ],
          onGenerateRoute: (settings) => _buildRoute(settings, scaleCtrl),
        );
      },
    );
  }
}

class _PublicRouteGate extends StatelessWidget {
  const _PublicRouteGate({
    required this.auth,
    required this.fontScale,
  });

  final AuthController auth;
  final FontScaleController fontScale;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        if (!auth.isInitialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        // On first app boot with an existing admin session, navigate to real /#/admin URL.
        if (auth.isAuthenticated &&
            (auth.user?.isVendorAdmin ?? false) &&
            !auth.didInitialAdminRedirect) {
          auth.markInitialAdminRedirectDone();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              Navigator.of(context).pushReplacementNamed('/admin');
            }
          });
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return SeniorHomeShell(auth: auth, fontScale: fontScale);
      },
    );
  }
}

class _AdminRouteGate extends StatelessWidget {
  const _AdminRouteGate({
    required this.auth,
    required this.fontScale,
  });

  final AuthController auth;
  final FontScaleController fontScale;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        if (!auth.isInitialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!auth.isAuthenticated || !(auth.user?.isVendorAdmin ?? false)) {
          return LoginScreen(auth: auth, adminOnly: true);
        }
        auth.markInitialAdminRedirectDone();
        return VendorDashboardScreen(auth: auth);
      },
    );
  }
}

class _CourseDetailRouteGate extends StatelessWidget {
  const _CourseDetailRouteGate({
    required this.auth,
    required this.courseId,
    this.initialCourse,
  });

  final AuthController auth;
  final String courseId;
  final Course? initialCourse;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        if (!auth.isInitialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        auth.markInitialAdminRedirectDone();
        return SeniorCourseDetailScreen(
          auth: auth,
          courseId: courseId,
          initialCourse: initialCourse,
        );
      },
    );
  }
}
