package com.readnext.dto;

import jakarta.validation.constraints.NotBlank;

import java.util.List;
import java.util.Map;

public final class SyncDtos {
    private SyncDtos() {}

    public record SyncChangeItem(
            @NotBlank String id,
            @NotBlank String entityType,
            @NotBlank String operation,
            long baseVersion,
            long clientUpdatedAt,
            Map<String, Object> payload
    ) {}

    public record SyncPushRequest(
            List<SyncChangeItem> changes
    ) {}

    public record SyncConflict(
            String entityType,
            String entityId,
            long clientVersion,
            long serverVersion,
            String resolution,
            Map<String, Object> serverPayload
    ) {}

    public record SyncPushResponse(
            int appliedCount,
            int conflictCount,
            long serverTimestamp,
            List<SyncConflict> conflicts,
            List<String> appliedIds
    ) {}

    public record SyncPullResponse(
            long serverTimestamp,
            List<LibraryDtos.FolderDto> folders,
            List<LibraryDtos.DocumentDto> documents,
            List<LibraryDtos.TagDto> tags,
            List<LibraryDtos.BookmarkDto> bookmarks,
            List<LibraryDtos.AnnotationDto> annotations,
            List<LibraryDtos.DocumentNoteDto> notes,
            LibraryDtos.ReadingGoalDto readingGoal,
            List<LibraryDtos.ReadingSessionDto> readingSessions,
            List<String> availableFileDocumentIds
    ) {}
}
