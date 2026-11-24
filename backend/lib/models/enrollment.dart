import 'package:senior_course_backend/db/database.dart';
import 'package:senior_course_backend/models/course.dart';

class UserEnrollment {
  const UserEnrollment({
    required this.enrollmentId,
    required this.enrollmentStatus,
    required this.attendanceStatus,
    required this.enrolledAt,
    required this.course,
    this.cancelledAt,
    this.attendedAt,
  });

  factory UserEnrollment.fromJoinedRow(Map<String, String?> row) {
    return UserEnrollment(
      enrollmentId: row['enrollment_id'] ?? '',
      enrollmentStatus: row['enrollment_status'] ?? 'confirmed',
      attendanceStatus: row['attendance_status'] ?? 'pending',
      enrolledAt: parseUtcDateTime(row['enrolled_at']!),
      cancelledAt: row['cancelled_at'] != null
          ? parseUtcDateTime(row['cancelled_at']!)
          : null,
      attendedAt: row['attended_at'] != null
          ? parseUtcDateTime(row['attended_at']!)
          : null,
      course: Course.fromRow({
        ...row,
        'my_enrollment_status': row['enrollment_status'],
      }),
    );
  }

  final String enrollmentId;
  final String enrollmentStatus;
  final String attendanceStatus;
  final DateTime enrolledAt;
  final DateTime? cancelledAt;
  final DateTime? attendedAt;
  final Course course;

  Map<String, dynamic> toJson() => {
        'enrollmentId': enrollmentId,
        'status': enrollmentStatus,
        'attendanceStatus': attendanceStatus,
        'enrolledAt': enrolledAt.toIso8601String(),
        'cancelledAt': cancelledAt?.toIso8601String(),
        'attendedAt': attendedAt?.toIso8601String(),
        'course': course.toJson(),
      };
}

class RosterEntry {
  const RosterEntry({
    required this.enrollmentId,
    required this.userId,
    required this.displayName,
    required this.email,
    required this.status,
    required this.attendanceStatus,
    required this.enrolledAt,
    this.cancelledAt,
    this.attendedAt,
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
      status: row['enrollment_status'] ?? 'confirmed',
      attendanceStatus: row['attendance_status'] ?? 'pending',
      enrolledAt: parseUtcDateTime(row['enrolled_at']!),
      cancelledAt: row['cancelled_at'] != null
          ? parseUtcDateTime(row['cancelled_at']!)
          : null,
      attendedAt: row['attended_at'] != null
          ? parseUtcDateTime(row['attended_at']!)
          : null,
    );
  }

  final String enrollmentId;
  final String userId;
  final String displayName;
  final String email;
  final String? phoneNumber;
  final String? avatarUrl;
  final String status;
  final String attendanceStatus;
  final DateTime enrolledAt;
  final DateTime? cancelledAt;
  final DateTime? attendedAt;

  Map<String, dynamic> toJson() => {
        'enrollmentId': enrollmentId,
        'userId': userId,
        'displayName': displayName,
        'email': email,
        'phoneNumber': phoneNumber,
        'avatarUrl': avatarUrl,
        'status': status,
        'attendanceStatus': attendanceStatus,
        'enrolledAt': enrolledAt.toIso8601String(),
        'cancelledAt': cancelledAt?.toIso8601String(),
        'attendedAt': attendedAt?.toIso8601String(),
      };
}

class EnrollmentEvent {
  const EnrollmentEvent({
    required this.id,
    required this.enrollmentId,
    required this.userId,
    required this.displayName,
    required this.email,
    required this.action,
    required this.createdAt,
  });

  factory EnrollmentEvent.fromRow(Map<String, String?> row) {
    return EnrollmentEvent(
      id: row['id'] ?? '',
      enrollmentId: row['enrollment_id'] ?? '',
      userId: row['user_id'] ?? '',
      displayName: row['display_name'] ?? '',
      email: row['email'] ?? '',
      action: row['action'] ?? 'enrolled',
      createdAt: parseUtcDateTime(row['created_at']!),
    );
  }

  final String id;
  final String enrollmentId;
  final String userId;
  final String displayName;
  final String email;
  final String action;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'enrollmentId': enrollmentId,
        'userId': userId,
        'displayName': displayName,
        'email': email,
        'action': action,
        'createdAt': createdAt.toIso8601String(),
      };
}

class CourseRosterResponse {
  const CourseRosterResponse({
    required this.confirmedCount,
    required this.cancelledCount,
    required this.attendedCount,
    required this.limit,
    required this.offset,
    required this.entries,
    required this.events,
  });

  final int confirmedCount;
  final int cancelledCount;
  final int attendedCount;
  final int limit;
  final int offset;
  final List<RosterEntry> entries;
  final List<EnrollmentEvent> events;

  Map<String, dynamic> toJson() => {
        'confirmedCount': confirmedCount,
        'cancelledCount': cancelledCount,
        'attendedCount': attendedCount,
        'totalCount': confirmedCount + cancelledCount,
        'limit': limit,
        'offset': offset,
        'entries': entries.map((e) => e.toJson()).toList(),
        'events': events.map((e) => e.toJson()).toList(),
      };
}
