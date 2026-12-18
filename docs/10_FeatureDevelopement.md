# ReadNext — Feature Development Guide

## 1. Feature workflow
1. Read the product requirement and existing feature matrix.
2. Inspect the current implementation and dependencies.
3. Define acceptance criteria and supported platforms.
4. Design model, repository, service, API, and UI changes.
5. Add a migration if persistence changes.
6. Implement error/loading/empty states.
7. Add unit, widget, integration, and API tests as applicable.
8. Run analyzer, tests, and builds.
9. Update documentation and feature status.

## 2. Architecture boundaries
- UI widgets render state and dispatch user actions.
- Riverpod providers coordinate state and dependencies.
- Repositories own persistence and data access.
- Services own file, PDF, API, and synchronization workflows.
- Backend controllers validate and delegate to services.
- Backend services enforce business rules and ownership.
- Repositories isolate database access.

## 3. Database changes
- Prefer additive migrations.
- Preserve old records and identifiers.
- Include indexes and constraints based on actual query patterns.
- Test upgrades from the previous schema.
- Never reset user data to make a feature appear functional.

## 4. PDF feature rules
- Validate inputs before processing.
- Preserve the original file.
- Write output to a new temporary destination, validate it, then move it into final storage.
- Handle cancellation, low storage, corrupt files, password-protected files, and large files.
- Do not claim support for a feature until the engine and platform support it.

## 5. Synchronization rules
- Persist locally first.
- Queue changes idempotently.
- Use stable IDs, versions, and tombstones.
- Keep failed operations retryable.
- Do not include PDF bytes in metadata sync unless a separately documented explicit backup action is invoked.

## 6. Feature status
Use these labels consistently:
- **Not started:** no working implementation.
- **In progress:** partial implementation exists.
- **Implemented, unverified:** code exists but acceptance tests are incomplete.
- **Verified:** acceptance criteria and relevant tests pass.
- **Blocked:** external dependency or decision prevents completion.

## 7. Pull request checklist
- No secrets or debug credentials.
- No unrelated formatting churn.
- Migration and rollback implications documented.
- Tests cover success and failure paths.
- Accessibility and responsive behavior checked.
- README/API/feature matrix updated.
