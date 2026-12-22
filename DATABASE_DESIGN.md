# Database Design — SQLite & PostgreSQL

ReadNext uses mirrored schemas across **SQLite** (`database/sqlite/V1__init.sql`, `V2__sync_files_notes_goals.sql`, `frontend/lib/core/database/readnext_db.dart` version 4) and **PostgreSQL / Flyway** (`database/postgresql/V1__init.sql`, `V2__sync_files_notes_goals.sql`, `backend/src/main/resources/db/migration/`).

## Core & Sync Tables
- `users`: `id`, `username`, `password_hash`, `display_name`, `role`, `plan`, `is_demo`, `created_at`, `updated_at`, `deleted_at`, `version`
- `folders`: hierarchical `parent_id`, `name`, `color`, `version`, soft delete `deleted_at`
- `documents`: `id`, `user_id`, `folder_id`, `title`, `file_name`, `storage_key`, `file_size`, `page_count`, `checksum` (SHA-256 duplicate prevention), `is_favorite`, `is_pinned`, `last_page`, `reading_progress`, `last_opened_at`, `is_encrypted`, `has_password`, `permissions_json`, `cloud_backed_up`, `deleted_at`, `version`
- `document_files` *(V2)*: stores binary PDF `content` (`BYTEA`), `content_type`, `file_size`, `checksum`, `updated_at` separately from metadata rows for on-demand/background file synchronization
- `tags` & `document_tags`: category & hex color tags with M:N document assignment
- `document_text_index`: full-text extracted PDF content enabling instant offline search
- `bookmarks`, `annotations`, `document_notes` *(V2)*: page-indexed annotations, highlights, strokes, stamps, bookmarks, and multi-line document notes
- `reading_goals` & `reading_sessions` *(V2)*: daily page/minute targets, reminder schedule, and daily reading logs
- `subscriptions` & `subscription_history`: active plan (`FREE`, `MONTHLY`, `ANNUAL`, `LIFETIME`), status, dummy payment transaction logs
- `workspaces`, `collaborations`, `cloud_backups`, `operation_history`, `audit_logs`, `sync_outbox` (SQLite client), and `sync_tombstones`

## Conflict Resolution & Retention Rules
- Every syncable table tracks `version` (monotonic integer), `updated_at` (epoch ms), and `deleted_at` (tombstone).
- `sync_outbox` coalesces edits per `(user_id, entity_type, entity_id)` while preserving the earliest `base_version` until pushed.
- Documents moved to Trash retain `deleted_at`; startup cleanup (`LibraryRepository.purgeExpiredTrash`) and backend cron (`@Scheduled(cron = "0 0 3 * * *")`) purge items older than **30 days** along with their local files.
