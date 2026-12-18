# ReadNext — Authentication and Security

## 1. Security objectives
Protect user accounts, documents, metadata, API operations, and optional cloud integrations. Security must be enforced by the backend for remote resources and by the local application for on-device data.

## 2. Authentication
- Registration and login use validated input.
- Backend passwords are stored as BCrypt hashes; plaintext passwords must never be persisted.
- The backend issues signed JWT bearer tokens.
- Protected API requests must validate token signature, expiry, and identity.
- Password change requires verification of the current password.
- Logout/session invalidation behavior must be documented and tested.

## 3. Authorization
- Every user-scoped query and mutation must enforce ownership.
- Roles documented by the project include `USER`, `MANAGER`, `ADMIN`, and `ENTERPRISE_ADMIN`.
- Pro features must be enforced server-side.
- A hidden or disabled frontend button is not an authorization control.

## 4. Local security
- Avoid plaintext credentials in SQLite, logs, preferences, or crash reports.
- Protect local session material using platform-appropriate secure storage where available.
- Document the local offline authentication mechanism and its limitations.
- Do not claim equivalent protection to backend BCrypt/JWT unless verified.

## 5. Data protection
- Use HTTPS in production.
- Validate file type, size, and content before processing.
- Restrict file paths to application-managed storage.
- Avoid path traversal and unsafe archive extraction.
- Keep secrets out of logs and API error messages.
- Use explicit user action for cloud PDF backup.

## 6. Operational security
- Configure CORS narrowly.
- Apply secure headers where applicable.
- Rotate compromised secrets.
- Keep dependencies updated through reviewed changes.
- Maintain audit records for privileged operations where required.

## 7. Security test cases
- Invalid credentials are rejected.
- Expired/invalid JWTs cannot access protected routes.
- User A cannot read or modify User B's records.
- Pro-only routes reject Free users.
- Downgrade does not delete user documents.
- Malformed uploads are rejected safely.
- Secrets are absent from source control and logs.

## 8. Limitations
Security controls must be confirmed against the actual implementation and deployment configuration. This document is a security requirement and checklist, not a penetration-test certification.
