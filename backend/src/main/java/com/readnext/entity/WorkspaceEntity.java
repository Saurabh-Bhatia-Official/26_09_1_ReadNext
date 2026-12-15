package com.readnext.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;

@Entity
@Table(name = "workspaces")
public class WorkspaceEntity extends BaseSyncEntity {
    @Column(name = "owner_id", nullable = false, length = 36)
    private String ownerId;

    @Column(nullable = false, length = 160)
    private String name;

    @Column(length = 500)
    private String description;

    @Column(name = "storage_limit_mb", nullable = false)
    private int storageLimitMb = 1024;

    @Column(name = "storage_used_bytes", nullable = false)
    private long storageUsedBytes = 0L;

    public String getOwnerId() { return ownerId; }
    public void setOwnerId(String ownerId) { this.ownerId = ownerId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }
    public int getStorageLimitMb() { return storageLimitMb; }
    public void setStorageLimitMb(int storageLimitMb) { this.storageLimitMb = storageLimitMb; }
    public long getStorageUsedBytes() { return storageUsedBytes; }
    public void setStorageUsedBytes(long storageUsedBytes) { this.storageUsedBytes = storageUsedBytes; }
}
