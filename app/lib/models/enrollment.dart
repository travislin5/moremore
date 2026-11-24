import 'package:senior_course_app/models/course.dart';

class UserEnrollment {
  const UserEnrollment({
    required this.enrollmentId,
    required this.status,
    required this.enrolledAt,
    required this.course,
    this.cancelledAt,
  });

  factory UserEnrollment.fromJson(Map<String, dynamic> json) {
    return UserEnrollment(
      enrollmentId: json['enrollmentId'] as String? ?? '',
      status: json['status'] as String? ?? 'confirmed',
      enrolledAt: DateTime.parse(json['enrolledAt'] as String).toUtc(),
      cancelledAt: json['cancelledAt'] != null
          ? DateTime.parse(json['cancelledAt'] as String).toUtc()
          : null,
      course: Course.fromJson(json['course'] as Map<String, dynamic>),
    );
  }

  final String enrollmentId;
  final String status;
  final DateTime enrolledAt;
  final DateTime? cancelledAt;
  final Course course;
}

class RosterEntry {
  const RosterEntry({
    required this.enrollmentId,
    required this.userId,
    required this.displayName,
    required this.email,
    required this.status,
    required this.enrolledAt,
    this.cancelledAt,
    this.phoneNumber,
    this.avatarUrl,
  });

  factory RosterEntry.fromJson(Map<String, dynamic> json) {
    return RosterEntry(
      enrollmentId: json['enrollmentId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      status: json['status'] as String? ?? 'confirmed',
      phoneNumber: json['phoneNumber'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      enrolledAt: DateTime.parse(json['enrolledAt'] as String).toUtc(),
      cancelledAt: json['cancelledAt'] != null
          ? DateTime.parse(json['cancelledAt'] as String).toUtc()
          : null,
    );
  }

  final String enrollmentId;
  final String userId;
  final String displayName;
  final String email;
  final String status;
  final String? phoneNumber;
  final String? avatarUrl;
  final DateTime enrolledAt;
  final DateTime? cancelledAt;

  bool get isConfirmed => status == 'confirmed';
  bool get isCancelled => status == 'cancelled';
}

class EnrollmentEventItem {
  const EnrollmentEventItem({
    required this.id,
    required this.enrollmentId,
    required this.userId,
    required this.displayName,
    required this.email,
    required this.action,
    required this.createdAt,
  });

  factory EnrollmentEventItem.fromJson(Map<String, dynamic> json) {
    return EnrollmentEventItem(
      id: json['id'] as String? ?? '',
      enrollmentId: json['enrollmentId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      action: json['action'] as String? ?? 'enrolled',
      createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    );
  }

  final String id;
  final String enrollmentId;
  final String userId;
  final String displayName;
  final String email;
  final String action;
  final DateTime createdAt;
}

class CourseRoster {
  const CourseRoster({
    required this.confirmedCount,
    required this.cancelledCount,
    required this.entries,
    required this.events,
  });

  factory CourseRoster.fromJson(Map<String, dynamic> json) {
    final entriesList = (json['entries'] as List<dynamic>? ?? [])
        .map((e) => RosterEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    final eventsList = (json['events'] as List<dynamic>? ?? [])
        .map((e) => EnrollmentEventItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return CourseRoster(
      confirmedCount: (json['confirmedCount'] as num?)?.toInt() ?? 0,
      cancelledCount: (json['cancelledCount'] as num?)?.toInt() ?? 0,
      entries: entriesList,
      events: eventsList,
    );
  }

  final int confirmedCount;
  final int cancelledCount;
  final List<RosterEntry> entries;
  final List<EnrollmentEventItem> events;

  int get totalCount => confirmedCount + cancelledCount;
}
