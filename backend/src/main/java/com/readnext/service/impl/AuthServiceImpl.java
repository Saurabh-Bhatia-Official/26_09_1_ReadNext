package com.readnext.service.impl;

import com.readnext.config.ReadNextProperties;
import com.readnext.dto.AuthDtos;
import com.readnext.entity.AppUser;
import com.readnext.entity.SubscriptionEntity;
import com.readnext.exception.ApiException;
import com.readnext.mapper.EntityMapper;
import com.readnext.repository.AppUserRepository;
import com.readnext.repository.SubscriptionRepository;
import com.readnext.security.JwtService;
import com.readnext.security.UserPrincipal;
import com.readnext.service.AuditService;
import com.readnext.service.AuthService;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.UUID;

@Service
public class AuthServiceImpl implements AuthService {
    private final AppUserRepository userRepository;
    private final SubscriptionRepository subscriptionRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final ReadNextProperties properties;
    private final AuditService auditService;

    public AuthServiceImpl(
            AppUserRepository userRepository,
            SubscriptionRepository subscriptionRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService,
            ReadNextProperties properties,
            AuditService auditService
    ) {
        this.userRepository = userRepository;
        this.subscriptionRepository = subscriptionRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.properties = properties;
        this.auditService = auditService;
    }

    @Override
    @Transactional
    public AuthDtos.AuthResponse register(AuthDtos.RegisterRequest request) {
        String username = request.username().trim();
        if (!request.password().equals(request.confirmPassword())) {
            throw ApiException.badRequest("PASSWORD_MISMATCH", "Password and confirm password do not match");
        }
        if (userRepository.existsByUsernameIgnoreCase(username)) {
            throw ApiException.conflict("USERNAME_EXISTS", "Username is already taken");
        }

        long now = Instant.now().toEpochMilli();
        AppUser user = new AppUser();
        user.setId(UUID.randomUUID().toString());
        user.setUsername(username);
        user.setPasswordHash(passwordEncoder.encode(request.password()));
        user.setDisplayName(username);
        user.setRole("USER");
        user.setPlan("FREE");
        user.setDemo(false);
        user.setCreatedAt(now);
        user.setUpdatedAt(now);
        user.setVersion(1L);
        userRepository.save(user);

        SubscriptionEntity sub = new SubscriptionEntity();
        sub.setId(UUID.randomUUID().toString());
        sub.setUserId(user.getId());
        sub.setPlan("FREE");
        sub.setStatus("ACTIVE");
        sub.setStartedAt(now);
        sub.setAmountCents(0L);
        sub.setUpdatedAt(now);
        sub.setVersion(1L);
        subscriptionRepository.save(sub);

        auditService.record(user.getId(), user.getUsername(), "USER_REGISTER", "USER", user.getId(), "Account created");
        return buildAuthResponse(user);
    }

    @Override
    public AuthDtos.AuthResponse login(AuthDtos.LoginRequest request) {
        AppUser user = userRepository.findByUsernameIgnoreCaseAndDeletedAtIsNull(request.username().trim())
                .orElseThrow(() -> ApiException.unauthorized("Invalid username or password"));

        if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            throw ApiException.unauthorized("Invalid username or password");
        }

        auditService.record(user.getId(), user.getUsername(), "USER_LOGIN", "USER", user.getId(), "Signed in");
        return buildAuthResponse(user);
    }

    @Override
    @Transactional
    public AuthDtos.AuthResponse demoLogin() {
        String demoUsername = "demo_reader";
        AppUser user = userRepository.findByUsernameIgnoreCaseAndDeletedAtIsNull(demoUsername)
                .orElseGet(() -> {
                    long now = Instant.now().toEpochMilli();
                    AppUser demo = new AppUser();
                    demo.setId(UUID.randomUUID().toString());
                    demo.setUsername(demoUsername);
                    demo.setPasswordHash(passwordEncoder.encode(UUID.randomUUID().toString()));
                    demo.setDisplayName("Demo Reader");
                    demo.setRole("USER");
                    demo.setPlan("FREE");
                    demo.setDemo(true);
                    demo.setCreatedAt(now);
                    demo.setUpdatedAt(now);
                    demo.setVersion(1L);
                    userRepository.save(demo);

                    SubscriptionEntity sub = new SubscriptionEntity();
                    sub.setId(UUID.randomUUID().toString());
                    sub.setUserId(demo.getId());
                    sub.setPlan("FREE");
                    sub.setStatus("ACTIVE");
                    sub.setStartedAt(now);
                    sub.setAmountCents(0L);
                    sub.setUpdatedAt(now);
                    sub.setVersion(1L);
                    subscriptionRepository.save(sub);
                    return demo;
                });

        return buildAuthResponse(user);
    }

    @Override
    public AuthDtos.UserProfileDto getProfile(String userId) {
        AppUser user = userRepository.findByIdAndDeletedAtIsNull(userId)
                .orElseThrow(() -> ApiException.notFound("User account not found"));
        return EntityMapper.toUserDto(user);
    }

    @Override
    @Transactional
    public AuthDtos.UserProfileDto updateProfile(String userId, AuthDtos.UpdateProfileRequest request) {
        AppUser user = userRepository.findByIdAndDeletedAtIsNull(userId)
                .orElseThrow(() -> ApiException.notFound("User account not found"));
        user.setDisplayName(request.displayName().trim());
        user.setUpdatedAt(Instant.now().toEpochMilli());
        user.setVersion(user.getVersion() + 1);
        userRepository.save(user);
        return EntityMapper.toUserDto(user);
    }

    @Override
    @Transactional
    public void changePassword(String userId, AuthDtos.ChangePasswordRequest request) {
        AppUser user = userRepository.findByIdAndDeletedAtIsNull(userId)
                .orElseThrow(() -> ApiException.notFound("User account not found"));
        if (!passwordEncoder.matches(request.currentPassword(), user.getPasswordHash())) {
            throw ApiException.badRequest("INVALID_PASSWORD", "Current password is incorrect");
        }
        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        user.setUpdatedAt(Instant.now().toEpochMilli());
        user.setVersion(user.getVersion() + 1);
        userRepository.save(user);
        auditService.record(user.getId(), user.getUsername(), "PASSWORD_CHANGED", "USER", user.getId(), "Password updated");
    }

    private AuthDtos.AuthResponse buildAuthResponse(AppUser user) {
        UserPrincipal principal = new UserPrincipal(
                user.getId(),
                user.getUsername(),
                user.getRole(),
                user.getPlan(),
                user.isDemo()
        );
        String token = jwtService.issueToken(principal);
        long expiresAt = Instant.now().plusSeconds(properties.security().jwtExpirationSeconds()).toEpochMilli();
        return new AuthDtos.AuthResponse(token, expiresAt, EntityMapper.toUserDto(user));
    }
}
