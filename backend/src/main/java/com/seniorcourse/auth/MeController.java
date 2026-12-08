package com.seniorcourse.auth;

import com.seniorcourse.common.ApiException;
import com.seniorcourse.common.ApiResponse;
import com.seniorcourse.course.CourseDtos.UserEnrollmentDto;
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
@RequestMapping("/api/v1")
public class MeController {

    private final AuthService authService;
    private final EnrollmentService enrollmentService;

    public MeController(AuthService authService, EnrollmentService enrollmentService) {
        this.authService = authService;
        this.enrollmentService = enrollmentService;
    }

    @PostMapping("/me/complete-profile")
    public ResponseEntity<Map<String, Object>> completeProfile(
            @RequestBody Map<String, Object> body,
            HttpServletRequest request
    ) {
        AuthUser authUser = AuthContext.requireAuth(request);
        String phone = body.get("phoneNumber") != null ? body.get("phoneNumber").toString() : "";
        String firstName = body.get("firstName") != null ? body.get("firstName").toString() : null;
        String lastName = body.get("lastName") != null ? body.get("lastName").toString() : null;
        String email = body.get("email") != null ? body.get("email").toString() : null;
        String displayName = body.get("displayName") != null ? body.get("displayName").toString() : null;
        boolean privacyAccepted = Boolean.TRUE.equals(body.get("privacyAccepted"));
        String policyVersion = body.get("privacyPolicyVersion") != null
                ? body.get("privacyPolicyVersion").toString()
                : null;

        UserDto updated = authService.completeProfile(
                authUser.id(), phone, firstName, lastName, email, displayName,
                privacyAccepted, policyVersion
        );
        return ApiResponse.ok(Map.of("user", updated.toJsonMap()));
    }

    @GetMapping("/me/enrollments")
    public ResponseEntity<Map<String, Object>> myEnrollments(HttpServletRequest request) {
        AuthUser authUser = AuthContext.requireAuth(request);
        List<UserEnrollmentDto> list = enrollmentService.getUserEnrollments(authUser.id());
        return ApiResponse.ok(list.stream().map(UserEnrollmentDto::toJsonMap).toList());
    }

    @GetMapping("/users/{userId}/enrollments")
    public ResponseEntity<Map<String, Object>> userEnrollments(
            @PathVariable String userId,
            HttpServletRequest request
    ) {
        AuthUser authUser = AuthContext.requireAuth(request);
        if (!authUser.isVendorAdmin() && !authUser.id().equals(userId)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "無權查看其他學員的報名紀錄。");
        }
        List<UserEnrollmentDto> list = enrollmentService.getUserEnrollments(userId);
        return ApiResponse.ok(list.stream().map(UserEnrollmentDto::toJsonMap).toList());
    }
}
