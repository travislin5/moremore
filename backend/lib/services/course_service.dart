import 'dart:io';

import 'package:senior_course_backend/db/database.dart';
import 'package:senior_course_backend/models/course.dart';
import 'package:senior_course_backend/models/enrollment.dart';
import 'package:senior_course_backend/utils/http_helpers.dart';
import 'package:uuid/uuid.dart';

class CourseService {
  CourseService(this._db);

  final Database _db;
  final _uuid = const Uuid();

  Future<List<Course>> listCourses({
    String? category,
    String? userId,
    bool includeAll = false,
  }) async {
    final whereClauses = <String>[];
    final params = <String, dynamic>{};

    if (!includeAll) {
      whereClauses.add("c.status = 'published'");
      whereClauses.add('c.end_time > UTC_TIMESTAMP()');
    }
    if (category != null && category.trim().isNotEmpty && category != '全部') {
      whereClauses.add('c.category = :category');
      params['category'] = category.trim();
    }

    final whereSql =
        whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';

    String selectEnrollment = 'NULL AS my_enrollment_status';
    String joinEnrollment = '';
    if (userId != null && userId.isNotEmpty) {
      selectEnrollment = 'e.status AS my_enrollment_status';
      joinEnrollment =
          'LEFT JOIN enrollments e ON e.course_id = c.id AND e.user_id = :userId';
      params['userId'] = userId;
    }

    final result = await _db.execute(
      '''
      SELECT c.*, $selectEnrollment
      FROM courses c
      $joinEnrollment
      $whereSql
      ORDER BY c.start_time ASC
      ''',
      params,
    );

    return result.rows.map((r) => Course.fromRow(r.assoc())).toList();
  }

  Future<Course> getCourseById(String courseId, {String? userId}) async {
    final params = <String, dynamic>{'id': courseId};
    String selectEnrollment = 'NULL AS my_enrollment_status';
    String joinEnrollment = '';
    if (userId != null && userId.isNotEmpty) {
      selectEnrollment = 'e.status AS my_enrollment_status';
      joinEnrollment =
          'LEFT JOIN enrollments e ON e.course_id = c.id AND e.user_id = :userId';
      params['userId'] = userId;
    }

    final result = await _db.execute(
      '''
      SELECT c.*, $selectEnrollment
      FROM courses c
      $joinEnrollment
      WHERE c.id = :id
      LIMIT 1
      ''',
      params,
    );

    if (result.rows.isEmpty) {
      throw const ApiException(HttpStatus.notFound, '找不到此課程。');
    }
    return Course.fromRow(result.rows.first.assoc());
  }

  Future<Course> createCourse(
    Map<String, dynamic> body, {
    required String createdBy,
  }) async {
    final validated = _validateCoursePayload(body, isCreate: true);
    final id = _uuid.v4();

    // Newly uploaded courses start in pending_review (or draft) until verified.
    final rawStatus = validated['status'] as String;
    final initialStatus = rawStatus == 'draft' ? 'draft' : 'pending_review';

    await _db.execute(
      '''
      INSERT INTO courses (
        id, title, description, category, instructor_name, cover_image_url,
        location_or_link, is_online, start_time, end_time, capacity, status,
        created_by
      ) VALUES (
        :id, :title, :description, :category, :instructorName, :coverImageUrl,
        :locationOrLink, :isOnline, :startTime, :endTime, :capacity, :status,
        :createdBy
      )
      ''',
      {
        'id': id,
        ...validated,
        'status': initialStatus,
        'createdBy': createdBy,
      },
    );

    return getCourseById(id);
  }

