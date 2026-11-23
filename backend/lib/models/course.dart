import 'package:senior_course_backend/db/database.dart';

class Course {
  const Course({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.instructorName,
    required this.locationOrLink,
    required this.isOnline,
    required this.startTime,
    required this.endTime,
    required this.capacity,
    required this.enrolledCount,
    required this.status,
    this.coverImageUrl,
    this.myEnrollmentStatus,
  });

  factory Course.fromRow(Map<String, String?> row) {
    return Course(
      id: row['id'] ?? '',
      title: row['title'] ?? '',
      description: row['description'] ?? '',
      category: row['category'] ?? '生活保健',
      instructorName: row['instructor_name'] ?? '',
      coverImageUrl: row['cover_image_url'],
      locationOrLink: row['location_or_link'] ?? '',
      isOnline: parseMySqlBool(row['is_online']),
      startTime: parseUtcDateTime(row['start_time']!),
      endTime: parseUtcDateTime(row['end_time']!),
      capacity: int.tryParse(row['capacity'] ?? '0') ?? 0,
      enrolledCount: int.tryParse(row['enrolled_count'] ?? '0') ?? 0,
      status: row['status'] ?? 'published',
      myEnrollmentStatus: row['my_enrollment_status'],
    );
  }

  final String id;
  final String title;
  final String description;
  final String category;
  final String instructorName;
  final String? coverImageUrl;
  final String locationOrLink;
  final bool isOnline;
  final DateTime startTime;
  final DateTime endTime;
  final int capacity;
  final int enrolledCount;
  final String status;
  final String? myEnrollmentStatus;

  int get remainingSeats => (capacity - enrolledCount).clamp(0, capacity);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'category': category,
        'instructorName': instructorName,
        'coverImageUrl': coverImageUrl,
        'locationOrLink': locationOrLink,
        'isOnline': isOnline,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'capacity': capacity,
        'enrolledCount': enrolledCount,
        'remainingSeats': remainingSeats,
        'status': status,
        'myEnrollmentStatus': myEnrollmentStatus,
      };
}
