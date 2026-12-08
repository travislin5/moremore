package com.seniorcourse.course;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.seniorcourse.common.ApiException;
import com.seniorcourse.common.DateTimeUtil;
import com.seniorcourse.course.CourseDtos.CourseDto;
import com.seniorcourse.course.CourseDtos.CourseHistoryEventDto;
import com.seniorcourse.course.CourseDtos.CourseSessionDto;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.TreeSet;
import java.util.UUID;
import java.util.regex.Pattern;

@Service
public class CourseService {

    private static final Set<String> VALID_STATUSES = Set.of(
            "draft", "pending_review", "needs_revision", "published", "rejected", "cancelled"
    );
    private static final Pattern ISO_DATE_PATTERN = Pattern.compile("^\\d{4}-\\d{2}-\\d{2}$");

    private final NamedParameterJdbcTemplate jdbc;
    private final CourseRankingEngine rankingEngine;
    private final ObjectMapper objectMapper;

    public CourseService(
            NamedParameterJdbcTemplate jdbc,
            CourseRankingEngine rankingEngine,
            ObjectMapper objectMapper
    ) {
        this.jdbc = jdbc;
        this.rankingEngine = rankingEngine;
        this.objectMapper = objectMapper;
    }

    public static CourseDto mapCourseRow(ResultSet rs, List<CourseSessionDto> sessions, String enrollCol)
            throws SQLException {
        String rawDays = rs.getString("recurrence_days");
        List<Integer> recurrenceDays = parseRecurrenceDays(rawDays);
        String enrollStatus = enrollCol != null ? rs.getString(enrollCol) : null;
        return new CourseDto(
                rs.getString("id"),
                rs.getString("title"),
                rs.getString("description"),
                rs.getString("category") == null ? "生活保健" : rs.getString("category"),
                rs.getString("instructor_name"),
                rs.getString("cover_image_url"),
                rs.getString("location_or_link"),
                rs.getBoolean("is_online"),
                DateTimeUtil.readUtcInstant(rs, "start_time"),
                DateTimeUtil.readUtcInstant(rs, "end_time"),
                rs.getString("schedule_type") == null ? "single" : rs.getString("schedule_type"),
                recurrenceDays,
                DateTimeUtil.readIsoDate(rs, "series_end_date"),
                rs.getInt("total_sessions"),
                rs.getInt("capacity"),
                rs.getInt("enrolled_count"),
                rs.getInt("price_twd"),
                rs.getBoolean("is_featured"),
                rs.getString("status"),
                rs.getInt("revision_number"),
                rs.getString("review_notes"),
                rs.getString("created_by"),
                rs.getString("verified_by"),
                DateTimeUtil.readUtcInstant(rs, "verified_at"),
                DateTimeUtil.readUtcInstant(rs, "created_at"),
                enrollStatus,
                sessions
        );
    }

    private static List<Integer> parseRecurrenceDays(String raw) {
        if (raw == null || raw.isBlank()) {
            return List.of();
        }
        return Arrays.stream(raw.split(","))
                .map(String::trim)
                .filter(s -> !s.isEmpty())
                .map(s -> {
                    try {
                        return Integer.parseInt(s);
                    } catch (NumberFormatException e) {
                        return -1;
                    }
                })
                .filter(d -> d >= 1 && d <= 7)
                .distinct()
                .sorted()
                .toList();
    }

