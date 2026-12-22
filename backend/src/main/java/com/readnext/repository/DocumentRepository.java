package com.readnext.repository;

import com.readnext.entity.DocumentEntity;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface DocumentRepository extends JpaRepository<DocumentEntity, String> {
    Page<DocumentEntity> findAllByUserIdAndDeletedAtIsNull(String userId, Pageable pageable);
    Page<DocumentEntity> findAllByUserIdAndFolderIdAndDeletedAtIsNull(String userId, String folderId, Pageable pageable);
    List<DocumentEntity> findAllByUserIdAndFavoriteTrueAndDeletedAtIsNull(String userId);
    List<DocumentEntity> findAllByUserIdAndDeletedAtIsNotNullOrderByDeletedAtDesc(String userId);
    List<DocumentEntity> findAllByUserIdAndDeletedAtIsNotNullAndDeletedAtBefore(String userId, long cutoff);
    List<DocumentEntity> findAllByDeletedAtIsNotNullAndDeletedAtBefore(long cutoff);
    List<DocumentEntity> findAllByUserIdAndLastOpenedAtIsNotNull(String userId);
    List<DocumentEntity> findAllByUserIdAndLastOpenedAtIsNotNullAndDeletedAtIsNullOrderByLastOpenedAtDesc(String userId);
    List<DocumentEntity> findAllByUserIdAndUpdatedAtGreaterThan(String userId, long since);
    List<DocumentEntity> findAllByUserIdAndFolderId(String userId, String folderId);
    Optional<DocumentEntity> findByIdAndUserId(String id, String userId);

    @Query("SELECT d FROM DocumentEntity d WHERE d.userId = :userId AND d.deletedAt IS NULL AND " +
           "(LOWER(d.title) LIKE LOWER(CONCAT('%', :q, '%')) OR LOWER(d.fileName) LIKE LOWER(CONCAT('%', :q, '%')))")
    List<DocumentEntity> searchByQuery(@Param("userId") String userId, @Param("q") String query);
}
