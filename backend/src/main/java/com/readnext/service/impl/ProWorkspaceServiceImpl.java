package com.readnext.service.impl;

import com.readnext.dto.AuthDtos;
import com.readnext.dto.PagedResponse;
import com.readnext.dto.ProDtos;
import com.readnext.entity.*;
import com.readnext.exception.ApiException;
import com.readnext.mapper.EntityMapper;
import com.readnext.repository.*;
import com.readnext.service.AuditService;
import com.readnext.service.ProWorkspaceService;
import com.readnext.service.SubscriptionService;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.IOException;
import java.time.Instant;
import java.util.*;

@Service
public class ProWorkspaceServiceImpl implements ProWorkspaceService {
    private final WorkspaceRepository workspaceRepository;
    private final CloudBackupRepository cloudBackupRepository;
    private final CollaborationRepository collaborationRepository;
    private final DocumentRepository documentRepository;
    private final FolderRepository folderRepository;
    private final BookmarkRepository bookmarkRepository;
    private final AnnotationRepository annotationRepository;
    private final OperationHistoryRepository operationHistoryRepository;
    private final AppUserRepository userRepository;
    private final AuditLogRepository auditLogRepository;
    private final SubscriptionService subscriptionService;
    private final AuditService auditService;

    public ProWorkspaceServiceImpl(
            WorkspaceRepository workspaceRepository,
            CloudBackupRepository cloudBackupRepository,
            CollaborationRepository collaborationRepository,
            DocumentRepository documentRepository,
            FolderRepository folderRepository,
            BookmarkRepository bookmarkRepository,
            AnnotationRepository annotationRepository,
            OperationHistoryRepository operationHistoryRepository,
            AppUserRepository userRepository,
            AuditLogRepository auditLogRepository,
            SubscriptionService subscriptionService,
            AuditService auditService
    ) {
        this.workspaceRepository = workspaceRepository;
        this.cloudBackupRepository = cloudBackupRepository;
        this.collaborationRepository = collaborationRepository;
        this.documentRepository = documentRepository;
        this.folderRepository = folderRepository;
        this.bookmarkRepository = bookmarkRepository;
        this.annotationRepository = annotationRepository;
        this.operationHistoryRepository = operationHistoryRepository;
        this.userRepository = userRepository;
        this.auditLogRepository = auditLogRepository;
        this.subscriptionService = subscriptionService;
        this.auditService = auditService;
    }

    private AppUser requireEnterpriseAdmin(String actorUserId) {
        subscriptionService.requireProPlan(actorUserId, "Enterprise Tools");
        AppUser actor = userRepository.findByIdAndDeletedAtIsNull(actorUserId)
                .orElseThrow(() -> ApiException.notFound("Actor user not found"));
        if (!"ADMIN".equalsIgnoreCase(actor.getRole())
                && !"ENTERPRISE_ADMIN".equalsIgnoreCase(actor.getRole())) {
            throw ApiException.forbidden("ADMIN_REQUIRED", "Enterprise administrator role required");
        }
        return actor;
    }

    @Override
    public List<ProDtos.WorkspaceDto> listWorkspaces(String userId) {
        subscriptionService.requireProPlan(userId, "Unlimited Workspace");
        return workspaceRepository.findAllByOwnerIdAndDeletedAtIsNullOrderByCreatedAtDesc(userId).stream()
                .map(EntityMapper::toWorkspaceDto)
                .toList();
    }

    @Override
    @Transactional
    public ProDtos.WorkspaceDto createWorkspace(String userId, ProDtos.WorkspaceDto dto) {
        subscriptionService.requireProPlan(userId, "Unlimited Workspace");
        long now = Instant.now().toEpochMilli();
        WorkspaceEntity entity = new WorkspaceEntity();
        entity.setId(dto.id() != null && !dto.id().isBlank() ? dto.id() : UUID.randomUUID().toString());
        entity.setOwnerId(userId);
        entity.setName(dto.name().trim());
        entity.setDescription(dto.description());
        entity.setStorageLimitMb(dto.storageLimitMb() > 0 ? dto.storageLimitMb() : 10240);
        entity.setStorageUsedBytes(0L);
        entity.setCreatedAt(now);
        entity.setUpdatedAt(now);
        entity.setVersion(1L);
        workspaceRepository.save(entity);
        return EntityMapper.toWorkspaceDto(entity);
    }

