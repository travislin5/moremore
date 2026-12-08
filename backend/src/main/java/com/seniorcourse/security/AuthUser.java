package com.seniorcourse.security;

public record AuthUser(String id, String email, String role) {
    public boolean isVendorAdmin() {
        return "vendor_admin".equals(role);
    }
}
