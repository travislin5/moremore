package com.seniorcourse.auth;

import com.fasterxml.jackson.annotation.JsonInclude;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;

@JsonInclude(JsonInclude.Include.ALWAYS)
public record UserDto(
        String id,
        String email,
        String displayName,
        String firstName,
        String lastName,
        String avatarUrl,
        String phoneNumber,
        String role,
        String signupMethod,
        Instant privacyAcceptedAt,
        String privacyPolicyVersion,
        Instant createdAt
) {
    public Map<String, Object> toJsonMap() {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("id", id);
        map.put("email", email == null ? "" : email);
        map.put("displayName", displayName == null ? "" : displayName);
        map.put("firstName", firstName);
        map.put("lastName", lastName);
        map.put("avatarUrl", avatarUrl);
        map.put("phoneNumber", phoneNumber);
        map.put("role", role == null ? "user" : role);
        map.put("signupMethod", signupMethod == null ? "phone" : signupMethod);
        if (privacyAcceptedAt != null) {
            map.put("privacyAcceptedAt", privacyAcceptedAt.toString());
        }
        if (privacyPolicyVersion != null) {
            map.put("privacyPolicyVersion", privacyPolicyVersion);
        }
        if (createdAt != null) {
            map.put("createdAt", createdAt.toString());
        }
        return map;
    }
}
