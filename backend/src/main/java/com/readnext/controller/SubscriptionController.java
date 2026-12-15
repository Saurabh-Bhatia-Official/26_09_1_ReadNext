package com.readnext.controller;

import com.readnext.dto.ApiResponse;
import com.readnext.dto.SubscriptionDtos;
import com.readnext.security.UserPrincipal;
import com.readnext.service.SubscriptionService;
import jakarta.validation.Valid;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/subscription")
public class SubscriptionController {
    private final SubscriptionService subscriptionService;

    public SubscriptionController(SubscriptionService subscriptionService) {
        this.subscriptionService = subscriptionService;
    }

    @GetMapping
    public ApiResponse<SubscriptionDtos.SubscriptionDto> getSubscription(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(subscriptionService.getSubscription(principal.userId()));
    }

    @PostMapping("/upgrade")
    public ApiResponse<SubscriptionDtos.SubscriptionDto> upgrade(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody SubscriptionDtos.UpgradeRequest request
    ) {
        return ApiResponse.ok("Upgraded to ReadNext Pro", subscriptionService.upgradeToPro(principal.userId(), request));
    }

    @PostMapping("/downgrade")
    public ApiResponse<SubscriptionDtos.SubscriptionDto> downgrade(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestBody(required = false) SubscriptionDtos.DowngradeRequest request
    ) {
        return ApiResponse.ok("Downgraded to Free (all data preserved)", subscriptionService.downgradeToFree(principal.userId(), request));
    }

    @GetMapping("/history")
    public ApiResponse<List<SubscriptionDtos.SubscriptionHistoryDto>> history(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(subscriptionService.getHistory(principal.userId()));
    }

    @GetMapping("/validate-pro")
    public ApiResponse<Map<String, Object>> validatePro(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(defaultValue = "Pro Feature") String feature
    ) {
        subscriptionService.requireProPlan(principal.userId(), feature);
        return ApiResponse.ok("Pro access granted", Map.of("pro", true, "feature", feature));
    }
}
