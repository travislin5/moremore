package com.seniorcourse.course;

import com.seniorcourse.course.CourseDtos.CourseDto;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;

class CourseRankingEngineTest {

    private final CourseRankingEngine engine = new CourseRankingEngine();

    private CourseDto sampleCourse(
            String id,
            String category,
            int capacity,
            int enrolled,
            int priceTwd,
            boolean featured,
            String myEnrollStatus,
            Instant startTime
    ) {
        return new CourseDto(
                id,
                "Course " + id,
                "Desc",
                category,
                "Teacher",
                null,
                "Room 1",
                false,
                startTime,
                startTime.plus(2, ChronoUnit.HOURS),
                "single",
                List.of(),
                null,
                1,
                capacity,
                enrolled,
                priceTwd,
                featured,
                "published",
                1,
                null,
                null,
                null,
                startTime.minus(10, ChronoUnit.DAYS),
                startTime.minus(10, ChronoUnit.DAYS),
                myEnrollStatus,
                List.of()
        );
    }

    @Test
    void recommendedPrioritizesFeaturedAndDemotesEnrolledAndFull() {
        Instant now = Instant.parse("2026-12-01T00:00:00Z");
        CourseDto full = sampleCourse("full", "數位科技", 5, 5, 0, true, null, now.plus(1, ChronoUnit.DAYS));
        CourseDto enrolled = sampleCourse("enrolled", "數位科技", 10, 2, 0, true, "confirmed", now.plus(2, ChronoUnit.DAYS));
        CourseDto openPlain = sampleCourse("plain", "生活保健", 20, 0, 0, false, null, now.plus(2, ChronoUnit.DAYS));
        CourseDto openFeatured = sampleCourse("featured", "數位科技", 20, 2, 300, true, null, now.plus(10, ChronoUnit.DAYS));

        List<CourseDto> ranked = engine.rankPublicCourses(
                List.of(full, enrolled, openPlain, openFeatured),
                "recommended",
                Map.of(),
                now
        );

        assertEquals(List.of("featured", "plain", "enrolled", "full"),
                ranked.stream().map(CourseDto::id).toList());
    }

    @Test
    void freeFirstOrdersByPriceAndKeepsFullLast() {
        Instant now = Instant.parse("2026-12-01T00:00:00Z");
        CourseDto fullFree = sampleCourse("fullFree", "藝文手作", 4, 4, 0, false, null, now.plus(1, ChronoUnit.DAYS));
        CourseDto paid = sampleCourse("paid", "數位科技", 10, 1, 500, false, null, now.plus(1, ChronoUnit.DAYS));
        CourseDto free = sampleCourse("free", "生活保健", 10, 0, 0, false, null, now.plus(5, ChronoUnit.DAYS));

        List<CourseDto> ranked = engine.rankPublicCourses(
                List.of(fullFree, paid, free),
                "free_first",
                Map.of(),
                now
        );

        assertEquals(List.of("free", "paid", "fullFree"),
                ranked.stream().map(CourseDto::id).toList());
    }
}
