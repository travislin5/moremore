import 'package:flutter/foundation.dart';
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
      home: ListenableBuilder(
        listenable: auth,
        builder: (context, _) {
          if (!auth.isInitialized) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          if (!auth.isAuthenticated) {
            return LoginScreen(auth: auth);
          }

          final user = auth.user!;
          // Adaptive entrypoint:
          // - Web defaults to Vendor Admin (if vendor_admin) with Senior preview toggle
          // - Mobile defaults to Senior Learner experience
          if (kIsWeb && user.isVendorAdmin && !auth.isSeniorPreviewOnWeb) {
            return VendorDashboardScreen(auth: auth);
          }

          return SeniorHomeShell(auth: auth);
        },
      ),
    );
  }
}
