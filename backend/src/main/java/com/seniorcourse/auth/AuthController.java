package com.seniorcourse.auth;

import com.seniorcourse.common.ApiResponse;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/dev-login")
    public ResponseEntity<Map<String, Object>> devLogin(@RequestBody(required = false) Map<String, Object> body) {
        String role = body != null && body.get("role") != null ? body.get("role").toString() : "user";
        String email = body != null && body.get("email") != null ? body.get("email").toString() : null;
        return ApiResponse.ok(authService.devLogin(role, email));
    }

    @PostMapping("/google")
    public ResponseEntity<Map<String, Object>> googleLogin(@RequestBody Map<String, Object> body) {
        String idToken = body.get("idToken") != null ? body.get("idToken").toString() : null;
        String accessToken = body.get("accessToken") != null ? body.get("accessToken").toString() : null;
        return ApiResponse.ok(authService.googleLogin(idToken, accessToken));
    }

    @PostMapping("/line")
    public ResponseEntity<Map<String, Object>> lineLogin(@RequestBody Map<String, Object> body) {
        String code = body.get("code") != null ? body.get("code").toString() : "";
        String redirectUri = body.get("redirectUri") != null ? body.get("redirectUri").toString() : "";
        return ApiResponse.ok(authService.lineLogin(code, redirectUri));
    }
}
