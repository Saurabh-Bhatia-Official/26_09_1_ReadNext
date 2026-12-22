package com.readnext.service.impl;

import com.readnext.dto.SubscriptionDtos;
import com.readnext.entity.AppUser;
import com.readnext.entity.SubscriptionEntity;
import com.readnext.entity.SubscriptionHistoryEntity;
import com.readnext.exception.ApiException;
import com.readnext.mapper.EntityMapper;
import com.readnext.repository.AppUserRepository;
import com.readnext.repository.SubscriptionHistoryRepository;
import com.readnext.repository.SubscriptionRepository;
import com.readnext.service.AuditService;
import com.readnext.service.SubscriptionService;
import com.readnext.util.ModuleCatalog;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

@Service
public class SubscriptionServiceImpl implements SubscriptionService {
    private static final long PRO_PRICE_CENTS = 999L;

    private final AppUserRepository userRepository;
    private final SubscriptionRepository subscriptionRepository;
    private final SubscriptionHistoryRepository historyRepository;
    private final AuditService auditService;

    public SubscriptionServiceImpl(
            AppUserRepository userRepository,
            SubscriptionRepository subscriptionRepository,
            SubscriptionHistoryRepository historyRepository,
            AuditService auditService
    ) {
        this.userRepository = userRepository;
        this.subscriptionRepository = subscriptionRepository;
        this.historyRepository = historyRepository;
        this.auditService = auditService;
    }

    @Override
    @Transactional
    public SubscriptionDtos.SubscriptionDto getSubscription(String userId) {
        SubscriptionEntity entity = ensureSubscription(userId);
        // Check expiration automatically
        if ("PRO".equalsIgnoreCase(entity.getPlan())
                && entity.getExpiresAt() != null
                && entity.getExpiresAt() < Instant.now().toEpochMilli()) {
            downgradeInternal(userId, entity, "EXPIRED", "Pro subscription expired");
        }
        return EntityMapper.toSubscriptionDto(entity, ModuleCatalog.unlockedForPlan(entity.getPlan()));
    }

    @Override
    @Transactional
    public SubscriptionDtos.SubscriptionDto upgradeToPro(String userId, SubscriptionDtos.UpgradeRequest request) {
        AppUser user = userRepository.findByIdAndDeletedAtIsNull(userId)
                .orElseThrow(() -> ApiException.notFound("User not found"));
        SubscriptionEntity entity = ensureSubscription(userId);
        long now = Instant.now().toEpochMilli();
        String ref = "TESTPAY-" + UUID.randomUUID().toString().substring(0, 8).toUpperCase();

        if (request.simulateFailure() || "FAIL".equalsIgnoreCase(request.testPaymentMethod())) {
            recordHistory(userId, entity.getPlan(), "PRO", "PAYMENT_FAILED", ref, PRO_PRICE_CENTS,
                    "Simulated test payment declined for method: " + request.testPaymentMethod());
            throw ApiException.badRequest("PAYMENT_FAILED", "Test payment simulation failed (declined). Your plan was not changed.");
        }

        int durationDays = request.durationDays() != null && request.durationDays() > 0 ? request.durationDays() : 30;
        long expiresAt = Instant.now().plus(durationDays, ChronoUnit.DAYS).toEpochMilli();
        String fromPlan = entity.getPlan();

        entity.setPlan("PRO");
        entity.setStatus("ACTIVE");
        entity.setStartedAt(now);
        entity.setExpiresAt(expiresAt);
        entity.setPaymentRef(ref);
        entity.setAmountCents(PRO_PRICE_CENTS);
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        subscriptionRepository.save(entity);

        user.setPlan("PRO");
        user.setUpdatedAt(now);
        user.setVersion(user.getVersion() + 1);
        userRepository.save(user);

        recordHistory(userId, fromPlan, "PRO", "SUCCEEDED", ref, PRO_PRICE_CENTS,
                "Test payment succeeded via " + request.testPaymentMethod());
        auditService.record(userId, user.getUsername(), "SUBSCRIPTION_UPGRADE", "SUBSCRIPTION", entity.getId(),
                "Upgraded from " + fromPlan + " to PRO (" + ref + ")");

        return EntityMapper.toSubscriptionDto(entity, ModuleCatalog.unlockedForPlan("PRO"));
    }

    @Override
    @Transactional
    public SubscriptionDtos.SubscriptionDto downgradeToFree(String userId, SubscriptionDtos.DowngradeRequest request) {
        SubscriptionEntity entity = ensureSubscription(userId);
        String reason = request != null && request.reason() != null && !request.reason().isBlank()
                ? request.reason()
                : "User downgraded to Free plan (all documents, folders, bookmarks, and annotations preserved)";
        downgradeInternal(userId, entity, "DOWNGRADED", reason);
        return EntityMapper.toSubscriptionDto(entity, ModuleCatalog.unlockedForPlan("FREE"));
    }

