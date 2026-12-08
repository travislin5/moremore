package com.seniorcourse.course;

import com.seniorcourse.common.ApiException;
import com.seniorcourse.common.ApiResponse;
import com.seniorcourse.course.CourseDtos.CourseDto;
import com.seniorcourse.course.CourseDtos.CourseHistoryEventDto;
import com.seniorcourse.course.CourseDtos.CourseRosterResponseDto;
import com.seniorcourse.course.CourseDtos.RosterEntryDto;
import com.seniorcourse.enrollment.EnrollmentService;
import com.seniorcourse.security.AuthContext;
import com.seniorcourse.security.AuthUser;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/courses")
public class CourseController {

    private final CourseService courseService;
    private final EnrollmentService enrollmentService;

    public CourseController(CourseService courseService, EnrollmentService enrollmentService) {
        this.courseService = courseService;
        this.enrollmentService = enrollmentService;
    }

    @GetMapping
    public ResponseEntity<Map<String, Object>> listCourses(
            @RequestParam(required = false) String category,
            @RequestParam(defaultValue = "recommended") String sort,
            @RequestParam(defaultValue = "false") boolean includeAll,
            HttpServletRequest request
    ) {
        AuthUser authUser = AuthContext.optional(request);
        boolean effectiveAll = includeAll && authUser != null && authUser.isVendorAdmin();
        List<CourseDto> courses = courseService.listCourses(
                category,
                authUser != null ? authUser.id() : null,
                effectiveAll,
                sort
        );
        return ApiResponse.ok(courses.stream().map(CourseDto::toJsonMap).toList());
    }

    @PostMapping
    public ResponseEntity<Map<String, Object>> createCourse(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        AuthUser admin = AuthContext.requireVendorAdmin(request);
        CourseDto created = courseService.createCourse(body, admin.id());
        return ApiResponse.created(created.toJsonMap());
    }

    @GetMapping("/{id}")
    public ResponseEntity<Map<String, Object>> getCourse(
            @PathVariable String id,
            HttpServletRequest request
    ) {
        AuthUser authUser = AuthContext.optional(request);
        CourseDto course = courseService.getCourseById(id, authUser != null ? authUser.id() : null);
        boolean isAdmin = authUser != null && authUser.isVendorAdmin();
        boolean isEnrolled = "confirmed".equals(course.myEnrollmentStatus());
        if (!isAdmin && !"published".equals(course.status()) && !isEnrolled) {
            throw new ApiException(HttpStatus.NOT_FOUND, "找不到此課程或課程尚未公開。");
        }
        return ApiResponse.ok(course.toJsonMap());
    }

    @PutMapping("/{id}")
    public ResponseEntity<Map<String, Object>> updateCourse(
            @PathVariable String id,
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        AuthUser admin = AuthContext.requireVendorAdmin(request);
        CourseDto updated = courseService.updateCourse(id, body, admin.id());
        return ApiResponse.ok(updated.toJsonMap());
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Map<String, Object>> cancelCourse(
            @PathVariable String id,
            HttpServletRequest request
    ) {
        AuthUser admin = AuthContext.requireVendorAdmin(request);
        CourseDto cancelled = courseService.cancelCourse(id, admin.id());
        return ApiResponse.ok(cancelled.toJsonMap());
    }

    @PostMapping("/{id}/verify")
    public ResponseEntity<Map<String, Object>> verifyCourse(
            @PathVariable String id,
            @RequestBody(required = false) Map<String, Object> body,
            HttpServletRequest request
    ) {
        AuthUser admin = AuthContext.requireVendorAdmin(request);
        String decision = (body != null && body.get("decision") != null)
                ? body.get("decision").toString().trim()
                : "approved";
        String notes = (body != null && body.get("notes") != null)
                ? body.get("notes").toString()
                : null;
        CourseDto reviewed = courseService.reviewCourse(id, admin.id(), decision, notes);
        return ApiResponse.ok(reviewed.toJsonMap());
    }

    @GetMapping("/{id}/history")
    public ResponseEntity<Map<String, Object>> getHistory(
            @PathVariable String id,
            HttpServletRequest request
    ) {
        AuthContext.requireVendorAdmin(request);
        List<CourseHistoryEventDto> events = courseService.getCourseHistory(id);
        return ApiResponse.ok(events.stream().map(CourseHistoryEventDto::toJsonMap).toList());
    }

    @PutMapping("/{id}/sessions/{sessionId}")
    public ResponseEntity<Map<String, Object>> updateSession(
            @PathVariable String id,
            @PathVariable String sessionId,
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        AuthUser admin = AuthContext.requireVendorAdmin(request);
        String status = body.get("status") != null ? body.get("status").toString().trim() : "";
        String note = body.get("note") != null ? body.get("note").toString() : null;
        CourseDto updated = courseService.updateSessionStatus(id, sessionId, status, admin.id(), note);
        return ApiResponse.ok(updated.toJsonMap());
    }

    @PostMapping("/{id}/enroll")
    public ResponseEntity<Map<String, Object>> enroll(
            @PathVariable String id,
            HttpServletRequest request
    ) {
        AuthUser user = AuthContext.requireAuth(request);
        CourseDto updated = enrollmentService.enroll(id, user.id());
        return ApiResponse.ok(updated.toJsonMap());
    }

    @PostMapping("/{id}/unenroll")
    public ResponseEntity<Map<String, Object>> unenroll(
            @PathVariable String id,
            HttpServletRequest request
    ) {
        AuthUser user = AuthContext.requireAuth(request);
        CourseDto updated = enrollmentService.unenroll(id, user.id());
        return ApiResponse.ok(updated.toJsonMap());
    }

    @GetMapping("/{id}/roster")
    public ResponseEntity<Map<String, Object>> getRoster(
            @PathVariable String id,
            @RequestParam(defaultValue = "all") String status,
            @RequestParam(defaultValue = "50") int limit,
            @RequestParam(defaultValue = "0") int offset,
            HttpServletRequest request
    ) {
        AuthContext.requireVendorAdmin(request);
        CourseRosterResponseDto roster = enrollmentService.getCourseRoster(id, status, limit, offset);
        return ApiResponse.ok(roster.toJsonMap());
    }

    @PostMapping("/{id}/enrollments/{enrollmentId}/attendance")
    public ResponseEntity<Map<String, Object>> updateAttendance(
            @PathVariable String id,
            @PathVariable String enrollmentId,
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        AuthUser admin = AuthContext.requireVendorAdmin(request);
        String attendanceStatus = body.get("attendanceStatus") != null
                ? body.get("attendanceStatus").toString().trim()
                : "";
        RosterEntryDto updated = enrollmentService.updateAttendance(
                id, enrollmentId, attendanceStatus, admin.id()
        );
        return ApiResponse.ok(updated.toJsonMap());
    }
}
