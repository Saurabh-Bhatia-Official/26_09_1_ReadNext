# LetNote Spring API

Java 21 / Spring Boot 3.5 REST API. The Flutter application remains offline-first; the API is optional and must only be enabled when the user explicitly configures an account/server.

## Run locally (H2 file database)
```bash
# Java 21 and Maven 3.9+
mvn spring-boot:run
```
The API listens on `http://localhost:8086`. Health: `/actuator/health`. H2 stores data in `backend/data/` by default.

## PostgreSQL
Create a database and user, set `DATABASE_URL`, `DATABASE_USERNAME`, `DATABASE_PASSWORD`, and `LETNOTE_JWT_SECRET` (at least 32 bytes), then:
```bash
mvn spring-boot:run -Dspring-boot.run.profiles=postgres
```
Flyway applies PostgreSQL schema migrations automatically when the API starts; the PostgreSQL profile requires an explicit JWT secret and disables the H2 console.

## SQLite and PostgreSQL data
Flutter creates and upgrades its on-device SQLite database automatically at app startup. The Spring API uses its own PostgreSQL database and applies Flyway schema migrations automatically at server startup. No in-app migration button is required for either schema.

These are separate databases. To enable automatic data migration and sync, build the Flutter app with the deployed API URL:
```bash
flutter build web --release --dart-define=LETNOTE_API_BASE_URL=https://api.example.com
```
With that build, account creation/login authenticates against Spring, then the app automatically migrates the safe SQLite rows and keeps them synchronized on startup, app resume, and a background interval. Existing local users are registered on the server the next time they sign in with the configured build. No migration/sync button is shown. Demo mode stays local. Attachment files and security settings are intentionally excluded; attachment metadata without file transfer is not migrated. The first transfer requires an online server and a successful server sign-in; local-only builds continue to work offline without contacting the API.

## Authentication
- `POST /api/v1/auth/register` JSON `{ "email":"user@example.com", "password":"at-least-10-chars", "displayName":"Name" }`
- `POST /api/v1/auth/login` JSON `{ "email":"user@example.com", "password":"..." }`
Both return a bearer access token. Send `Authorization: Bearer <accessToken>` for all resource endpoints.

## Offline-first resource API
Supported resource types: workspaces, pages, blocks, tasks, calendar-events, daily-plans, habits, habit-logs, goals, focus-sessions, tags, attachments, templates, databases, database-rows, settings, versions, favorites, activity.

- `GET /api/v1/{type}` list owned non-deleted resources
- `PUT /api/v1/{type}` upsert `{ "clientId":"local-id", "data":{...}, "baseRevision":1 }`
- `DELETE /api/v1/{type}/{clientId}` soft delete
- `GET /api/v1/sync/changes?since=2026-01-01T00:00:00Z` incremental change feed

All records are scoped to the authenticated user. `revision` is monotonically increased; a stale supplied base revision returns HTTP 409. Store only non-sensitive data unless transport is protected by HTTPS. Do not expose H2 console in production.

## Security and deployment notes
Set a unique random `LETNOTE_JWT_SECRET`, use HTTPS, configure a managed PostgreSQL instance and backups, restrict CORS at the deployment edge, and rotate credentials. This starter API does not yet implement refresh tokens, email verification, password reset, rate limiting, attachment binary upload, or two-way automatic client sync.

## Docker deployment
Set `POSTGRES_PASSWORD`, `LETNOTE_JWT_SECRET` (a random value of at least 32 bytes), and `LETNOTE_CORS_ORIGINS` (comma-separated exact frontend origins, including scheme) in the shell, then run:
```bash
docker compose up --build -d
```
