# ReadNext — Debugging Guide

## 1. First response
- Reproduce the issue with exact steps.
- Record platform, OS, Flutter/Dart version, Java version, and dependency versions.
- Capture the first meaningful error, not only the final summary.
- Determine whether the issue existed before the latest change.
- Back up relevant data before database or storage troubleshooting.

## 2. Flutter issues
### Dependency resolution
Check `flutter --version`, `flutter doctor -v`, `pubspec.yaml`, and lockfile consistency. Avoid deleting lockfiles or upgrading every dependency as a first response.

### Analyzer/compiler errors
Fix the earliest root error first. Verify imports and exact package API versions. Re-run analyzer after each coherent fix.

### Platform plugin errors
Confirm plugin support for the target platform and required native setup. A plugin working on Android does not prove web/desktop support.

## 3. Backend issues
### Maven build
Check Java version, wrapper configuration, dependency resolution, and the first compiler/test failure.

### Spring Boot startup
Inspect active profile, port conflicts, environment variables, database availability, and Flyway logs.

### API errors
Check request path, HTTP method, JSON schema, bearer token, ownership, and server logs. Do not expose secrets in shared logs.

## 4. Database issues
- Back up the database before repair.
- Inspect Flyway history and migration state.
- Check schema version, constraints, indexes, and foreign keys.
- Prefer a forward migration.
- Never reset or delete the database merely to clear an error.

## 5. PDF and file issues
- Reproduce with a known-good sample.
- Check file size, readability, permissions, and available storage.
- Confirm output path and output validation.
- Ensure failed operations leave original files untouched.

## 6. Synchronization issues
Inspect outbox item ID, entity ID, base version, retry count, last error, cursor, and server response. Check idempotency and tombstone handling. Keep pending changes until acknowledged.

## 7. Bug report template
- Summary:
- Environment:
- Build/commit:
- Steps to reproduce:
- Expected result:
- Actual result:
- First relevant error:
- Reproducibility:
- Data impact:
- Logs/screenshots:
- Workaround:
