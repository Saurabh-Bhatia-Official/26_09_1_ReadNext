# Offline Mode & SQLite ↔ PostgreSQL Synchronization

## 1. Offline-First Lifecycle
- All library, folder, tag, bookmark, annotation, note, goal, and reading progress mutations execute immediately against local SQLite (`ReadNextDatabase` v4) and local file/blob storage (`LocalFileStorage`).
- Opening, reading, searching (`document_text_index`), annotating, and running all 35 Free PDF utilities + offline-capable Pro utilities operate with zero network connectivity.

## 2. Connectivity & Automatic Online/Offline Switching
- `SyncService` subscribes to `connectivity_plus` stream events and schedules a 45-second background sync timer whenever an authenticated session is active.
- Offline demo sessions remain cleanly local (`isOnline: false`, no unauthorized sync push errors).
- Standard accounts automatically push queued changes and pull deltas whenever connectivity returns.

## 3. Outbox Coalescing, Conflict Resolution & Tombstones
- Every mutation inserts/updates a row in `sync_outbox` (`user_id`, `entity_type`, `entity_id`, `operation`, `payload_json`, `base_version`), coalescing repeated local edits while preserving the baseline `base_version`.
- `SyncController` (`POST /api/sync/push` & `GET /api/sync/pull?since=`) handles:
  - Folders, Tags, Documents, Bookmarks, Annotations, Document Notes, Reading Goals, Reading Sessions.
  - Optimistic conflict detection: when server `version > baseVersion && serverUpdatedAt > clientUpdatedAt`, the conflict is surfaced in `conflictCount` (`SERVER_WINS_NEWER`) and synced safely without data corruption.
  - Duplicate prevention: PDF imports hash content via SHA-256 (`checksum`) before creating duplicate library entries.
  - Soft-delete tombstones (`deletedAt`): deletions propagate bidirectionally across devices.

## 4. Separate Metadata & Binary PDF Synchronization
- After metadata pull, `SyncService` compares local PDFs against `availableFileDocumentIds` from `SyncPullResponse`:
  - Missing remote binaries are uploaded via `POST /api/v1/documents/{id}/file`.
  - Remote binaries missing on the local device are downloaded via `GET /api/v1/documents/{id}/file`, saved to `LocalFileStorage`, and indexed via `PdfTextExtractor` for offline search.
