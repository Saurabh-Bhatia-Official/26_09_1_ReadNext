package com.readnext.repository;

import com.readnext.entity.OperationHistoryEntity;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface OperationHistoryRepository extends JpaRepository<OperationHistoryEntity, String> {
    Page<OperationHistoryEntity> findAllByUserIdOrderByCreatedAtDesc(String userId, Pageable pageable);
    List<OperationHistoryEntity> findTop100ByUserIdOrderByCreatedAtDesc(String userId);
}
