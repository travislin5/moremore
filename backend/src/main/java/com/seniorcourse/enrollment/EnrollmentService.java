package com.seniorcourse.enrollment;

import com.seniorcourse.common.ApiException;
import com.seniorcourse.common.DateTimeUtil;
import com.seniorcourse.course.CourseDtos.CourseDto;
import com.seniorcourse.course.CourseDtos.CourseRosterResponseDto;
import com.seniorcourse.course.CourseDtos.EnrollmentEventDto;
import com.seniorcourse.course.CourseDtos.RosterEntryDto;
import com.seniorcourse.course.CourseDtos.UserEnrollmentDto;
import com.seniorcourse.course.CourseService;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@Service
public class EnrollmentService {

    private static final RowMapper<RosterEntryDto> ROSTER_ROW_MAPPER = (rs, i) -> new RosterEntryDto(
            rs.getString("enrollment_id"),
            rs.getString("user_id"),
            rs.getString("display_name"),
            rs.getString("email") == null ? "" : rs.getString("email"),
            rs.getString("phone_number"),
            rs.getString("avatar_url"),
            rs.getString("enrollment_status"),
            rs.getString("attendance_status"),
            DateTimeUtil.readUtcInstant(rs, "enrolled_at"),
            DateTimeUtil.readUtcInstant(rs, "cancelled_at"),
            DateTimeUtil.readUtcInstant(rs, "attended_at")
    );

    private final NamedParameterJdbcTemplate jdbc;
    private final CourseService courseService;

    public EnrollmentService(NamedParameterJdbcTemplate jdbc, CourseService courseService) {
        this.jdbc = jdbc;
        this.courseService = courseService;
    }

    @Transactional
    public CourseDto enroll(String courseId, String userId) {
        List<Map<String, Object>> courseRows = jdbc.queryForList(
                """
                SELECT id, capacity, enrolled_count, status, end_time, series_end_date
                FROM courses
                WHERE id = :courseId
                FOR UPDATE
                """,
                Map.of("courseId", courseId)
        );
        if (courseRows.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "找不到此課程。");
        }

        Map<String, Object> row = courseRows.get(0);
        String status = String.valueOf(row.get("status"));
        int capacity = ((Number) row.get("capacity")).intValue();
        int enrolledCount = ((Number) row.get("enrolled_count")).intValue();
        Instant endTime = DateTimeUtil.parseIsoInstant(String.valueOf(row.get("end_time")));
        String seriesEndDate = row.get("series_end_date") != null ? row.get("series_end_date").toString() : null;
        Instant effectiveEnd = DateTimeUtil.effectiveCourseEndUtc(endTime, seriesEndDate);

        if (!"published".equals(status)) {
            throw new ApiException(HttpStatus.CONFLICT, "此課程目前未開放報名。");
        }
        if (effectiveEnd == null || !effectiveEnd.isAfter(Instant.now())) {
            throw new ApiException(HttpStatus.CONFLICT, "此課程已結束，無法報名。");
        }

        List<Map<String, Object>> existingRows = jdbc.queryForList(
                """
                SELECT id, status
                FROM enrollments
                WHERE user_id = :userId AND course_id = :courseId
                FOR UPDATE
                """,
                Map.of("userId", userId, "courseId", courseId)
        );

        String enrollmentId;
        String eventAction;

        if (!existingRows.isEmpty()) {
            Map<String, Object> existing = existingRows.get(0);
            if ("confirmed".equals(existing.get("status"))) {
                throw new ApiException(HttpStatus.CONFLICT, "您已經報名過這堂課程囉！");
            }
            if (enrolledCount >= capacity) {
                throw new ApiException(HttpStatus.CONFLICT, "很抱歉，此課程名額已滿。");
            }
            enrollmentId = String.valueOf(existing.get("id"));
            eventAction = "re_enrolled";
            jdbc.update(
                    """
                    UPDATE enrollments
                    SET status = 'confirmed',
                        attendance_status = 'pending',
                        enrolled_at = CURRENT_TIMESTAMP,
                        cancelled_at = NULL,
                        attended_at = NULL,
                        checked_in_by = NULL
                    WHERE id = :id
                    """,
                    Map.of("id", enrollmentId)
            );
        } else {
            if (enrolledCount >= capacity) {
                throw new ApiException(HttpStatus.CONFLICT, "很抱歉，此課程名額已滿。");
            }
            enrollmentId = UUID.randomUUID().toString();
            eventAction = "enrolled";
            jdbc.update(
                    """
                    INSERT INTO enrollments (id, user_id, course_id, status, cancelled_at)
                    VALUES (:id, :userId, :courseId, 'confirmed', NULL)
                    """,
                    Map.of("id", enrollmentId, "userId", userId, "courseId", courseId)
            );
        }