    @Override
    @Transactional
    public void deleteWorkspace(String userId, String workspaceId) {
        subscriptionService.requireProPlan(userId, "Unlimited Workspace");
        WorkspaceEntity entity = workspaceRepository.findByIdAndOwnerId(workspaceId, userId)
                .orElseThrow(() -> ApiException.notFound("Workspace not found"));
        long now = Instant.now().toEpochMilli();
        entity.setDeletedAt(now);
        entity.setUpdatedAt(now);
        workspaceRepository.save(entity);
    }

    @Override
    public List<ProDtos.CloudBackupDto> listCloudBackups(String userId) {
        subscriptionService.requireProPlan(userId, "Cloud Backup");
        return cloudBackupRepository.findAllByUserIdOrderByUpdatedAtDesc(userId).stream()
                .map(EntityMapper::toCloudBackupDto)
                .toList();
    }

    @Override
    @Transactional
    public ProDtos.CloudBackupDto uploadCloudBackup(String userId, String documentId, String fileName, String checksum, byte[] bytes) {
        subscriptionService.requireProPlan(userId, "Cloud Backup");
        DocumentEntity document = documentRepository.findByIdAndUserId(documentId, userId)
                .orElseThrow(() -> ApiException.notFound("Document not found"));
        if (bytes == null || bytes.length == 0) {
            throw ApiException.badRequest("INVALID_PDF", "Cloud backup must contain a readable PDF");
        }
        try (PDDocument pdf = Loader.loadPDF(bytes)) {
            if (pdf.getNumberOfPages() == 0) {
                throw ApiException.badRequest("INVALID_PDF", "Cloud backup PDF contains no pages");
            }
        } catch (ApiException exception) {
            throw exception;
        } catch (IOException exception) {
            throw ApiException.badRequest("INVALID_PDF", "Cloud backup must contain a readable PDF");
        }

        long now = Instant.now().toEpochMilli();
        CloudBackupEntity entity = cloudBackupRepository.findByUserIdAndDocumentId(userId, documentId)
                .orElseGet(CloudBackupEntity::new);
        if (entity.getId() == null) {
            entity.setId(UUID.randomUUID().toString());
            entity.setCreatedAt(now);
        }
        entity.setUserId(userId);
        entity.setDocumentId(documentId);
        entity.setFileName(fileName == null || fileName.isBlank() ? document.getFileName() : fileName);
        entity.setFileSize(bytes.length);
        entity.setChecksum(checksum);
        entity.setContentBytes(bytes);
        entity.setUpdatedAt(now);
        cloudBackupRepository.save(entity);

        document.setCloudBackedUp(true);
        document.setCloudObjectKey(entity.getId());
        document.setUpdatedAt(now);
        document.setVersion(document.getVersion() + 1);
        documentRepository.save(document);
        return EntityMapper.toCloudBackupDto(entity);
    }

    @Override
    public byte[] downloadCloudBackup(String userId, String backupId) {
        subscriptionService.requireProPlan(userId, "Cloud Backup");
        CloudBackupEntity entity = cloudBackupRepository.findById(backupId)
                .filter(b -> b.getUserId().equals(userId))
                .orElseThrow(() -> ApiException.notFound("Cloud backup not found"));
        return entity.getContentBytes();
    }

    @Override
    @Transactional
    public void deleteCloudBackup(String userId, String backupId) {
        subscriptionService.requireProPlan(userId, "Cloud Backup");
        CloudBackupEntity entity = cloudBackupRepository.findById(backupId)
                .filter(b -> b.getUserId().equals(userId))
                .orElseThrow(() -> ApiException.notFound("Cloud backup not found"));
        if (!collaborationRepository
                .findAllByOwnerIdAndDocumentIdAndDeletedAtIsNull(userId, entity.getDocumentId())
                .isEmpty()) {
            throw ApiException.conflict(
                    "BACKUP_HAS_ACTIVE_SHARES",
                    "Revoke active document shares before deleting this cloud backup"
            );
        }
        cloudBackupRepository.delete(entity);
        documentRepository.findByIdAndUserId(entity.getDocumentId(), userId).ifPresent(document -> {
            document.setCloudBackedUp(false);
            document.setCloudObjectKey(null);
            document.setUpdatedAt(Instant.now().toEpochMilli());
            document.setVersion(document.getVersion() + 1);
            documentRepository.save(document);
        });
    }

