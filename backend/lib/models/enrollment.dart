import 'package:senior_course_backend/db/database.dart';
import 'package:senior_course_backend/models/course.dart';

class UserEnrollment {
  const UserEnrollment({
    required this.enrollmentId,
    required this.enrollmentStatus,
    required this.enrolledAt,
    required this.course,
  });

  factory UserEnrollment.fromJoinedRow(Map<String, String?> row) {
    return UserEnrollment(
      enrollmentId: row['enrollment_id'] ?? '',
      enrollmentStatus: row['enrollment_status'] ?? 'confirmed',
      enrolledAt: parseUtcDateTime(row['enrolled_at']!),
      course: Course.fromRow({
        ...row,
        'my_enrollment_status': row['enrollment_status'],
      }),
    );
  }

  final String enrollmentId;
  final String enrollmentStatus;
  final DateTime enrolledAt;
  final Course course;

  Map<String, dynamic> toJson() => {
        'enrollmentId': enrollmentId,
        'status': enrollmentStatus,
        'enrolledAt': enrolledAt.toIso8601String(),
        'course': course.toJson(),
      };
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

  factory RosterEntry.fromRow(Map<String, String?> row) {
    return RosterEntry(
      enrollmentId: row['enrollment_id'] ?? '',
      userId: row['user_id'] ?? '',
      displayName: row['display_name'] ?? '',
      email: row['email'] ?? '',
      phoneNumber: row['phone_number'],
      avatarUrl: row['avatar_url'],
      enrolledAt: parseUtcDateTime(row['enrolled_at']!),
    );
  }

  final String enrollmentId;
  final String userId;
  final String displayName;
  final String email;
  final String? phoneNumber;
  final String? avatarUrl;
  final DateTime enrolledAt;

  Map<String, dynamic> toJson() => {
        'enrollmentId': enrollmentId,
        'userId': userId,
        'displayName': displayName,
        'email': email,
        'phoneNumber': phoneNumber,
        'avatarUrl': avatarUrl,
        'enrolledAt': enrolledAt.toIso8601String(),
      };
}
