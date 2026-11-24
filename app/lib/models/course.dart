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
    this.reviewNotes,
    this.coverImageUrl,
    this.createdBy,
    this.verifiedBy,
    this.verifiedAt,
    this.myEnrollmentStatus,
  });

  factory Course.fromJson(Map<String, dynamic> json) {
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
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      enrolledCount: (json['enrolledCount'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'pending_review',
      reviewNotes: json['reviewNotes'] as String?,
      createdBy: json['createdBy'] as String?,
      verifiedBy: json['verifiedBy'] as String?,
      verifiedAt: json['verifiedAt'] != null
          ? DateTime.parse(json['verifiedAt'] as String).toUtc()
          : null,
      myEnrollmentStatus: json['myEnrollmentStatus'] as String?,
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
  final String? reviewNotes;
  final String? createdBy;
  final String? verifiedBy;
  final DateTime? verifiedAt;
  final String? myEnrollmentStatus;

  int get remainingSeats => (capacity - enrolledCount).clamp(0, capacity);
  bool get isEnrolled => myEnrollmentStatus == 'confirmed';
  bool get isFull => remainingSeats <= 0;
  bool get isCancelled => status == 'cancelled';
  bool get isPublished => status == 'published';
  bool get isPendingReview => status == 'pending_review';
  bool get isNeedsRevision => status == 'needs_revision';
  bool get isRejected => status == 'rejected';
  bool get isDraft => status == 'draft';
}
