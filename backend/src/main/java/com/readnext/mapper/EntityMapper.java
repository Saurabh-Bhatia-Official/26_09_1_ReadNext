package com.readnext.mapper;

import com.readnext.dto.AuthDtos;
import com.readnext.dto.LibraryDtos;
import com.readnext.dto.ProDtos;
import com.readnext.dto.SubscriptionDtos;
import com.readnext.entity.*;

import java.util.List;

public final class EntityMapper {
    private EntityMapper() {}

    public static AuthDtos.UserProfileDto toUserDto(AppUser user) {
        return new AuthDtos.UserProfileDto(
                user.getId(),
                user.getUsername(),
                user.getDisplayName(),
                user.getRole(),
                user.getPlan(),
                user.isDemo(),
                user.getCreatedAt(),
                user.getUpdatedAt(),
                user.getVersion()
        );
    }

    public static LibraryDtos.FolderDto toFolderDto(FolderEntity entity) {
        return new LibraryDtos.FolderDto(
                entity.getId(),
                entity.getParentId(),
                entity.getName(),
                entity.getColor(),
                entity.getCreatedAt(),
                entity.getUpdatedAt(),
                entity.getDeletedAt(),
                entity.getVersion()
        );
    }

    public static LibraryDtos.DocumentDto toDocumentDto(DocumentEntity entity, List<String> tagIds) {
        return new LibraryDtos.DocumentDto(
                entity.getId(),
                entity.getFolderId(),
                entity.getTitle(),
                entity.getFileName(),
                entity.getStorageKey(),
                entity.getFileSize(),
                entity.getPageCount(),
                entity.getChecksum(),
                entity.isFavorite(),
                entity.isPinned(),
                entity.getLastPage(),
                entity.getReadingProgress(),
                entity.getLastOpenedAt(),
                entity.isEncrypted(),
                entity.isHasPassword(),
                entity.getPasswordHint(),
                entity.getPermissionsJson(),
                entity.isCloudBackedUp(),
                entity.getCloudObjectKey(),
                tagIds,
                entity.getCreatedAt(),
                entity.getUpdatedAt(),
                entity.getDeletedAt(),
                entity.getVersion()
        );
    }

    public static LibraryDtos.TagDto toTagDto(TagEntity entity) {
        return new LibraryDtos.TagDto(
                entity.getId(),
                entity.getName(),
                entity.getCategory(),
                entity.getColor(),
                entity.getCreatedAt(),
                entity.getUpdatedAt(),
                entity.getDeletedAt(),
                entity.getVersion()
        );
    }

    public static LibraryDtos.BookmarkDto toBookmarkDto(BookmarkEntity entity) {
        return new LibraryDtos.BookmarkDto(
                entity.getId(),
                entity.getDocumentId(),
                entity.getPageNumber(),
                entity.getTitle(),
                entity.getNote(),
                entity.getCreatedAt(),
                entity.getUpdatedAt(),
                entity.getDeletedAt(),
                entity.getVersion()
        );
    }

    public static LibraryDtos.AnnotationDto toAnnotationDto(AnnotationEntity entity) {
        return new LibraryDtos.AnnotationDto(
                entity.getId(),
                entity.getDocumentId(),
                entity.getPageNumber(),
                entity.getType(),
                entity.getColor(),
                entity.getStrokeWidth(),
                entity.getBoundsJson(),
                entity.getPointsJson(),
                entity.getContent(),
                entity.getAuthor(),
                entity.getCreatedAt(),
                entity.getUpdatedAt(),
                entity.getDeletedAt(),
                entity.getVersion()
        );
    }

    public static LibraryDtos.OperationHistoryDto toOperationDto(OperationHistoryEntity entity) {
        return new LibraryDtos.OperationHistoryDto(
                entity.getId(),
                entity.getDocumentId(),
                entity.getOperationType(),
                entity.getInputSummary(),
                entity.getOutputPath(),
                entity.getOutputSize(),
                entity.getStatus(),
                entity.getDurationMs(),
                entity.getDetailsJson(),
                entity.getCreatedAt()
        );
    }

