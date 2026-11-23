import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senior_course_app/core/api/api_client.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/main.dart';

void main() {
  testWidgets('SeniorCourseApp builds without crashing',
      (WidgetTester tester) async {
    final auth = AuthController(ApiClient());
    await tester.pumpWidget(SeniorCourseApp(auth: auth));
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
