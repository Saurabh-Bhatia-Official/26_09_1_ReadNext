package com.readnext.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;

@Entity
@Table(name = "collaborations")
public class CollaborationEntity extends BaseSyncEntity {
    @Column(name = "workspace_id", length = 36)
    private String workspaceId;

    @Column(name = "document_id", length = 36)
    private String documentId;

    @Column(name = "owner_id", nullable = false, length = 36)
    private String ownerId;

    @Column(name = "shared_with_username", nullable = false, length = 80)
    private String sharedWithUsername;

    @Column(nullable = false, length = 24)
    private String permission = "VIEW";

    public String getWorkspaceId() { return workspaceId; }
    public void setWorkspaceId(String workspaceId) { this.workspaceId = workspaceId; }
    public String getDocumentId() { return documentId; }
    public void setDocumentId(String documentId) { this.documentId = documentId; }
    public String getOwnerId() { return ownerId; }
    public void setOwnerId(String ownerId) { this.ownerId = ownerId; }
    public String getSharedWithUsername() { return sharedWithUsername; }
    public void setSharedWithUsername(String sharedWithUsername) { this.sharedWithUsername = sharedWithUsername; }
    public String getPermission() { return permission; }
    public void setPermission(String permission) { this.permission = permission; }
}
