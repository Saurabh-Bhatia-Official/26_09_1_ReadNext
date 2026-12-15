package com.readnext.controller;

import com.readnext.dto.ApiResponse;
import com.readnext.dto.AuthDtos;
import com.readnext.security.UserPrincipal;
import com.readnext.service.AuthService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping({"/api/auth", "/api/v1/auth"})
public class AuthController {
    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/register")
    public ResponseEntity<ApiResponse<AuthDtos.AuthResponse>> register(@Valid @RequestBody AuthDtos.RegisterRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.ok("Account created successfully", authService.register(request)));
    }

    @PostMapping("/login")
    public ApiResponse<AuthDtos.AuthResponse> login(@Valid @RequestBody AuthDtos.LoginRequest request) {
        return ApiResponse.ok("Login successful", authService.login(request));
    }

    @PostMapping("/demo")
    public ApiResponse<AuthDtos.AuthResponse> demo() {
        return ApiResponse.ok("Demo session created", authService.demoLogin());
    }

    @GetMapping("/me")
    public ApiResponse<AuthDtos.UserProfileDto> me(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(authService.getProfile(principal.userId()));
    }

    @PutMapping("/profile")
    public ApiResponse<AuthDtos.UserProfileDto> updateProfile(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody AuthDtos.UpdateProfileRequest request
    ) {
        return ApiResponse.ok("Profile updated", authService.updateProfile(principal.userId(), request));
    }

    @PostMapping("/change-password")
    public ApiResponse<Void> changePassword(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody AuthDtos.ChangePasswordRequest request
    ) {
        authService.changePassword(principal.userId(), request);
        return ApiResponse.ok("Password updated successfully", null);
    }

    @PostMapping("/logout")
    public ApiResponse<Void> logout() {
        return ApiResponse.ok("Signed out", null);
    }
}
