package com.readnext.controller;

import com.readnext.dto.ApiResponse;
import com.readnext.dto.AuthDtos;
import com.readnext.dto.PagedResponse;
import com.readnext.dto.ProDtos;
import com.readnext.security.UserPrincipal;
import com.readnext.service.ProWorkspaceService;
import jakarta.validation.Valid;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.List;

@RestController
@RequestMapping("/api/v1/pro")
public class ProController {
    private final ProWorkspaceService proService;

    public ProController(ProWorkspaceService proService) {
        this.proService = proService;
    }

    @GetMapping("/workspaces")
    public ApiResponse<List<ProDtos.WorkspaceDto>> listWorkspaces(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(proService.listWorkspaces(principal.userId()));
    }

    @PostMapping("/workspaces")
    public ApiResponse<ProDtos.WorkspaceDto> createWorkspace(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody ProDtos.WorkspaceDto dto
    ) {
        return ApiResponse.ok("Workspace created", proService.createWorkspace(principal.userId(), dto));
    }

    @DeleteMapping("/workspaces/{id}")
    public ApiResponse<Void> deleteWorkspace(@AuthenticationPrincipal UserPrincipal principal, @PathVariable String id) {
        proService.deleteWorkspace(principal.userId(), id);
        return ApiResponse.ok("Workspace deleted", null);
    }

    @GetMapping("/cloud-backups")
    public ApiResponse<List<ProDtos.CloudBackupDto>> listBackups(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(proService.listCloudBackups(principal.userId()));
    }

    @PostMapping(value = "/cloud-backups/{documentId}", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ApiResponse<ProDtos.CloudBackupDto> uploadBackup(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String documentId,
            @RequestPart("file") MultipartFile file,
            @RequestParam(required = false) String checksum
    ) throws IOException {
        String name = file.getOriginalFilename() != null ? file.getOriginalFilename() : documentId + ".pdf";
        return ApiResponse.ok("Backup uploaded", proService.uploadCloudBackup(
                principal.userId(), documentId, name, checksum, file.getBytes()
        ));
    }

    @GetMapping("/cloud-backups/{backupId}/download")
    public ResponseEntity<byte[]> downloadBackup(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String backupId
    ) {
        byte[] bytes = proService.downloadCloudBackup(principal.userId(), backupId);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=backup_" + backupId + ".pdf")
                .contentType(MediaType.APPLICATION_PDF)
                .body(bytes);
    }

    @DeleteMapping("/cloud-backups/{backupId}")
    public ApiResponse<Void> deleteBackup(@AuthenticationPrincipal UserPrincipal principal, @PathVariable String backupId) {
        proService.deleteCloudBackup(principal.userId(), backupId);
        return ApiResponse.ok("Backup deleted", null);
    }

    @GetMapping("/collaborations")
    public ApiResponse<List<ProDtos.CollaborationDto>> listCollaborations(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(proService.listCollaborations(principal.userId(), principal.username()));
    }

    @GetMapping("/collaborations/{id}/download")
    public ResponseEntity<byte[]> downloadSharedDocument(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String id
    ) {
        byte[] bytes = proService.downloadSharedDocument(principal.username(), id);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=shared_document.pdf")
                .contentType(MediaType.APPLICATION_PDF)
                .body(bytes);
    }

    @PostMapping("/collaborations")
    public ApiResponse<ProDtos.CollaborationDto> share(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody ProDtos.CollaborationDto dto
    ) {
        return ApiResponse.ok("Document/Workspace shared", proService.shareWithUser(principal.userId(), dto));
    }

    @DeleteMapping("/collaborations/{id}")
    public ApiResponse<Void> revoke(@AuthenticationPrincipal UserPrincipal principal, @PathVariable String id) {
        proService.revokeCollaboration(principal.userId(), id);
        return ApiResponse.ok("Collaboration access revoked", null);
    }

    @GetMapping("/analytics")
    public ApiResponse<ProDtos.AnalyticsSummaryDto> analytics(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(proService.getAnalytics(principal.userId()));
    }

    @GetMapping("/enterprise/users")
    public ApiResponse<List<AuthDtos.UserProfileDto>> enterpriseUsers(@AuthenticationPrincipal UserPrincipal principal) {
        return ApiResponse.ok(proService.listEnterpriseUsers(principal.userId()));
    }

    @PutMapping("/enterprise/users/{targetUserId}")
    public ApiResponse<AuthDtos.UserProfileDto> updateEnterpriseUser(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String targetUserId,
            @Valid @RequestBody ProDtos.UpdateUserRoleRequest request
    ) {
        return ApiResponse.ok("User permissions updated",
                proService.updateUserRoleOrPlan(principal.userId(), targetUserId, request));
    }

    @GetMapping("/enterprise/audit-logs")
    public ApiResponse<PagedResponse<ProDtos.AuditLogDto>> auditLogs(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size
    ) {
        return ApiResponse.ok(proService.listAuditLogs(principal.userId(), page, size));
    }
}
