# ReadNext Spring Boot API

ReadNext's backend is a Java 21 / Spring Boot 3.4.3 REST API. It provides
username/password authentication, PDF operations, subscription checks, Pro
services, and synchronization endpoints for the Flutter client.

## Run locally

From the repository root in PowerShell:

```powershell
cd backend
.\mvnw.cmd spring-boot:run
```

The API listens on `http://localhost:8086`. Health checks are available at
`/api/health` and `/actuator/health`. By default, the backend uses a persistent
H2 database under `backend/data/`.

## Run tests

```powershell
cd backend
.\mvnw.cmd package
```

## PostgreSQL

Create the `readnext` database, then set the variables expected by
`application-postgres.yml` and `application.yml`:

```powershell
$env:SPRING_PROFILES_ACTIVE = "postgres"
$env:DATABASE_URL = "jdbc:postgresql://localhost:5432/readnext"
$env:DATABASE_USER = "postgres"
$env:DATABASE_PASSWORD = "your-password"
$env:READNEXT_TOKEN_SECRET = "replace-with-a-random-secret-of-at-least-32-bytes"
$env:READNEXT_CORS_ORIGINS = "http://localhost:8085"
.\mvnw.cmd spring-boot:run
```

Flyway applies database migrations at startup. Do not use the development JWT
secret or permissive local CORS origins in production; use HTTPS and restrict
CORS to trusted frontend origins.

## Certificate-based PDF signatures

The Pro signing endpoint needs a server-managed PKCS#12 keystore. Configure
`READNEXT_PDF_SIGNING_KEYSTORE_PATH`, `READNEXT_PDF_SIGNING_KEYSTORE_PASSWORD`,
and `READNEXT_PDF_SIGNING_KEY_ALIAS` in the backend's secret manager/runtime
environment. In Compose, mount the keystore read-only into the backend container
and set `READNEXT_PDF_SIGNING_KEYSTORE_PATH` to its container path; Compose
forwards the environment values but does not copy the keystore into the image.
Keep the keystore and password out of the repository. Without a
valid configuration, signing returns `503 SIGNING_NOT_CONFIGURED` (or
`SIGNING_CONFIGURATION_INVALID`); signature verification remains available.

Verification checks the cryptographic integrity of embedded signatures. It does
not validate certificate trust, revocation status, or a trusted timestamp.

## Smart OCR runtime

The backend invokes Tesseract for scanned PDFs and images. The Docker image
installs Tesseract and the English, Hindi, and Marathi language data used by
Module 38. Build and start it with `docker compose up --build`; the backend
service in Compose uses this image.

When running the backend directly on a host, install Tesseract and its
`eng`, `hin`, and `mar` language data, then verify availability with
`tesseract --list-langs`. Without the executable or selected language data,
scanned documents cannot be recognized; the API explicitly reports when it
can only return existing embedded PDF text.

## Shared PDFs

The Pro owner must be signed in and have an active subscription to grant
document access. The Flutter client uploads the current PDF to cloud backup
before granting access. A collaborator can list incoming shares with
`GET /api/v1/pro/collaborations` and download an active document share with
`GET /api/v1/pro/collaborations/{shareId}/download`; recipients do not need a
Pro subscription. These shares are view/download-only; comments, edits, and
workspace membership are not implemented. Revoking a share immediately
prevents further downloads. Workspace-only shares are explicitly rejected
until workspaces have document membership.

## Authentication and client setup

Public authentication endpoints are:

- `POST /api/auth/register` with `username`, `password`, and `confirmPassword`
- `POST /api/auth/login` with `username` and `password`
- `POST /api/auth/demo`

Profile, password-change, logout, resource, PDF, subscription, and Pro endpoints
require `Authorization: Bearer <accessToken>`. The Flutter client uses the
`READNEXT_API_URL` define; for local Chrome development:

```powershell
cd frontend
flutter run -d chrome --web-port=8085 --dart-define=READNEXT_API_URL=http://localhost:8086/api
```

The Flutter client's local SQLite database and the backend database are
separate. Local-first sync is performed through `/api/v1/sync/push` and
`/api/v1/sync/pull` after a server-backed sign-in. Demo sessions remain local.
Enterprise user administration and audit-log access additionally require an
`ADMIN` or `ENTERPRISE_ADMIN` role; provision that role through a trusted
deployment/database process, never through public registration.
