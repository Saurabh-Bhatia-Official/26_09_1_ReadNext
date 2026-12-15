package com.readnext.repository;

import com.readnext.entity.TagEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface TagRepository extends JpaRepository<TagEntity, String> {
    List<TagEntity> findAllByUserIdAndDeletedAtIsNullOrderByNameAsc(String userId);
    List<TagEntity> findAllByUserIdAndUpdatedAtGreaterThan(String userId, long since);
    Optional<TagEntity> findByIdAndUserId(String id, String userId);
}
