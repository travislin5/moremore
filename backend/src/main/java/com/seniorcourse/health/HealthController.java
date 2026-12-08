package com.seniorcourse.health;

import com.seniorcourse.common.ApiResponse;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;

@RestController
@RequestMapping("/api/v1")
public class HealthController {

    private final JdbcTemplate jdbc;

    public HealthController(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @GetMapping("/health")
    public ResponseEntity<Map<String, Object>> health() {
        try {
            Integer ping = jdbc.queryForObject("SELECT 1", Integer.class);
            boolean dbOk = ping != null && ping == 1;
            Map<String, Object> data = new LinkedHashMap<>();
            data.put("status", dbOk ? "ok" : "degraded");
            data.put("database", dbOk ? "connected" : "unreachable");
            data.put("timestamp", Instant.now().toString());
            return ApiResponse.ok(data);
        } catch (Exception e) {
            return ApiResponse.error(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Database connection failed: " + e.getMessage()
            );
        }
    }
}
