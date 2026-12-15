package com.readnext.dto;

import jakarta.validation.constraints.NotBlank;

import java.util.List;

public final class SubscriptionDtos {
    private SubscriptionDtos() {}

    public record SubscriptionDto(
            String id,
            String userId,
            String plan,
            String status,
            long startedAt,
            Long expiresAt,
            String paymentRef,
            long amountCents,
            long updatedAt,
            long version,
            List<String> unlockedModules
    ) {}

    public record SubscriptionHistoryDto(
            String id,
            String fromPlan,
            String toPlan,
            String status,
            String paymentRef,
            long amountCents,
            String note,
            long createdAt
    ) {}

    public record UpgradeRequest(
            @NotBlank(message = "Test card/payment token is required") String testPaymentMethod,
            boolean simulateFailure,
            Integer durationDays
    ) {}

    public record DowngradeRequest(
            String reason
    ) {}
}