    @Override
    @Transactional
    public void setPlanByAdmin(String userId, String plan) {
        String normalizedPlan = plan.trim().toUpperCase(Locale.ROOT);
        if (!"FREE".equals(normalizedPlan) && !"PRO".equals(normalizedPlan)) {
            throw ApiException.badRequest("INVALID_PLAN", "Plan must be FREE or PRO");
        }

        AppUser user = userRepository.findByIdAndDeletedAtIsNull(userId)
                .orElseThrow(() -> ApiException.notFound("User not found"));
        SubscriptionEntity entity = ensureSubscription(userId);
        String fromPlan = entity.getPlan();
        long now = Instant.now().toEpochMilli();

        entity.setPlan(normalizedPlan);
        entity.setStatus("ACTIVE");
        entity.setStartedAt(now);
        entity.setExpiresAt(null);
        entity.setPaymentRef(null);
        entity.setAmountCents(0L);
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        subscriptionRepository.save(entity);

        user.setPlan(normalizedPlan);
        user.setUpdatedAt(now);
        user.setVersion(user.getVersion() + 1);
        userRepository.save(user);

        if (!fromPlan.equalsIgnoreCase(normalizedPlan)) {
            recordHistory(userId, fromPlan, normalizedPlan, "ADMIN_UPDATED", null, 0L,
                    "Plan set to " + normalizedPlan + " by an administrator");
        }
    }

    @Override
    public List<SubscriptionDtos.SubscriptionHistoryDto> getHistory(String userId) {
        return historyRepository.findAllByUserIdOrderByCreatedAtDesc(userId).stream()
                .map(EntityMapper::toSubscriptionHistoryDto)
                .toList();
    }

    @Override
    public void requireProPlan(String userId, String featureName) {
        SubscriptionDtos.SubscriptionDto sub = getSubscription(userId);
        if (!"PRO".equalsIgnoreCase(sub.plan()) || !"ACTIVE".equalsIgnoreCase(sub.status())) {
            throw ApiException.paymentRequired(
                    featureName + " is a ReadNext Pro feature. Upgrade to Pro in Settings to unlock all 50 modules."
            );
        }
    }

    private void downgradeInternal(String userId, SubscriptionEntity entity, String status, String note) {
        AppUser user = userRepository.findByIdAndDeletedAtIsNull(userId)
                .orElseThrow(() -> ApiException.notFound("User not found"));
        long now = Instant.now().toEpochMilli();
        String fromPlan = entity.getPlan();

        // Data preservation rule: NEVER delete documents, folders, bookmarks, notes, or annotations on downgrade.
        entity.setPlan("FREE");
        entity.setStatus("ACTIVE");
        entity.setExpiresAt(null);
        entity.setUpdatedAt(now);
        entity.setVersion(entity.getVersion() + 1);
        subscriptionRepository.save(entity);

        user.setPlan("FREE");
        user.setUpdatedAt(now);
        user.setVersion(user.getVersion() + 1);
        userRepository.save(user);

        recordHistory(userId, fromPlan, "FREE", status, entity.getPaymentRef(), 0L, note);
        auditService.record(userId, user.getUsername(), "SUBSCRIPTION_DOWNGRADE", "SUBSCRIPTION", entity.getId(), note);
    }

    private SubscriptionEntity ensureSubscription(String userId) {
        return subscriptionRepository.findByUserId(userId).orElseGet(() -> {
            AppUser user = userRepository.findByIdAndDeletedAtIsNull(userId)
                    .orElseThrow(() -> ApiException.notFound("User not found"));
            long now = Instant.now().toEpochMilli();
            SubscriptionEntity created = new SubscriptionEntity();
            created.setId(UUID.randomUUID().toString());
            created.setUserId(userId);
            created.setPlan(user.getPlan());
            created.setStatus("ACTIVE");
            created.setStartedAt(now);
            created.setAmountCents(0L);
            created.setUpdatedAt(now);
            created.setVersion(1L);
            return subscriptionRepository.save(created);
        });
    }

    private void recordHistory(
            String userId,
            String fromPlan,
            String toPlan,
            String status,
            String paymentRef,
            long amountCents,
            String note
    ) {
        SubscriptionHistoryEntity history = new SubscriptionHistoryEntity();
        history.setId(UUID.randomUUID().toString());
        history.setUserId(userId);
        history.setFromPlan(fromPlan);
        history.setToPlan(toPlan);
        history.setStatus(status);
        history.setPaymentRef(paymentRef);
        history.setAmountCents(amountCents);
        history.setNote(note);
        history.setCreatedAt(Instant.now().toEpochMilli());
        historyRepository.save(history);
    }
}