  /// Reviews a course with 3 decisions:
  /// - `approved` -> sets status = `published` (visible on user frontend)
  /// - `needs_revision` -> requires notes explaining what needs modifying
  /// - `rejected` -> requires notes explaining rejection reason
  Future<Course> reviewCourse(
    String courseId, {
    required String reviewerId,
    required String decision,
    String? notes,
  }) async {
    if (!const ['approved', 'needs_revision', 'rejected'].contains(decision)) {
      throw const ApiException(
        HttpStatus.badRequest,
        'decision 必須為 "approved"、"needs_revision" 或 "rejected"。',
      );
    }

    final trimmedNotes = notes?.trim() ?? '';
    if ((decision == 'needs_revision' || decision == 'rejected') &&
        trimmedNotes.isEmpty) {
      throw ApiException(
        HttpStatus.badRequest,
        decision == 'needs_revision'
            ? '選擇「需修改」時，請填寫修改建議說明。'
            : '選擇「退件拒絕」時，請填寫退件原因。',
      );
    }

    final existing = await getCourseById(courseId);
    if (existing.status == 'cancelled') {
      throw const ApiException(
        HttpStatus.conflict,
        '已取消的課程無法審核，請先調整狀態。',
      );
    }

    final nextStatus = switch (decision) {
      'approved' => 'published',
      'needs_revision' => 'needs_revision',
      _ => 'rejected',
    };

    await _db.transactional((conn) async {
      await conn.execute(
        '''
        UPDATE courses
        SET status = :status,
            review_notes = :reviewNotes,
            verified_by = :reviewerId,
            verified_at = UTC_TIMESTAMP()
        WHERE id = :id
        ''',
        {
          'id': courseId,
          'status': nextStatus,
          'reviewNotes': trimmedNotes.isEmpty ? null : trimmedNotes,
          'reviewerId': reviewerId,
        },
      );

      await conn.execute(
        '''
        INSERT INTO course_review_events (
          id, course_id, decision, notes, reviewer_id
        ) VALUES (
          :id, :courseId, :decision, :notes, :reviewerId
        )
        ''',
        {
          'id': _uuid.v4(),
          'courseId': courseId,
          'decision': decision,
          'notes': trimmedNotes.isEmpty ? null : trimmedNotes,
          'reviewerId': reviewerId,
        },
      );
    });

    return getCourseById(courseId);
  }

  /// Backward-compatible helper that approves & publishes a course.
  Future<Course> verifyCourse(
    String courseId, {
    required String verifiedBy,
    String? notes,
  }) {
    return reviewCourse(
      courseId,
      reviewerId: verifiedBy,
      decision: 'approved',
      notes: notes,
    );
  }

  Future<Course> updateCourse(String courseId, Map<String, dynamic> body) async {
    final existing = await getCourseById(courseId);
    final validated = _validateCoursePayload(body, existing: existing);

    final newCapacity = validated['capacity'] as int;
    if (newCapacity < existing.enrolledCount) {
      throw ApiException(
        HttpStatus.conflict,
        '名額上限不可小於目前已報名人數（${existing.enrolledCount} 人）。',
      );
    }

    await _db.execute(
      '''
      UPDATE courses
      SET title = :title,
          description = :description,
          category = :category,
          instructor_name = :instructorName,
          cover_image_url = :coverImageUrl,
          location_or_link = :locationOrLink,
          is_online = :isOnline,
          start_time = :startTime,
          end_time = :endTime,
          capacity = :capacity,
          status = :status
      WHERE id = :id
      ''',
      {
        'id': courseId,
        ...validated,
      },
    );

    return getCourseById(courseId);
  }

  /// Soft-cancels a course so enrolled seniors still see it marked cancelled.
  Future<Course> cancelCourse(String courseId) async {
    await getCourseById(courseId);
    await _db.execute(
      "UPDATE courses SET status = 'cancelled' WHERE id = :id",
      {'id': courseId},
    );
    return getCourseById(courseId);
  }