    public List<CourseDto> listCourses(String category, String userId, boolean includeAll, String sort) {
        List<String> where = new ArrayList<>();
        MapSqlParameterSource params = new MapSqlParameterSource();

        if (!includeAll) {
            where.add("c.status = 'published'");
            where.add("COALESCE(TIMESTAMP(c.series_end_date, '23:59:59'), c.end_time) > UTC_TIMESTAMP()");
        }
        if (category != null && !category.trim().isEmpty() && !"全部".equals(category.trim())) {
            where.add("c.category = :category");
            params.addValue("category", category.trim());
        }

        String whereSql = where.isEmpty() ? "" : "WHERE " + String.join(" AND ", where);
        String selectEnroll = "NULL AS my_enrollment_status";
        String joinEnroll = "";
        if (userId != null && !userId.isEmpty()) {
            selectEnroll = "e.status AS my_enrollment_status";
            joinEnroll = "LEFT JOIN enrollments e ON e.course_id = c.id AND e.user_id = :userId";
            params.addValue("userId", userId);
        }

        String sql = "SELECT c.*, " + selectEnroll + " FROM courses c " + joinEnroll + " "
                + whereSql + " ORDER BY c.start_time ASC";

        List<CourseDto> courses = jdbc.query(sql, params, (rs, i) ->
                mapCourseRow(rs, List.of(), "my_enrollment_status")
        );

        if (includeAll || courses.size() <= 1) {
            return courses;
        }

        Map<String, Integer> affinity = new HashMap<>();
        if (userId != null && !userId.isEmpty()) {
            jdbc.query(
                    """
                    SELECT c.category, COUNT(*) AS cnt
                    FROM enrollments e
                    INNER JOIN courses c ON c.id = e.course_id
                    WHERE e.user_id = :userId
                    GROUP BY c.category
                    """,
                    Map.of("userId", userId),
                    rs -> {
                        String cat = rs.getString("category");
                        int cnt = rs.getInt("cnt");
                        if (cat != null && !cat.isEmpty() && cnt > 0) {
                            affinity.put(cat, cnt);
                        }
                    }
            );
        }

        return rankingEngine.rankPublicCourses(courses, sort, affinity);
    }

