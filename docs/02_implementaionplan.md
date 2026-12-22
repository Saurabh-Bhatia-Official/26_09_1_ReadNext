# ReadNext — Implementation Plan

## 1. Delivery principles
- Inspect the existing repository before changing code.
- Preserve existing user data, working modules, and database contents.
- Prefer additive migrations and backward-compatible changes.
- Implement in small, independently testable increments.
- Do not mark a task complete based only on file creation.

## 2. Phases
### Phase 0 — Baseline and safety
- Record branch, commit, project tree, SDK versions, and current build status.
- Back up the project and database files.
- Run dependency resolution, analyzer, frontend tests, backend tests, and builds.
- Capture existing failures separately from regressions.

### Phase 1 — Architecture and foundations
- Confirm Flutter/Riverpod application startup and platform initialization.
- Confirm repository interfaces and SQLite schema/migrations.
- Confirm Spring Boot configuration, PostgreSQL connection, Flyway migration, and health endpoint.
- Validate environment-variable handling and secret exclusion.

### Phase 2 — Authentication and account security
- Implement and test registration, login, current-user profile, and password change.
- Verify password hashing and JWT validation.
- Verify ownership checks on every user-scoped endpoint.

### Phase 3 — Library and organization
- Complete import, file storage, library listing, folders, favorites, tags, recent items, trash, restore, and permanent delete.
- Add repository tests and database migration tests.
- Verify file metadata and binary lifecycle together.

### Phase 4 — Reader and annotations
- Validate the chosen PDF package APIs for the pinned dependency version.
- Implement reader navigation, reading position, bookmarks, text search/selection where supported, and annotations.
- Test native and web behavior separately.

### Phase 5 — PDF tools
- Implement each operation independently.
- Preserve the original file and write output atomically.
- Re-open or inspect generated output before reporting success.
- Add malformed-input, large-file, and permission tests.

### Phase 6 — Offline sync
- Verify outbox schema, idempotent push, cursor pull, tombstones, version conflicts, retry behavior, and status reporting.
- Test offline mutations followed by reconnection.
- Verify PDF bytes are not uploaded by metadata synchronization.

### Phase 7 — Pro and integrations
- Implement subscription state and server-side Pro enforcement.
- Add workspace, backup, collaboration, analytics, and enterprise features only against confirmed requirements.
- Integrations/MCP connections require documented scopes, consent, and failure behavior.

### Phase 8 — Release readiness
- Run complete automated tests and platform builds.
- Perform manual end-to-end acceptance.
- Review accessibility, performance, security, backup, and rollback.
- Publish release notes and deployment instructions.

## 3. Definition of done
A task is done when code is present, dependencies resolve, static analysis is clean or documented, tests pass, relevant platform build succeeds, error states are handled, and the acceptance criteria are demonstrated.

## 4. Risk controls
- Never delete or recreate production databases to resolve migration issues.
- Do not commit credentials, signing keys, JWT secrets, or provider tokens.
- Pin and verify third-party package APIs before coding against them.
- Record unsupported platform capabilities rather than silently substituting behavior.
