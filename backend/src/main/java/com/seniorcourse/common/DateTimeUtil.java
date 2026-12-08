package com.seniorcourse.common;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;

public final class DateTimeUtil {

    public static final DateTimeFormatter MYSQL_DATETIME_FMT =
            DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss").withZone(ZoneOffset.UTC);

    private DateTimeUtil() {
    }

    public static String toMySqlUtc(Instant instant) {
        return MYSQL_DATETIME_FMT.format(instant);
    }

    public static Instant parseIsoInstant(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String s = raw.trim();
        try {
            return Instant.parse(s);
        } catch (Exception ignored) {
        }
        try {
            return OffsetDateTime.parse(s).toInstant();
        } catch (Exception ignored) {
        }
        try {
            String normalized = s.contains("T") ? s : s.replace(' ', 'T');
            return LocalDateTime.parse(normalized).toInstant(ZoneOffset.UTC);
        } catch (Exception ignored) {
            return null;
        }
    }

    public static Instant readUtcInstant(ResultSet rs, String column) throws SQLException {
        Object obj = rs.getObject(column);
        if (obj == null) {
            return null;
        }
        if (obj instanceof Timestamp ts) {
            return ts.toLocalDateTime().toInstant(ZoneOffset.UTC);
        }
        if (obj instanceof LocalDateTime ldt) {
            return ldt.toInstant(ZoneOffset.UTC);
        }
        if (obj instanceof OffsetDateTime odt) {
            return odt.toInstant();
        }
        if (obj instanceof Instant inst) {
            return inst;
        }
        return parseIsoInstant(obj.toString());
    }

    public static String readIsoDate(ResultSet rs, String column) throws SQLException {
        Object obj = rs.getObject(column);
        if (obj == null) {
            return null;
        }
        if (obj instanceof java.sql.Date sqlDate) {
            return sqlDate.toLocalDate().toString();
        }
        if (obj instanceof LocalDate ld) {
            return ld.toString();
        }
        String raw = obj.toString().trim();
        if (raw.isEmpty()) {
            return null;
        }
        return raw.split("[ T]")[0];
    }

    public static Instant effectiveCourseEndUtc(Instant endTime, String seriesEndDate) {
        if (seriesEndDate != null && !seriesEndDate.isBlank()) {
            String dateOnly = seriesEndDate.trim().split("[ T]")[0];
            try {
                LocalDate d = LocalDate.parse(dateOnly);
                return d.atTime(23, 59, 59).toInstant(ZoneOffset.UTC);
            } catch (Exception ignored) {
            }
        }
        return endTime;
    }
}