  /// Transactionally enrolls a user in a course using `SELECT ... FOR UPDATE`.
  /// Safely supports re-enrollment after a prior cancellation.
  Future<Course> enroll({
    required String courseId,
    required String userId,
  }) async {
    await _db.transactional((conn) async {
      final courseRes = await conn.execute(
        '''
        SELECT id, capacity, enrolled_count, status, end_time
        FROM courses
        WHERE id = :courseId
        FOR UPDATE
        ''',
        {'courseId': courseId},
      );

      if (courseRes.rows.isEmpty) {
        throw const ApiException(HttpStatus.notFound, '找不到此課程。');
      }

      final courseRow = courseRes.rows.first.assoc();
      final status = courseRow['status'] ?? 'cancelled';
      final capacity = int.parse(courseRow['capacity'] ?? '0');
      final enrolledCount = int.parse(courseRow['enrolled_count'] ?? '0');
      final endTime = parseUtcDateTime(courseRow['end_time']!);

      if (status != 'published') {
        throw const ApiException(HttpStatus.conflict, '此課程目前未開放報名。');
      }
      if (!endTime.isAfter(DateTime.now().toUtc())) {
        throw const ApiException(HttpStatus.conflict, '此課程已結束，無法報名。');
      }

      final existingEnroll = await conn.execute(
        '''
        SELECT id, status
        FROM enrollments
        WHERE user_id = :userId AND course_id = :courseId
        FOR UPDATE
        ''',
        {'userId': userId, 'courseId': courseId},
      );

      late final String enrollmentId;
      late final String eventAction;

      if (existingEnroll.rows.isNotEmpty) {
        final enrollRow = existingEnroll.rows.first.assoc();
        if (enrollRow['status'] == 'confirmed') {
          throw const ApiException(HttpStatus.conflict, '您已經報名過這堂課程囉！');
        }
        if (enrolledCount >= capacity) {
          throw const ApiException(HttpStatus.conflict, '很抱歉，此課程名額已滿。');
        }
        enrollmentId = enrollRow['id']!;
        eventAction = 're_enrolled';
        await conn.execute(
          '''
          UPDATE enrollments
          SET status = 'confirmed',
              attendance_status = 'pending',
              enrolled_at = CURRENT_TIMESTAMP,
              cancelled_at = NULL,
              attended_at = NULL,
              checked_in_by = NULL
          WHERE id = :id
          ''',
          {'id': enrollmentId},
        );
      } else {
        if (enrolledCount >= capacity) {
          throw const ApiException(HttpStatus.conflict, '很抱歉，此課程名額已滿。');
        }
        enrollmentId = _uuid.v4();
        eventAction = 'enrolled';
        await conn.execute(
          '''
          INSERT INTO enrollments (id, user_id, course_id, status, cancelled_at)
          VALUES (:id, :userId, :courseId, 'confirmed', NULL)
          ''',
          {
            'id': enrollmentId,
            'userId': userId,
            'courseId': courseId,
          },
        );
      }

      await conn.execute(
        '''
        INSERT INTO enrollment_events (
          id, enrollment_id, course_id, user_id, action, actor_user_id
        ) VALUES (
          :id, :enrollmentId, :courseId, :userId, :action, :actorUserId
        )
        ''',
        {
          'id': _uuid.v4(),
          'enrollmentId': enrollmentId,
          'courseId': courseId,
          'userId': userId,
          'action': eventAction,
          'actorUserId': userId,
        },
      );

      await conn.execute(
        '''
        UPDATE courses
        SET enrolled_count = enrolled_count + 1
        WHERE id = :courseId
        ''',
        {'courseId': courseId},
      );
    });

    return getCourseById(courseId, userId: userId);
  }

