package com.seniorcourse.course;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

public final class CourseDtos {

    private CourseDtos() {
    }

    public record CourseSessionDto(
            String id,
            int sessionNumber,
            Instant startTime,
            Instant endTime,
            String status,
            String note
    ) {
        public Map<String, Object> toJsonMap() {
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("id", id);
            map.put("sessionNumber", sessionNumber);
            map.put("startTime", startTime.toString());
            map.put("endTime", endTime.toString());
            map.put("status", status);
            if (note != null && !note.isEmpty()) {
                map.put("note", note);
            }
            return map;
        }
    }

    public record CourseDto(
            String id,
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
            List<Integer> recurrenceDays,
            String seriesEndDate,
            int totalSessions,
            int capacity,
            int enrolledCount,
            int priceTwd,
            boolean isFeatured,
            String status,
            int revisionNumber,
            String reviewNotes,
            String createdBy,
            String verifiedBy,
            Instant verifiedAt,
            Instant createdAt,
            String myEnrollmentStatus,
            List<CourseSessionDto> sessions
    ) {
        public int remainingSeats() {
            return Math.max(0, Math.min(capacity, capacity - enrolledCount));
        }

        public Map<String, Object> toJsonMap() {
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("id", id);
            map.put("title", title);
            map.put("description", description);
            map.put("category", category);
            map.put("instructorName", instructorName);
            map.put("coverImageUrl", coverImageUrl);
            map.put("locationOrLink", locationOrLink);
            map.put("isOnline", isOnline);
            map.put("startTime", startTime.toString());
            map.put("endTime", endTime.toString());
            map.put("scheduleType", scheduleType);
            map.put("recurrenceDays", recurrenceDays);
            map.put("seriesEndDate", seriesEndDate);
            map.put("totalSessions", totalSessions);
            map.put("capacity", capacity);
            map.put("enrolledCount", enrolledCount);
            map.put("remainingSeats", remainingSeats());
            map.put("priceTwd", priceTwd);
            map.put("isFeatured", isFeatured);
            map.put("status", status);
            map.put("revisionNumber", revisionNumber);
            map.put("reviewNotes", reviewNotes);
            map.put("createdBy", createdBy);
            map.put("verifiedBy", verifiedBy);
            map.put("verifiedAt", verifiedAt != null ? verifiedAt.toString() : null);
            if (createdAt != null) {
                map.put("createdAt", createdAt.toString());
            }
            map.put("myEnrollmentStatus", myEnrollmentStatus);
            if (sessions != null && !sessions.isEmpty()) {
                map.put("sessions", sessions.stream().map(CourseSessionDto::toJsonMap).toList());
            }
            return map;
        }
    }

    public record CourseHistoryEventDto(
            String id,
            String action,
            int revisionNumber,
            String notes,
            Map<String, Object> changes,
            String actorName,
            String actorEmail,
            Instant createdAt
    ) {
        public Map<String, Object> toJsonMap() {
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("id", id);
            map.put("action", action);
            map.put("revisionNumber", revisionNumber);
            map.put("notes", notes);
            map.put("changes", changes);
            map.put("actorName", actorName);
            map.put("actorEmail", actorEmail);
            map.put("createdAt", createdAt.toString());
            return map;
        }
    }

    public record UserEnrollmentDto(
            String enrollmentId,
            String status,
            String attendanceStatus,
            Instant enrolledAt,
            Instant cancelledAt,
            Instant attendedAt,
            CourseDto course
    ) {
        public Map<String, Object> toJsonMap() {
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("enrollmentId", enrollmentId);
            map.put("status", status);
            map.put("attendanceStatus", attendanceStatus);
            map.put("enrolledAt", enrolledAt.toString());
            map.put("cancelledAt", cancelledAt != null ? cancelledAt.toString() : null);
            map.put("attendedAt", attendedAt != null ? attendedAt.toString() : null);
            map.put("course", course.toJsonMap());
            return map;
        }
    }

    public record RosterEntryDto(
            String enrollmentId,
            String userId,
            String displayName,
            String email,
            String phoneNumber,
            String avatarUrl,
            String status,
            String attendanceStatus,
            Instant enrolledAt,
            Instant cancelledAt,
            Instant attendedAt
    ) {
        public Map<String, Object> toJsonMap() {
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("enrollmentId", enrollmentId);
            map.put("userId", userId);
            map.put("displayName", displayName);
            map.put("email", email);
            map.put("phoneNumber", phoneNumber);
            map.put("avatarUrl", avatarUrl);
            map.put("status", status);
            map.put("attendanceStatus", attendanceStatus);
            map.put("enrolledAt", enrolledAt.toString());
            map.put("cancelledAt", cancelledAt != null ? cancelledAt.toString() : null);
            map.put("attendedAt", attendedAt != null ? attendedAt.toString() : null);
            return map;
        }
    }

    public record EnrollmentEventDto(
            String id,
            String enrollmentId,
            String userId,
            String displayName,
            String email,
            String action,
            Instant createdAt
    ) {
        public Map<String, Object> toJsonMap() {
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("id", id);
            map.put("enrollmentId", enrollmentId);
            map.put("userId", userId);
            map.put("displayName", displayName);
            map.put("email", email);
            map.put("action", action);
            map.put("createdAt", createdAt.toString());
            return map;
        }
    }

    public record CourseRosterResponseDto(
            int confirmedCount,
            int cancelledCount,
            int attendedCount,
            int limit,
            int offset,
            List<RosterEntryDto> entries,
            List<EnrollmentEventDto> events
    ) {
        public Map<String, Object> toJsonMap() {
            Map<String, Object> map = new LinkedHashMap<>();
            map.put("confirmedCount", confirmedCount);
            map.put("cancelledCount", cancelledCount);
            map.put("attendedCount", attendedCount);
            map.put("totalCount", confirmedCount + cancelledCount);
            map.put("limit", limit);
            map.put("offset", offset);
            map.put("entries", entries.stream().map(RosterEntryDto::toJsonMap).toList());
            map.put("events", events.stream().map(EnrollmentEventDto::toJsonMap).toList());
            return map;
        }
    }
}
