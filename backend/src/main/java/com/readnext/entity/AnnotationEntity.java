package com.readnext.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;

@Entity
@Table(name = "annotations")
public class AnnotationEntity extends BaseSyncEntity {
    @Column(name = "user_id", nullable = false, length = 36)
    private String userId;

    @Column(name = "document_id", nullable = false, length = 36)
    private String documentId;

    @Column(name = "page_number", nullable = false)
    private int pageNumber;

    @Column(nullable = false, length = 32)
    private String type;

    @Column(nullable = false)
    private long color = 4294961979L;

    @Column(name = "stroke_width", nullable = false)
    private double strokeWidth = 2.5;

    @Column(name = "bounds_json", columnDefinition = "TEXT")
    private String boundsJson;

    @Column(name = "points_json", columnDefinition = "TEXT")
    private String pointsJson;

    @Column(columnDefinition = "TEXT")
    private String content;

    @Column(length = 120)
    private String author;

    public String getUserId() { return userId; }
    public void setUserId(String userId) { this.userId = userId; }
    public String getDocumentId() { return documentId; }
    public void setDocumentId(String documentId) { this.documentId = documentId; }
    public int getPageNumber() { return pageNumber; }
    public void setPageNumber(int pageNumber) { this.pageNumber = pageNumber; }
    public String getType() { return type; }
    public void setType(String type) { this.type = type; }
    public long getColor() { return color; }
    public void setColor(long color) { this.color = color; }
    public double getStrokeWidth() { return strokeWidth; }
    public void setStrokeWidth(double strokeWidth) { this.strokeWidth = strokeWidth; }
    public String getBoundsJson() { return boundsJson; }
    public void setBoundsJson(String boundsJson) { this.boundsJson = boundsJson; }
    public String getPointsJson() { return pointsJson; }
    public void setPointsJson(String pointsJson) { this.pointsJson = pointsJson; }
    public String getContent() { return content; }
    public void setContent(String content) { this.content = content; }
    public String getAuthor() { return author; }
    public void setAuthor(String author) { this.author = author; }
}
