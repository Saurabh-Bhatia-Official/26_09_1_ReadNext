package com.readnext.repository;

import com.readnext.entity.DocumentNoteEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface DocumentNoteRepository extends JpaRepository<DocumentNoteEntity, String> {
    List<DocumentNoteEntity> findAllByUserIdAndDocumentIdAndDeletedAtIsNullOrderByUpdatedAtDesc(String userId, String documentId);
    List<DocumentNoteEntity> findAllByUserIdAndDeletedAtIsNullOrderByUpdatedAtDesc(String userId);
    List<DocumentNoteEntity> findAllByUserIdAndUpdatedAtGreaterThan(String userId, long since);
    Optional<DocumentNoteEntity> findByIdAndUserId(String id, String userId);
}