  /// Transactionally cancels a confirmed enrollment and releases the seat.
  Future<Course> unenroll({
    required String courseId,
    required String userId,
  }) async {
    await _db.transactional((conn) async {
      final courseRes = await conn.execute(
        '''
        SELECT id, enrolled_count, end_time
        FROM courses
        WHERE id = :courseId
        FOR UPDATE
        ''',
        {'courseId': courseId},
      );

      if (courseRes.rows.isEmpty) {
        throw const ApiException(HttpStatus.notFound, '找不到此課程。');
      }

      final endTime = parseUtcDateTime(courseRes.rows.first.assoc()['end_time']!);

      final existingEnroll = await conn.execute(
        '''
        SELECT id, status, attendance_status
        FROM enrollments
        WHERE user_id = :userId AND course_id = :courseId
        FOR UPDATE
        ''',
        {'userId': userId, 'courseId': courseId},
      );

      if (existingEnroll.rows.isEmpty ||
          existingEnroll.rows.first.assoc()['status'] != 'confirmed') {
        throw const ApiException(HttpStatus.conflict, '您目前沒有報名此課程。');
      }

      final enrollRow = existingEnroll.rows.first.assoc();
      if (enrollRow['attendance_status'] == 'attended') {
        throw const ApiException(HttpStatus.conflict, '您已完成這堂課程，無法取消報名。');
      }
      if (!endTime.isAfter(DateTime.now().toUtc())) {
        throw const ApiException(HttpStatus.conflict, '此課程已結束，無法取消報名。');
      }

      final enrollmentId = enrollRow['id']!;

      await conn.execute(
        '''
        UPDATE enrollments
        SET status = 'cancelled',
            cancelled_at = UTC_TIMESTAMP()
        WHERE id = :id
        ''',
        {'id': enrollmentId},
      );

      await conn.execute(
        '''
        INSERT INTO enrollment_events (
          id, enrollment_id, course_id, user_id, action, actor_user_id
        ) VALUES (
          :id, :enrollmentId, :courseId, :userId, 'cancelled', :actorUserId
        )
        ''',
        {
          'id': _uuid.v4(),
          'enrollmentId': enrollmentId,
          'courseId': courseId,
          'userId': userId,
          'actorUserId': userId,
        },
      );

      await conn.execute(
        '''
        UPDATE courses
        SET enrolled_count = GREATEST(enrolled_count - 1, 0)
        WHERE id = :courseId
        ''',
        {'courseId': courseId},
      );
    });

    return getCourseById(courseId, userId: userId);
  }

  Future<List<UserEnrollment>> getUserEnrollments(String userId) async {
    final result = await _db.execute(
      '''
      SELECT
        e.id AS enrollment_id,
        e.status AS enrollment_status,
        e.attendance_status AS attendance_status,
        e.enrolled_at AS enrolled_at,
        e.cancelled_at AS cancelled_at,
        e.attended_at AS attended_at,
        c.*
      FROM enrollments e
      INNER JOIN courses c ON c.id = e.course_id
      WHERE e.user_id = :userId AND e.status = 'confirmed'
      ORDER BY c.start_time ASC
      ''',
      {'userId': userId},
    );

    return result.rows
        .map((r) => UserEnrollment.fromJoinedRow(r.assoc()))
        .toList();
  }

  /// Admin check-in: marks a confirmed student as `attended`, `no_show`, or `pending`.
  Future<RosterEntry> updateAttendance({
    required String courseId,
    required String enrollmentId,
    required String attendanceStatus,
    required String actorUserId,
  }) async {
    if (!const ['pending', 'attended', 'no_show'].contains(attendanceStatus)) {
      throw const ApiException(
        HttpStatus.badRequest,
        'attendanceStatus 必須為 "pending"、"attended" 或 "no_show"。',
      );
    }

    await _db.transactional((conn) async {
      final res = await conn.execute(
        '''
        SELECT id, user_id, status
        FROM enrollments
        WHERE id = :enrollmentId AND course_id = :courseId
        FOR UPDATE
        ''',
        {'enrollmentId': enrollmentId, 'courseId': courseId},
      );

      if (res.rows.isEmpty) {
        throw const ApiException(HttpStatus.notFound, '找不到此筆報名紀錄。');
      }

      final row = res.rows.first.assoc();
      if (row['status'] != 'confirmed') {
        throw const ApiException(HttpStatus.conflict, '已取消報名的學員無法點名。');
      }

      final targetUserId = row['user_id']!;
      final attendedAtSql =
          attendanceStatus == 'attended' ? 'UTC_TIMESTAMP()' : 'NULL';
      final checkedInBy = attendanceStatus == 'pending' ? null : actorUserId;

      await conn.execute(
        '''
        UPDATE enrollments
        SET attendance_status = :attendanceStatus,
            attended_at = $attendedAtSql,
            checked_in_by = :checkedInBy
        WHERE id = :enrollmentId
        ''',
        {
          'enrollmentId': enrollmentId,
          'attendanceStatus': attendanceStatus,
          'checkedInBy': checkedInBy,
        },
      );

      final action = switch (attendanceStatus) {
        'attended' => 'checked_in',
        'no_show' => 'marked_no_show',
        _ => 'attendance_reset',
      };

      await conn.execute(
        '''
        INSERT INTO enrollment_events (
          id, enrollment_id, course_id, user_id, action, actor_user_id
        ) VALUES (
          :id, :enrollmentId, :courseId, :userId, :action, :actorUserId
        )
        ''',
        {
          'id': _uuid.v4(),
          'enrollmentId': enrollmentId,
          'courseId': courseId,
          'userId': targetUserId,
          'action': action,
          'actorUserId': actorUserId,
        },
      );
    });

    final updated = await _db.execute(
      '''
      SELECT
        e.id AS enrollment_id,
        e.status AS enrollment_status,
        e.attendance_status AS attendance_status,
        e.enrolled_at AS enrolled_at,
        e.cancelled_at AS cancelled_at,
        e.attended_at AS attended_at,
        u.id AS user_id,
        u.display_name,
        u.email,
        u.phone_number,
        u.avatar_url
      FROM enrollments e
      INNER JOIN users u ON u.id = e.user_id
      WHERE e.id = :enrollmentId
      LIMIT 1
      ''',
      {'enrollmentId': enrollmentId},
    );

    return RosterEntry.fromRow(updated.rows.first.assoc());
  }

