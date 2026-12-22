# ReadNext OpenAPI Contract Specification

## 1. Purpose
Define the machine-readable API contract for ReadNext's backend, if a backend API is part of the deployed application.

The OpenAPI file should be generated or maintained from the actual Spring Boot controllers and DTOs. This document is a checklist and structure guide; it does not invent endpoint paths or schemas.

## 2. Contract artifact
- OpenAPI version: [3.0.x / 3.1.x]
- API title: ReadNext API
- API version: [Version]
- Base URL (development): [URL]
- Base URL (staging): [URL]
- Base URL (production): [URL]
- Specification file: [openapi.yaml / openapi.json]
- Source commit: [Commit]
- Generated from: [Springdoc / other verified tooling]

## 3. Required contract sections
The specification should include:
- `info`: API title, version, description, contact.
- `servers`: environment base URLs without secrets.
- `tags`: logical API groups.
- `paths`: actual routes and HTTP methods.
- `components.schemas`: request and response DTOs.
- `components.securitySchemes`: actual authentication mechanism.
- `responses`: consistent error models.
- `parameters`: pagination, sorting, and filtering.
- `security`: endpoint-level access requirements.

## 4. API groups to inventory

Only include groups that exist in the running backend.

| API group | Actual controller / route | Authentication | Contract status |
|---|---|---|---|
| Authentication | [Inspect source] | [ ] | [ ] |
| User profile | [Inspect source] | [ ] | [ ] |
| Documents / library | [Inspect source] | [ ] | [ ] |
| Folders | [Inspect source] | [ ] | [ ] |
| Tags | [Inspect source] | [ ] | [ ] |
| Bookmarks | [Inspect source] | [ ] | [ ] |
| Annotations | [Inspect source] | [ ] | [ ] |
| Synchronization | [Inspect source] | [ ] | [ ] |
| Subscription / entitlement | [Inspect source] | [ ] | [ ] |
| Backup / export | [Inspect source] | [ ] | [ ] |

## 5. Contract rules
- Use stable, documented response schemas.
- Document required and optional fields.
- Define validation constraints and error responses.
- Specify pagination and ordering behavior.
- Document authentication and authorization per endpoint.
- Avoid exposing internal entity objects directly.
- Use consistent timestamps and timezone conventions.
- Define idempotency for retryable mutations where needed.
- Document version/conflict behavior for synchronization.
- Do not expose secrets or internal infrastructure details.

## 6. Example error model

The actual schema may differ; align it with backend implementation.

```json
{
  "timestamp": "2026-01-01T12:00:00Z",
  "status": 400,
  "code": "VALIDATION_ERROR",
  "message": "Request validation failed",
  "path": "/api/example",
  "traceId": "example-correlation-id"
}
```

Do not return stack traces, SQL errors, tokens, or sensitive internal details to clients.

## 7. Contract validation
- [ ] Specification matches deployed routes.
- [ ] Request and response schemas match DTOs.
- [ ] Authentication requirements are accurate.
- [ ] Error responses are documented.
- [ ] Contract tests run in CI.
- [ ] Breaking changes are versioned or communicated.
- [ ] API docs do not expose production secrets.
- [ ] Mobile client compatibility is tested before backend rollout.

## 8. Change management
For each API change, record:
- Changed endpoint and schema.
- Backward-compatibility impact.
- Minimum client version, if applicable.
- Migration / rollout plan.
- Tests and release reference.

## 9. Ownership
API owner: [Name]
Last generated: [Date]
Specification review: [Name / Date]
