package com.readnext.repository;

import com.readnext.entity.FolderEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface FolderRepository extends JpaRepository<FolderEntity, String> {
    List<FolderEntity> findAllByUserIdAndDeletedAtIsNullOrderByNameAsc(String userId);
    List<FolderEntity> findAllByUserIdAndUpdatedAtGreaterThan(String userId, long since);
    Optional<FolderEntity> findByIdAndUserId(String id, String userId);
}
