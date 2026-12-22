# ReadNext — Database Design and Operations

## 1. Database architecture
ReadNext documents two persistence layers:
- Local SQLite for immediate, offline-first application data.
- PostgreSQL for authenticated server-side data and optional synchronization.

The two schemas serve related purposes but should not be assumed to be identical.

## 2. Local SQLite responsibilities
- Store document and folder metadata.
- Store tags, bookmarks, annotations, settings, and activity as supported by the active schema.
- Track pending synchronization operations in an outbox where implemented.
- Store references to locally managed PDF files.
- Keep the application usable when the server is unavailable.

## 3. PostgreSQL responsibilities
The server schema documents users, folders, documents, tags, document-tag links, bookmarks, annotations, operation history, subscriptions, subscription history, workspaces, collaborations, cloud backup metadata, and audit logs.

## 4. Common data conventions
- Stable UUID identifiers.
- Creation and update timestamps.
- Soft-delete tombstones where supported.
- Version values for conflict detection.
- Foreign keys and indexes for ownership and query patterns.

## 5. Data integrity
- Enforce foreign keys.
- Scope user data by authenticated owner.
- Use transactions for related metadata changes.
- Avoid orphaned file references.
- Validate checksums and file metadata where available.
- Keep document binary storage lifecycle coordinated with metadata deletion/restore.

## 6. Migrations
### SQLite
Use explicit schema versioning and migration callbacks. Test upgrades from every supported released schema. The technical notes in this project identify a schema-version/migration limitation; verify and address it before shipping database changes.

### PostgreSQL
Use Flyway versioned migrations. Never modify an already-applied migration in a deployed environment. Add a new migration and test both fresh installation and upgrade.

## 7. Backup and recovery
- Back up local database and file storage together.
- Clearly distinguish metadata export from full document backup.
- The existing technical notes state that the JSON export contains metadata only, not PDF bytes.
- Cloud binary backup should occur only through an explicit, user-authorized workflow.
- Test restore procedures, not just backup creation.

## 8. Maintenance
- Purge expired trash only according to the documented retention policy.
- Avoid unbounded history/outbox growth.
- Keep indexes aligned with real query patterns.
- Monitor database size and migration failures.
- Never run destructive maintenance without a verified backup.

## 9. Database verification checklist
- Fresh database migration succeeds.
- Existing database upgrade preserves data.
- CRUD operations enforce ownership.
- Foreign-key constraints behave as expected.
- Soft delete and restore work.
- Sync conflict and tombstone cases work.
- Backup and restore recover both metadata and file bytes when full backup is claimed.
