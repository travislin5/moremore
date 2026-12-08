package com.seniorcourse.course;

import com.seniorcourse.course.CourseDtos.CourseDto;
import org.springframework.stereotype.Component;

import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;

@Component
public class CourseRankingEngine {

    private static final Set<String> VALID_MODES = Set.of(
            "recommended", "soonest", "popular", "free_first"
    );

    public List<CourseDto> rankPublicCourses(
            List<CourseDto> courses,
            String sort,
            Map<String, Integer> categoryAffinity
    ) {
        return rankPublicCourses(courses, sort, categoryAffinity, Instant.now());
    }

    public List<CourseDto> rankPublicCourses(
            List<CourseDto> courses,
            String sort,
            Map<String, Integer> categoryAffinity,
            Instant nowUtc
    ) {
        String mode = (sort != null && VALID_MODES.contains(sort)) ? sort : "recommended";
        List<CourseDto> ranked = new ArrayList<>(courses);

        ranked.sort((a, b) -> {
            if ("recommended".equals(mode)) {
                int tierCmp = Integer.compare(availabilityTier(a), availabilityTier(b));
                if (tierCmp != 0) return tierCmp;
                int scoreCmp = Double.compare(
                        recommendedScore(b, categoryAffinity, nowUtc),
                        recommendedScore(a, categoryAffinity, nowUtc)
                );
                if (scoreCmp != 0) return scoreCmp;
                return a.startTime().compareTo(b.startTime());
            }

            // Explicit sort modes still keep Full courses below open ones.
            int aFull = a.remainingSeats() <= 0 ? 1 : 0;
            int bFull = b.remainingSeats() <= 0 ? 1 : 0;
            if (aFull != bFull) return Integer.compare(aFull, bFull);

            if ("soonest".equals(mode)) {
                return a.startTime().compareTo(b.startTime());
            }

            if ("popular".equals(mode)) {
                double aRatio = a.capacity() > 0 ? (double) a.enrolledCount() / a.capacity() : 0.0;
                double bRatio = b.capacity() > 0 ? (double) b.enrolledCount() / b.capacity() : 0.0;
                int ratioCmp = Double.compare(bRatio, aRatio);
                if (ratioCmp != 0) return ratioCmp;
                int cntCmp = Integer.compare(b.enrolledCount(), a.enrolledCount());
                if (cntCmp != 0) return cntCmp;
                return a.startTime().compareTo(b.startTime());
            }

            // free_first
            int priceCmp = Integer.compare(a.priceTwd(), b.priceTwd());
            if (priceCmp != 0) return priceCmp;
            return a.startTime().compareTo(b.startTime());
        });

        return ranked;
    }

    private int availabilityTier(CourseDto c) {
        boolean isEnrolled = "confirmed".equals(c.myEnrollmentStatus());
        boolean isFull = c.remainingSeats() <= 0;
        if (!isFull && !isEnrolled) return 0; // Open & discoverable first
        if (isEnrolled) return 1;             // Already in "我的課"
        return 2;                             // Full classes pushed to bottom
    }

    public double recommendedScore(
            CourseDto c,
            Map<String, Integer> categoryAffinity,
            Instant nowUtc
    ) {
        double score = 0.0;

        // 1. Editorial Spotlight (Admin Featured)
        if (c.isFeatured()) {
            score += 100.0;
        }

        // 2. Personal Category Affinity (past/current enrollments)
        int pastCount = categoryAffinity.getOrDefault(c.category(), 0);
        if (pastCount > 0) {
            score += Math.min(30, pastCount * 15);
        }

        // 3. Urgency / Time Decay
        double daysUntilStart = Duration.between(nowUtc, c.startTime()).toHours() / 24.0;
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
        if (c.capacity() > 0) {
            double fillRatio = Math.max(0.0, Math.min(1.0, (double) c.enrolledCount() / c.capacity()));
            score += fillRatio * 20.0;
        }
        if (c.remainingSeats() > 0 && c.remainingSeats() <= 3) {
            score += 8.0;
        }

        // 5. Freshness Boost (newly published / verified within 7 days)
        Instant freshAnchor = c.verifiedAt() != null ? c.verifiedAt() : c.createdAt();
        if (freshAnchor != null && Duration.between(freshAnchor, nowUtc).toDays() <= 7) {
            score += 10.0;
        }

        return score;
    }
}
