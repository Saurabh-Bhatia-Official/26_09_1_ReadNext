package com.readnext.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;

@Entity
@Table(name = "documents")
public class DocumentEntity extends BaseSyncEntity {
    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;

    @Column(name = "folder_id", length = 36)
    private String folderId;

    @Column(nullable = false, length = 255)
    private String title;

    @Column(name = "file_name", nullable = false, length = 255)
    private String fileName;

    @Column(name = "storage_key", nullable = false, length = 255)
    private String storageKey;

    @Column(name = "file_size", nullable = false)
    private long fileSize = 0L;

    @Column(name = "page_count", nullable = false)
    private int pageCount = 1;

    @Column(length = 128)
    private String checksum;

    @Column(name = "is_favorite", nullable = false)
    private boolean favorite = false;

    @Column(name = "is_pinned", nullable = false)
    private boolean pinned = false;

    @Column(name = "last_page", nullable = false)
    private int lastPage = 1;

    @Column(name = "reading_progress", nullable = false)
    private double readingProgress = 0.0;

    @Column(name = "last_opened_at")
    private Long lastOpenedAt;

    @Column(name = "is_encrypted", nullable = false)
    private boolean encrypted = false;

    @Column(name = "has_password", nullable = false)
    private boolean hasPassword = false;

    @Column(name = "password_hint", length = 255)
    private String passwordHint;

    @Column(name = "permissions_json", columnDefinition = "TEXT")
    private String permissionsJson;

    @Column(name = "cloud_backed_up", nullable = false)
    private boolean cloudBackedUp = false;

    @Column(name = "cloud_object_key", length = 255)
    private String cloudObjectKey;

    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public String getFolderId() { return folderId; }
    public void setFolderId(String folderId) { this.folderId = folderId; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getFileName() { return fileName; }
    public void setFileName(String fileName) { this.fileName = fileName; }
    public String getStorageKey() { return storageKey; }
    public void setStorageKey(String storageKey) { this.storageKey = storageKey; }
    public long getFileSize() { return fileSize; }
    public void setFileSize(long fileSize) { this.fileSize = fileSize; }
    public int getPageCount() { return pageCount; }
    public void setPageCount(int pageCount) { this.pageCount = pageCount; }
    public String getChecksum() { return checksum; }
    public void setChecksum(String checksum) { this.checksum = checksum; }
    public boolean isFavorite() { return favorite; }
    public void setFavorite(boolean favorite) { this.favorite = favorite; }
    public boolean isPinned() { return pinned; }
    public void setPinned(boolean pinned) { this.pinned = pinned; }
    public int getLastPage() { return lastPage; }
    public void setLastPage(int lastPage) { this.lastPage = lastPage; }
    public double getReadingProgress() { return readingProgress; }
    public void setReadingProgress(double readingProgress) { this.readingProgress = readingProgress; }
    public Long getLastOpenedAt() { return lastOpenedAt; }
    public void setLastOpenedAt(Long lastOpenedAt) { this.lastOpenedAt = lastOpenedAt; }
    public boolean isEncrypted() { return encrypted; }
    public void setEncrypted(boolean encrypted) { this.encrypted = encrypted; }
    public boolean isHasPassword() { return hasPassword; }
    public void setHasPassword(boolean hasPassword) { this.hasPassword = hasPassword; }
    public String getPasswordHint() { return passwordHint; }
    public void setPasswordHint(String passwordHint) { this.passwordHint = passwordHint; }
    public String getPermissionsJson() { return permissionsJson; }
    public void setPermissionsJson(String permissionsJson) { this.permissionsJson = permissionsJson; }
    public boolean isCloudBackedUp() { return cloudBackedUp; }
    public void setCloudBackedUp(boolean cloudBackedUp) { this.cloudBackedUp = cloudBackedUp; }
    public String getCloudObjectKey() { return cloudObjectKey; }
    public void setCloudObjectKey(String cloudObjectKey) { this.cloudObjectKey = cloudObjectKey; }
}