    @Override
    public List<ProDtos.CollaborationDto> listCollaborations(String userId, String username) {
        List<CollaborationEntity> owned = collaborationRepository.findAllByOwnerIdAndDeletedAtIsNullOrderByCreatedAtDesc(userId);
        List<CollaborationEntity> sharedWithMe = collaborationRepository.findAllBySharedWithUsernameIgnoreCaseAndDeletedAtIsNull(username);
        Map<String, CollaborationEntity> combined = new LinkedHashMap<>();
        owned.forEach(c -> combined.put(c.getId(), c));
        sharedWithMe.forEach(c -> combined.put(c.getId(), c));
        return combined.values().stream().map(EntityMapper::toCollaborationDto).toList();
    }

    @Override
    @Transactional
    public ProDtos.CollaborationDto shareWithUser(String userId, ProDtos.CollaborationDto dto) {
        subscriptionService.requireProPlan(userId, "Collaboration & Sharing");
        boolean hasDocument = dto.documentId() != null && !dto.documentId().isBlank();
        boolean hasWorkspace = dto.workspaceId() != null && !dto.workspaceId().isBlank();
        if (!hasDocument && !hasWorkspace) {
            throw ApiException.badRequest("SHARE_TARGET_REQUIRED", "A document or workspace must be selected");
        }
        if (hasDocument && hasWorkspace) {
            throw ApiException.badRequest("INVALID_SHARE_TARGET", "Share a document or workspace, not both");
        }
        if (hasWorkspace) {
            throw ApiException.badRequest(
                    "WORKSPACE_SHARING_UNAVAILABLE",
                    "Workspaces do not yet contain associated documents that can be shared"
            );
        }
        if (dto.sharedWithUsername() == null || dto.sharedWithUsername().isBlank()) {
            throw ApiException.badRequest("COLLABORATOR_REQUIRED", "A collaborator username is required");
        }
        String permission = dto.permission() == null ? "" : dto.permission().trim().toUpperCase(Locale.ROOT);
        if (!Set.of("VIEW").contains(permission)) {
            throw ApiException.badRequest("INVALID_PERMISSION", "Only VIEW permission is supported");
        }
        if (hasDocument) {
            documentRepository.findByIdAndUserId(dto.documentId(), userId)
                    .orElseThrow(() -> ApiException.notFound("Document not found"));
            cloudBackupRepository.findByUserIdAndDocumentId(userId, dto.documentId())
                    .orElseThrow(() -> ApiException.conflict(
                            "DOCUMENT_NOT_BACKED_UP",
                            "Upload a cloud backup before sharing this document"
                    ));
        }
        AppUser sharedWith = userRepository.findByUsernameIgnoreCaseAndDeletedAtIsNull(dto.sharedWithUsername().trim())
                .orElseThrow(() -> ApiException.notFound("Collaborator account not found"));
        if (sharedWith.getId().equals(userId)) {
            throw ApiException.badRequest("CANNOT_SHARE_WITH_SELF", "A document or workspace cannot be shared with its owner");
        }

        long now = Instant.now().toEpochMilli();
        CollaborationEntity entity = new CollaborationEntity();
        entity.setId(UUID.randomUUID().toString());
        entity.setOwnerId(userId);
        entity.setWorkspaceId(dto.workspaceId());
        entity.setDocumentId(dto.documentId());
        entity.setSharedWithUsername(dto.sharedWithUsername().trim());
        entity.setPermission(permission);
        entity.setCreatedAt(now);
        entity.setUpdatedAt(now);
        entity.setVersion(1L);
        collaborationRepository.save(entity);
        return EntityMapper.toCollaborationDto(entity);
    }

    @Override
    @Transactional(readOnly = true)
    public byte[] downloadSharedDocument(String username, String collaborationId) {
        CollaborationEntity collaboration = collaborationRepository.findByIdAndDeletedAtIsNull(collaborationId)
                .filter(share -> share.getDocumentId() != null
                        && share.getSharedWithUsername().equalsIgnoreCase(username))
                .orElseThrow(() -> ApiException.notFound("Shared document not found"));
        CloudBackupEntity backup = cloudBackupRepository
                .findByUserIdAndDocumentId(collaboration.getOwnerId(), collaboration.getDocumentId())
                .orElseThrow(() -> ApiException.notFound("Shared document backup is unavailable"));
        return backup.getContentBytes();
    }

    @Override
    @Transactional
    public void revokeCollaboration(String userId, String collaborationId) {
        CollaborationEntity entity = collaborationRepository.findByIdAndOwnerId(collaborationId, userId)
                .orElseThrow(() -> ApiException.notFound("Collaboration share not found"));
        long now = Instant.now().toEpochMilli();
        entity.setDeletedAt(now);
        entity.setUpdatedAt(now);
        collaborationRepository.save(entity);
    }

