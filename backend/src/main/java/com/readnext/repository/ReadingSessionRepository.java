package com.readnext.repository;

import com.readnext.entity.ReadingSessionEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface ReadingSessionRepository extends JpaRepository<ReadingSessionEntity, String> {
    List<ReadingSessionEntity> findAllByUserIdOrderByActivityDateDesc(String userId);
    List<ReadingSessionEntity> findAllByUserIdAndUpdatedAtGreaterThan(String userId, long since);
    Optional<ReadingSessionEntity> findByUserIdAndActivityDateAndDocumentId(String userId, String activityDate, String documentId);
}
