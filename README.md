# ReadNext

ReadNext is an offline-first PDF management app with a Flutter client and an
optional Spring Boot REST API. The client keeps its library and PDF operations
local; the API provides account, library, sync, subscription, and PDF endpoints
when configured.

## Repository layout

- `frontend/` — canonical Flutter app, assets, platform runners, and tests.
- `backend/` — Java 21 / Spring Boot 3.4 API and Flyway migrations.
- `database/` — SQLite and PostgreSQL reference schemas.
- `docs/` — architecture, API, database, setup, and operations documentation.
- `playstore/` — store, privacy, and release materials.
- `scripts/` — reserved for repository-level helper scripts.

See [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md) for the source tree details.

## Run locally

Start the backend with the default file-backed H2 database:

```powershell
cd backend
.\mvnw.cmd spring-boot:run
```

The API listens on `http://localhost:8086`; its health endpoint is
`http://localhost:8086/api/health`.

In another terminal, run the Flutter app:

```powershell
cd frontend
flutter pub get
flutter run -d chrome --web-port=8085 --dart-define=READNEXT_API_URL=http://localhost:8086/api
```

Web and desktop builds default to the local API URL. Android emulator builds
default to `http://10.0.2.2:8086/api`; physical devices need a reachable host URL
passed with `--dart-define=READNEXT_API_URL=...`. Use HTTPS for deployed builds.

## PostgreSQL and containers

The root `docker-compose.yml` runs PostgreSQL and builds the backend image:

```powershell
docker compose up --build
```

Its default credentials and token secret are for local development only. Set
`POSTGRES_USER`, `POSTGRES_PASSWORD`, `READNEXT_TOKEN_SECRET`, and
`READNEXT_CORS_ORIGINS` explicitly before using a non-local environment.

## Verify

```powershell
cd frontend
flutter pub get
flutter analyze
flutter test
```

```powershell
cd backend
.\mvnw.cmd test
```

GitHub Actions runs the Flutter checks and backend tests on pushes and pull
requests.
