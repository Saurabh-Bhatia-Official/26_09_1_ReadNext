package com.readnext.dto;

import jakarta.validation.constraints.NotBlank;

import java.util.List;

public final class LibraryDtos {
    private LibraryDtos() {}

    public record FolderDto(
            String id,
            String parentId,
            @NotBlank(message = "Folder name is required") String name,
            long color,
            long createdAt,
            long updatedAt,
            Long deletedAt,
            long version
    ) {}

    public record DocumentDto(
            String id,
            String folderId,
            @NotBlank(message = "Document title is required") String title,
            @NotBlank(message = "File name is required") String fileName,
            String storageKey,
            long fileSize,
            int pageCount,
            String checksum,
            boolean favorite,
            boolean pinned,
            int lastPage,
            double readingProgress,
            Long lastOpenedAt,
            boolean encrypted,
            boolean hasPassword,
            String passwordHint,
            String permissionsJson,
            boolean cloudBackedUp,
            String cloudObjectKey,
            List<String> tagIds,
            long createdAt,
            long updatedAt,
            Long deletedAt,
            long version
    ) {}

    public record TagDto(
            String id,
            @NotBlank(message = "Tag name is required") String name,
            String category,
            long color,
            long createdAt,
            long updatedAt,
            Long deletedAt,
            long version
    ) {}

    public record BookmarkDto(
            String id,
            @NotBlank(message = "Document ID is required") String documentId,
            int pageNumber,
            @NotBlank(message = "Bookmark title is required") String title,
            String note,
            long createdAt,
            long updatedAt,
            Long deletedAt,
            long version
    ) {}

    public record AnnotationDto(
            String id,
            @NotBlank(message = "Document ID is required") String documentId,
            int pageNumber,
            @NotBlank(message = "Annotation type is required") String type,
            long color,
            double strokeWidth,
            String boundsJson,
            String pointsJson,
            String content,
            String author,
            long createdAt,
            long updatedAt,
            Long deletedAt,
            long version
    ) {}

    public record OperationHistoryDto(
            String id,
            String documentId,
            @NotBlank String operationType,
            @NotBlank String inputSummary,
            String outputPath,
            long outputSize,
            @NotBlank String status,
            long durationMs,
            String detailsJson,
            long createdAt
    ) {}

    public record DocumentNoteDto(
            String id,
            @NotBlank(message = "Document ID is required") String documentId,
            int pageNumber,
            @NotBlank(message = "Note title is required") String title,
            @NotBlank(message = "Note content is required") String content,
            long createdAt,
            long updatedAt,
            Long deletedAt,
            long version
    ) {}

    public record ReadingGoalDto(
            String id,
            int dailyPagesTarget,
            int dailyMinutesTarget,
            int weeklyDocsTarget,
            boolean reminderEnabled,
            int reminderHour,
            int reminderMinute,
            long updatedAt,
            long version
    ) {}

    public record ReadingSessionDto(
            String id,
            String documentId,
            @NotBlank String activityDate,
            int pagesRead,
            int secondsSpent,
            long updatedAt
    ) {}
}
