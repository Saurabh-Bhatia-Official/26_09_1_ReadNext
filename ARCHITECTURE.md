# System Architecture — ReadNext

## Layered Architecture
ReadNext follows a clean **offline-first dual-database architecture**:

```mermaid
flowchart TD
    UI[Flutter UI Screens & 50 Module Tools] --> State[Riverpod Providers]
    State --> Repo[LibraryRepository]
    State --> PdfSvc[PdfEngine / Organizer / Compressor / Converter / Security / Watermark / Comparison]
    Repo --> SQLite[(SQLite readnext.db v4 + LocalFileStorage)]
    Repo --> Outbox[sync_outbox Queue]
    Outbox --> Sync[SyncService + Connectivity Monitor]
    Sync -->|JWT REST + Multipart Binary Sync| API[Spring Boot 3.4 Backend]
    API --> JPA[Spring Data JPA + Flyway V1/V2]
    JPA --> PG[(PostgreSQL 18 / H2)]
    API --> PDFBox[Apache PDFBox 3.0.3 + BouncyCastle]
```

## Frontend Key Layers (`frontend/lib/`)
- `core/database/readnext_db.dart` (v4) & `core/local_storage/file_storage.dart`: Local SQLite schema and binary PDF/blob storage.
- `core/synchronization/sync_service.dart`: Watches connectivity and syncs both metadata (`/api/sync/push`, `/api/sync/pull`) and PDF binaries (`/api/v1/documents/{id}/file`).
- `core/services/` & `services/pdf/`: Pure-Dart + `pdfx` + `pdf` + `image` + `archive` offline PDF engine, OOXML Office converters, page organizer, compressor, watermarker, security, and comparator.
- `state/`: Unified Riverpod notifiers (`auth_provider`, `license_provider`, `library_provider`, `document_provider`, `annotation_provider`, `bookmark_provider`, `navigation_provider`, `settings_provider`, `search_provider`, `zoom_provider`, `queue_provider`, `backend_providers`).
- `ui/screens/` & `ui/widgets/`: Responsive Desktop / Tablet / Mobile shell (`MainShell`), `HomeDashboardScreen`, `LibraryScreen`, `ViewerScreen`, `SettingsScreen`, `ToolsHubScreen`, `GlobalSearchScreen`, and 20+ specialized PDF tools.

## Backend Key Layers (`backend/src/main/java/com/readnext/`)
- `controller/`: `AuthController`, `LibraryController`, `SyncController`, `SubscriptionController`, `PdfOperationsController`, `ProController`, `HealthController`.
- `service/impl/`: Business logic including 30-day scheduled trash purge (`@Scheduled`), optimistic conflict resolution (`SyncServiceImpl`), PDFBox & PKCS#7 operations (`PdfOperationsServiceImpl`), and plan enforcement (`SubscriptionServiceImpl`).
- `db/migration/`: `V1__init.sql` and `V2__sync_files_notes_goals.sql` keeping H2, PostgreSQL, and SQLite aligned.
