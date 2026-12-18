# ReadNext — Coding Standards and Conventions

## Purpose
Keep the codebase consistent, readable, testable, and maintainable.

## General rules
- Follow the conventions of the language and framework used in each module.
- Prefer small, single-purpose functions and clear names.
- Avoid duplicated business logic.
- Validate external input at application boundaries.
- Do not commit credentials, private keys, tokens, or production data.
- Add tests for behavior changes and bug fixes.
- Document non-obvious decisions and public interfaces.

## Flutter / Dart
- Apply `dart format` before committing.
- Run `flutter analyze` and resolve or explicitly justify findings.
- Use the project's established state-management and dependency-injection patterns.
- Keep widgets focused; move business logic into the existing service/controller/repository layers.
- Handle asynchronous loading, empty, success, and error states.
- Dispose controllers, streams, and other owned resources.

## Spring Boot / Java
- Follow the repository's Java version and package structure.
- Keep controllers thin; place business rules in services.
- Use DTOs at API boundaries and validate request payloads.
- Use transactions for multi-step database changes where required.
- Return consistent error responses without leaking stack traces or secrets.

## SQL and persistence
- Use parameterized queries or the project's ORM safely.
- Define migrations for schema changes.
- Add indexes based on measured query needs.
- Preserve backward compatibility and user data during upgrades.

## Pull request checklist
Build passes; tests pass; migrations reviewed; no secrets; documentation updated; reviewer approval recorded.
