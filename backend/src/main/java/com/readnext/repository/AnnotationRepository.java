package com.readnext.repository;

import com.readnext.entity.AnnotationEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface AnnotationRepository extends JpaRepository<AnnotationEntity, String> {
    List<AnnotationEntity> findAllByUserIdAndDocumentIdAndDeletedAtIsNullOrderByPageNumberAscCreatedAtAsc(String userId, String documentId);
    List<AnnotationEntity> findAllByUserIdAndUpdatedAtGreaterThan(String userId, long since);
    Optional<AnnotationEntity> findByIdAndUserId(String id, String userId);
}
