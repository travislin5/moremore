import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senior_course_app/core/api/api_client.dart';
import 'package:senior_course_app/core/auth/auth_controller.dart';
import 'package:senior_course_app/core/theme/senior_theme.dart';
import 'package:senior_course_app/features/senior_catalog/senior_home_shell.dart';
import 'package:senior_course_app/main.dart';
import 'package:senior_course_app/models/course.dart';
import 'package:senior_course_app/models/enrollment.dart';
import 'package:senior_course_app/models/user.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient();

  String? activeToken;
  Completer<List<UserEnrollment>>? pendingEnrollmentsCompleter;
  Completer<List<Course>>? pendingCoursesCompleter;

  static final _baseCourse = Course(
    id: 'course-1',
    title: '樂齡養生太極',
    description: '輕鬆學習太極拳',
    category: '運動保健',
    instructorName: '李教練',
    locationOrLink: '陽光公園',
    isOnline: false,
    startTime: DateTime.utc(2026, 12, 20, 2, 0),
    endTime: DateTime.utc(2026, 12, 20, 4, 0),
    scheduleType: 'single',
    recurrenceDays: const [],
    totalSessions: 1,
    capacity: 20,
    enrolledCount: 1,
    priceTwd: 0,
    status: 'published',
  );

  static final _enrolledCourse = Course(
    id: _baseCourse.id,
    title: _baseCourse.title,
    description: _baseCourse.description,
    category: _baseCourse.category,
    instructorName: _baseCourse.instructorName,
    locationOrLink: _baseCourse.locationOrLink,
    isOnline: _baseCourse.isOnline,
    startTime: _baseCourse.startTime,
    endTime: _baseCourse.endTime,
    scheduleType: _baseCourse.scheduleType,
    recurrenceDays: _baseCourse.recurrenceDays,
    totalSessions: _baseCourse.totalSessions,
    capacity: _baseCourse.capacity,
    enrolledCount: _baseCourse.enrolledCount,
    priceTwd: _baseCourse.priceTwd,
    status: _baseCourse.status,
    myEnrollmentStatus: 'confirmed',
  );

  static final _userAEnrollment = UserEnrollment(
    enrollmentId: 'enroll-a-1',
    status: 'confirmed',
    attendanceStatus: 'pending',
    enrolledAt: DateTime.utc(2026, 11, 20),
    course: _enrolledCourse,
  );

  @override
  void setToken(String? token) {
    activeToken = token;
    super.setToken(token);
  }

  @override
  Future<AuthResponse> devLogin({required String role, String? email}) async {
    if (email == 'user.a@test.local') {
      return const AuthResponse(
        token: 'token-user-a',
        user: AppUser(
          id: 'user-a',
          email: 'user.a@test.local',
          displayName: '舊學員A',
          role: 'user',
        ),
      );
    }
    return const AuthResponse(
      token: 'token-user-b',
      user: AppUser(
        id: 'user-b',
        email: 'user.b@test.local',
        displayName: '新學員B',
        role: 'user',
      ),
    );
  }

  @override
  Future<List<Course>> fetchCourses({
    String? category,
    bool includeAll = false,
  }) async {
    if (pendingCoursesCompleter != null) {
      return pendingCoursesCompleter!.future;
    }
    if (activeToken == 'token-user-a') {
      return [_enrolledCourse];
    }
    return [_baseCourse];
  }

  @override
  Future<List<UserEnrollment>> fetchMyEnrollments() async {
    if (pendingEnrollmentsCompleter != null) {
      return pendingEnrollmentsCompleter!.future;
    }
    if (activeToken == 'token-user-a') {
      return [_userAEnrollment];
    }
    return const [];
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('SeniorCourseApp builds without crashing',
      (WidgetTester tester) async {
    final auth = AuthController(ApiClient());
    await tester.pumpWidget(SeniorCourseApp(auth: auth));
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets(
      'switching to a newly signed-up user never shows previous user enrollments or stale in-flight responses',
      (WidgetTester tester) async {
    final fakeApi = _FakeApiClient();
    final auth = AuthController(fakeApi);
    await auth.devLogin(role: 'user', email: 'user.a@test.local');

    await tester.pumpWidget(
      MaterialApp(
        home: SeniorHomeShell(
          auth: auth,
          fontScale: FontScaleController(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // User A sees their enrolled course badge on Catalog.
    expect(find.text('您已報名這堂課'), findsOneWidget);

    // Switch to "我的課" tab and verify User A's enrolled course appears.
    await tester.tap(find.text('我的課'));
    await tester.pumpAndSettle();
    expect(find.text('即將上課 (1)'), findsOneWidget);
    expect(find.text('已報名・請準時出席'), findsOneWidget);

    // Trigger a slow in-flight User A request (simulating tab refresh right before logout).
    final staleUserAEnrollments = Completer<List<UserEnrollment>>();
    final staleUserACourses = Completer<List<Course>>();
    fakeApi.pendingEnrollmentsCompleter = staleUserAEnrollments;
    fakeApi.pendingCoursesCompleter = staleUserACourses;

    await tester.tap(find.text('我的課'));
    await tester.pump();

    // User A logs out while those requests are still in-flight.
    fakeApi.pendingEnrollmentsCompleter = null;
    fakeApi.pendingCoursesCompleter = null;
    await auth.logout();
    await tester.pump();

    // Now the stale in-flight responses from User A arrive late!
    staleUserAEnrollments.complete([_FakeApiClient._userAEnrollment]);
    staleUserACourses.complete([_FakeApiClient._enrolledCourse]);
    await tester.pumpAndSettle();

    // Brand-new User B signs up and logs in; pause User B's fetch to verify
    // zero flash of User A's courses even while User B's data is still loading.
    final userBEnrollments = Completer<List<UserEnrollment>>();
    final userBCourses = Completer<List<Course>>();
    fakeApi.pendingEnrollmentsCompleter = userBEnrollments;
    fakeApi.pendingCoursesCompleter = userBCourses;

    await auth.devLogin(role: 'user', email: 'user.b@test.local');
    await tester.pump();

    // While loading for User B, User A's course must NOT be visible.
    expect(find.text('已報名・請準時出席'), findsNothing);
    expect(find.text('即將上課 (1)'), findsNothing);
    expect(find.text('您已報名這堂課'), findsNothing);

    // Complete User B's empty enrollment & clean catalog fetches.
    userBEnrollments.complete(const []);
    userBCourses.complete([_FakeApiClient._baseCourse]);
    await tester.pumpAndSettle();

    expect(find.text('即將上課 (0)'), findsOneWidget);
    expect(find.text('目前沒有即將上課的課程'), findsOneWidget);

    await tester.tap(find.text('找課程'));
    await tester.pumpAndSettle();
    expect(find.text('您已報名這堂課'), findsNothing);
  });
}
