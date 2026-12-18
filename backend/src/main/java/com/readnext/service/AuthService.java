package com.readnext.service;

import com.readnext.dto.AuthDtos;

public interface AuthService {
    AuthDtos.AuthResponse register(AuthDtos.RegisterRequest request);
    AuthDtos.AuthResponse login(AuthDtos.LoginRequest request);
    AuthDtos.AuthResponse demoLogin();
    AuthDtos.UserProfileDto getProfile(String userId);
    AuthDtos.UserProfileDto updateProfile(String userId, AuthDtos.UpdateProfileRequest request);
    void changePassword(String userId, AuthDtos.ChangePasswordRequest request);
}
