package com.readnext.repository;

import com.readnext.entity.CloudBackupEntity;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface CloudBackupRepository extends JpaRepository<CloudBackupEntity, String> {
    List<CloudBackupEntity> findAllByUserIdOrderByUpdatedAtDesc(String userId);
    Optional<CloudBackupEntity> findByUserIdAndDocumentId(String userId, String documentId);
}
