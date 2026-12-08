package com.seniorcourse.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.Arrays;
import java.util.Set;
import java.util.stream.Collectors;

@Component
public class AppProperties {

    private final String jwtSecret;
    private final String googleClientId;
    private final String lineChannelId;
    private final String lineChannelSecret;
    private final Set<String> adminEmails;

    public AppProperties(
            @Value("${app.jwt-secret}") String jwtSecret,
            @Value("${app.google-client-id:}") String googleClientId,
            @Value("${app.line-channel-id:}") String lineChannelId,
            @Value("${app.line-channel-secret:}") String lineChannelSecret,
            @Value("${app.admin-emails:}") String adminEmailsRaw
    ) {
        this.jwtSecret = jwtSecret == null ? "" : jwtSecret.trim();
        this.googleClientId = googleClientId == null ? "" : googleClientId.trim();
        this.lineChannelId = lineChannelId == null ? "" : lineChannelId.trim();
        this.lineChannelSecret = lineChannelSecret == null ? "" : lineChannelSecret.trim();
        this.adminEmails = Arrays.stream((adminEmailsRaw == null ? "" : adminEmailsRaw).split(","))
                .map(s -> s.trim().toLowerCase())
                .filter(s -> !s.isEmpty())
                .collect(Collectors.toUnmodifiableSet());
    }

    public String getJwtSecret() {
        return jwtSecret;
    }

    public String getGoogleClientId() {
        return googleClientId;
    }

    public String getLineChannelId() {
        return lineChannelId;
    }

    public String getLineChannelSecret() {
        return lineChannelSecret;
    }

    public Set<String> getAdminEmails() {
        return adminEmails;
    }
}
