package com.readnext.controller;

import com.readnext.dto.ApiResponse;
import com.readnext.dto.SyncDtos;
import com.readnext.security.UserPrincipal;
import com.readnext.service.SyncService;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping({"/api/sync", "/api/v1/sync"})
public class SyncController {
    private final SyncService syncService;

    public SyncController(SyncService syncService) {
        this.syncService = syncService;
    }

    @PostMapping("/push")
    public ApiResponse<SyncDtos.SyncPushResponse> push(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestBody SyncDtos.SyncPushRequest request
    ) {
        return ApiResponse.ok("Sync push processed", syncService.pushChanges(principal.userId(), request));
    }

    @GetMapping("/pull")
    public ApiResponse<SyncDtos.SyncPullResponse> pull(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(defaultValue = "0") long since
    ) {
        return ApiResponse.ok("Sync pull completed", syncService.pullChanges(principal.userId(), since));
    }
}
