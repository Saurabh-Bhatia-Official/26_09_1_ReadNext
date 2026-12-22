package com.readnext.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import jakarta.persistence.EmbeddedId;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;

import java.io.Serializable;
import java.util.Objects;

@Entity
@Table(name = "document_tags")
public class DocumentTagEntity {

    @EmbeddedId
    private DocumentTagId id;

    @Column(name = "created_at", nullable = false)
    private long createdAt;

    public DocumentTagId getId() { return id; }
    public void setId(DocumentTagId id) { this.id = id; }
    public long getCreatedAt() { return createdAt; }
    public void setCreatedAt(long createdAt) { this.createdAt = createdAt; }

    @Embeddable
    public static class DocumentTagId implements Serializable {
        @Column(name = "document_id", length = 36, nullable = false)
        private String documentId;

        @Column(name = "tag_id", length = 36, nullable = false)
        private String tagId;

        public DocumentTagId() {}

        public DocumentTagId(String documentId, String tagId) {
            this.documentId = documentId;
            this.tagId = tagId;
        }

        public String getDocumentId() { return documentId; }
        public void setDocumentId(String documentId) { this.documentId = documentId; }
        public String getTagId() { return tagId; }
        public void setTagId(String tagId) { this.tagId = tagId; }

        @Override
        public boolean equals(Object o) {
            if (this == o) return true;
            if (!(o instanceof DocumentTagId that)) return false;
            return Objects.equals(documentId, that.documentId) && Objects.equals(tagId, that.tagId);
        }

        @Override
        public int hashCode() {
            return Objects.hash(documentId, tagId);
        }
    }
}
