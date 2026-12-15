# 13. Technical Handover Document

## Project
ReadNext – Smart PDF Reader & Utility Suite

## Repository layout
- `frontend/`: Flutter application source.
- `backend/`: empty future backend structure; no server implementation.
- `docs/`: project, design, operations, testing and handover documentation.

## Key entry points
- `frontend/lib/main.dart`: startup and dependency initialization.
- `frontend/lib/app.dart`: root application widget and theme selection.
- `frontend/lib/data/repo.dart`: SQLite schema and persistence methods.
- `frontend/lib/data/models.dart`: local data models.
- `frontend/lib/services/import_service.dart`: PDF import and text indexing.
- `frontend/lib/services/pdf_service.dart`: PDF rendering/conversion pipeline.
- `frontend/lib/platform/`: platform-specific persistence and file operations.
- `frontend/pubspec.yaml`: package dependencies and SDK constraints.

## Local developer commands
```bash
cd frontend
flutter pub get
flutter analyze
flutter test
flutter run
```
If platform runner folders are absent in a fresh checkout, run the one-time `flutter create . --platforms=android,ios,web,windows,linux,macos` step described in `run.md`.

## Data notes
Database schema version is 1. Native PDF bytes are stored under the app's `ReadNext/files` directory; web bytes are stored in `readnext_files.db`. Metadata JSON export is not a complete backup.

## Open work / handover risks
- Implement and test SQLite migrations before schema changes.
- Review PIN hashing and improve it with a salted password KDF.
- Complete test execution and performance measurements.
- Verify PDF features and plugin support on each target OS.
- Decide whether backend/cloud sync is actually in scope before implementing it.
- Define complete backup/restore including PDF bytes.
- Add CI release signing and artifact retention controls.
- Add admin/RBAC only if multi-user server functionality is approved.

## Handover checklist
- [ ] Source repository and branch access transferred
- [ ] Flutter toolchain documented
- [ ] Secrets/signing credentials transferred securely (not in source)
- [ ] Build and test pipeline verified
- [ ] Database and file backup procedure tested
- [ ] Known issues and open defects reviewed
- [ ] Product owner accepts scope and limitations
