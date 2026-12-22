package com.readnext.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

import java.util.List;
import java.util.Map;

public final class ProDtos {
    private ProDtos() {}

    public record WorkspaceDto(
            String id,
            String ownerId,
            @NotBlank String name,
            String description,
            int storageLimitMb,
            long storageUsedBytes,
            long createdAt,
            long updatedAt,
            long version
    ) {}

    public record CollaborationDto(
            String id,
            String workspaceId,
            String documentId,
            String ownerId,
            @NotBlank String sharedWithUsername,
            @NotBlank
            @Pattern(regexp = "(?i)VIEW", message = "Only VIEW permission is supported")
            String permission,
            long createdAt,
            long updatedAt
    ) {}

    public record CloudBackupDto(
            String id,
            String documentId,
            String fileName,
            long fileSize,
            String checksum,
            long createdAt,
            long updatedAt
    ) {}

    public record AuditLogDto(
            String id,
            String userId,
            String actorUsername,
            String action,
            String targetType,
            String targetId,
            String details,
            long createdAt
    ) {}

    public record AnalyticsSummaryDto(
            long totalDocuments,
            long totalFolders,
            long favoriteDocuments,
            long totalPages,
            long totalStorageBytes,
            long totalBookmarks,
            long totalAnnotations,
            long totalOperations,
            Map<String, Long> operationsByType,
            List<LibraryDtos.OperationHistoryDto> recentOperations
    ) {}

    public record PageDifference(
            int pageNumber,
            boolean identical,
            String leftPreview,
            String rightPreview,
            int addedLines,
            int removedLines
    ) {}

    public record PdfCompareResultDto(
            int leftPageCount,
            int rightPageCount,
            int pagesCompared,
            int pagesWithDifferences,
            List<PageDifference> differences
    ) {}

    public record PdfRepairResultDto(
            boolean repaired,
            int recoveredPages,
            String diagnosticMessage,
            long outputSizeBytes,
            String outputBase64
    ) {}

    public record OcrResultDto(
            String language,
            boolean engineAvailable,
            String engineName,
            String extractedText,
            String note
    ) {}

    public record UpdateUserRoleRequest(
            @NotBlank
            @Pattern(regexp = "(?i)USER|ADMIN|ENTERPRISE_ADMIN", message = "Role must be USER, ADMIN, or ENTERPRISE_ADMIN")
            String role,
            @Pattern(regexp = "(?i)FREE|PRO", message = "Plan must be FREE or PRO")
            String plan
    ) {}

    public record PdfSignatureVerificationDto(
            boolean hasSignatures,
            List<PdfSignatureCheckDto> signatures
    ) {}

    public record PdfSignatureCheckDto(
            String signerName,
            String reason,
            String signingCertificate,
            boolean cryptographicallyValid
    ) {}

}
