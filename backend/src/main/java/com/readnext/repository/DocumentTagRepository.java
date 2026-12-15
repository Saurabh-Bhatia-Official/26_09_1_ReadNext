package com.readnext.repository;

import com.readnext.entity.DocumentTagEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface DocumentTagRepository extends JpaRepository<DocumentTagEntity, DocumentTagEntity.DocumentTagId> {
    List<DocumentTagEntity> findAllByIdDocumentId(String documentId);
    List<DocumentTagEntity> findAllByIdTagId(String tagId);
    void deleteAllByIdDocumentId(String documentId);
}
