import 'package:senior_course_app/models/course.dart';

class UserEnrollment {
  const UserEnrollment({
    required this.enrollmentId,
    required this.status,
    required this.enrolledAt,
    required this.course,
  });

  factory UserEnrollment.fromJson(Map<String, dynamic> json) {
    return UserEnrollment(
      enrollmentId: json['enrollmentId'] as String? ?? '',
      status: json['status'] as String? ?? 'confirmed',
      enrolledAt: DateTime.parse(json['enrolledAt'] as String).toUtc(),
      course: Course.fromJson(json['course'] as Map<String, dynamic>),
    );
  }

  final String enrollmentId;
  final String status;
  final DateTime enrolledAt;
  final Course course;
}

class RosterEntry {
  const RosterEntry({
    required this.enrollmentId,
    required this.userId,
    required this.displayName,
    required this.email,
    required this.enrolledAt,
    this.phoneNumber,
    this.avatarUrl,
  });

  factory RosterEntry.fromJson(Map<String, dynamic> json) {
    return RosterEntry(
      enrollmentId: json['enrollmentId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phoneNumber: json['phoneNumber'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      enrolledAt: DateTime.parse(json['enrolledAt'] as String).toUtc(),
    );
  }

  final String enrollmentId;
  final String userId;
  final String displayName;
  final String email;
  final String? phoneNumber;
  final String? avatarUrl;
  final DateTime enrolledAt;
}
