package com.readnext.repository;

import com.readnext.entity.ReadingGoalEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface ReadingGoalRepository extends JpaRepository<ReadingGoalEntity, String> {
    Optional<ReadingGoalEntity> findByUserId(String userId);
}
