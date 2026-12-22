package com.readnext.repository;

import com.readnext.entity.DocumentFileEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface DocumentFileRepository extends JpaRepository<DocumentFileEntity, String> {
    Optional<DocumentFileEntity> findByUserIdAndDocumentId(String userId, String documentId);
    List<DocumentFileEntity> findAllByUserId(String userId);
    void deleteByUserIdAndDocumentId(String userId, String documentId);
}
