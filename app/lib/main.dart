import 'package:flutter/material.dart';
import 'package:senior_course_app/core/api/api_client.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/auth/login_screen.dart';
import 'package:senior_course_app/features/senior_catalog/senior_home_shell.dart';
import 'package:senior_course_app/features/vendor_admin/vendor_dashboard_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final authController = AuthController(ApiClient())..restoreSession();
  runApp(SeniorCourseApp(auth: authController));
}

class SeniorCourseApp extends StatelessWidget {
  const SeniorCourseApp({
    required this.auth,
    super.key,
  });

  final AuthController auth;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '樂齡學堂',
      debugShowCheckedModeBanner: false,
      theme: SeniorTheme.build(),
      onGenerateRoute: (settings) {
        final name = settings.name ?? '/';

        if (name == '/admin' || name.startsWith('/admin/')) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => _AdminRouteGate(auth: auth),
          );
        }

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => _PublicRouteGate(auth: auth),
        );
      },
    );
  }
}

class _PublicRouteGate extends StatelessWidget {
  const _PublicRouteGate({required this.auth});

  final AuthController auth;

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
        // Logged-in admins land on the Admin Dashboard first unless they
        // explicitly switch to viewing the public user-facing UI.
        if (auth.isAuthenticated &&
            (auth.user?.isVendorAdmin ?? false) &&
            !auth.viewingPublicAsAdmin) {
          return VendorDashboardScreen(auth: auth);
        }
        return SeniorHomeShell(auth: auth);
      },
    );
  }
}

class _AdminRouteGate extends StatelessWidget {
  const _AdminRouteGate({required this.auth});

  final AuthController auth;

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
        if (auth.viewingPublicAsAdmin) {
          return SeniorHomeShell(auth: auth);
        }
        return VendorDashboardScreen(auth: auth);
      },
    );
  }
}
