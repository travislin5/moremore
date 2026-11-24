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

  /// Verifies and publishes a course so it becomes visible on the user frontend.
  Future<Course> verifyCourse(
    String courseId, {
    required String verifiedBy,
  }) async {
    final existing = await getCourseById(courseId);
    if (existing.status == 'cancelled') {
      throw const ApiException(
        HttpStatus.conflict,
        '已取消的課程無法直接審核發布，請先編輯狀態。',
      );
    }

    await _db.execute(
      '''
      UPDATE courses
      SET status = 'published',
          verified_by = :verifiedBy,
          verified_at = UTC_TIMESTAMP()
      WHERE id = :id
      ''',
      {
        'id': courseId,
        'verifiedBy': verifiedBy,
      },
    );

    return getCourseById(courseId);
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
        SELECT id, capacity, enrolled_count, status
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

      if (status != 'published') {
        throw const ApiException(HttpStatus.conflict, '此課程目前未開放報名。');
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

      if (existingEnroll.rows.isNotEmpty) {
        final enrollRow = existingEnroll.rows.first.assoc();
        if (enrollRow['status'] == 'confirmed') {
          throw const ApiException(HttpStatus.conflict, '您已經報名過這堂課程囉！');
        }
        if (enrolledCount >= capacity) {
          throw const ApiException(HttpStatus.conflict, '很抱歉，此課程名額已滿。');
        }
        await conn.execute(
          '''
          UPDATE enrollments
          SET status = 'confirmed', enrolled_at = CURRENT_TIMESTAMP
          WHERE id = :id
          ''',
          {'id': enrollRow['id']},
        );
      } else {
        if (enrolledCount >= capacity) {
          throw const ApiException(HttpStatus.conflict, '很抱歉，此課程名額已滿。');
        }
        await conn.execute(
          '''
          INSERT INTO enrollments (id, user_id, course_id, status)
          VALUES (:id, :userId, :courseId, 'confirmed')
          ''',
          {
            'id': _uuid.v4(),
            'userId': userId,
            'courseId': courseId,
          },
        );
      }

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
        SELECT id, enrolled_count
        FROM courses
        WHERE id = :courseId
        FOR UPDATE
        ''',
        {'courseId': courseId},
      );

      if (courseRes.rows.isEmpty) {
        throw const ApiException(HttpStatus.notFound, '找不到此課程。');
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

      if (existingEnroll.rows.isEmpty ||
          existingEnroll.rows.first.assoc()['status'] != 'confirmed') {
        throw const ApiException(HttpStatus.conflict, '您目前沒有報名此課程。');
      }

      await conn.execute(
        "UPDATE enrollments SET status = 'cancelled' WHERE id = :id",
        {'id': existingEnroll.rows.first.assoc()['id']},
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
        e.enrolled_at AS enrolled_at,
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

  Future<List<RosterEntry>> getCourseRoster(String courseId) async {
    await getCourseById(courseId);
    final result = await _db.execute(
      '''
      SELECT
        e.id AS enrollment_id,
        e.enrolled_at AS enrolled_at,
        u.id AS user_id,
        u.display_name,
        u.email,
        u.phone_number,
        u.avatar_url
      FROM enrollments e
      INNER JOIN users u ON u.id = e.user_id
      WHERE e.course_id = :courseId AND e.status = 'confirmed'
      ORDER BY e.enrolled_at ASC
      ''',
      {'courseId': courseId},
    );

    return result.rows.map((r) => RosterEntry.fromRow(r.assoc())).toList();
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
    if (!const ['draft', 'pending_review', 'published', 'cancelled']
        .contains(status)) {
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
