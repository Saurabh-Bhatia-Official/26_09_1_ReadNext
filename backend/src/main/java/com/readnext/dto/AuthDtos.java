package com.readnext.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public final class AuthDtos {
    private AuthDtos() {}

    public record RegisterRequest(
            @NotBlank(message = "Username is required")
            @Size(min = 3, max = 64, message = "Username must be between 3 and 64 characters")
            String username,
            @NotBlank(message = "Password is required")
            @Size(min = 6, max = 128, message = "Password must be at least 6 characters")
            String password,
            @NotBlank(message = "Confirm password is required")
            String confirmPassword
    ) {}

    public record LoginRequest(
            @NotBlank(message = "Username is required")
            String username,
            @NotBlank(message = "Password is required")
            String password
    ) {}

    public record UpdateProfileRequest(
            @NotBlank(message = "Display name is required")
            @Size(max = 120)
            String displayName
    ) {}

    public record ChangePasswordRequest(
            @NotBlank(message = "Current password is required")
            String currentPassword,
            @NotBlank(message = "New password is required")
            @Size(min = 6, max = 128, message = "New password must be at least 6 characters")
            String newPassword
    ) {}

    public record UserProfileDto(
            String id,
            String username,
            String displayName,
            String role,
            String plan,
            boolean demo,
            long createdAt,
            long updatedAt,
            long version
    ) {}

    public record AuthResponse(
            String accessToken,
            long expiresAt,
            UserProfileDto user
    ) {}
}
