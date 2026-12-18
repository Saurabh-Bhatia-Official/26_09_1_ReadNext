# ReadNext — API Specification

**Documented local base URL:** `http://localhost:8086/api`
**Production:** configure the deployed HTTPS base URL; do not hard-code it in source.

## 1. Response format
The backend documentation describes an `ApiResponse<T>` envelope containing `success`, `message`, `data`, `errorCode`, and `timestamp`. Confirm the exact serialized shape against the current controller implementation.

## 2. Authentication and profile
| Method | Route | Access | Purpose |
|---|---|---|---|
| GET | `/health` | Public | Health check |
| POST | `/auth/register` | Public | Register |
| POST | `/auth/login` | Public | Login and issue JWT |
| POST | `/auth/demo` | Public | Demo session |
| GET | `/auth/me` | Bearer | Current profile |
| PUT | `/auth/profile` | Bearer | Update display name |
| POST | `/auth/change-password` | Bearer | Change password |

## 3. Library API
Documented routes include:
- `GET /v1/documents`
- `POST /v1/documents`
- `POST /v1/documents/{id}/restore`
- `DELETE /v1/documents/{id}`
- `GET /v1/favorites`
- `GET /v1/recent`
- `GET /v1/trash`
- `DELETE /v1/trash/{id}` and `DELETE /v1/trash`
- `GET /v1/folders`, `POST /v1/folders`, `DELETE /v1/folders/{id}`
- `GET /v1/tags`, `POST /v1/tags`, `DELETE /v1/tags/{id}`
- `PUT /v1/documents/{id}/tags`

## 4. Reader metadata
- `GET /v1/documents/{docId}/bookmarks`
- `POST /v1/bookmarks`
- `DELETE /v1/bookmarks/{id}`
- `GET /v1/documents/{docId}/annotations`
- `POST /v1/annotations`
- `DELETE /v1/annotations/{id}`
- `GET /v1/operations`
- `POST /v1/operations`

## 5. Subscription API
Under `/v1/subscription`: current subscription, upgrade simulation, downgrade, history, and Pro validation routes are documented. The backend must enforce entitlements independently of frontend visibility.

## 6. Synchronization API
- `POST /sync/push` — submit pending local changes.
- `GET /sync/pull?since=<epochMillis>` — fetch incremental changes and tombstones.

## 7. PDF operations API
The documented `/v1/pdf` routes cover merge, split, compress, rotate, extract, reorder, watermark, header/footer, protect, unlock, and text extraction. Pro routes are documented under `/v1/pdf/pro` for signing, OCR, conversion, comparison, repair, redaction, and forms. Verify route names, request schemas, and actual implementation before client integration.

## 8. Pro workspace API
Documented routes cover workspaces, cloud backups, collaborations, analytics, and enterprise user/audit functions under `/v1/pro`.

## 9. API conventions
- Send `Authorization: Bearer <token>` to protected routes.
- Use JSON request bodies unless a file upload endpoint specifies multipart.
- Validate content type and payload size.
- Return meaningful HTTP status codes and stable error codes.
- Never expose stack traces or secrets in API responses.

## 10. Contract verification
This is a documentation baseline, not a substitute for generated OpenAPI or controller inspection. Add contract tests and keep this file synchronized with the actual backend.
