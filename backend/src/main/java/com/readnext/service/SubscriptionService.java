package com.readnext.service;

import com.readnext.dto.SubscriptionDtos;

import java.util.List;

public interface SubscriptionService {
    SubscriptionDtos.SubscriptionDto getSubscription(String userId);
    SubscriptionDtos.SubscriptionDto upgradeToPro(String userId, SubscriptionDtos.UpgradeRequest request);
    SubscriptionDtos.SubscriptionDto downgradeToFree(String userId, SubscriptionDtos.DowngradeRequest request);
    void setPlanByAdmin(String userId, String plan);
    List<SubscriptionDtos.SubscriptionHistoryDto> getHistory(String userId);
    void requireProPlan(String userId, String featureName);
}
