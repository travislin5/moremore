package com.seniorcourse.security;

import com.seniorcourse.common.ApiException;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.HttpStatus;

public final class AuthContext {

    private AuthContext() {
    }

    public static AuthUser optional(HttpServletRequest request) {
        Object attr = request.getAttribute(JwtAuthFilter.AUTH_USER_ATTR);
        return (attr instanceof AuthUser u) ? u : null;
    }

    public static AuthUser requireAuth(HttpServletRequest request) {
        AuthUser user = optional(request);
        if (user == null) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "請先登入帳號。");
        }
        return user;
    }

    public static AuthUser requireVendorAdmin(HttpServletRequest request) {
        AuthUser user = requireAuth(request);
        if (!user.isVendorAdmin()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "需要管理員權限才能執行此操作。");
        }
        return user;
    }
}
