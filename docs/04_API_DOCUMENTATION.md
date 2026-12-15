# 4. REST API Documentation

Base URL: `http://localhost:8086/api`  
Response envelope: `ApiResponse<T>` `{ success, message, data, errorCode, timestamp }`.

## Authentication & Profile
| Method | Endpoint | Auth | Description |
|---|---|---|---|
| GET | `/api/health` | Public | API health check |
| POST | `/api/auth/register` | Public | Register with `{ username, password, confirmPassword }` |
| POST | `/api/auth/login` | Public | Login & issue JWT bearer token |
| POST | `/api/auth/demo` | Public | Create/enter demo session |
| GET | `/api/auth/me` | Bearer | Current user profile |
| PUT | `/api/auth/profile` | Bearer | Update display name |
| POST | `/api/auth/change-password` | Bearer | Change password with current password check |

## Library, Bookmarks, Annotations & History (`/api/v1`)
- `GET /v1/documents?folderId=&q=&page=0&size=50` (paginated & searchable)
- `POST /v1/documents`, `POST /v1/documents/{id}/restore`, `DELETE /v1/documents/{id}`
- `GET /v1/favorites`, `GET /v1/recent`, `GET /v1/trash`, `DELETE /v1/trash/{id}`, `DELETE /v1/trash`
- `GET /v1/folders`, `POST /v1/folders`, `DELETE /v1/folders/{id}`
- `GET /v1/tags`, `POST /v1/tags`, `DELETE /v1/tags/{id}`, `PUT /v1/documents/{id}/tags`
- `GET /v1/documents/{docId}/bookmarks`, `POST /v1/bookmarks`, `DELETE /v1/bookmarks/{id}`
- `GET /v1/documents/{docId}/annotations`, `POST /v1/annotations`, `DELETE /v1/annotations/{id}`
- `GET /v1/operations`, `POST /v1/operations`

## Subscriptions (`/api/v1/subscription`)
- `GET /v1/subscription` — current plan, status, expiration, unlocked modules
- `POST /v1/subscription/upgrade` — test payment simulation (`simulateFailure` supported)
- `POST /v1/subscription/downgrade` — downgrade to Free while preserving all user data
- `GET /v1/subscription/history`, `GET /v1/subscription/validate-pro`

## Synchronization (`/api/sync`)
- `POST /api/sync/push` — idempotent batch push with optimistic version conflict detection
- `GET /api/sync/pull?since=<epochMillis>` — incremental delta & tombstone feed

## PDF Operations (`/api/v1/pdf`)
- Free: `POST /v1/pdf/merge`, `/split`, `/compress`, `/rotate`, `/extract`, `/reorder`, `/watermark`, `/header-footer`, `/protect`, `/unlock`, `/extract-text`
- Pro (backend-enforced HTTP 402 if Free): `POST /v1/pdf/pro/sign`, `/ocr`, `/convert`, `/compare`, `/repair`, `/redact`, `/forms`

## Pro Workspace, Cloud Backup, Collaboration, Analytics & Enterprise (`/api/v1/pro`)
- `GET/POST/DELETE /v1/pro/workspaces`
- `GET/POST/DELETE /v1/pro/cloud-backups` & `GET /v1/pro/cloud-backups/{id}/download`
- `GET/POST/DELETE /v1/pro/collaborations`
- `GET /v1/pro/analytics`
- `GET /v1/pro/enterprise/users`, `PUT /v1/pro/enterprise/users/{id}`, `GET /v1/pro/enterprise/audit-logs`
