package com.readnext.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;

@Entity
@Table(name = "folders")
public class FolderEntity extends BaseSyncEntity {
    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;

    @Column(name = "parent_id", length = 36)
    private String parentId;

    @Column(nullable = false, length = 160)
    private String name;

    @Column(nullable = false)
    private long color = 4280391411L;

    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public String getParentId() { return parentId; }
    public void setParentId(String parentId) { this.parentId = parentId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public long getColor() { return color; }
    public void setColor(long color) { this.color = color; }
}
