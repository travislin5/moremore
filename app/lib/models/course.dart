class CourseHistoryEvent {
  const CourseHistoryEvent({
    required this.id,
    required this.action,
    required this.revisionNumber,
    required this.createdAt,
    this.notes,
    this.changes,
    this.actorName,
    this.actorEmail,
  });

  factory CourseHistoryEvent.fromJson(Map<String, dynamic> json) {
    final rawChanges = json['changes'];
    return CourseHistoryEvent(
      id: json['id'] as String? ?? '',
      action: json['action'] as String? ?? 'edited',
      revisionNumber: (json['revisionNumber'] as num?)?.toInt() ?? 1,
      notes: json['notes'] as String?,
      changes: rawChanges is Map<String, dynamic> ? rawChanges : null,
      actorName: json['actorName'] as String?,
      actorEmail: json['actorEmail'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    );
  }

  final String id;
  final String action;
  final int revisionNumber;
  final String? notes;
  final Map<String, dynamic>? changes;
  final String? actorName;
  final String? actorEmail;
  final DateTime createdAt;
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

  factory CourseSession.fromJson(Map<String, dynamic> json) {
    return CourseSession(
      id: json['id'] as String? ?? '',
      sessionNumber: (json['sessionNumber'] as num?)?.toInt() ?? 1,
      startTime: DateTime.parse(json['startTime'] as String).toUtc(),
      endTime: DateTime.parse(json['endTime'] as String).toUtc(),
      status: json['status'] as String? ?? 'scheduled',
      note: json['note'] as String?,
    );
  }

  final String id;
  final int sessionNumber;
  final DateTime startTime;
  final DateTime endTime;
  final String status;
  final String? note;

  bool get isCancelled => status == 'cancelled';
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
    this.myEnrollmentStatus,
    this.sessions = const [],
  });

  factory Course.fromJson(Map<String, dynamic> json) {
    final rawDays = json['recurrenceDays'] as List<dynamic>? ?? const [];
    final days = rawDays
        .map((e) => (e as num?)?.toInt())
        .whereType<int>()
        .where((d) => d >= 1 && d <= 7)
        .toList()
      ..sort();

    final rawSessions = json['sessions'] as List<dynamic>? ?? const [];
    final sessions = rawSessions
        .map((e) => CourseSession.fromJson(e as Map<String, dynamic>))
        .toList();

    return Course(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      category: json['category'] as String? ?? '生活保健',
      instructorName: json['instructorName'] as String? ?? '',
      coverImageUrl: json['coverImageUrl'] as String?,
      locationOrLink: json['locationOrLink'] as String? ?? '',
      isOnline: json['isOnline'] as bool? ?? false,
      startTime: DateTime.parse(json['startTime'] as String).toUtc(),
      endTime: DateTime.parse(json['endTime'] as String).toUtc(),
      scheduleType: json['scheduleType'] as String? ?? 'single',
      recurrenceDays: days,
      seriesEndDate: json['seriesEndDate'] as String?,
      totalSessions: (json['totalSessions'] as num?)?.toInt() ?? 1,
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      enrolledCount: (json['enrolledCount'] as num?)?.toInt() ?? 0,
      priceTwd: (json['priceTwd'] as num?)?.toInt() ?? 0,
      isFeatured: json['isFeatured'] as bool? ?? false,
      status: json['status'] as String? ?? 'pending_review',
      revisionNumber: (json['revisionNumber'] as num?)?.toInt() ?? 1,
      reviewNotes: json['reviewNotes'] as String?,
      createdBy: json['createdBy'] as String?,
      verifiedBy: json['verifiedBy'] as String?,
      verifiedAt: json['verifiedAt'] != null
          ? DateTime.parse(json['verifiedAt'] as String).toUtc()
          : null,
      myEnrollmentStatus: json['myEnrollmentStatus'] as String?,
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
  final List<int> recurrenceDays; // 1=Mon..7=Sun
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
  final String? myEnrollmentStatus;
  final List<CourseSession> sessions;

  bool get isRecurring => scheduleType == 'recurring';
  int get remainingSeats => (capacity - enrolledCount).clamp(0, capacity);
  bool get isFree => priceTwd <= 0;
  String get priceLabel => isFree ? '免費' : 'NT\$ $priceTwd';
  bool get isEnrolled => myEnrollmentStatus == 'confirmed';
  bool get isFull => remainingSeats <= 0;
  bool get isCancelled => status == 'cancelled';
  bool get isPublished => status == 'published';
  bool get isPendingReview => status == 'pending_review';
  bool get isNeedsRevision => status == 'needs_revision';
  bool get isRejected => status == 'rejected';
  bool get isDraft => status == 'draft';

  DateTime get effectiveEndTimeUtc {
    if (isRecurring && seriesEndDate != null && seriesEndDate!.isNotEmpty) {
      final parsed = DateTime.tryParse('${seriesEndDate!}T23:59:59Z');
      if (parsed != null) return parsed.toUtc();
    }
    return endTime;
  }
}
