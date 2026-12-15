# ReadNext — Read. Manage. Move Forward.

ReadNext is a complete full-stack, offline-first PDF management and productivity suite featuring all **50 modules** (35 Free + 15 Pro), built with **Flutter (Material Design 3)**, **Java 21 / Spring Boot 3.4**, **SQLite**, and **PostgreSQL**.

## Project Layout
- `frontend/` — Flutter client (mobile, tablet, desktop, web) with `assets/images/readnext_logo.jpg`
- `backend/` — Java 21 / Spring Boot REST API with Flyway migrations, Spring Security JWT, and Apache PDFBox 3.0.3
- `database/` — SQLite (`database/sqlite/V1__init.sql`) and PostgreSQL (`database/postgresql/V1__init.sql`) schemas
- `docs/` — Complete architecture, database ER diagram, API, sync, security, and setup documentation

## Run Backend (Java 21 / Spring Boot)
Default local H2 mode:
```powershell
cd backend
.\mvnw.cmd spring-boot:run
```
PostgreSQL mode (database `readnext`):
```powershell
$env:SPRING_PROFILES_ACTIVE="postgres"
$env:DATABASE_URL="jdbc:postgresql://localhost:5432/readnext"
$env:DATABASE_USER="postgres"
$env:DATABASE_PASSWORD="your-password"
$env:READNEXT_TOKEN_SECRET="replace-with-random-32-plus-byte-secret"
.\mvnw.cmd spring-boot:run
```
Backend tests:
```powershell
cd backend
.\mvnw.cmd test
```

## Run Frontend (Flutter)
```powershell
cd frontend
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port=8085 --dart-define=READNEXT_API_URL=http://localhost:8086/api
```
