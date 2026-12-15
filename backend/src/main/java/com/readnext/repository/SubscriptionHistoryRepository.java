package com.readnext.repository;

import com.readnext.entity.SubscriptionHistoryEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface SubscriptionHistoryRepository extends JpaRepository<SubscriptionHistoryEntity, String> {
    List<SubscriptionHistoryEntity> findAllByUserIdOrderByCreatedAtDesc(String userId);
}
