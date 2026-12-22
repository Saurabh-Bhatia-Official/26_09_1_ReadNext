# 3. Database Documentation & ER Diagram

## Dual Database Architecture
- **Local Client Store:** SQLite (`database/sqlite/V1__init.sql` & `frontend/lib/core/database/readnext_db.dart`)
- **Remote Server Store:** PostgreSQL (`database/postgresql/V1__init.sql` & `backend/src/main/resources/db/migration/V1__init.sql` via Flyway)

All primary entities use UUID strings (`VARCHAR(36)` / `TEXT`), epoch-millisecond `created_at` and `updated_at` timestamps, `deleted_at` tombstones, and monotonically incremented `version` numbers for conflict detection.

## Entity Relationship Diagram
```mermaid
erDiagram
    USERS ||--o{ FOLDERS : owns
    USERS ||--o{ DOCUMENTS : owns
    USERS ||--o{ TAGS : owns
    USERS ||--|| SUBSCRIPTIONS : has
    USERS ||--o{ SUBSCRIPTION_HISTORY : records
    USERS ||--o{ WORKSPACES : owns
    USERS ||--o{ OPERATION_HISTORY : logs
    FOLDERS ||--o{ DOCUMENTS : contains
    DOCUMENTS ||--o{ DOCUMENT_TAGS : tagged
    TAGS ||--o{ DOCUMENT_TAGS : assigned
    DOCUMENTS ||--o{ BOOKMARKS : has
    DOCUMENTS ||--o{ ANNOTATIONS : has
    DOCUMENTS ||--o| DOCUMENT_TEXT_INDEX : indexed_as
    WORKSPACES ||--o{ COLLABORATIONS : shares
    DOCUMENTS ||--o{ CLOUD_BACKUPS : backed_up_in

    USERS {
        varchar id PK
        varchar username UK
        varchar password_hash
        varchar display_name
        varchar role
        varchar plan
        boolean is_demo
        bigint created_at
        bigint updated_at
        bigint deleted_at
        bigint version
    }
    FOLDERS {
        varchar id PK
        varchar user_id FK
        varchar parent_id FK
        varchar name
        bigint color
        bigint created_at
        bigint updated_at
        bigint deleted_at
        bigint version
    }
    DOCUMENTS {
        varchar id PK
        varchar user_id FK
        varchar folder_id FK
        varchar title
        varchar file_name
        varchar storage_key
        bigint file_size
        integer page_count
        varchar checksum
        boolean is_favorite
        boolean is_pinned
        integer last_page
        double reading_progress
        bigint last_opened_at
        boolean is_encrypted
        boolean has_password
        boolean cloud_backed_up
        bigint created_at
        bigint updated_at
        bigint deleted_at
        bigint version
    }
    SUBSCRIPTIONS {
        varchar id PK
        varchar user_id FK
        varchar plan
        varchar status
        bigint started_at
        bigint expires_at
        varchar payment_ref
        bigint amount_cents
        bigint updated_at
        bigint version
    }
```

## Indexes & Constraints
- `idx_docs_user_folder` on `documents(user_id, folder_id, deleted_at)`
- `idx_docs_recent` on `documents(user_id, last_opened_at DESC)`
- `idx_bookmarks_doc` on `bookmarks(document_id, deleted_at, page_number)`
- `idx_annotations_doc` on `annotations(document_id, page_number, deleted_at)`
- `idx_outbox_user` on `sync_outbox(user_id, created_at ASC)`
