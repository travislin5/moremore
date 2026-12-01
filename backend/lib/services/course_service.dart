import 'dart:convert';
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
    String sort = 'recommended',
  }) async {
    final whereClauses = <String>[];
    final params = <String, dynamic>{};

    if (!includeAll) {
      whereClauses.add("c.status = 'published'");
      whereClauses.add(
        "COALESCE(TIMESTAMP(c.series_end_date, '23:59:59'), c.end_time) > UTC_TIMESTAMP()",
      );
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

    final courses = result.rows.map((r) => Course.fromRow(r.assoc())).toList();
    if (includeAll || courses.length <= 1) {
      return courses;
    }

    // Personalization signal: categories this senior enrolled in previously.
    final categoryAffinity = <String, int>{};
    if (userId != null && userId.isNotEmpty) {
      final affRes = await _db.execute(
        '''
        SELECT c.category, COUNT(*) AS cnt
        FROM enrollments e
        INNER JOIN courses c ON c.id = e.course_id
        WHERE e.user_id = :userId
        GROUP BY c.category
        ''',
        {'userId': userId},
      );
      for (final row in affRes.rows) {
        final map = row.assoc();
        final cat = map['category'];
        final cnt = int.tryParse(map['cnt'] ?? '0') ?? 0;
        if (cat != null && cat.isNotEmpty && cnt > 0) {
          categoryAffinity[cat] = cnt;
        }
      }
    }

    return _rankPublicCourses(
      courses,
      sort: sort,
      categoryAffinity: categoryAffinity,
    );
  }

  /// Smart ranking engine combining MasterClass editorial curation, Eventbrite/
  /// ClassPass availability + urgency, and lightweight enrollment affinity.
  List<Course> _rankPublicCourses(
    List<Course> courses, {
    required String sort,
    required Map<String, int> categoryAffinity,
  }) {
    final nowUtc = DateTime.now().toUtc();
    final mode = const ['recommended', 'soonest', 'popular', 'free_first']
            .contains(sort)
        ? sort
        : 'recommended';

    int availabilityTier(Course c) {
      final isEnrolled = c.myEnrollmentStatus == 'confirmed';
      final isFull = c.remainingSeats <= 0;
      if (!isFull && !isEnrolled) return 0; // Open & discoverable first
      if (isEnrolled) return 1; // Already in "我的課"
      return 2; // Full classes pushed to the bottom
    }

    double recommendedScore(Course c) {
      var score = 0.0;

      // 1. Editorial Spotlight (Admin Featured)
      if (c.isFeatured) {
        score += 100.0;
      }

      // 2. Personal Category Affinity (past/current enrollments)
      final pastCount = categoryAffinity[c.category] ?? 0;
      if (pastCount > 0) {
        score += (pastCount * 15).clamp(0, 30).toDouble();
      }

      // 3. Urgency / Time Decay (fill imminent seats before class begins)
      final daysUntilStart = c.startTime.difference(nowUtc).inHours / 24.0;
      if (daysUntilStart >= -1 && daysUntilStart <= 3) {
        score += 28.0;
      } else if (daysUntilStart <= 7) {
        score += 22.0;
      } else if (daysUntilStart <= 14) {
        score += 14.0;
      } else if (daysUntilStart <= 30) {
        score += 6.0;
      }

      // 4. Popularity & Scarcity Momentum
      if (c.capacity > 0) {
        final fillRatio = (c.enrolledCount / c.capacity).clamp(0.0, 1.0);
        score += fillRatio * 20.0;
      }
      if (c.remainingSeats > 0 && c.remainingSeats <= 3) {
        score += 8.0;
      }

      // 5. Freshness Boost (newly published / verified within 7 days)
      final freshAnchor = c.verifiedAt ?? c.createdAt;
      if (freshAnchor != null && nowUtc.difference(freshAnchor).inDays <= 7) {
        score += 10.0;
      }

      return score;
    }

    final ranked = List<Course>.from(courses);
    ranked.sort((a, b) {
      if (mode == 'recommended') {
        final tierCmp = availabilityTier(a).compareTo(availabilityTier(b));
        if (tierCmp != 0) return tierCmp;
        final scoreCmp = recommendedScore(b).compareTo(recommendedScore(a));
        if (scoreCmp != 0) return scoreCmp;
        return a.startTime.compareTo(b.startTime);
      }

      // For explicit user sort modes, still keep Full courses below open ones.
      final aFull = a.remainingSeats <= 0 ? 1 : 0;
      final bFull = b.remainingSeats <= 0 ? 1 : 0;
      if (aFull != bFull) return aFull.compareTo(bFull);

      if (mode == 'soonest') {
        return a.startTime.compareTo(b.startTime);
      }
      if (mode == 'popular') {
        final aRatio = a.capacity > 0 ? a.enrolledCount / a.capacity : 0.0;
        final bRatio = b.capacity > 0 ? b.enrolledCount / b.capacity : 0.0;
        final ratioCmp = bRatio.compareTo(aRatio);
        if (ratioCmp != 0) return ratioCmp;
        final cntCmp = b.enrolledCount.compareTo(a.enrolledCount);
        if (cntCmp != 0) return cntCmp;
        return a.startTime.compareTo(b.startTime);
      }
      // free_first
      final priceCmp = a.priceTwd.compareTo(b.priceTwd);
      if (priceCmp != 0) return priceCmp;
      return a.startTime.compareTo(b.startTime);
    });

    return ranked;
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

    final sessionsRes = await _db.execute(
      '''
      SELECT id, session_number, start_time, end_time, status, note
      FROM course_sessions
      WHERE course_id = :courseId
      ORDER BY session_number ASC
      ''',
      {'courseId': courseId},
    );
    final sessions = sessionsRes.rows
        .map((r) => CourseSession.fromRow(r.assoc()))
        .toList();

    return Course.fromRow(result.rows.first.assoc(), sessions: sessions);
  }

  Future<Course> createCourse(
    Map<String, dynamic> body, {
    required String createdBy,
  }) async {
    final validated = _validateCoursePayload(body, isCreate: true);
    final id = _uuid.v4();

    // Newly uploaded courses start in pending_review (or draft) until verified.
    final rawStatus = validated.fields['status'] as String;
    final initialStatus = rawStatus == 'draft' ? 'draft' : 'pending_review';

    await _db.transactional((conn) async {
      await conn.execute(
        '''
        INSERT INTO courses (
          id, title, description, category, instructor_name, cover_image_url,
          location_or_link, is_online, start_time, end_time,
          schedule_type, recurrence_days, series_end_date, total_sessions,
          capacity, price_twd, is_featured, status, created_by
        ) VALUES (
          :id, :title, :description, :category, :instructorName, :coverImageUrl,
          :locationOrLink, :isOnline, :startTime, :endTime,
          :scheduleType, :recurrenceDays, :seriesEndDate, :totalSessions,
          :capacity, :priceTwd, :isFeatured, :status, :createdBy
        )
        ''',
        {
          'id': id,
          ...validated.fields,
          'status': initialStatus,
          'createdBy': createdBy,
        },
      );

      for (final s in validated.sessions) {
        await conn.execute(
          '''
          INSERT INTO course_sessions (
            id, course_id, session_number, start_time, end_time, status, note
          ) VALUES (
            :id, :courseId, :sessionNumber, :startTime, :endTime, :status, :note
          )
          ''',
          {
            'id': _uuid.v4(),
            'courseId': id,
            'sessionNumber': s.sessionNumber,
            'startTime': toMySqlUtcDateTime(s.startTime),
            'endTime': toMySqlUtcDateTime(s.endTime),
            'status': s.status,
            'note': s.note,
          },
        );
      }

      await conn.execute(
        '''
        INSERT INTO course_review_events (
          id, course_id, decision, revision_number, notes, reviewer_id
        ) VALUES (
          :id, :courseId, 'submitted', 1, NULL, :actorUserId
        )
        ''',
        {
          'id': _uuid.v4(),
          'courseId': id,
          'actorUserId': createdBy,
        },
      );
    });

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
          id, course_id, decision, revision_number, notes, reviewer_id
        ) VALUES (
          :id, :courseId, :decision, :revisionNumber, :notes, :reviewerId
        )
        ''',
        {
          'id': _uuid.v4(),
          'courseId': courseId,
          'decision': decision,
          'revisionNumber': existing.revisionNumber,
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

  Future<Course> updateCourse(
    String courseId,
    Map<String, dynamic> body, {
    required String actorUserId,
  }) async {
    final existing = await getCourseById(courseId);
    final validated = _validateCoursePayload(body, existing: existing);

    final newCapacity = validated.fields['capacity'] as int;
    if (newCapacity < existing.enrolledCount) {
      throw ApiException(
        HttpStatus.conflict,
        '名額上限不可小於目前已報名人數（${existing.enrolledCount} 人）。',
      );
    }

    final nextStatus = validated.fields['status'] as String;
    final isResubmit =
        (existing.status == 'needs_revision' || existing.status == 'rejected') &&
            nextStatus == 'pending_review';
    final nextRevision =
        isResubmit ? existing.revisionNumber + 1 : existing.revisionNumber;
    final clearReviewNotes =
        isResubmit || (existing.status != 'pending_review' && nextStatus == 'pending_review');
    final changes = _computeCourseDiff(existing, validated.fields);

    await _db.transactional((conn) async {
      await conn.execute(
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
            schedule_type = :scheduleType,
            recurrence_days = :recurrenceDays,
            series_end_date = :seriesEndDate,
            total_sessions = :totalSessions,
            capacity = :capacity,
            price_twd = :priceTwd,
            is_featured = :isFeatured,
            status = :status,
            revision_number = :revisionNumber,
            review_notes = CASE WHEN :clearReviewNotes = 1 THEN NULL ELSE review_notes END
        WHERE id = :id
        ''',
        {
          'id': courseId,
          ...validated.fields,
          'revisionNumber': nextRevision,
          'clearReviewNotes': clearReviewNotes ? 1 : 0,
        },
      );

      final hasExplicitSkippedDates = body.containsKey('skippedDates');

      // Preserve existing per-session cancellations only if client did not send explicit skippedDates.
      final preservedCancelled = <String, String?>{};
      if (!hasExplicitSkippedDates) {
        final prevSessionsRes = await conn.execute(
          '''
          SELECT start_time, status, note
          FROM course_sessions
          WHERE course_id = :courseId AND status = 'cancelled'
          ''',
          {'courseId': courseId},
        );
        for (final row in prevSessionsRes.rows) {
          final map = row.assoc();
          final st = map['start_time'];
          if (st != null && st.isNotEmpty) {
            preservedCancelled[st] = map['note'];
          }
        }
      }

      await conn.execute(
        'DELETE FROM course_sessions WHERE course_id = :courseId',
        {'courseId': courseId},
      );

      var activeSessionsCount = 0;
      for (final s in validated.sessions) {
        final utcStart = toMySqlUtcDateTime(s.startTime);
        final isPreservedCancelled =
            !hasExplicitSkippedDates && preservedCancelled.containsKey(utcStart);
        final sessionStatus =
            isPreservedCancelled ? 'cancelled' : s.status;
        final sessionNote =
            isPreservedCancelled ? preservedCancelled[utcStart] : s.note;
        if (sessionStatus == 'scheduled') {
          activeSessionsCount++;
        }
        await conn.execute(
          '''
          INSERT INTO course_sessions (
            id, course_id, session_number, start_time, end_time, status, note
          ) VALUES (
            :id, :courseId, :sessionNumber, :startTime, :endTime, :status, :note
          )
          ''',
          {
            'id': _uuid.v4(),
            'courseId': courseId,
            'sessionNumber': s.sessionNumber,
            'startTime': utcStart,
            'endTime': toMySqlUtcDateTime(s.endTime),
            'status': sessionStatus,
            'note': sessionNote,
          },
        );
      }

      await conn.execute(
        'UPDATE courses SET total_sessions = :total WHERE id = :id',
        {
          'total': activeSessionsCount > 0 ? activeSessionsCount : 1,
          'id': courseId,
        },
      );

      await conn.execute(
        '''
        INSERT INTO course_review_events (
          id, course_id, decision, revision_number, notes, changes_json, reviewer_id
        ) VALUES (
          :id, :courseId, :decision, :revisionNumber, NULL, :changesJson, :actorUserId
        )
        ''',
        {
          'id': _uuid.v4(),
          'courseId': courseId,
          'decision': isResubmit ? 'resubmitted' : 'edited',
          'revisionNumber': nextRevision,
          'changesJson': changes.isEmpty ? null : jsonEncode(changes),
          'actorUserId': actorUserId,
        },
      );
    });

    return getCourseById(courseId);
  }

  /// Marks an individual recurring course session as `cancelled` (e.g. holiday)
  /// or restores it to `scheduled`, keeping `courses.total_sessions` in sync
  /// and recording an audit note in `course_review_events`.
  Future<Course> updateSessionStatus({
    required String courseId,
    required String sessionId,
    required String status,
    required String actorUserId,
    String? note,
  }) async {
    if (status != 'scheduled' && status != 'cancelled') {
      throw const ApiException(
        HttpStatus.badRequest,
        'status must be "scheduled" or "cancelled".',
      );
    }

    final existing = await getCourseById(courseId);
    final match = existing.sessions.where((s) => s.id == sessionId).toList();
    if (match.isEmpty) {
      throw const ApiException(HttpStatus.notFound, '找不到此堂次紀錄。');
    }
    final target = match.first;
    final trimmedNote = (note?.trim() ?? '');
    final storedNote =
        (status == 'cancelled' && trimmedNote.isNotEmpty) ? trimmedNote : null;

    await _db.transactional((conn) async {
      await conn.execute(
        '''
        UPDATE course_sessions
        SET status = :status,
            note = :note
        WHERE id = :sessionId AND course_id = :courseId
        ''',
        {
          'status': status,
          'note': storedNote,
          'sessionId': sessionId,
          'courseId': courseId,
        },
      );

      final countRes = await conn.execute(
        '''
        SELECT COUNT(*) AS active_cnt
        FROM course_sessions
        WHERE course_id = :courseId AND status = 'scheduled'
        ''',
        {'courseId': courseId},
      );
      final activeCnt = int.tryParse(
            countRes.rows.first.assoc()['active_cnt'] ?? '1',
          ) ??
          1;

      await conn.execute(
        'UPDATE courses SET total_sessions = :total WHERE id = :id',
        {
          'total': activeCnt > 0 ? activeCnt : 1,
          'id': courseId,
        },
      );

      final localDate = target.startTime.add(const Duration(hours: 8));
      final dateLabel =
          '${localDate.year}-${localDate.month.toString().padLeft(2, '0')}-${localDate.day.toString().padLeft(2, '0')}';
      final auditNote = status == 'cancelled'
          ? '第 ${target.sessionNumber} 堂（$dateLabel）標記停課'
              '${storedNote != null ? "：$storedNote" : ""}'
          : '第 ${target.sessionNumber} 堂（$dateLabel）恢復正常上課';

      await conn.execute(
        '''
        INSERT INTO course_review_events (
          id, course_id, decision, revision_number, notes, reviewer_id
        ) VALUES (
          :id, :courseId, 'edited', :revisionNumber, :notes, :actorUserId
        )
        ''',
        {
          'id': _uuid.v4(),
          'courseId': courseId,
          'revisionNumber': existing.revisionNumber,
          'notes': auditNote,
          'actorUserId': actorUserId,
        },
      );
    });

    return getCourseById(courseId);
  }

  /// Soft-cancels a course so enrolled seniors still see it marked cancelled.
  Future<Course> cancelCourse(
    String courseId, {
    required String actorUserId,
  }) async {
    final existing = await getCourseById(courseId);
    await _db.transactional((conn) async {
      await conn.execute(
        "UPDATE courses SET status = 'cancelled' WHERE id = :id",
        {'id': courseId},
      );
      await conn.execute(
        '''
        INSERT INTO course_review_events (
          id, course_id, decision, revision_number, notes, reviewer_id
        ) VALUES (
          :id, :courseId, 'cancelled', :revisionNumber, NULL, :actorUserId
        )
        ''',
        {
          'id': _uuid.v4(),
          'courseId': courseId,
          'revisionNumber': existing.revisionNumber,
          'actorUserId': actorUserId,
        },
      );
    });
    return getCourseById(courseId);
  }

  /// Returns full chronological lifecycle & revision history for a course.
  Future<List<CourseHistoryEvent>> getCourseHistory(String courseId) async {
    await getCourseById(courseId);
    final res = await _db.execute(
      '''
      SELECT
        r.id,
        r.decision,
        r.revision_number,
        r.notes,
        r.changes_json,
        r.created_at,
        u.display_name AS actor_name,
        u.email AS actor_email
      FROM course_review_events r
      LEFT JOIN users u ON u.id = r.reviewer_id
      WHERE r.course_id = :courseId
      ORDER BY r.created_at ASC, r.revision_number ASC
      LIMIT 100
      ''',
      {'courseId': courseId},
    );
    return res.rows
        .map((r) => CourseHistoryEvent.fromRow(r.assoc()))
        .toList();
  }

  Map<String, dynamic> _computeCourseDiff(
    Course existing,
    Map<String, dynamic> next,
  ) {
    final diff = <String, dynamic>{};

    void check(String key, Object? before, Object? after) {
      if (before != after) {
        diff[key] = {'from': before, 'to': after};
      }
    }

    check('title', existing.title, next['title']);
    check('category', existing.category, next['category']);
    check('instructorName', existing.instructorName, next['instructorName']);
    check('locationOrLink', existing.locationOrLink, next['locationOrLink']);
    check('isOnline', existing.isOnline, (next['isOnline'] as int) == 1);
    check('capacity', existing.capacity, next['capacity']);
    check('priceTwd', existing.priceTwd, next['priceTwd']);
    check('isFeatured', existing.isFeatured, (next['isFeatured'] as int) == 1);
    check('scheduleType', existing.scheduleType, next['scheduleType']);
    check(
      'recurrenceDays',
      existing.recurrenceDays.join(','),
      next['recurrenceDays'] ?? '',
    );
    check('seriesEndDate', existing.seriesEndDate, next['seriesEndDate']);
    check('totalSessions', existing.totalSessions, next['totalSessions']);
    check('status', existing.status, next['status']);
    if (existing.description != next['description']) {
      diff['description'] = {'from': '(已修改前內容)', 'to': '(已更新課程介紹)'};
    }
    return diff;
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
        SELECT id, capacity, enrolled_count, status, end_time, series_end_date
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
      final effectiveEnd = _effectiveCourseEndUtc(
        courseRow['end_time']!,
        courseRow['series_end_date'],
      );

      if (status != 'published') {
        throw const ApiException(HttpStatus.conflict, '此課程目前未開放報名。');
      }
      if (!effectiveEnd.isAfter(DateTime.now().toUtc())) {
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
        SELECT id, enrolled_count, end_time, series_end_date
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
      final effectiveEnd = _effectiveCourseEndUtc(
        courseRow['end_time']!,
        courseRow['series_end_date'],
      );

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
      if (!effectiveEnd.isAfter(DateTime.now().toUtc())) {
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

  DateTime _effectiveCourseEndUtc(String endTimeRaw, String? seriesEndDateRaw) {
    if (seriesEndDateRaw != null && seriesEndDateRaw.trim().isNotEmpty) {
      final dateOnly = seriesEndDateRaw.trim().split(' ').first.split('T').first;
      final parsed = DateTime.tryParse('${dateOnly}T23:59:59Z');
      if (parsed != null) return parsed.toUtc();
    }
    return parseUtcDateTime(endTimeRaw);
  }

  _ValidatedCourse _validateCoursePayload(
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
    final isFeatured = body['isFeatured'] is bool
        ? body['isFeatured'] as bool
        : (existing?.isFeatured ?? false);
    final rawStatus = (body['status'] as String?)?.trim();
    final status = rawStatus ??
        (existing != null && existing.status == 'needs_revision'
            ? 'pending_review'
            : (existing?.status ?? (isCreate ? 'pending_review' : 'published')));

    final scheduleType = (body['scheduleType'] as String?)?.trim() ??
        existing?.scheduleType ??
        'single';
    if (scheduleType != 'single' && scheduleType != 'recurring') {
      throw const ApiException(
        HttpStatus.badRequest,
        'scheduleType 必須為 "single" 或 "recurring"。',
      );
    }

    final rawCapacity = body['capacity'];
    final capacity = rawCapacity is int
        ? rawCapacity
        : (rawCapacity is String ? int.tryParse(rawCapacity) : existing?.capacity);

    final rawPrice = body['priceTwd'];
    final priceTwd = rawPrice is int
        ? rawPrice
        : (rawPrice is String
            ? int.tryParse(rawPrice)
            : (existing?.priceTwd ?? 0));

    final rawTz = body['timezoneOffsetMinutes'];
    final tzOffsetMinutes = rawTz is int
        ? rawTz
        : (rawTz is String ? (int.tryParse(rawTz) ?? 480) : 480);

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
    if (priceTwd == null || priceTwd < 0) {
      throw const ApiException(HttpStatus.badRequest, '課程費用不可為負數。');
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

    // Build session list (1 session for single, generated weekly dates for recurring)
    final sessions = <_PlannedSession>[];
    String? recurrenceDaysStr;
    String? seriesEndDateStr;

    if (scheduleType == 'recurring') {
      final rawDays = body['recurrenceDays'];
      final daysSet = <int>{};
      if (rawDays is List) {
        for (final item in rawDays) {
          final n = item is int ? item : int.tryParse(item.toString());
          if (n != null && n >= 1 && n <= 7) daysSet.add(n);
        }
      } else if (rawDays is String) {
        for (final part in rawDays.split(',')) {
          final n = int.tryParse(part.trim());
          if (n != null && n >= 1 && n <= 7) daysSet.add(n);
        }
      } else if (existing != null) {
        daysSet.addAll(existing.recurrenceDays);
      }

      if (daysSet.isEmpty) {
        throw const ApiException(HttpStatus.badRequest, '期課請至少選擇一個每週上課星期。');
      }
      final sortedDays = daysSet.toList()..sort();
      recurrenceDaysStr = sortedDays.join(',');

      final rawEndDate = (body['seriesEndDate'] as String?)?.trim() ??
          existing?.seriesEndDate ??
          '';
      final endDateMatch = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawEndDate);
      if (!endDateMatch) {
        throw const ApiException(
          HttpStatus.badRequest,
          '期課請提供有效的結業日期 (YYYY-MM-DD)。',
        );
      }
      seriesEndDateStr = rawEndDate;

      final tzDelta = Duration(minutes: tzOffsetMinutes);
      final duration = endTime.difference(startTime);
      final localStart = startTime.add(tzDelta);
      final endDateParts = rawEndDate.split('-').map(int.parse).toList();
      final startDay = DateTime.utc(localStart.year, localStart.month, localStart.day);
      final endDay = DateTime.utc(endDateParts[0], endDateParts[1], endDateParts[2]);

      if (endDay.isBefore(startDay)) {
        throw const ApiException(HttpStatus.badRequest, '結業日期不可早於開課日期。');
      }

      // Parse optional holiday / skipped dates (YYYY-MM-DD -> optional note)
      final skippedByDate = <String, String?>{};
      final rawSkipped = body['skippedDates'];
      if (rawSkipped is List) {
        for (final item in rawSkipped) {
          if (item is String) {
            final d = item.trim();
            if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d)) {
              skippedByDate[d] = '國定假日停課';
            }
          } else if (item is Map) {
            final d = (item['date']?.toString() ?? '').trim();
            final n = (item['note']?.toString() ?? '').trim();
            if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d)) {
              skippedByDate[d] = n.isNotEmpty ? n : null;
            }
          }
        }
      }

      var cursor = startDay;
      var num = 0;
      while (!cursor.isAfter(endDay)) {
        if (daysSet.contains(cursor.weekday)) {
          num++;
          if (num > 104) {
            throw const ApiException(
              HttpStatus.badRequest,
              '單一期課最多支援 104 堂課（約 2 年），請縮短區間。',
            );
          }
          final isoDate =
              '${cursor.year}-${cursor.month.toString().padLeft(2, '0')}-${cursor.day.toString().padLeft(2, '0')}';
          final isSkipped = skippedByDate.containsKey(isoDate);
          final localSessionStart = DateTime.utc(
            cursor.year,
            cursor.month,
            cursor.day,
            localStart.hour,
            localStart.minute,
          );
          final utcSessionStart = localSessionStart.subtract(tzDelta);
          sessions.add(
            _PlannedSession(
              sessionNumber: num,
              startTime: utcSessionStart,
              endTime: utcSessionStart.add(duration),
              status: isSkipped ? 'cancelled' : 'scheduled',
              note: isSkipped ? skippedByDate[isoDate] : null,
            ),
          );
        }
        cursor = cursor.add(const Duration(days: 1));
      }

      if (sessions.isEmpty) {
        throw const ApiException(
          HttpStatus.badRequest,
          '在開課與結業日期區間內，找不到符合所選星期的上課日。',
        );
      }

      final activeCount =
          sessions.where((s) => s.status == 'scheduled').length;
      if (activeCount <= 0) {
        throw const ApiException(
          HttpStatus.badRequest,
          '至少須保留 1 堂正常上課日期，不可將所有堂次皆設為停課。',
        );
      }

      // Align course start_time/end_time to the first actual session
      startTime = sessions.first.startTime;
      endTime = sessions.first.endTime;
    } else {
      sessions.add(
        _PlannedSession(
          sessionNumber: 1,
          startTime: startTime,
          endTime: endTime,
        ),
      );
    }

    final activeTotalSessions =
        sessions.where((s) => s.status == 'scheduled').length;

    return _ValidatedCourse(
      fields: {
        'title': title,
        'description': description,
        'category': category.isEmpty ? '生活保健' : category,
        'instructorName': instructorName,
        'coverImageUrl': (coverImageUrl != null && coverImageUrl.isNotEmpty)
            ? coverImageUrl
            : null,
        'locationOrLink': locationOrLink,
        'isOnline': isOnline ? 1 : 0,
        'startTime': toMySqlUtcDateTime(startTime),
        'endTime': toMySqlUtcDateTime(endTime),
        'scheduleType': scheduleType,
        'recurrenceDays': recurrenceDaysStr,
        'seriesEndDate': seriesEndDateStr,
        'totalSessions': activeTotalSessions > 0 ? activeTotalSessions : 1,
        'capacity': capacity,
        'priceTwd': priceTwd,
        'isFeatured': isFeatured ? 1 : 0,
        'status': status,
      },
      sessions: sessions,
    );
  }
}

class _PlannedSession {
  const _PlannedSession({
    required this.sessionNumber,
    required this.startTime,
    required this.endTime,
    this.status = 'scheduled',
    this.note,
  });

  final int sessionNumber;
  final DateTime startTime;
  final DateTime endTime;
  final String status;
  final String? note;
}

class _ValidatedCourse {
  const _ValidatedCourse({
    required this.fields,
    required this.sessions,
  });

  final Map<String, dynamic> fields;
  final List<_PlannedSession> sessions;
}