  /// Returns paginated current roster (confirmed + cancelled) and recent audit events.
  Future<CourseRosterResponse> getCourseRoster(
    String courseId, {
    String status = 'all',
    int limit = 50,
    int offset = 0,
  }) async {
    await getCourseById(courseId);

    if (!const ['all', 'confirmed', 'cancelled'].contains(status)) {
      throw const ApiException(
        HttpStatus.badRequest,
        'status must be "all", "confirmed", or "cancelled".',
      );
    }

    final safeLimit = limit.clamp(1, 200);
    final safeOffset = offset < 0 ? 0 : offset;

    final countsRes = await _db.execute(
      '''
      SELECT
        status,
        SUM(CASE WHEN status = 'confirmed' AND attendance_status = 'attended' THEN 1 ELSE 0 END) AS attended_cnt,
        COUNT(*) AS cnt
      FROM enrollments
      WHERE course_id = :courseId
      GROUP BY status
      ''',
      {'courseId': courseId},
    );

    var confirmedCount = 0;
    var cancelledCount = 0;
    var attendedCount = 0;
    for (final row in countsRes.rows) {
      final map = row.assoc();
      final cnt = int.tryParse(map['cnt'] ?? '0') ?? 0;
      if (map['status'] == 'confirmed') {
        confirmedCount = cnt;
        attendedCount = int.tryParse(map['attended_cnt'] ?? '0') ?? 0;
      } else if (map['status'] == 'cancelled') {
        cancelledCount = cnt;
      }
    }

    final params = <String, dynamic>{'courseId': courseId};
    var statusFilter = '';
    if (status != 'all') {
      statusFilter = 'AND e.status = :status';
      params['status'] = status;
    }

    final rosterRes = await _db.execute(
      '''
      SELECT
        e.id AS enrollment_id,
        e.status AS enrollment_status,
        e.attendance_status AS attendance_status,
        e.enrolled_at AS enrolled_at,
        e.cancelled_at AS cancelled_at,
        e.attended_at AS attended_at,
        u.id AS user_id,
        u.display_name,
        u.email,
        u.phone_number,
        u.avatar_url
      FROM enrollments e
      INNER JOIN users u ON u.id = e.user_id
      WHERE e.course_id = :courseId $statusFilter
      ORDER BY
        CASE WHEN e.status = 'confirmed' THEN 0 ELSE 1 END,
        e.enrolled_at ASC
      LIMIT $safeLimit OFFSET $safeOffset
      ''',
      params,
    );

    final eventsRes = await _db.execute(
      '''
      SELECT
        ev.id,
        ev.enrollment_id,
        ev.user_id,
        ev.action,
        ev.created_at,
        u.display_name,
        u.email
      FROM enrollment_events ev
      INNER JOIN users u ON u.id = ev.user_id
      WHERE ev.course_id = :courseId
      ORDER BY ev.created_at DESC
      LIMIT 100
      ''',
      {'courseId': courseId},
    );

    return CourseRosterResponse(
      confirmedCount: confirmedCount,
      cancelledCount: cancelledCount,
      attendedCount: attendedCount,
      limit: safeLimit,
      offset: safeOffset,
      entries: rosterRes.rows.map((r) => RosterEntry.fromRow(r.assoc())).toList(),
      events: eventsRes.rows
          .map((r) => EnrollmentEvent.fromRow(r.assoc()))
          .toList(),
    );
  }

