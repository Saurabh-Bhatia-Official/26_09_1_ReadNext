package com.readnext.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "reading_sessions")
public class ReadingSessionEntity {
    @Id
    @Column(length = 36, nullable = false)
    private String id;

    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;

    @Column(name = "document_id", length = 36)
    private String documentId;

    @Column(name = "activity_date", nullable = false, length = 16)
    private String activityDate;

    @Column(name = "pages_read", nullable = false)
    private int pagesRead = 0;

    @Column(name = "seconds_spent", nullable = false)
    private int secondsSpent = 0;

    @Column(name = "updated_at", nullable = false)
    private long updatedAt;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public String getDocumentId() { return documentId; }
    public void setDocumentId(String documentId) { this.documentId = documentId; }
    public String getActivityDate() { return activityDate; }
    public void setActivityDate(String activityDate) { this.activityDate = activityDate; }
    public int getPagesRead() { return pagesRead; }
    public void setPagesRead(int pagesRead) { this.pagesRead = pagesRead; }
    public int getSecondsSpent() { return secondsSpent; }
    public void setSecondsSpent(int secondsSpent) { this.secondsSpent = secondsSpent; }
    public long getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(long updatedAt) { this.updatedAt = updatedAt; }
}
