# ReadNext — Testing and QA Plan

## 1. Quality objective
Verify that features work end-to-end, preserve data, and behave consistently across supported platforms. File creation or a successful dependency download is not a test pass.

## 2. Frontend checks
Run from `frontend/`:
```bash
flutter pub get
flutter analyze
flutter test
```
Then build each supported release target, for example:
```bash
flutter build web
```
Run platform-specific builds only where the required SDK/toolchain is installed.

## 3. Backend checks
Run from `backend/`:
```bash
./mvnw test
```
On Windows:
```powershell
.\mvnw.cmd test
```
Also verify application startup, health endpoint, PostgreSQL connection, and Flyway migration.

## 4. Test layers
- Unit tests: models, validators, services, conflict resolution.
- Widget tests: screens, navigation, forms, empty/error states.
- Repository tests: SQLite reads/writes and migrations.
- Integration tests: file storage, PDF engine, API, sync.
- Backend tests: controller, service, repository, security, migration.
- End-to-end tests: import → organize → read → process → reopen.

## 5. Critical scenarios
- First launch with an empty database.
- Existing database upgrade without data loss.
- Import valid, corrupt, oversized, and password-protected PDFs.
- Offline import/read and later sync.
- Duplicate sync requests and version conflicts.
- Network interruption during upload/download.
- Unauthorized and cross-user API access.
- Free user access to Pro endpoint.
- PDF operation failure without source-file damage.
- Trash restore and retention cleanup.
- Web storage and download behavior.

## 6. Release gate
A release candidate must have:
- Successful dependency resolution.
- No unexplained analyzer errors.
- Passing automated tests.
- Successful supported-target builds.
- Verified database migrations.
- Manual smoke test results.
- Known limitations documented.
- Backup and rollback instructions.

## 7. Test report template
| Check | Command/environment | Result | Evidence/notes |
|---|---|---|---|
| Flutter dependencies | `flutter pub get` | Not run | |
| Flutter analyzer | `flutter analyze` | Not run | |
| Flutter tests | `flutter test` | Not run | |
| Web build | `flutter build web` | Not run | |
| Backend tests | `mvnw test` | Not run | |
| API smoke test | health/auth/library | Not run | |