    public CourseDto getCourseById(String courseId, String userId) {
        MapSqlParameterSource params = new MapSqlParameterSource("id", courseId);
        String selectEnroll = "NULL AS my_enrollment_status";
        String joinEnroll = "";
        if (userId != null && !userId.isEmpty()) {
            selectEnroll = "e.status AS my_enrollment_status";
            joinEnroll = "LEFT JOIN enrollments e ON e.course_id = c.id AND e.user_id = :userId";
            params.addValue("userId", userId);
        }

        List<CourseSessionDto> sessions = jdbc.query(
                """
                SELECT id, session_number, start_time, end_time, status, note
                FROM course_sessions
                WHERE course_id = :courseId
                ORDER BY session_number ASC
                """,
                Map.of("courseId", courseId),
                (rs, i) -> new CourseSessionDto(
                        rs.getString("id"),
                        rs.getInt("session_number"),
                        DateTimeUtil.readUtcInstant(rs, "start_time"),
                        DateTimeUtil.readUtcInstant(rs, "end_time"),
                        rs.getString("status"),
                        rs.getString("note")
                )
        );

        String sql = "SELECT c.*, " + selectEnroll + " FROM courses c " + joinEnroll
                + " WHERE c.id = :id LIMIT 1";

        List<CourseDto> rows = jdbc.query(sql, params, (rs, i) ->
                mapCourseRow(rs, sessions, "my_enrollment_status")
        );
        if (rows.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "找不到此課程。");
        }
        return rows.get(0);
    }

    @Transactional
    public CourseDto createCourse(Map<String, Object> body, String createdBy) {
        ValidatedCourse validated = validateCoursePayload(body, null, true);
        String id = UUID.randomUUID().toString();
        String initialStatus = "draft".equals(validated.status) ? "draft" : "pending_review";

        MapSqlParameterSource params = validated.toSqlParams()
                .addValue("id", id)
                .addValue("status", initialStatus)
                .addValue("createdBy", createdBy);

        jdbc.update(
                """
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
                """,
                params
        );

        for (PlannedSession s : validated.sessions) {
            jdbc.update(
                    """
                    INSERT INTO course_sessions (
                      id, course_id, session_number, start_time, end_time, status, note
                    ) VALUES (
                      :id, :courseId, :sessionNumber, :startTime, :endTime, :status, :note
                    )
                    """,
                    new MapSqlParameterSource()
                            .addValue("id", UUID.randomUUID().toString())
                            .addValue("courseId", id)
                            .addValue("sessionNumber", s.sessionNumber)
                            .addValue("startTime", DateTimeUtil.toMySqlUtc(s.startTime))
                            .addValue("endTime", DateTimeUtil.toMySqlUtc(s.endTime))
                            .addValue("status", s.status)
                            .addValue("note", s.note)
            );
        }

        jdbc.update(
                """
                INSERT INTO course_review_events (
                  id, course_id, decision, revision_number, notes, reviewer_id
                ) VALUES (
                  :id, :courseId, 'submitted', 1, NULL, :actorUserId
                )
                """,
                new MapSqlParameterSource()
                        .addValue("id", UUID.randomUUID().toString())
                        .addValue("courseId", id)
                        .addValue("actorUserId", createdBy)
        );

        return getCourseById(id, null);
    }

    @Transactional
    public CourseDto reviewCourse(String courseId, String reviewerId, String decision, String notes) {
        if (!Set.of("approved", "needs_revision", "rejected").contains(decision)) {
            throw new ApiException(
                    HttpStatus.BAD_REQUEST,
                    "decision 必須為 \"approved\"、\"needs_revision\" 或 \"rejected\"。"
            );
        }

        String trimmedNotes = notes == null ? "" : notes.trim();
        if (("needs_revision".equals(decision) || "rejected".equals(decision)) && trimmedNotes.isEmpty()) {
            throw new ApiException(
                    HttpStatus.BAD_REQUEST,
                    "needs_revision".equals(decision)
                            ? "選擇「需修改」時，請填寫修改建議說明。"
                            : "選擇「退件拒絕」時，請填寫退件原因。"
            );
        }

        CourseDto existing = getCourseById(courseId, null);
        if ("cancelled".equals(existing.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "已取消的課程無法審核，請先調整狀態。");
        }

        String nextStatus = switch (decision) {
            case "approved" -> "published";
            case "needs_revision" -> "needs_revision";
            default -> "rejected";
        };
        String storedNotes = trimmedNotes.isEmpty() ? null : trimmedNotes;

        jdbc.update(
                """
                UPDATE courses
                SET status = :status,
                    review_notes = :reviewNotes,
                    verified_by = :reviewerId,
                    verified_at = UTC_TIMESTAMP()
                WHERE id = :id
                """,
                new MapSqlParameterSource()
                        .addValue("id", courseId)
                        .addValue("status", nextStatus)
                        .addValue("reviewNotes", storedNotes)
                        .addValue("reviewerId", reviewerId)
        );

        jdbc.update(
                """
                INSERT INTO course_review_events (
                  id, course_id, decision, revision_number, notes, reviewer_id
                ) VALUES (
                  :id, :courseId, :decision, :revisionNumber, :notes, :reviewerId
                )
                """,
                new MapSqlParameterSource()
                        .addValue("id", UUID.randomUUID().toString())
                        .addValue("courseId", courseId)
                        .addValue("decision", decision)
                        .addValue("revisionNumber", existing.revisionNumber())
                        .addValue("notes", storedNotes)
                        .addValue("reviewerId", reviewerId)
        );

        return getCourseById(courseId, null);
    }

    @Transactional
    public CourseDto updateCourse(String courseId, Map<String, Object> body, String actorUserId) {
        CourseDto existing = getCourseById(courseId, null);
        ValidatedCourse validated = validateCoursePayload(body, existing, false);

        if (validated.capacity < existing.enrolledCount()) {
            throw new ApiException(
                    HttpStatus.CONFLICT,
                    "名額上限不可小於目前已報名人數（" + existing.enrolledCount() + " 人）。"
            );
        }

        boolean isResubmit = ("needs_revision".equals(existing.status()) || "rejected".equals(existing.status()))
                && "pending_review".equals(validated.status);
        int nextRevision = isResubmit ? existing.revisionNumber() + 1 : existing.revisionNumber();
        boolean clearReviewNotes = isResubmit
                || (!"pending_review".equals(existing.status()) && "pending_review".equals(validated.status));

        Map<String, Object> changes = computeCourseDiff(existing, validated);

        MapSqlParameterSource params = validated.toSqlParams()
                .addValue("id", courseId)
                .addValue("revisionNumber", nextRevision)
                .addValue("clearReviewNotes", clearReviewNotes ? 1 : 0);

        jdbc.update(
                """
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
                """,
                params
        );

        boolean hasExplicitSkippedDates = body.containsKey("skippedDates");
        Map<String, String> preservedCancelled = new HashMap<>();
        if (!hasExplicitSkippedDates) {
            jdbc.query(
                    """
                    SELECT start_time, note
                    FROM course_sessions
                    WHERE course_id = :courseId AND status = 'cancelled'
                    """,
                    Map.of("courseId", courseId),
                    rs -> {
                        Instant st = DateTimeUtil.readUtcInstant(rs, "start_time");
                        if (st != null) {
                            preservedCancelled.put(DateTimeUtil.toMySqlUtc(st), rs.getString("note"));
                        }
                    }
            );
        }

        jdbc.update("DELETE FROM course_sessions WHERE course_id = :courseId", Map.of("courseId", courseId));

        int activeCount = 0;
        for (PlannedSession s : validated.sessions) {
            String utcStart = DateTimeUtil.toMySqlUtc(s.startTime);
            boolean keepCancelled = !hasExplicitSkippedDates && preservedCancelled.containsKey(utcStart);
            String sessionStatus = keepCancelled ? "cancelled" : s.status;
            String sessionNote = keepCancelled ? preservedCancelled.get(utcStart) : s.note;
            if ("scheduled".equals(sessionStatus)) {
                activeCount++;
            }
            jdbc.update(
                    """
                    INSERT INTO course_sessions (
                      id, course_id, session_number, start_time, end_time, status, note
                    ) VALUES (
                      :id, :courseId, :sessionNumber, :startTime, :endTime, :status, :note
                    )
                    """,
                    new MapSqlParameterSource()
                            .addValue("id", UUID.randomUUID().toString())
                            .addValue("courseId", courseId)
                            .addValue("sessionNumber", s.sessionNumber)
                            .addValue("startTime", utcStart)
                            .addValue("endTime", DateTimeUtil.toMySqlUtc(s.endTime))
                            .addValue("status", sessionStatus)
                            .addValue("note", sessionNote)
            );
        }

        jdbc.update(
                "UPDATE courses SET total_sessions = :total WHERE id = :id",
                Map.of("total", Math.max(1, activeCount), "id", courseId)
        );

        String changesJson = null;
        if (!changes.isEmpty()) {
            try {
                changesJson = objectMapper.writeValueAsString(changes);
            } catch (Exception ignored) {
            }
        }

        jdbc.update(
                """
                INSERT INTO course_review_events (
                  id, course_id, decision, revision_number, notes, changes_json, reviewer_id
                ) VALUES (
                  :id, :courseId, :decision, :revisionNumber, NULL, :changesJson, :actorUserId
                )
                """,
                new MapSqlParameterSource()
                        .addValue("id", UUID.randomUUID().toString())
                        .addValue("courseId", courseId)
                        .addValue("decision", isResubmit ? "resubmitted" : "edited")
                        .addValue("revisionNumber", nextRevision)
                        .addValue("changesJson", changesJson)
                        .addValue("actorUserId", actorUserId)
        );

        return getCourseById(courseId, null);
    }

    @Transactional
    public CourseDto updateSessionStatus(
            String courseId,
            String sessionId,
            String status,
            String actorUserId,
            String note
    ) {
        if (!"scheduled".equals(status) && !"cancelled".equals(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "status must be \"scheduled\" or \"cancelled\".");
        }

        CourseDto existing = getCourseById(courseId, null);
        CourseSessionDto target = existing.sessions().stream()
                .filter(s -> s.id().equals(sessionId))
                .findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "找不到此堂次紀錄。"));

        String trimmedNote = note == null ? "" : note.trim();
        String storedNote = ("cancelled".equals(status) && !trimmedNote.isEmpty()) ? trimmedNote : null;

        jdbc.update(
                """
                UPDATE course_sessions
                SET status = :status,
                    note = :note
                WHERE id = :sessionId AND course_id = :courseId
                """,
                new MapSqlParameterSource()
                        .addValue("status", status)
                        .addValue("note", storedNote)
                        .addValue("sessionId", sessionId)
                        .addValue("courseId", courseId)
        );

        Integer activeCnt = jdbc.queryForObject(
                """
                SELECT COUNT(*)
                FROM course_sessions
                WHERE course_id = :courseId AND status = 'scheduled'
                """,
                Map.of("courseId", courseId),
                Integer.class
        );
        int safeTotal = (activeCnt != null && activeCnt > 0) ? activeCnt : 1;

        jdbc.update(
                "UPDATE courses SET total_sessions = :total WHERE id = :id",
                Map.of("total", safeTotal, "id", courseId)
        );

        LocalDate taipeiDate = target.startTime().plus(Duration.ofHours(8)).atZone(ZoneOffset.UTC).toLocalDate();
        String auditNote = "cancelled".equals(status)
                ? "第 " + target.sessionNumber() + " 堂（" + taipeiDate + "）標記停課"
                + (storedNote != null ? "：" + storedNote : "")
                : "第 " + target.sessionNumber() + " 堂（" + taipeiDate + "）恢復正常上課";

        jdbc.update(
                """
                INSERT INTO course_review_events (
                  id, course_id, decision, revision_number, notes, reviewer_id
                ) VALUES (
                  :id, :courseId, 'edited', :revisionNumber, :notes, :actorUserId
                )
                """,
                new MapSqlParameterSource()
                        .addValue("id", UUID.randomUUID().toString())
                        .addValue("courseId", courseId)
                        .addValue("revisionNumber", existing.revisionNumber())
                        .addValue("notes", auditNote)
                        .addValue("actorUserId", actorUserId)
        );

        return getCourseById(courseId, null);
    }

    @Transactional
    public CourseDto cancelCourse(String courseId, String actorUserId) {
        CourseDto existing = getCourseById(courseId, null);
        jdbc.update("UPDATE courses SET status = 'cancelled' WHERE id = :id", Map.of("id", courseId));
        jdbc.update(
                """
                INSERT INTO course_review_events (
                  id, course_id, decision, revision_number, notes, reviewer_id
                ) VALUES (
                  :id, :courseId, 'cancelled', :revisionNumber, NULL, :actorUserId
                )
                """,
                new MapSqlParameterSource()
                        .addValue("id", UUID.randomUUID().toString())
                        .addValue("courseId", courseId)
                        .addValue("revisionNumber", existing.revisionNumber())
                        .addValue("actorUserId", actorUserId)
        );
        return getCourseById(courseId, null);
    }

    public List<CourseHistoryEventDto> getCourseHistory(String courseId) {
        getCourseById(courseId, null);
        return jdbc.query(
                """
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
                """,
                Map.of("courseId", courseId),
                (rs, i) -> {
                    Map<String, Object> parsedChanges = null;
                    String rawJson = rs.getString("changes_json");
                    if (rawJson != null && !rawJson.isBlank()) {
                        try {
                            parsedChanges = objectMapper.readValue(rawJson, new TypeReference<>() {});
                        } catch (Exception ignored) {
                        }
                    }
                    return new CourseHistoryEventDto(
                            rs.getString("id"),
                            rs.getString("decision"),
                            rs.getInt("revision_number"),
                            rs.getString("notes"),
                            parsedChanges,
                            rs.getString("actor_name"),
                            rs.getString("actor_email"),
                            DateTimeUtil.readUtcInstant(rs, "created_at")
                    );
                }
        );
    }

    private Map<String, Object> computeCourseDiff(CourseDto existing, ValidatedCourse next) {
        Map<String, Object> diff = new LinkedHashMap<>();
        putDiff(diff, "title", existing.title(), next.title);
        putDiff(diff, "category", existing.category(), next.category);
        putDiff(diff, "instructorName", existing.instructorName(), next.instructorName);
        putDiff(diff, "locationOrLink", existing.locationOrLink(), next.locationOrLink);
        putDiff(diff, "isOnline", existing.isOnline(), next.isOnline);
        putDiff(diff, "capacity", existing.capacity(), next.capacity);
        putDiff(diff, "priceTwd", existing.priceTwd(), next.priceTwd);
        putDiff(diff, "isFeatured", existing.isFeatured(), next.isFeatured);
        putDiff(diff, "scheduleType", existing.scheduleType(), next.scheduleType);
        String oldDays = String.join(",", existing.recurrenceDays().stream().map(String::valueOf).toList());
        putDiff(diff, "recurrenceDays", oldDays, next.recurrenceDays == null ? "" : next.recurrenceDays);
        putDiff(diff, "seriesEndDate", existing.seriesEndDate(), next.seriesEndDate);
        putDiff(diff, "totalSessions", existing.totalSessions(), next.totalSessions);
        putDiff(diff, "status", existing.status(), next.status);
        if (!Objects.equals(existing.description(), next.description)) {
            diff.put("description", Map.of("from", "(已修改前內容)", "to", "(已更新課程介紹)"));
        }
        return diff;
    }

    private void putDiff(Map<String, Object> diff, String key, Object before, Object after) {
        if (!Objects.equals(before, after)) {
            Map<String, Object> entry = new LinkedHashMap<>();
            entry.put("from", before);
            entry.put("to", after);
            diff.put(key, entry);
        }
    }

    @SuppressWarnings("unchecked")
    private ValidatedCourse validateCoursePayload(Map<String, Object> body, CourseDto existing, boolean isCreate) {
        String title = getTrimmedString(body, "title", existing != null ? existing.title() : "");
        String description = getTrimmedString(body, "description", existing != null ? existing.description() : "");
        String category = getTrimmedString(body, "category", existing != null ? existing.category() : "生活保健");
        if (category.isEmpty()) category = "生活保健";
        String instructorName = getTrimmedString(body, "instructorName", existing != null ? existing.instructorName() : "");
        String coverImageUrl = body.containsKey("coverImageUrl")
                ? trimOrNull(body.get("coverImageUrl"))
                : (existing != null ? existing.coverImageUrl() : null);
        String locationOrLink = getTrimmedString(body, "locationOrLink", existing != null ? existing.locationOrLink() : "");

        boolean isOnline = body.get("isOnline") instanceof Boolean b
                ? b : (existing != null && existing.isOnline());
        boolean isFeatured = body.get("isFeatured") instanceof Boolean b
                ? b : (existing != null && existing.isFeatured());

        String rawStatus = trimOrNull(body.get("status"));
        String status;
        if (rawStatus != null) {
            status = rawStatus;
        } else if (existing != null && "needs_revision".equals(existing.status())) {
            status = "pending_review";
        } else if (existing != null) {
            status = existing.status();
        } else {
            status = isCreate ? "pending_review" : "published";
        }

        String scheduleType = trimOrNull(body.get("scheduleType"));
        if (scheduleType == null) {
            scheduleType = existing != null ? existing.scheduleType() : "single";
        }
        if (!"single".equals(scheduleType) && !"recurring".equals(scheduleType)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "scheduleType 必須為 \"single\" 或 \"recurring\"。");
        }

        Integer capacity = parseIntOrFallback(body.get("capacity"), existing != null ? existing.capacity() : null);
        Integer priceTwd = parseIntOrFallback(body.get("priceTwd"), existing != null ? existing.priceTwd() : 0);
        Integer tzOffsetMinutes = parseIntOrFallback(body.get("timezoneOffsetMinutes"), 480);
        if (tzOffsetMinutes == null) tzOffsetMinutes = 480;

        Instant startTime = body.get("startTime") instanceof String s
                ? DateTimeUtil.parseIsoInstant(s) : (existing != null ? existing.startTime() : null);
        Instant endTime = body.get("endTime") instanceof String s
                ? DateTimeUtil.parseIsoInstant(s) : (existing != null ? existing.endTime() : null);

        if (title.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "請填寫課程名稱。");
        if (description.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "請填寫課程介紹。");
        if (instructorName.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "請填寫講師姓名。");
        if (locationOrLink.isEmpty()) throw new ApiException(HttpStatus.BAD_REQUEST, "請填寫上課地點或線上連結。");
        if (startTime == null || endTime == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "請提供有效的開始與結束時間 (ISO-8601)。");
        }
        if (!endTime.isAfter(startTime)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "結束時間必須晚於開始時間。");
        }
        if (capacity == null || capacity <= 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "名額上限必須大於 0。");
        }
        if (priceTwd == null || priceTwd < 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "課程費用不可為負數。");
        }
        if (!VALID_STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "無效的課程狀態。");
        }

        List<PlannedSession> sessions = new ArrayList<>();
        String recurrenceDaysStr = null;
        String seriesEndDateStr = null;

        if ("recurring".equals(scheduleType)) {
            TreeSet<Integer> daysSet = new TreeSet<>();
            Object rawDays = body.get("recurrenceDays");
            if (rawDays instanceof List<?> list) {
                for (Object item : list) {
                    Integer n = parseIntOrFallback(item, null);
                    if (n != null && n >= 1 && n <= 7) daysSet.add(n);
                }
            } else if (rawDays instanceof String str) {
                daysSet.addAll(parseRecurrenceDays(str));
            } else if (existing != null) {
                daysSet.addAll(existing.recurrenceDays());
            }

            if (daysSet.isEmpty()) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "期課請至少選擇一個每週上課星期。");
            }
            recurrenceDaysStr = String.join(",", daysSet.stream().map(String::valueOf).toList());

            String rawEndDate = trimOrNull(body.get("seriesEndDate"));
            if (rawEndDate == null && existing != null) {
                rawEndDate = existing.seriesEndDate();
            }
            if (rawEndDate == null || !ISO_DATE_PATTERN.matcher(rawEndDate).matches()) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "期課請提供有效的結業日期 (YYYY-MM-DD)。");
            }
            seriesEndDateStr = rawEndDate;

            Duration tzDelta = Duration.ofMinutes(tzOffsetMinutes);
            Duration duration = Duration.between(startTime, endTime);
            LocalDateTime localStart = LocalDateTime.ofInstant(startTime.plus(tzDelta), ZoneOffset.UTC);
            LocalDate startDay = localStart.toLocalDate();
            LocalDate endDay = LocalDate.parse(seriesEndDateStr);

            if (endDay.isBefore(startDay)) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "結業日期不可早於開課日期。");
            }

            Map<String, String> skippedByDate = new HashMap<>();
            Object rawSkipped = body.get("skippedDates");
            if (rawSkipped instanceof List<?> list) {
                for (Object item : list) {
                    if (item instanceof String dStr) {
                        String d = dStr.trim();
                        if (ISO_DATE_PATTERN.matcher(d).matches()) {
                            skippedByDate.put(d, "國定假日停課");
                        }
                    } else if (item instanceof Map<?, ?> m) {
                        String d = trimOrNull(m.get("date"));
                        String n = trimOrNull(m.get("note"));
                        if (d != null && ISO_DATE_PATTERN.matcher(d).matches()) {
                            skippedByDate.put(d, n);
                        }
                    }
                }
            }

            LocalDate cursor = startDay;
            int num = 0;
            while (!cursor.isAfter(endDay)) {
                int isoWeekday = cursor.getDayOfWeek().getValue(); // 1=Mon..7=Sun
                if (daysSet.contains(isoWeekday)) {
                    num++;
                    if (num > 104) {
                        throw new ApiException(
                                HttpStatus.BAD_REQUEST,
                                "單一期課最多支援 104 堂課（約 2 年），請縮短區間。"
                        );
                    }
                    String isoDate = cursor.toString();
                    boolean isSkipped = skippedByDate.containsKey(isoDate);
                    LocalDateTime localSessionStart = cursor.atTime(localStart.getHour(), localStart.getMinute());
                    Instant utcSessionStart = localSessionStart.toInstant(ZoneOffset.UTC).minus(tzDelta);
                    sessions.add(new PlannedSession(
                            num,
                            utcSessionStart,
                            utcSessionStart.plus(duration),
                            isSkipped ? "cancelled" : "scheduled",
                            isSkipped ? skippedByDate.get(isoDate) : null
                    ));
                }
                cursor = cursor.plusDays(1);
            }

            if (sessions.isEmpty()) {
                throw new ApiException(
                        HttpStatus.BAD_REQUEST,
                        "在開課與結業日期區間內，找不到符合所選星期的上課日。"
                );
            }
            long activeCount = sessions.stream().filter(s -> "scheduled".equals(s.status)).count();
            if (activeCount <= 0) {
                throw new ApiException(
                        HttpStatus.BAD_REQUEST,
                        "至少須保留 1 堂正常上課日期，不可將所有堂次皆設為停課。"
                );
            }
            startTime = sessions.get(0).startTime;
            endTime = sessions.get(0).endTime;
        } else {
            sessions.add(new PlannedSession(1, startTime, endTime, "scheduled", null));
        }

        int activeTotal = (int) sessions.stream().filter(s -> "scheduled".equals(s.status)).count();
        return new ValidatedCourse(
                title, description, category, instructorName, coverImageUrl, locationOrLink,
                isOnline, startTime, endTime, scheduleType, recurrenceDaysStr, seriesEndDateStr,
                Math.max(1, activeTotal), capacity, priceTwd, isFeatured, status, sessions
        );
    }

    private static String getTrimmedString(Map<String, Object> body, String key, String fallback) {
        Object val = body.get(key);
        if (val instanceof String s) return s.trim();
        return fallback == null ? "" : fallback;
    }

    private static String trimOrNull(Object val) {
        if (val == null) return null;
        String s = val.toString().trim();
        return s.isEmpty() ? null : s;
    }

    private static Integer parseIntOrFallback(Object raw, Integer fallback) {
        if (raw == null) return fallback;
        if (raw instanceof Number n) return n.intValue();
        try {
            return Integer.parseInt(raw.toString().trim());
        } catch (NumberFormatException e) {
            return fallback;
        }
    }

    private record PlannedSession(
            int sessionNumber,
            Instant startTime,
            Instant endTime,
            String status,
            String note
    ) {}

    private record ValidatedCourse(
            String title,
            String description,
            String category,
            String instructorName,
            String coverImageUrl,
            String locationOrLink,
            boolean isOnline,
            Instant startTime,
            Instant endTime,
            String scheduleType,
            String recurrenceDays,
            String seriesEndDate,
            int totalSessions,
            int capacity,
            int priceTwd,
            boolean isFeatured,
            String status,
            List<PlannedSession> sessions
    ) {
        MapSqlParameterSource toSqlParams() {
            return new MapSqlParameterSource()
                    .addValue("title", title)
                    .addValue("description", description)
                    .addValue("category", category)
                    .addValue("instructorName", instructorName)
                    .addValue("coverImageUrl", coverImageUrl)
                    .addValue("locationOrLink", locationOrLink)
                    .addValue("isOnline", isOnline ? 1 : 0)
                    .addValue("startTime", DateTimeUtil.toMySqlUtc(startTime))
                    .addValue("endTime", DateTimeUtil.toMySqlUtc(endTime))
                    .addValue("scheduleType", scheduleType)
                    .addValue("recurrenceDays", recurrenceDays)
                    .addValue("seriesEndDate", seriesEndDate)
                    .addValue("totalSessions", totalSessions)
                    .addValue("capacity", capacity)
                    .addValue("priceTwd", priceTwd)
                    .addValue("isFeatured", isFeatured ? 1 : 0)
                    .addValue("status", status);
        }
    }
}