  Map<String, dynamic> _validateCoursePayload(
    Map<String, dynamic> body, {
    Course? existing,
    bool isCreate = false,
  }) {
    final title = (body['title'] as String?)?.trim() ?? existing?.title ?? '';
    final description =
        (body['description'] as String?)?.trim() ?? existing?.description ?? '';
    final category =
        (body['category'] as String?)?.trim() ?? existing?.category ?? '生活保健';
    final instructorName = (body['instructorName'] as String?)?.trim() ??
        existing?.instructorName ??
        '';
    final coverImageUrl = body.containsKey('coverImageUrl')
        ? (body['coverImageUrl'] as String?)?.trim()
        : existing?.coverImageUrl;
    final locationOrLink = (body['locationOrLink'] as String?)?.trim() ??
        existing?.locationOrLink ??
        '';
    final isOnline =
        body['isOnline'] is bool ? body['isOnline'] as bool : (existing?.isOnline ?? false);
    final status = (body['status'] as String?)?.trim() ??
        existing?.status ??
        (isCreate ? 'pending_review' : 'published');

    final rawCapacity = body['capacity'];
    final capacity = rawCapacity is int
        ? rawCapacity
        : (rawCapacity is String ? int.tryParse(rawCapacity) : existing?.capacity);

    DateTime? startTime;
    if (body['startTime'] is String) {
      startTime = DateTime.tryParse(body['startTime'] as String)?.toUtc();
    } else {
      startTime = existing?.startTime;
    }

    DateTime? endTime;
    if (body['endTime'] is String) {
      endTime = DateTime.tryParse(body['endTime'] as String)?.toUtc();
    } else {
      endTime = existing?.endTime;
    }

    if (title.isEmpty) {
      throw const ApiException(HttpStatus.badRequest, '請填寫課程名稱。');
    }
    if (description.isEmpty) {
      throw const ApiException(HttpStatus.badRequest, '請填寫課程介紹。');
    }
    if (instructorName.isEmpty) {
      throw const ApiException(HttpStatus.badRequest, '請填寫講師姓名。');
    }
    if (locationOrLink.isEmpty) {
      throw const ApiException(HttpStatus.badRequest, '請填寫上課地點或線上連結。');
    }
    if (startTime == null || endTime == null) {
      throw const ApiException(HttpStatus.badRequest, '請提供有效的開始與結束時間 (ISO-8601)。');
    }
    if (!endTime.isAfter(startTime)) {
      throw const ApiException(HttpStatus.badRequest, '結束時間必須晚於開始時間。');
    }
    if (capacity == null || capacity <= 0) {
      throw const ApiException(HttpStatus.badRequest, '名額上限必須大於 0。');
    }
    if (!const [
      'draft',
      'pending_review',
      'needs_revision',
      'published',
      'rejected',
      'cancelled',
    ].contains(status)) {
      throw const ApiException(HttpStatus.badRequest, '無效的課程狀態。');
    }

    return {
      'title': title,
      'description': description,
      'category': category.isEmpty ? '生活保健' : category,
      'instructorName': instructorName,
      'coverImageUrl':
          (coverImageUrl != null && coverImageUrl.isNotEmpty) ? coverImageUrl : null,
      'locationOrLink': locationOrLink,
      'isOnline': isOnline ? 1 : 0,
      'startTime': toMySqlUtcDateTime(startTime),
      'endTime': toMySqlUtcDateTime(endTime),
      'capacity': capacity,
      'status': status,
    };
  }
}
