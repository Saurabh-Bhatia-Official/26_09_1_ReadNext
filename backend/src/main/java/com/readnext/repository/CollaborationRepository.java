package com.readnext.repository;

import com.readnext.entity.CollaborationEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface CollaborationRepository extends JpaRepository<CollaborationEntity, String> {
    List<CollaborationEntity> findAllByOwnerIdAndDeletedAtIsNullOrderByCreatedAtDesc(String ownerId);
    List<CollaborationEntity> findAllBySharedWithUsernameIgnoreCaseAndDeletedAtIsNull(String username);
    Optional<CollaborationEntity> findByIdAndOwnerId(String id, String ownerId);
}
