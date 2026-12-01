import 'dart:convert';

import 'package:senior_course_backend/db/database.dart';

class CourseHistoryEvent {
  const CourseHistoryEvent({
    required this.id,
    required this.decision,
    required this.revisionNumber,
    required this.createdAt,
    this.notes,
    this.changes,
    this.actorName,
    this.actorEmail,
  });

  factory CourseHistoryEvent.fromRow(Map<String, String?> row) {
    Map<String, dynamic>? parsedChanges;
    final rawChanges = row['changes_json'];
    if (rawChanges != null && rawChanges.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawChanges);
        if (decoded is Map<String, dynamic>) {
          parsedChanges = decoded;
        }
      } catch (_) {}
    }

    return CourseHistoryEvent(
      id: row['id'] ?? '',
      decision: row['decision'] ?? 'edited',
      revisionNumber: int.tryParse(row['revision_number'] ?? '1') ?? 1,
      notes: row['notes'],
      changes: parsedChanges,
      actorName: row['actor_name'],
      actorEmail: row['actor_email'],
      createdAt: parseUtcDateTime(row['created_at']!),
    );
  }

  final String id;
  final String decision;
  final int revisionNumber;
  final String? notes;
  final Map<String, dynamic>? changes;
  final String? actorName;
  final String? actorEmail;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'action': decision,
        'revisionNumber': revisionNumber,
        'notes': notes,
        'changes': changes,
        'actorName': actorName,
        'actorEmail': actorEmail,
        'createdAt': createdAt.toIso8601String(),
      };
}

class CourseSession {
  const CourseSession({
    required this.id,
    required this.sessionNumber,
    required this.startTime,
    required this.endTime,
    required this.status,
    this.note,
  });

  factory CourseSession.fromRow(Map<String, String?> row) {
    return CourseSession(
      id: row['id'] ?? '',
      sessionNumber: int.tryParse(row['session_number'] ?? '1') ?? 1,
      startTime: parseUtcDateTime(row['start_time']!),
      endTime: parseUtcDateTime(row['end_time']!),
      status: row['status'] ?? 'scheduled',
      note: row['note'],
    );
  }

  final String id;
  final int sessionNumber;
  final DateTime startTime;
  final DateTime endTime;
  final String status;
  final String? note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'sessionNumber': sessionNumber,
        'startTime': startTime.toIso8601String(),
        'endTime': endTime.toIso8601String(),
        'status': status,
        if (note != null && note!.isNotEmpty) 'note': note,
      };
}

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
    required this.scheduleType,
    required this.recurrenceDays,
    required this.totalSessions,
    required this.capacity,
    required this.enrolledCount,
    required this.priceTwd,
    required this.status,
    this.isFeatured = false,
    this.revisionNumber = 1,
    this.seriesEndDate,
    this.reviewNotes,
    this.coverImageUrl,
    this.createdBy,
    this.verifiedBy,
    this.verifiedAt,
    this.createdAt,
    this.myEnrollmentStatus,
    this.sessions = const [],
  });

  factory Course.fromRow(
    Map<String, String?> row, {
    List<CourseSession> sessions = const [],
  }) {
    final rawDays = row['recurrence_days'] ?? '';
    final parsedDays = rawDays
        .split(',')
        .map((s) => int.tryParse(s.trim()))
        .whereType<int>()
        .where((d) => d >= 1 && d <= 7)
        .toList()
      ..sort();

    final rawEndDate = row['series_end_date'];
    final normalizedEndDate = (rawEndDate != null && rawEndDate.trim().isNotEmpty)
        ? rawEndDate.trim().split(' ').first.split('T').first
        : null;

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
      scheduleType: row['schedule_type'] ?? 'single',
      recurrenceDays: parsedDays,
      seriesEndDate: normalizedEndDate,
      totalSessions: int.tryParse(row['total_sessions'] ?? '1') ?? 1,
      capacity: int.tryParse(row['capacity'] ?? '0') ?? 0,
      enrolledCount: int.tryParse(row['enrolled_count'] ?? '0') ?? 0,
      priceTwd: int.tryParse(row['price_twd'] ?? '0') ?? 0,
      isFeatured: parseMySqlBool(row['is_featured']),
      status: row['status'] ?? 'pending_review',
      revisionNumber: int.tryParse(row['revision_number'] ?? '1') ?? 1,
      reviewNotes: row['review_notes'],
      createdBy: row['created_by'],
      verifiedBy: row['verified_by'],
      verifiedAt: row['verified_at'] != null
          ? parseUtcDateTime(row['verified_at']!)
          : null,
      createdAt: row['created_at'] != null
          ? parseUtcDateTime(row['created_at']!)
          : null,
      myEnrollmentStatus: row['my_enrollment_status'],
      sessions: sessions,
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
  final String scheduleType; // single | recurring
  final List<int> recurrenceDays; // ISO weekdays 1=Mon..7=Sun
  final String? seriesEndDate; // YYYY-MM-DD
  final int totalSessions;
  final int capacity;
  final int enrolledCount;
  final int priceTwd;
  final bool isFeatured;
  final String status;
  final int revisionNumber;
  final String? reviewNotes;
  final String? createdBy;
  final String? verifiedBy;
  final DateTime? verifiedAt;
  final DateTime? createdAt;
  final String? myEnrollmentStatus;
  final List<CourseSession> sessions;

  bool get isRecurring => scheduleType == 'recurring';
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
        'scheduleType': scheduleType,
        'recurrenceDays': recurrenceDays,
        'seriesEndDate': seriesEndDate,
        'totalSessions': totalSessions,
        'capacity': capacity,
        'enrolledCount': enrolledCount,
        'remainingSeats': remainingSeats,
        'priceTwd': priceTwd,
        'isFeatured': isFeatured,
        'status': status,
        'revisionNumber': revisionNumber,
        'reviewNotes': reviewNotes,
        'createdBy': createdBy,
        'verifiedBy': verifiedBy,
        'verifiedAt': verifiedAt?.toIso8601String(),
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
        'myEnrollmentStatus': myEnrollmentStatus,
        if (sessions.isNotEmpty)
          'sessions': sessions.map((s) => s.toJson()).toList(),
      };
}