        jdbc.update(
                """
                INSERT INTO enrollment_events (
                  id, enrollment_id, course_id, user_id, action, actor_user_id
                ) VALUES (
                  :id, :enrollmentId, :courseId, :userId, :action, :actorUserId
                )
                """,
                new MapSqlParameterSource()
                        .addValue("id", UUID.randomUUID().toString())
                        .addValue("enrollmentId", enrollmentId)
                        .addValue("courseId", courseId)
                        .addValue("userId", userId)
                        .addValue("action", eventAction)
                        .addValue("actorUserId", userId)
        );

        jdbc.update(
                "UPDATE courses SET enrolled_count = enrolled_count + 1 WHERE id = :courseId",
                Map.of("courseId", courseId)
        );

        return courseService.getCourseById(courseId, userId);
    }

    @Transactional
    public CourseDto unenroll(String courseId, String userId) {
        List<Map<String, Object>> courseRows = jdbc.queryForList(
                """
                SELECT id, enrolled_count, end_time, series_end_date
                FROM courses
                WHERE id = :courseId
                FOR UPDATE
                """,
                Map.of("courseId", courseId)
        );
        if (courseRows.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "找不到此課程。");
        }

        Map<String, Object> cRow = courseRows.get(0);
        Instant endTime = DateTimeUtil.parseIsoInstant(String.valueOf(cRow.get("end_time")));
        String seriesEndDate = cRow.get("series_end_date") != null ? cRow.get("series_end_date").toString() : null;
        Instant effectiveEnd = DateTimeUtil.effectiveCourseEndUtc(endTime, seriesEndDate);

        List<Map<String, Object>> enrollRows = jdbc.queryForList(
                """
                SELECT id, status, attendance_status
                FROM enrollments
                WHERE user_id = :userId AND course_id = :courseId
                FOR UPDATE
                """,
                Map.of("userId", userId, "courseId", courseId)
        );
        if (enrollRows.isEmpty() || !"confirmed".equals(enrollRows.get(0).get("status"))) {
            throw new ApiException(HttpStatus.CONFLICT, "您目前沒有報名此課程。");
        }

        Map<String, Object> eRow = enrollRows.get(0);
        if ("attended".equals(eRow.get("attendance_status"))) {
            throw new ApiException(HttpStatus.CONFLICT, "您已完成這堂課程，無法取消報名。");
        }
        if (effectiveEnd == null || !effectiveEnd.isAfter(Instant.now())) {
            throw new ApiException(HttpStatus.CONFLICT, "此課程已結束，無法取消報名。");
        }

        String enrollmentId = String.valueOf(eRow.get("id"));
        jdbc.update(
                """
                UPDATE enrollments
                SET status = 'cancelled',
                    cancelled_at = UTC_TIMESTAMP()
                WHERE id = :id
                """,
                Map.of("id", enrollmentId)
        );

        jdbc.update(
                """
                INSERT INTO enrollment_events (
                  id, enrollment_id, course_id, user_id, action, actor_user_id
                ) VALUES (
                  :id, :enrollmentId, :courseId, :userId, 'cancelled', :actorUserId
                )
                """,
                new MapSqlParameterSource()
                        .addValue("id", UUID.randomUUID().toString())
                        .addValue("enrollmentId", enrollmentId)
                        .addValue("courseId", courseId)
                        .addValue("userId", userId)
                        .addValue("actorUserId", userId)
        );

        jdbc.update(
                "UPDATE courses SET enrolled_count = GREATEST(enrolled_count - 1, 0) WHERE id = :courseId",
                Map.of("courseId", courseId)
        );

        return courseService.getCourseById(courseId, userId);
    }

    public List<UserEnrollmentDto> getUserEnrollments(String userId) {
        return jdbc.query(
                """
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
                """,
                Map.of("userId", userId),
                (rs, i) -> new UserEnrollmentDto(
                        rs.getString("enrollment_id"),
                        rs.getString("enrollment_status"),
                        rs.getString("attendance_status"),
                        DateTimeUtil.readUtcInstant(rs, "enrolled_at"),
                        DateTimeUtil.readUtcInstant(rs, "cancelled_at"),
                        DateTimeUtil.readUtcInstant(rs, "attended_at"),
                        CourseService.mapCourseRow(rs, List.of(), "enrollment_status")
                )
        );
    }

    @Transactional
    public RosterEntryDto updateAttendance(
            String courseId,
            String enrollmentId,
            String attendanceStatus,
            String actorUserId
    ) {
        if (!Set.of("pending", "attended", "no_show").contains(attendanceStatus)) {
            throw new ApiException(
                    HttpStatus.BAD_REQUEST,
                    "attendanceStatus 必須為 \"pending\"、\"attended\" 或 \"no_show\"。"
            );
        }

        List<Map<String, Object>> rows = jdbc.queryForList(
                """
                SELECT id, user_id, status
                FROM enrollments
                WHERE id = :enrollmentId AND course_id = :courseId
                FOR UPDATE
                """,
                Map.of("enrollmentId", enrollmentId, "courseId", courseId)
        );
        if (rows.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "找不到此筆報名紀錄。");
        }

        Map<String, Object> row = rows.get(0);
        if (!"confirmed".equals(row.get("status"))) {
            throw new ApiException(HttpStatus.CONFLICT, "已取消報名的學員無法點名。");
        }

        String targetUserId = String.valueOf(row.get("user_id"));
        String attendedExpr = "attended".equals(attendanceStatus) ? "UTC_TIMESTAMP()" : "NULL";
        String checkedInBy = "pending".equals(attendanceStatus) ? null : actorUserId;

        jdbc.update(
                "UPDATE enrollments SET attendance_status = :attendanceStatus, attended_at = "
                        + attendedExpr + ", checked_in_by = :checkedInBy WHERE id = :enrollmentId",
                new MapSqlParameterSource()
                        .addValue("enrollmentId", enrollmentId)
                        .addValue("attendanceStatus", attendanceStatus)
                        .addValue("checkedInBy", checkedInBy)
        );

        String action = switch (attendanceStatus) {
            case "attended" -> "checked_in";
            case "no_show" -> "marked_no_show";
            default -> "attendance_reset";
        };

        jdbc.update(
                """
                INSERT INTO enrollment_events (
                  id, enrollment_id, course_id, user_id, action, actor_user_id
                ) VALUES (
                  :id, :enrollmentId, :courseId, :userId, :action, :actorUserId
                )
                """,
                new MapSqlParameterSource()
                        .addValue("id", UUID.randomUUID().toString())
                        .addValue("enrollmentId", enrollmentId)
                        .addValue("courseId", courseId)
                        .addValue("userId", targetUserId)
                        .addValue("action", action)
                        .addValue("actorUserId", actorUserId)
        );

        List<RosterEntryDto> updated = jdbc.query(
                """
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
                """,
                Map.of("enrollmentId", enrollmentId),
                ROSTER_ROW_MAPPER
        );
        return updated.get(0);
    }

    public CourseRosterResponseDto getCourseRoster(String courseId, String status, int limit, int offset) {
        courseService.getCourseById(courseId, null);

        String resolvedStatus = (status == null || status.isBlank()) ? "all" : status.trim();
        if (!Set.of("all", "confirmed", "cancelled").contains(resolvedStatus)) {
            throw new ApiException(
                    HttpStatus.BAD_REQUEST,
                    "status must be \"all\", \"confirmed\", or \"cancelled\"."
            );
        }

        int safeLimit = Math.max(1, Math.min(200, limit));
        int safeOffset = Math.max(0, offset);

        final int[] counts = new int[3]; // [confirmed, cancelled, attended]
        jdbc.query(
                """
                SELECT
                  status,
                  SUM(CASE WHEN status = 'confirmed' AND attendance_status = 'attended' THEN 1 ELSE 0 END) AS attended_cnt,
                  COUNT(*) AS cnt
                FROM enrollments
                WHERE course_id = :courseId
                GROUP BY status
                """,
                Map.of("courseId", courseId),
                rs -> {
                    String st = rs.getString("status");
                    int cnt = rs.getInt("cnt");
                    if ("confirmed".equals(st)) {
                        counts[0] = cnt;
                        counts[2] = rs.getInt("attended_cnt");
                    } else if ("cancelled".equals(st)) {
                        counts[1] = cnt;
                    }
                }
        );

        MapSqlParameterSource params = new MapSqlParameterSource("courseId", courseId);
        String statusClause = "";
        if (!"all".equals(resolvedStatus)) {
            statusClause = "AND e.status = :status";
            params.addValue("status", resolvedStatus);
        }

        String rosterSql = """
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
                WHERE e.course_id = :courseId %s
                ORDER BY
                  CASE WHEN e.status = 'confirmed' THEN 0 ELSE 1 END,
                  e.enrolled_at ASC
                LIMIT %d OFFSET %d
                """.formatted(statusClause, safeLimit, safeOffset);

        List<RosterEntryDto> entries = jdbc.query(rosterSql, params, ROSTER_ROW_MAPPER);

        List<EnrollmentEventDto> events = jdbc.query(
                """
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
                """,
                Map.of("courseId", courseId),
                (rs, i) -> new EnrollmentEventDto(
                        rs.getString("id"),
                        rs.getString("enrollment_id"),
                        rs.getString("user_id"),
                        rs.getString("display_name"),
                        rs.getString("email") == null ? "" : rs.getString("email"),
                        rs.getString("action"),
                        DateTimeUtil.readUtcInstant(rs, "created_at")
                )
        );

        return new CourseRosterResponseDto(
                counts[0], counts[1], counts[2], safeLimit, safeOffset, entries, events
        );
    }
}
