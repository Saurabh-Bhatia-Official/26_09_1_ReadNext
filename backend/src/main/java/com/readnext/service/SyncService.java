package com.readnext.service;

import com.readnext.dto.SyncDtos;

public interface SyncService {
    SyncDtos.SyncPushResponse pushChanges(String userId, SyncDtos.SyncPushRequest request);
    SyncDtos.SyncPullResponse pullChanges(String userId, long since);
}
