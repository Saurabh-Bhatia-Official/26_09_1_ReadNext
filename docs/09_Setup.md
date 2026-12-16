# ReadNext — Setup Guide

## 1. Prerequisites
Install and verify:
- Flutter SDK matching the repository's SDK constraint.
- Dart bundled with Flutter.
- Java 21.
- Maven or the included Maven Wrapper.
- PostgreSQL for backend development.
- Android Studio/Android SDK or the relevant platform toolchain for the target build.

## 2. Repository layout
- `frontend/` — Flutter application.
- `backend/` — Spring Boot service.
- `database/` — database scripts/documentation where present.
- `docs/` — architecture, schema, API, testing, and operational documentation.

## 3. Frontend setup
From the frontend directory:
```bash
flutter doctor -v
flutter pub get
flutter analyze
flutter test
```
Run locally with the target device selected:
```bash
flutter run
```

## 4. Backend setup
From the backend directory:
```bash
java -version
./mvnw test
./mvnw spring-boot:run
```
On Windows use `mvnw.cmd` instead of `./mvnw`.

## 5. Database setup
- Create a PostgreSQL database and least-privilege application user.
- Configure connection URL, username, and password using environment variables or local untracked configuration.
- Allow Flyway to apply versioned migrations.
- Confirm schema migration completes before testing API routes.

## 6. Configuration
Set the backend port, database connection, JWT signing secret, CORS origins, and any storage configuration in the deployment environment. JWT secrets must meet the minimum length required by the application. Never paste production secrets into source files or commit them.

## 7. Health verification
- Check the backend health endpoint.
- Register and log in with a test account.
- Verify local import and reading while offline.
- Verify authenticated API access.
- Verify sync only after backend connectivity is available.

## 8. Troubleshooting
- Dependency resolution failure: check SDK versions and network/package cache.
- Database connection failure: verify service status, port, credentials, and database name.
- Flyway failure: inspect migration logs; do not delete a database as a shortcut.
- Flutter plugin failure: verify platform support and pinned package API.
- PDF failure: test with a known valid PDF and then a malformed/password-protected sample.
