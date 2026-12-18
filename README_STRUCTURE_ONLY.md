# ReadNext — Complete Project Structure

This archive contains the **folder structure only** for the ReadNext project.
It does not contain application implementation, generated source code, or working APIs.

## Technology layout
- Frontend: Flutter (Android, iOS, Web, Windows, macOS and Linux targets)
- Backend: Java Spring Boot REST API
- Offline/local data: SQLite owned by the Flutter client
- Future server data: PostgreSQL migration area reserved
- API contract and technical documentation: `docs/`

## Feature organization
The Flutter frontend is organized by feature. The first 35 modules in the ReadNext checklist are grouped under the standard `features/` folders. The 15 Pro modules are isolated under `frontend/lib/features/pro/`.
The backend has feature-oriented packages for APIs and server-side capabilities. Local-only functions remain in the Flutter app and do not require a server to work.

## Important
- This is a structural scaffold, not a completed or executable application.
- `.gitkeep` files preserve empty directories in Git/ZIP.
- Add Flutter project files (`pubspec.yaml`, `analysis_options.yaml`, platform runner files) when initializing the Flutter application.
- Add the Spring Boot Maven build file (`pom.xml`) and Java classes when initializing the backend.
- SQLite schema/migrations belong in `frontend/lib/core/database/` and `database/sqlite/`.
- PostgreSQL schema/migrations are reserved under `database/postgresql/` for a later server deployment.

## Top-level layout
```text
ReadNext/
├── frontend/       # Flutter client and offline-first features
├── backend/         # Spring Boot REST API structure
├── database/        # SQLite and future PostgreSQL schema folders
├── docs/            # Architecture, API, DB, workflows, security and testing docs
└── scripts/         # Project-level helper scripts
```
