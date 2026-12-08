package com.seniorcourse.auth;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.seniorcourse.common.ApiException;
import com.seniorcourse.common.DateTimeUtil;
import com.seniorcourse.config.AppProperties;
import com.seniorcourse.security.JwtService;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;

import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Pattern;

@Service
public class AuthService {

    public static final String CURRENT_PRIVACY_POLICY_VERSION = "2026-11-v1";

    private static final Pattern TAIWAN_PHONE_PATTERN = Pattern.compile("^09\\d{8}$");
    private static final Pattern EMAIL_PATTERN = Pattern.compile("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$");
    private static final Pattern CJK_PATTERN = Pattern.compile("[\\u4E00-\\u9FFF]");

    private static final RowMapper<UserDto> USER_ROW_MAPPER = (rs, rowNum) -> new UserDto(
            rs.getString("id"),
            rs.getString("email") == null ? "" : rs.getString("email"),
            rs.getString("display_name") == null ? "" : rs.getString("display_name"),
            rs.getString("first_name"),
            rs.getString("last_name"),
            rs.getString("avatar_url"),
            rs.getString("phone_number"),
            rs.getString("role") == null ? "user" : rs.getString("role"),
            rs.getString("signup_method") == null ? "phone" : rs.getString("signup_method"),
            DateTimeUtil.readUtcInstant(rs, "privacy_accepted_at"),
            rs.getString("privacy_policy_version"),
            DateTimeUtil.readUtcInstant(rs, "created_at")
    );

    private final NamedParameterJdbcTemplate jdbc;
    private final AppProperties props;
    private final JwtService jwtService;
    private final ObjectMapper objectMapper;
    private final HttpClient httpClient;

