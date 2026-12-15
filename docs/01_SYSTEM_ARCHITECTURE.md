# 1. System Architecture Document — ReadNext

**Product:** ReadNext – Complete Offline-First PDF Reader, Editor & Productivity Suite  
**Tagline:** Read. Manage. Move Forward.  
**Stack:** Flutter (Dart 3.13, Material Design 3, Riverpod) + Java 21 / Spring Boot 3.4 + SQLite + PostgreSQL

## Architectural Principles
1. **Local-First & Offline-First:** Every UI screen reads immediately from local SQLite (`readnext.db`) and local file/blob storage (`ReadNext/files` or `readnext_blobs.db` on web) without blocking on PostgreSQL or network availability.
2. **Eventual Consistency & Outbox Pattern:** Local mutations enqueue coalesced `sync_outbox` items with UUID primary keys, `version` counters, `updated_at` timestamps, and `deleted_at` soft-delete tombstones. When connectivity returns, `SyncService` pushes changes to `/api/sync/push` and pulls deltas from `/api/sync/pull`.
3. **Explicit Cloud Backup:** PDF binaries stay local by default; cloud binary backup (`/api/v1/pro/cloud-backups/{documentId}`) only executes when explicitly triggered by a Pro user.
4. **Layered Spring Boot Backend:** Controllers -> Services -> Service Implementations -> Spring Data JPA Repositories -> PostgreSQL (Flyway `V1__init.sql`), with BCrypt password hashing, JWT bearer security, and Apache PDFBox 3.0.3 server-side PDF operations.

```mermaid
flowchart TD
    UI[Flutter Material 3 Responsive UI] --> RP[Riverpod Providers]
    RP --> REPO[LibraryRepository]
    REPO --> SQLITE[(Local SQLite: readnext.db)]
    UI --> PDF[PdfEngineService: pdfx + pdf + image + archive]
    PDF --> FILES[LocalFileStorage]
    REPO --> OUTBOX[sync_outbox]
    OUTBOX --> SYNC[SyncService + Connectivity Monitor]
    SYNC -->|HTTPS REST + JWT| API[Spring Boot 3.4 REST API]
    API --> PG[(PostgreSQL 18 / Flyway)]
    API --> PDFBOX[Apache PDFBox 3.0.3 Engine]
```
