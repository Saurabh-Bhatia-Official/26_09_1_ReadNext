# ReadNext — Read. Manage. Move Forward.

ReadNext is an offline-first full-stack PDF reader, annotation suite, document library, and PDF utility application featuring **50 modules** (35 Free offline modules + 15 Pro advanced modules).

## Architecture Overview
- **Frontend (`frontend/`)**: Flutter (Dart `^3.12.0` / Material Design 3 + Riverpod `flutter_riverpod`) supporting Windows Desktop, Web (PDF.js `pdfjs-dist@4.6.82` + `sqflite_common_ffi_web`), Android, iOS, and Linux.
- **Backend (`backend/`)**: Java 21 / Spring Boot 3.4 REST API with Flyway migrations (`V1__init.sql`, `V2__sync_files_notes_goals.sql`), Spring Security JWT authentication, Apache PDFBox 3.0.3, and BouncyCastle PKCS#7 digital signatures.
- **Offline Storage**: SQLite (`readnext.db` schema v4 + `readnext_blobs.db` / local files) storing documents, folders, colored tags, bookmarks, annotations, document notes, reading goals/sessions, and sync outbox queues.
- **Online Sync**: PostgreSQL 18 schema + REST API (`/api/sync/push`, `/api/sync/pull`, `/api/v1/documents/{id}/file`) synchronizing metadata, tombstones, notes, reading progress, and binary PDF files automatically when online.

## Quick Start
1. **Backend (Java 21 / Maven)**:
   ```powershell
   cd backend
   mvn clean test
   mvn spring-boot:run
   ```
   Health check: `http://localhost:8086/api/health`
2. **Frontend (Flutter)**:
   ```powershell
   cd frontend
   flutter pub get
   flutter analyze
   flutter test
   flutter run -d chrome --web-port=8085 --dart-define=READNEXT_API_URL=http://localhost:8086/api
   ```

## Documentation Index
- [START_HERE.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/START_HERE.md)
- [FEATURE_IMPLEMENTATION_MATRIX.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/FEATURE_IMPLEMENTATION_MATRIX.md)
- [feature.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/feature.md)
- [run.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/run.md)
- [ARCHITECTURE.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/ARCHITECTURE.md)
- [DATABASE_DESIGN.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/DATABASE_DESIGN.md)
- [API_DOCUMENTATION.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/API_DOCUMENTATION.md)
- [PDF_READER_DOCUMENTATION.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/PDF_READER_DOCUMENTATION.md)
- [OFFLINE_SYNC.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/OFFLINE_SYNC.md)
- [TEST_REPORT.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/TEST_REPORT.md)
- [BUILD_STATUS.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/BUILD_STATUS.md)
- [TROUBLESHOOTING.md](file:///C:/Users/admin/Documents/26_09_1_ReadNext/TROUBLESHOOTING.md)