    public AuthService(
            NamedParameterJdbcTemplate jdbc,
            AppProperties props,
            JwtService jwtService,
            ObjectMapper objectMapper
    ) {
        this.jdbc = jdbc;
        this.props = props;
        this.jwtService = jwtService;
        this.objectMapper = objectMapper;
        this.httpClient = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(10))
                .build();
    }

    private String providerLabel(String method) {
        if (method == null) return "其他登入方式";
        return switch (method) {
            case "google" -> "Google 帳號";
            case "line" -> "LINE 帳號";
            case "phone" -> "手機號碼";
            default -> "其他登入方式";
        };
    }

    private void recordIdentity(String userId, String provider, String providerUserId, String providerEmail) {
        String sql = """
                INSERT INTO user_identities (
                  id, user_id, provider, provider_user_id, provider_email, last_login_at
                )
                VALUES (
                  :id, :userId, :provider, :providerUserId, :providerEmail, UTC_TIMESTAMP()
                )
                ON DUPLICATE KEY UPDATE
                  provider_email = COALESCE(VALUES(provider_email), provider_email),
                  last_login_at = UTC_TIMESTAMP()
                """;
        MapSqlParameterSource params = new MapSqlParameterSource()
                .addValue("id", UUID.randomUUID().toString())
                .addValue("userId", userId)
                .addValue("provider", provider)
                .addValue("providerUserId", providerUserId)
                .addValue("providerEmail", providerEmail);
        jdbc.update(sql, params);
    }

    private UserDto findUserById(String userId) {
        List<UserDto> list = jdbc.query(
                "SELECT * FROM users WHERE id = :id LIMIT 1",
                Map.of("id", userId),
                USER_ROW_MAPPER
        );
        if (list.isEmpty()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "找不到使用者帳號。");
        }
        return list.get(0);
    }

    private Map<String, Object> buildAuthResponse(UserDto user, Duration expiresIn) {
        String token = jwtService.signToken(user.id(), user.email(), user.role(), expiresIn);
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("token", token);
        result.put("user", user.toJsonMap());
        return result;
    }

    public Map<String, Object> devLogin(String role, String email) {
        String resolvedRole = (role == null || role.isBlank()) ? "user" : role.trim();
        if (!"user".equals(resolvedRole) && !"vendor_admin".equals(resolvedRole)) {
            throw new ApiException(
                    HttpStatus.BAD_REQUEST,
                    "role must be either \"user\" or \"vendor_admin\"."
            );
        }

        String targetEmail = (email != null && !email.trim().isEmpty())
                ? email.trim().toLowerCase()
                : ("vendor_admin".equals(resolvedRole)
                ? "admin@seniorcourse.local"
                : "mei.lin@seniorcourse.local");

        List<UserDto> existing = jdbc.query(
                "SELECT * FROM users WHERE email = :email LIMIT 1",
                Map.of("email", targetEmail),
                USER_ROW_MAPPER
        );

        UserDto user;
        if (!existing.isEmpty()) {
            user = existing.get(0);
        } else {
            String id = UUID.randomUUID().toString();
            String displayName = "vendor_admin".equals(resolvedRole) ? "樂齡學堂管理員" : "測試長輩學員";
            jdbc.update(
                    """
                    INSERT INTO users (id, email, display_name, role, signup_method)
                    VALUES (:id, :email, :displayName, :role, 'dev')
                    """,
                    new MapSqlParameterSource()
                            .addValue("id", id)
                            .addValue("email", targetEmail)
                            .addValue("displayName", displayName)
                            .addValue("role", resolvedRole)
            );
            user = findUserById(id);
        }

        return buildAuthResponse(user, Duration.ofDays(7));
    }

    public Map<String, Object> googleLogin(String idToken, String accessToken) {
        String trimmedId = idToken == null ? "" : idToken.trim();
        String trimmedAccess = accessToken == null ? "" : accessToken.trim();
        if (trimmedId.isEmpty() && trimmedAccess.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "idToken or accessToken is required.");
        }

        String googleId;
        String email;
        String name;
        String givenName;
        String familyName;
        String picture;

        if (!trimmedId.isEmpty()) {
            Map<String, Object> payload = getJson(
                    "https://oauth2.googleapis.com/tokeninfo?id_token=" + encode(trimmedId),
                    null,
                    "Google token verification failed."
            );
            String aud = asString(payload.get("aud"));
            if (!props.getGoogleClientId().isEmpty() && !props.getGoogleClientId().equals(aud)) {
                throw new ApiException(HttpStatus.UNAUTHORIZED, "Google token audience mismatch.");
            }
            if (!isTruthy(payload.get("email_verified"))) {
                throw new ApiException(HttpStatus.UNAUTHORIZED, "Google 帳號的 Email 尚未完成驗證。");
            }
            googleId = asString(payload.get("sub"));
            email = lowerOrNull(asString(payload.get("email")));
            name = trimOrNull(asString(payload.get("name")));
            givenName = trimOrNull(asString(payload.get("given_name")));
            familyName = trimOrNull(asString(payload.get("family_name")));
            picture = asString(payload.get("picture"));
        } else {
            Map<String, Object> tokenInfo = getJson(
                    "https://oauth2.googleapis.com/tokeninfo?access_token=" + encode(trimmedAccess),
                    null,
                    "Google access token verification failed."
            );
            String aud = asString(tokenInfo.get("aud"));
            if (aud == null || aud.isEmpty()) {
                aud = asString(tokenInfo.get("azp"));
            }
            if (!props.getGoogleClientId().isEmpty() && !props.getGoogleClientId().equals(aud)) {
                throw new ApiException(HttpStatus.UNAUTHORIZED, "Google token audience mismatch.");
            }

            Map<String, Object> profile = getJson(
                    "https://www.googleapis.com/oauth2/v3/userinfo",
                    "Bearer " + trimmedAccess,
                    "Unable to fetch Google account profile."
            );
            if (!isTruthy(profile.get("email_verified"))) {
                throw new ApiException(HttpStatus.UNAUTHORIZED, "Google 帳號的 Email 尚未完成驗證。");
            }
            googleId = asString(profile.get("sub"));
            email = lowerOrNull(asString(profile.get("email")));
            name = trimOrNull(asString(profile.get("name")));
            givenName = trimOrNull(asString(profile.get("given_name")));
            familyName = trimOrNull(asString(profile.get("family_name")));
            picture = asString(profile.get("picture"));
        }

        if (googleId == null || googleId.isEmpty() || email == null || email.isEmpty()) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "Incomplete Google account profile.");
        }

        boolean isAllowlistedAdmin = props.getAdminEmails().contains(email);

        List<UserDto> existing = jdbc.query(
                """
                SELECT u.*
                FROM users u
                LEFT JOIN user_identities ui
                  ON ui.user_id = u.id
                 AND ui.provider = 'google'
                 AND ui.provider_user_id = :googleId
                WHERE ui.id IS NOT NULL OR u.google_id = :googleId
                LIMIT 1
                """,
                Map.of("googleId", googleId),
                USER_ROW_MAPPER
        );

        UserDto user;
        if (!existing.isEmpty()) {
            UserDto current = existing.get(0);
            String nextRole = isAllowlistedAdmin ? "vendor_admin" : current.role();
            jdbc.update(
                    """
                    UPDATE users
                    SET google_id = :googleId,
                        display_name = CASE
                          WHEN display_name IS NULL OR display_name = '' THEN COALESCE(:displayName, display_name)
                          ELSE display_name
                        END,
                        first_name = COALESCE(first_name, :firstName),
                        last_name = COALESCE(last_name, :lastName),
                        avatar_url = COALESCE(:avatarUrl, avatar_url),
                        role = :role
                    WHERE id = :id
                    """,
                    new MapSqlParameterSource()
                            .addValue("id", current.id())
                            .addValue("googleId", googleId)
                            .addValue("displayName", name)
                            .addValue("firstName", givenName)
                            .addValue("lastName", familyName)
                            .addValue("avatarUrl", picture)
                            .addValue("role", nextRole)
            );
            recordIdentity(current.id(), "google", googleId, email);
            user = findUserById(current.id());
        } else {
            List<Map<String, Object>> emailOwners = jdbc.queryForList(
                    "SELECT id, signup_method FROM users WHERE email = :email LIMIT 1",
                    Map.of("email", email)
            );
            if (!emailOwners.isEmpty()) {
                String method = asString(emailOwners.get(0).get("signup_method"));
                throw new ApiException(
                        HttpStatus.CONFLICT,
                        "此電子信箱（" + email + "）已透過「" + providerLabel(method) + "」註冊過，請改用原本的方式登入。"
                );
            }

            String userId = UUID.randomUUID().toString();
            String initialRole = isAllowlistedAdmin ? "vendor_admin" : "user";
            String resolvedName = (name != null && !name.isEmpty())
                    ? name
                    : email.substring(0, email.indexOf('@'));
            jdbc.update(
                    """
                    INSERT INTO users (
                      id, google_id, email, display_name, first_name, last_name,
                      avatar_url, role, signup_method
                    )
                    VALUES (
                      :id, :googleId, :email, :displayName, :firstName, :lastName,
                      :avatarUrl, :role, 'google'
                    )
                    """,
                    new MapSqlParameterSource()
                            .addValue("id", userId)
                            .addValue("googleId", googleId)
                            .addValue("email", email)
                            .addValue("displayName", resolvedName)
                            .addValue("firstName", givenName)
                            .addValue("lastName", familyName)
                            .addValue("avatarUrl", picture)
                            .addValue("role", initialRole)
            );
            recordIdentity(userId, "google", googleId, email);
            user = findUserById(userId);
        }

        return buildAuthResponse(user, Duration.ofDays(7));
    }

    public Map<String, Object> lineLogin(String code, String redirectUri) {
        String trimmedCode = code == null ? "" : code.trim();
        String trimmedRedirect = redirectUri == null ? "" : redirectUri.trim();
        if (trimmedCode.isEmpty() || trimmedRedirect.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "LINE 登入授權碼無效，請重新登入。");
        }

        if (props.getLineChannelId().isEmpty()
                || props.getLineChannelSecret().isEmpty()
                || props.getLineChannelSecret().startsWith("paste_your_")) {
            throw new ApiException(
                    HttpStatus.INTERNAL_SERVER_ERROR,
                    "後端尚未設定 LINE_CHANNEL_SECRET，請填入 backend/.env 後重啟後端。"
            );
        }

        Map<String, Object> tokenPayload = postFormJson(
                "https://api.line.me/oauth2/v2.1/token",
                Map.of(
                        "grant_type", "authorization_code",
                        "code", trimmedCode,
                        "redirect_uri", trimmedRedirect,
                        "client_id", props.getLineChannelId(),
                        "client_secret", props.getLineChannelSecret()
                ),
                "LINE 登入驗證失敗，請確認 Callback URL 與 Channel Secret 設定是否正確。"
        );

        String accessToken = asString(tokenPayload.get("access_token"));
        String idToken = asString(tokenPayload.get("id_token"));

        String lineId = null;
        String name = null;
        String picture = null;
        String email = null;

        if (idToken != null && !idToken.isEmpty()) {
            Map<String, Object> verified = postFormJson(
                    "https://api.line.me/oauth2/v2.1/verify",
                    Map.of(
                            "id_token", idToken,
                            "client_id", props.getLineChannelId()
                    ),
                    "LINE 身分憑證驗證失敗，請重新登入。"
            );
            lineId = asString(verified.get("sub"));
            name = trimOrNull(asString(verified.get("name")));
            picture = asString(verified.get("picture"));
            email = lowerOrNull(asString(verified.get("email")));
        }

        if ((lineId == null || name == null || name.isEmpty())
                && accessToken != null && !accessToken.isEmpty()) {
            try {
                Map<String, Object> profile = getJson(
                        "https://api.line.me/v2/profile",
                        "Bearer " + accessToken,
                        "Unable to fetch LINE profile."
                );
                if (lineId == null) lineId = asString(profile.get("userId"));
                if (name == null || name.isEmpty()) {
                    name = trimOrNull(asString(profile.get("displayName")));
                }
                if (picture == null) picture = asString(profile.get("pictureUrl"));
            } catch (ApiException ignored) {
            }
        }

        if (lineId == null || lineId.isEmpty()) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "無法取得 LINE 帳號識別碼，請再試一次。");
        }

        boolean isAllowlistedAdmin = email != null && props.getAdminEmails().contains(email);

        List<UserDto> existing = jdbc.query(
                """
                SELECT u.*
                FROM users u
                LEFT JOIN user_identities ui
                  ON ui.user_id = u.id
                 AND ui.provider = 'line'
                 AND ui.provider_user_id = :lineId
                WHERE ui.id IS NOT NULL OR u.line_id = :lineId
                LIMIT 1
                """,
                Map.of("lineId", lineId),
                USER_ROW_MAPPER
        );

        UserDto user;
        if (!existing.isEmpty()) {
            UserDto current = existing.get(0);
            String nextRole = isAllowlistedAdmin ? "vendor_admin" : current.role();
            jdbc.update(
                    """
                    UPDATE users
                    SET line_id = :lineId,
                        email = COALESCE(email, :email),
                        display_name = CASE
                          WHEN display_name IS NULL OR display_name = '' THEN COALESCE(:displayName, display_name)
                          ELSE display_name
                        END,
                        avatar_url = COALESCE(:avatarUrl, avatar_url),
                        role = :role
                    WHERE id = :id
                    """,
                    new MapSqlParameterSource()
                            .addValue("id", current.id())
                            .addValue("lineId", lineId)
                            .addValue("email", email)
                            .addValue("displayName", name)
                            .addValue("avatarUrl", picture)
                            .addValue("role", nextRole)
            );
            recordIdentity(current.id(), "line", lineId, email);
            user = findUserById(current.id());
        } else {
            if (email != null) {
                List<Map<String, Object>> emailOwners = jdbc.queryForList(
                        "SELECT id, signup_method FROM users WHERE email = :email LIMIT 1",
                        Map.of("email", email)
                );
                if (!emailOwners.isEmpty()) {
                    String method = asString(emailOwners.get(0).get("signup_method"));
                    throw new ApiException(
                            HttpStatus.CONFLICT,
                            "此電子信箱（" + email + "）已透過「" + providerLabel(method) + "」註冊過，請改用原本的方式登入。"
                    );
                }
            }

            String userId = UUID.randomUUID().toString();
            String initialRole = isAllowlistedAdmin ? "vendor_admin" : "user";
            String resolvedName = (name != null && !name.isEmpty()) ? name : "LINE 學員";
            jdbc.update(
                    """
                    INSERT INTO users (id, line_id, email, display_name, avatar_url, role, signup_method)
                    VALUES (:id, :lineId, :email, :displayName, :avatarUrl, :role, 'line')
                    """,
                    new MapSqlParameterSource()
                            .addValue("id", userId)
                            .addValue("lineId", lineId)
                            .addValue("email", email)
                            .addValue("displayName", resolvedName)
                            .addValue("avatarUrl", picture)
                            .addValue("role", initialRole)
            );
            recordIdentity(userId, "line", lineId, email);
            user = findUserById(userId);
        }

        return buildAuthResponse(user, Duration.ofDays(30));
    }

    public UserDto completeProfile(
            String userId,
            String rawPhone,
            String firstName,
            String lastName,
            String email,
            String displayName,
            boolean privacyAccepted,
            String privacyPolicyVersion
    ) {
        if (!privacyAccepted) {
            throw new ApiException(
                    HttpStatus.BAD_REQUEST,
                    "請先詳閱並勾選同意《個人資料蒐集告知暨隱私權聲明》。"
            );
        }

        String resolvedPolicyVersion = (privacyPolicyVersion != null && !privacyPolicyVersion.trim().isEmpty())
                ? privacyPolicyVersion.trim()
                : CURRENT_PRIVACY_POLICY_VERSION;

        UserDto current = findUserById(userId);
        String existingEmail = current.email() == null ? "" : current.email().trim().toLowerCase();

        String emailToSave = null;
        if (existingEmail.isEmpty()) {
            String trimmedEmail = email == null ? "" : email.trim().toLowerCase();
            if (trimmedEmail.isEmpty() || !EMAIL_PATTERN.matcher(trimmedEmail).matches()) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "請填寫正確的電子信箱格式。");
            }
            List<Map<String, Object>> emailConflict = jdbc.queryForList(
                    "SELECT id, signup_method FROM users WHERE email = :email AND id <> :userId LIMIT 1",
                    Map.of("email", trimmedEmail, "userId", userId)
            );
            if (!emailConflict.isEmpty()) {
                String method = asString(emailConflict.get(0).get("signup_method"));
                throw new ApiException(
                        HttpStatus.CONFLICT,
                        "此電子信箱已透過「" + providerLabel(method) + "」註冊過，請更換電子信箱或改用原本的方式登入。"
                );
            }
            emailToSave = trimmedEmail;
        }

        String fName = firstName == null ? "" : firstName.trim();
        String lName = lastName == null ? "" : lastName.trim();
        String fallbackName = displayName == null ? "" : displayName.trim();
        String resolvedDisplayName;
        String resolvedFirstName = null;
        String resolvedLastName = null;
        if (!fName.isEmpty() && !lName.isEmpty()) {
            boolean hasCjk = CJK_PATTERN.matcher(lName + fName).find();
            resolvedDisplayName = hasCjk ? (lName + fName) : (fName + " " + lName);
            resolvedFirstName = fName;
            resolvedLastName = lName;
        } else if (!fallbackName.isEmpty()) {
            resolvedDisplayName = fallbackName;
        } else {
            throw new ApiException(HttpStatus.BAD_REQUEST, "請填寫您的姓氏與名字。");
        }

        String phoneToSave = normalizeTaiwanPhone(rawPhone);

        List<Map<String, Object>> phoneConflict = jdbc.queryForList(
                "SELECT id, signup_method FROM users WHERE phone_number = :phone AND id <> :userId LIMIT 1",
                Map.of("phone", phoneToSave, "userId", userId)
        );
        if (!phoneConflict.isEmpty()) {
            String method = asString(phoneConflict.get(0).get("signup_method"));
            throw new ApiException(
                    HttpStatus.CONFLICT,
                    "此手機號碼已透過「" + providerLabel(method) + "」綁定其他帳號，請確認號碼或改用原本的方式登入。"
            );
        }

        jdbc.update(
                """
                UPDATE users
                SET display_name = :displayName,
                    first_name = COALESCE(:firstName, first_name),
                    last_name = COALESCE(:lastName, last_name),
                    email = COALESCE(email, :email),
                    phone_number = :phone,
                    privacy_accepted_at = UTC_TIMESTAMP(),
                    privacy_policy_version = :policyVersion
                WHERE id = :userId
                """,
                new MapSqlParameterSource()
                        .addValue("userId", userId)
                        .addValue("displayName", resolvedDisplayName)
                        .addValue("firstName", resolvedFirstName)
                        .addValue("lastName", resolvedLastName)
                        .addValue("email", emailToSave)
                        .addValue("phone", phoneToSave)
                        .addValue("policyVersion", resolvedPolicyVersion)
        );

        return findUserById(userId);
    }

    private String normalizeTaiwanPhone(String raw) {
        String cleaned = (raw == null ? "" : raw.trim()).replaceAll("[\\s\\-()]", "");
        if (cleaned.startsWith("+886")) {
            cleaned = "0" + cleaned.substring(4);
        } else if (cleaned.startsWith("886") && cleaned.length() == 12) {
            cleaned = "0" + cleaned.substring(3);
        }
        if (!TAIWAN_PHONE_PATTERN.matcher(cleaned).matches()) {
            throw new ApiException(
                    HttpStatus.BAD_REQUEST,
                    "請輸入正確的台灣手機號碼（例如 0912-345-678）。"
            );
        }
        return cleaned;
    }

    private Map<String, Object> getJson(String url, String authorization, String errorMessage) {
        try {
            HttpRequest.Builder builder = HttpRequest.newBuilder(URI.create(url))
                    .timeout(Duration.ofSeconds(15))
                    .GET();
            if (authorization != null) {
                builder.header("Authorization", authorization);
            }
            HttpResponse<String> response = httpClient.send(builder.build(), HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) {
                throw new ApiException(HttpStatus.UNAUTHORIZED, errorMessage);
            }
            return objectMapper.readValue(response.body(), new TypeReference<>() {});
        } catch (ApiException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, errorMessage);
        }
    }

    private Map<String, Object> postFormJson(String url, Map<String, String> form, String errorMessage) {
        try {
            StringBuilder body = new StringBuilder();
            for (Map.Entry<String, String> entry : form.entrySet()) {
                if (!body.isEmpty()) body.append('&');
                body.append(encode(entry.getKey())).append('=').append(encode(entry.getValue()));
            }
            HttpRequest request = HttpRequest.newBuilder(URI.create(url))
                    .timeout(Duration.ofSeconds(15))
                    .header("Content-Type", "application/x-www-form-urlencoded")
                    .POST(HttpRequest.BodyPublishers.ofString(body.toString()))
                    .build();
            HttpResponse<String> response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) {
                throw new ApiException(HttpStatus.UNAUTHORIZED, errorMessage);
            }
            return objectMapper.readValue(response.body(), new TypeReference<>() {});
        } catch (ApiException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, errorMessage);
        }
    }

    private static String encode(String value) {
        return URLEncoder.encode(value == null ? "" : value, StandardCharsets.UTF_8);
    }

    private static String asString(Object obj) {
        return obj == null ? null : obj.toString();
    }

    private static String trimOrNull(String value) {
        if (value == null) return null;
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private static String lowerOrNull(String value) {
        String trimmed = trimOrNull(value);
        return trimmed == null ? null : trimmed.toLowerCase();
    }

    private static boolean isTruthy(Object obj) {
        return Boolean.TRUE.equals(obj) || "true".equalsIgnoreCase(String.valueOf(obj));
    }
}
