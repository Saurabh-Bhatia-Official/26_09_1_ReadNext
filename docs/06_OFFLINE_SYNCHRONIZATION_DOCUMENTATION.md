# 6. Offline Synchronization Documentation

## Architecture
ReadNext uses an **Outbox + Cursor Pull** synchronization architecture between local SQLite and remote PostgreSQL:

1. **Immediate Local Persistence:** Every folder, document, tag, bookmark, and annotation write commits directly to local SQLite first and coalesces a change item into `sync_outbox` with `base_version`.
2. **Connectivity Monitoring:** `SyncService` listens to `connectivity_plus` events and runs periodic sync every 45 seconds when online and authenticated.
3. **Push Phase (`POST /api/sync/push`):** Sends pending outbox items. The Spring Boot `SyncServiceImpl` checks `existing.version > item.baseVersion && existing.updatedAt > item.clientUpdatedAt`. Conflicting stale writes are reported in `SyncPushResponse.conflicts` (`SERVER_WINS_NEWER`) without crashing or dropping newer server state.
4. **Pull Phase (`GET /api/sync/pull?since=`):** Retrieves all records updated after the last `serverTimestamp` cursor, including `deletedAt` soft-delete tombstones, and merges them into local SQLite while preserving local PDF file paths.
5. **Retry & Error Handling:** Failed sync attempts increment `retry_count`, record `last_error` in `sync_outbox`, and surface the status and pending count in both the sidebar and Settings Sync Monitor.
6. **PDF Binary Boundary:** Local PDF bytes stay on-device during metadata sync and are uploaded only when the user explicitly invokes **Cloud Backup** in Pro Module 46.
