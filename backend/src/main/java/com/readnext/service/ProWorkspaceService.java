package com.readnext.service;

import com.readnext.dto.AuthDtos;
import com.readnext.dto.PagedResponse;
import com.readnext.dto.ProDtos;

import java.util.List;

public interface ProWorkspaceService {
    List<ProDtos.WorkspaceDto> listWorkspaces(String userId);
    ProDtos.WorkspaceDto createWorkspace(String userId, ProDtos.WorkspaceDto dto);
    void deleteWorkspace(String userId, String workspaceId);

    List<ProDtos.CloudBackupDto> listCloudBackups(String userId);
    ProDtos.CloudBackupDto uploadCloudBackup(String userId, String documentId, String fileName, String checksum, byte[] bytes);
    byte[] downloadCloudBackup(String userId, String backupId);
    void deleteCloudBackup(String userId, String backupId);

    List<ProDtos.CollaborationDto> listCollaborations(String userId, String username);
    ProDtos.CollaborationDto shareWithUser(String userId, ProDtos.CollaborationDto dto);
    byte[] downloadSharedDocument(String username, String collaborationId);
    void revokeCollaboration(String userId, String collaborationId);

    ProDtos.AnalyticsSummaryDto getAnalytics(String userId);

    List<AuthDtos.UserProfileDto> listEnterpriseUsers(String actorUserId);
    AuthDtos.UserProfileDto updateUserRoleOrPlan(String actorUserId, String targetUserId, ProDtos.UpdateUserRoleRequest request);
    PagedResponse<ProDtos.AuditLogDto> listAuditLogs(String actorUserId, int page, int size);
}