    @Override
    public ProDtos.AnalyticsSummaryDto getAnalytics(String userId) {
        subscriptionService.requireProPlan(userId, "Advanced Analytics & History");
        List<DocumentEntity> docs = documentRepository.findAllByUserIdAndDeletedAtIsNull(userId, PageRequest.of(0, 1000)).getContent();
        long totalFolders = folderRepository.findAllByUserIdAndDeletedAtIsNullOrderByNameAsc(userId).size();
        long favorites = docs.stream().filter(DocumentEntity::isFavorite).count();
        long totalPages = docs.stream().mapToLong(DocumentEntity::getPageCount).sum();
        long totalStorage = docs.stream().mapToLong(DocumentEntity::getFileSize).sum();
        long totalBookmarks = bookmarkRepository.findAllByUserIdAndUpdatedAtGreaterThan(userId, 0L).stream()
                .filter(b -> b.getDeletedAt() == null).count();
        long totalAnnotations = annotationRepository.findAllByUserIdAndUpdatedAtGreaterThan(userId, 0L).stream()
                .filter(a -> a.getDeletedAt() == null).count();
        List<OperationHistoryEntity> ops = operationHistoryRepository.findTop100ByUserIdOrderByCreatedAtDesc(userId);
        Map<String, Long> byType = new LinkedHashMap<>();
        for (OperationHistoryEntity op : ops) {
            byType.merge(op.getOperationType(), 1L, Long::sum);
        }
        return new ProDtos.AnalyticsSummaryDto(
                docs.size(),
                totalFolders,
                favorites,
                totalPages,
                totalStorage,
                totalBookmarks,
                totalAnnotations,
                ops.size(),
                byType,
                ops.stream().limit(20).map(EntityMapper::toOperationDto).toList()
        );
    }

    @Override
    public List<AuthDtos.UserProfileDto> listEnterpriseUsers(String actorUserId) {
        requireEnterpriseAdmin(actorUserId);
        return userRepository.findAllByDeletedAtIsNullOrderByCreatedAtDesc().stream()
                .map(EntityMapper::toUserDto)
                .toList();
    }

    @Override
    @Transactional
    public AuthDtos.UserProfileDto updateUserRoleOrPlan(String actorUserId, String targetUserId, ProDtos.UpdateUserRoleRequest request) {
        AppUser actor = requireEnterpriseAdmin(actorUserId);
        AppUser target = userRepository.findByIdAndDeletedAtIsNull(targetUserId)
                .orElseThrow(() -> ApiException.notFound("Target user not found"));
        String requestedRole = request.role().trim().toUpperCase(Locale.ROOT);
        String requestedPlan = request.plan() == null || request.plan().isBlank()
                ? null
                : request.plan().trim().toUpperCase(Locale.ROOT);
        if (actor.getId().equals(target.getId())
                && !actor.getRole().equalsIgnoreCase(requestedRole)) {
            throw ApiException.badRequest("CANNOT_CHANGE_OWN_ROLE", "Administrators cannot change their own role");
        }
        if (actor.getId().equals(target.getId()) && "FREE".equals(requestedPlan)) {
            throw ApiException.badRequest("CANNOT_CHANGE_OWN_PLAN", "Administrators cannot downgrade their own plan");
        }
        target.setRole(requestedRole);
        if (requestedPlan != null) {
            subscriptionService.setPlanByAdmin(targetUserId, requestedPlan);
        } else {
            target.setUpdatedAt(Instant.now().toEpochMilli());
            target.setVersion(target.getVersion() + 1);
            userRepository.save(target);
        }
        auditService.record(actorUserId, actor.getUsername(), "ENTERPRISE_UPDATE_USER", "USER", targetUserId,
                "Role=" + target.getRole() + ", Plan=" + target.getPlan());
        return EntityMapper.toUserDto(target);
    }

    @Override
    public PagedResponse<ProDtos.AuditLogDto> listAuditLogs(String actorUserId, int page, int size) {
        requireEnterpriseAdmin(actorUserId);
        Page<AuditLogEntity> paged = auditLogRepository.findAllByUserIdOrderByCreatedAtDesc(
                actorUserId,
                PageRequest.of(Math.max(page, 0), Math.min(Math.max(size, 1), 100))
        );
        return new PagedResponse<>(
                paged.getContent().stream().map(EntityMapper::toAuditLogDto).toList(),
                paged.getNumber(),
                paged.getSize(),
                paged.getTotalElements(),
                paged.getTotalPages()
        );
    }
}
