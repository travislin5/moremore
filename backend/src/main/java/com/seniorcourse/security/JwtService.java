package com.seniorcourse.security;

import com.seniorcourse.config.AppProperties;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.Date;

@Service
public class JwtService {

    private final SecretKey signingKey;

    public JwtService(AppProperties properties) {
        this.signingKey = buildKey(properties.getJwtSecret());
    }

    private static SecretKey buildKey(String secret) {
        byte[] raw = (secret == null ? "" : secret).getBytes(StandardCharsets.UTF_8);
        if (raw.length >= 32) {
            return Keys.hmacShaKeyFor(raw);
        }
        try {
            byte[] hashed = MessageDigest.getInstance("SHA-256").digest(raw);
            return Keys.hmacShaKeyFor(hashed);
        } catch (Exception e) {
            throw new IllegalStateException("Failed to initialize JWT signing key", e);
        }
    }

    public String signToken(String userId, String email, String role, Duration expiresIn) {
        Instant now = Instant.now();
        return Jwts.builder()
                .subject(userId)
                .claim("email", email == null ? "" : email)
                .claim("role", role == null ? "user" : role)
                .issuedAt(Date.from(now))
                .expiration(Date.from(now.plus(expiresIn)))
                .signWith(signingKey, Jwts.SIG.HS256)
                .compact();
    }

    public AuthUser verifyToken(String token) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(signingKey)
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            String id = claims.getSubject();
            String email = claims.get("email", String.class);
            String role = claims.get("role", String.class);
            if (id == null || email == null || role == null) {
                return null;
            }
            return new AuthUser(id, email, role);
        } catch (JwtException | IllegalArgumentException ex) {
            return null;
        }
    }
}
