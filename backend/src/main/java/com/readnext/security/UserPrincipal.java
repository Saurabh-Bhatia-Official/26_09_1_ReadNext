package com.readnext.security;

public record UserPrincipal(
        String userId,
        String username,
        String role,
        String plan,
        boolean demo
) {
    public boolean isPro() {
        return "PRO".equalsIgnoreCase(plan);
    }

    public boolean isAdmin() {
        return "ADMIN".equalsIgnoreCase(role) || "ENTERPRISE_ADMIN".equalsIgnoreCase(role);
    }
}
