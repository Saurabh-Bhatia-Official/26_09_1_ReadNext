# ReadNext — Backend Schema

## 1. Purpose
This document describes the server-side data model documented for ReadNext. The authoritative schema is the Flyway SQL migration under `backend/src/main/resources/db/migration/`; update this document whenever that migration changes.

## 2. Data conventions
- Primary identifiers: UUID strings (`VARCHAR(36)`).
- Timestamps: epoch milliseconds (`BIGINT`) where used by the project schema.
- Soft deletion: nullable `deleted_at` tombstone.
- Conflict tracking: monotonically increasing `version`.
- User-owned records must be scoped to the authenticated user.

## 3. Main entities
| Entity | Purpose | Key relationships |
|---|---|---|
| users | Account, role, plan, password hash | Owns folders, documents, tags, workspaces |
| folders | Hierarchical document organization | Belongs to user; may have parent folder |
| documents | PDF metadata and storage reference | Belongs to user and optional folder |
| tags | User-defined labels | Linked to documents through document_tags |
| document_tags | Many-to-many assignment | References documents and tags |
| bookmarks | Saved page positions | Belongs to document and user |
| annotations | Highlights, notes, and drawing metadata | Belongs to document and user |
| operation_history | Records document operations | Belongs to user/document as defined in migration |
| subscriptions | Current plan and status | Associated with user |
| subscription_history | Plan change history | Associated with user |
| workspaces | Pro workspace metadata | Owned by user |
| collaborations | Workspace sharing/access metadata | References workspace and participants |
| cloud_backups | Explicit cloud backup metadata | References document and owner |
| audit_logs | Administrative/security audit trail | Actor and target references |

## 4. Document fields
The documented model includes title, original file name, storage key, file size, page count, checksum, favorite/pinned flags, last page, reading progress, last-opened timestamp, encryption/password indicators, cloud-backup indicator, creation/update/deletion timestamps, and version.

## 5. Relationships
- One user owns many folders, documents, tags, workspaces, and operation-history records.
- A folder can contain child folders and documents.
- Documents and tags are many-to-many through `document_tags`.
- A document can have many bookmarks and annotations.
- A workspace can have collaboration records.
- A document can have cloud-backup metadata.

## 6. Indexes and constraints
The project documentation identifies indexes for user/folder/deletion filtering, recent documents, document bookmarks, annotations, and sync outbox ordering. Confirm exact names and columns in the active migration before applying schema changes.

## 7. Migration policy
- Use Flyway versioned migrations.
- Never edit an already-applied migration in a deployed environment.
- Add a new migration for schema changes.
- Test migration from an empty database and from the previous released schema.
- Preserve existing records and validate foreign keys and indexes.

## 8. Local database boundary
Flutter also maintains a local SQLite store and local file/blob storage. The local schema is not assumed to be identical to PostgreSQL. Keep local persistence available when the backend is unreachable.
