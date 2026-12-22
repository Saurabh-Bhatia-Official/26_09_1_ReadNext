# API Documentation — ReadNext Spring Boot Backend

**Base URL:** `http://localhost:8086/api`  
**Envelope:** `ApiResponse<T>` -> `{ "success": true|false, "message": "...", "data": ..., "errorCode": "...", "timestamp": ... }`

## 1. Health & Auth
- `GET /api/health` — Public health & version status
- `POST /api/auth/register` — `{ username, password, confirmPassword }`
- `POST /api/auth/login` — `{ username, password }` -> returns JWT `accessToken` + user summary
- `POST /api/auth/demo` — Issues demo session token
- `GET /api/auth/me` — Current authenticated user profile
- `PUT /api/auth/profile` / `POST /api/auth/change-password`

## 2. Documents, Library, Notes, Reading Goals & History (`/api/v1`)
- `GET /api/v1/documents`, `POST /api/v1/documents`, `DELETE /api/v1/documents/{id}`
- `POST /api/v1/documents/{id}/restore` — Restore trashed document
- `POST /api/v1/documents/{id}/duplicate` — Duplicate document metadata & tag links
- `POST /api/v1/documents/{id}/file` (multipart `file`) / `GET /api/v1/documents/{id}/file` — Binary PDF file sync
- `GET /api/v1/favorites`, `GET /api/v1/recent`, `DELETE /api/v1/recent` (clear reading history)
- `GET /api/v1/trash`, `DELETE /api/v1/trash/{id}`, `DELETE /api/v1/trash`, `POST /api/v1/trash/purge-expired`
- `GET/POST/DELETE /api/v1/folders`, `/api/v1/tags`, `PUT /api/v1/documents/{id}/tags`
- `GET/POST/DELETE /api/v1/bookmarks`, `/api/v1/annotations`
- `GET /api/v1/documents/{docId}/notes`, `POST /api/v1/notes`, `DELETE /api/v1/notes/{id}`
- `GET/PUT /api/v1/reading/goals`, `GET/POST /api/v1/reading/activity`
- `GET/POST /api/v1/operations`

## 3. Synchronization (`/api/sync`)
- `POST /api/sync/push` — Pushes queued folders, tags, documents, bookmarks, annotations, notes, reading goals, and reading sessions; returns `conflicts` (`SERVER_WINS_NEWER`) and server timestamp.
- `GET /api/sync/pull?since=<epochMillis>` — Returns delta changes, tombstones, and `availableFileDocumentIds`.

## 4. Subscriptions (`/api/v1/subscription`)
- `GET /api/v1/subscription` — Plan status & 50-module entitlement summary
- `POST /api/v1/subscription/upgrade` — Dummy payment processor (`MONTHLY`, `ANNUAL`, `LIFETIME`, `paymentMethod`, `simulateFailure`)
- `POST /api/v1/subscription/downgrade` — Switches back to `FREE` preserving all data
- `GET /api/v1/subscription/history`, `GET /api/v1/subscription/validate-pro`

## 5. PDF Processing (`/api/v1/pdf`) & Pro Extensions (`/api/v1/pro`)
- **Free PDF endpoints**: `/merge`, `/split`, `/compress`, `/rotate`, `/extract`, `/reorder`, `/watermark`, `/header-footer`, `/protect`, `/unlock`, `/extract-text`
- **Pro PDF endpoints** (enforces Pro tier with HTTP 402 if Free): `/pro/sign`, `/pro/sign/verify`, `/pro/ocr`, `/pro/convert`, `/pro/compare`, `/pro/repair`, `/pro/redact`, `/pro/forms`
- **Pro Collaboration/Enterprise**: `/pro/workspaces`, `/pro/cloud-backups`, `/pro/collaborations`, `/pro/analytics`, `/pro/enterprise/*`