    public static SubscriptionDtos.SubscriptionDto toSubscriptionDto(SubscriptionEntity entity, List<String> unlockedModules) {
        return new SubscriptionDtos.SubscriptionDto(
                entity.getId(),
                entity.getUserId(),
                entity.getPlan(),
                entity.getStatus(),
                entity.getStartedAt(),
                entity.getExpiresAt(),
                entity.getPaymentRef(),
                entity.getAmountCents(),
                entity.getUpdatedAt(),
                entity.getVersion(),
                unlockedModules
        );
    }

    public static SubscriptionDtos.SubscriptionHistoryDto toSubscriptionHistoryDto(SubscriptionHistoryEntity entity) {
        return new SubscriptionDtos.SubscriptionHistoryDto(
                entity.getId(),
                entity.getFromPlan(),
                entity.getToPlan(),
                entity.getStatus(),
                entity.getPaymentRef(),
                entity.getAmountCents(),
                entity.getNote(),
                entity.getCreatedAt()
        );
    }

    public static ProDtos.WorkspaceDto toWorkspaceDto(WorkspaceEntity entity) {
        return new ProDtos.WorkspaceDto(
                entity.getId(),
                entity.getOwnerId(),
                entity.getName(),
                entity.getDescription(),
                entity.getStorageLimitMb(),
                entity.getStorageUsedBytes(),
                entity.getCreatedAt(),
                entity.getUpdatedAt(),
                entity.getVersion()
        );
    }

    public static ProDtos.CollaborationDto toCollaborationDto(CollaborationEntity entity) {
        return new ProDtos.CollaborationDto(
                entity.getId(),
                entity.getWorkspaceId(),
                entity.getDocumentId(),
                entity.getOwnerId(),
                entity.getSharedWithUsername(),
                entity.getPermission(),
                entity.getCreatedAt(),
                entity.getUpdatedAt()
        );
    }

    public static ProDtos.CloudBackupDto toCloudBackupDto(CloudBackupEntity entity) {
        return new ProDtos.CloudBackupDto(
                entity.getId(),
                entity.getDocumentId(),
                entity.getFileName(),
                entity.getFileSize(),
                entity.getChecksum(),
                entity.getCreatedAt(),
                entity.getUpdatedAt()
        );
    }

    public static ProDtos.AuditLogDto toAuditLogDto(AuditLogEntity entity) {
        return new ProDtos.AuditLogDto(
                entity.getId(),
                entity.getUserId(),
                entity.getActorUsername(),
                entity.getAction(),
                entity.getTargetType(),
                entity.getTargetId(),
                entity.getDetails(),
                entity.getCreatedAt()
        );
    }

    public static LibraryDtos.DocumentNoteDto toDocumentNoteDto(DocumentNoteEntity entity) {
        return new LibraryDtos.DocumentNoteDto(
                entity.getId(),
                entity.getDocumentId(),
                entity.getPageNumber(),
                entity.getTitle(),
                entity.getContent(),
                entity.getCreatedAt(),
                entity.getUpdatedAt(),
                entity.getDeletedAt(),
                entity.getVersion()
        );
    }

    public static LibraryDtos.ReadingGoalDto toReadingGoalDto(ReadingGoalEntity entity) {
        return new LibraryDtos.ReadingGoalDto(
                entity.getId(),
                entity.getDailyPagesTarget(),
                entity.getDailyMinutesTarget(),
                entity.getWeeklyDocsTarget(),
                entity.isReminderEnabled(),
                entity.getReminderHour(),
                entity.getReminderMinute(),
                entity.getUpdatedAt(),
                entity.getVersion()
        );
    }

    public static LibraryDtos.ReadingSessionDto toReadingSessionDto(ReadingSessionEntity entity) {
        return new LibraryDtos.ReadingSessionDto(
                entity.getId(),
                entity.getDocumentId(),
                entity.getActivityDate(),
                entity.getPagesRead(),
                entity.getSecondsSpent(),
                entity.getUpdatedAt()
        );
    }
}
