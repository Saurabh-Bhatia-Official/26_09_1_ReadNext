# ReadNext — Technical Requirements

## 1. Documented technology baseline
| Layer | Technology documented |
|---|---|
| Frontend | Flutter / Dart 3.13 |
| UI | Material Design 3 |
| State management | Riverpod |
| Local data | SQLite |
| Backend | Java 21 / Spring Boot 3.4 |
| Server database | PostgreSQL |
| Schema migration | Flyway |
| PDF server processing | Apache PDFBox 3.0.3 |
| Authentication | BCrypt password hashing and JWT bearer tokens |

Verify exact versions in `pubspec.yaml`, `pom.xml`, and runtime configuration before upgrading.

## 2. Architecture requirements
- Keep UI, state, repository, storage, and PDF processing responsibilities separated.
- Use repository methods for persistence; do not place raw SQL in presentation widgets.
- Keep local database and file storage usable offline.
- Use typed models and predictable API response envelopes.
- Enforce authorization on the server, not only in the client.

## 3. Platform requirements
- Define and test Android, iOS, desktop, and web support individually.
- Web storage/download behavior differs from native file-system behavior.
- Confirm plugin compatibility for every target platform.
- Document unsupported features per platform.

## 4. Data and storage
- Local SQLite is the immediate source for offline UI operations.
- Keep PDF bytes in local storage by default.
- Store stable identifiers, metadata, timestamps, and version information.
- Use additive schema migrations and preserve existing data.

## 5. API requirements
- Use JSON REST APIs over HTTPS in production.
- Authenticate protected routes with bearer JWT.
- Return consistent success/error envelopes.
- Validate request payloads and enforce per-user ownership.
- Apply pagination to potentially large collections.

## 6. Quality requirements
- `flutter analyze` and `flutter test` must be run.
- Backend `mvn test` must be run.
- Production builds must be run for supported targets.
- Add integration tests for database, API, file, and sync boundaries.
- Record warnings and known limitations honestly.

## 7. Configuration and secrets
Use environment variables or secure deployment configuration for database credentials, JWT secrets, signing keys, and integration credentials. Do not commit real secrets or fallback production credentials.
