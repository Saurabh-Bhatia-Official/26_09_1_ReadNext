package com.readnext.repository;

import com.readnext.entity.BookmarkEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface BookmarkRepository extends JpaRepository<BookmarkEntity, String> {
    List<BookmarkEntity> findAllByUserIdAndDocumentIdAndDeletedAtIsNullOrderByPageNumberAsc(String userId, String documentId);
    List<BookmarkEntity> findAllByUserIdAndUpdatedAtGreaterThan(String userId, long since);
    Optional<BookmarkEntity> findByIdAndUserId(String id, String userId);
}
