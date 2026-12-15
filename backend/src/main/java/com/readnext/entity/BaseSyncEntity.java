package com.readnext.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Id;
import jakarta.persistence.MappedSuperclass;
import jakarta.persistence.PrePersist;

import java.time.Instant;
import java.util.UUID;

@MappedSuperclass
public abstract class BaseSyncEntity {
    @Id
    @Column(length = 36, nullable = false)
    private String id;

    @Column(name = "created_at", nullable = false)
    private long createdAt;

    @Column(name = "updated_at", nullable = false)
    private long updatedAt;

    @Column(name = "deleted_at")
    private Long deletedAt;

    @Column(nullable = false)
    private long version = 1L;

    @PrePersist
    public void prePersist() {
        long now = Instant.now().toEpochMilli();
        if (id == null || id.isBlank()) {
            id = UUID.randomUUID().toString();
        }
        if (createdAt == 0L) {
            createdAt = now;
        }
        if (updatedAt == 0L) {
            updatedAt = now;
        }
        if (version <= 0L) {
            version = 1L;
        }
    }

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public long getCreatedAt() { return createdAt; }
    public void setCreatedAt(long createdAt) { this.createdAt = createdAt; }
    public long getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(long updatedAt) { this.updatedAt = updatedAt; }
    public Long getDeletedAt() { return deletedAt; }
    public void setDeletedAt(Long deletedAt) { this.deletedAt = deletedAt; }
    public long getVersion() { return version; }
    public void setVersion(long version) { this.version = version; }
}
