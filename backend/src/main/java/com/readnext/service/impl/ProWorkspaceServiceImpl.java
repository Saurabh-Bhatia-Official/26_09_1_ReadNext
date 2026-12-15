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
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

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
        long now = Instant.now().toEpochMilli();
        CloudBackupEntity entity = cloudBackupRepository.findByUserIdAndDocumentId(userId, documentId)
                .orElseGet(CloudBackupEntity::new);
        if (entity.getId() == null) {
            entity.setId(UUID.randomUUID().toString());
            entity.setCreatedAt(now);
        }
        entity.setUserId(userId);
        entity.setDocumentId(documentId);
        entity.setFileName(fileName);
        entity.setFileSize(bytes.length);
        entity.setChecksum(checksum);
        entity.setContentBytes(bytes);
        entity.setUpdatedAt(now);
        cloudBackupRepository.save(entity);

        documentRepository.findByIdAndUserId(documentId, userId).ifPresent(doc -> {
            doc.setCloudBackedUp(true);
            doc.setCloudObjectKey(entity.getId());
            doc.setUpdatedAt(now);
            documentRepository.save(doc);
        });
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
        cloudBackupRepository.delete(entity);
    }

    @Override
    public List<ProDtos.CollaborationDto> listCollaborations(String userId, String username) {
        subscriptionService.requireProPlan(userId, "Collaboration & Sharing");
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
        long now = Instant.now().toEpochMilli();
        CollaborationEntity entity = new CollaborationEntity();
        entity.setId(UUID.randomUUID().toString());
        entity.setOwnerId(userId);
        entity.setWorkspaceId(dto.workspaceId());
        entity.setDocumentId(dto.documentId());
        entity.setSharedWithUsername(dto.sharedWithUsername().trim());
        entity.setPermission(dto.permission().trim().toUpperCase());
        entity.setCreatedAt(now);
        entity.setUpdatedAt(now);
        entity.setVersion(1L);
        collaborationRepository.save(entity);
        return EntityMapper.toCollaborationDto(entity);
    }

    @Override
    @Transactional
    public void revokeCollaboration(String userId, String collaborationId) {
        subscriptionService.requireProPlan(userId, "Collaboration & Sharing");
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
        subscriptionService.requireProPlan(actorUserId, "Enterprise Tools");
        return userRepository.findAllByDeletedAtIsNullOrderByCreatedAtDesc().stream()
                .map(EntityMapper::toUserDto)
                .toList();
    }

    @Override
    @Transactional
    public AuthDtos.UserProfileDto updateUserRoleOrPlan(String actorUserId, String targetUserId, ProDtos.UpdateUserRoleRequest request) {
        subscriptionService.requireProPlan(actorUserId, "Enterprise Tools");
        AppUser actor = userRepository.findByIdAndDeletedAtIsNull(actorUserId)
                .orElseThrow(() -> ApiException.notFound("Actor user not found"));
        AppUser target = userRepository.findByIdAndDeletedAtIsNull(targetUserId)
                .orElseThrow(() -> ApiException.notFound("Target user not found"));
        target.setRole(request.role().trim().toUpperCase());
        if (request.plan() != null && !request.plan().isBlank()) {
            target.setPlan(request.plan().trim().toUpperCase());
        }
        target.setUpdatedAt(Instant.now().toEpochMilli());
        target.setVersion(target.getVersion() + 1);
        userRepository.save(target);
        auditService.record(actorUserId, actor.getUsername(), "ENTERPRISE_UPDATE_USER", "USER", targetUserId,
                "Role=" + target.getRole() + ", Plan=" + target.getPlan());
        return EntityMapper.toUserDto(target);
    }

    @Override
    public PagedResponse<ProDtos.AuditLogDto> listAuditLogs(String actorUserId, int page, int size) {
        subscriptionService.requireProPlan(actorUserId, "Enterprise Tools");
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
