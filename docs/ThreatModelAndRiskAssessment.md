# ReadNext Threat Model and Risk Assessment

## 1. Purpose and scope
Identify realistic threats to ReadNext accounts, local documents, annotations, metadata, APIs, synchronization, release pipeline, and optional third-party integrations.

This is a working threat model, not a penetration-test report or security certification.

## 2. Assets to protect

| Asset | Location | Confidentiality | Integrity | Availability |
|---|---|---|---|---|
| User documents and PDFs | [Device / server / both] | High | High | High |
| Account credentials and tokens | [Secure storage / backend] | High | High | Medium |
| Reading progress, bookmarks, annotations | [SQLite / PostgreSQL] | Medium | High | High |
| Sync outbox and conflict records | [Local / backend] | Medium | High | High |
| Subscription entitlements | [Play Billing / backend] | Medium | High | Medium |
| Signing keys and deployment secrets | [Secret manager / secure location] | Critical | Critical | High |
| Logs and diagnostics | [Provider] | Medium | High | Medium |

Confirm actual storage locations and sensitivity classifications.

## 3. Trust boundaries
Document and diagram the boundaries between:
- Flutter UI and local repositories.
- App process and Android operating system / file picker.
- Local SQLite and application file storage.
- Mobile client and HTTPS API.
- Backend controllers, services, and PostgreSQL.
- Backend and object storage, if used.
- App and analytics, crash reporting, billing, OCR, AI, or other third parties, if used.
- Developer workstation / CI pipeline and production deployment.

## 4. Threat scenarios

| ID | Threat | Potential impact | Existing control to verify | Recommended mitigation |
|---|---|---|---|---|
| T-01 | One user accesses another user's records | Data disclosure or modification | Server-side ownership checks | Test every read/write endpoint with two accounts |
| T-02 | Stolen or leaked access token | Account takeover | Token expiry and secure storage | Short-lived tokens, revocation, safe storage, log redaction |
| T-03 | Malicious or malformed PDF | App crash, parser exploit, data exposure | PDF engine validation | Keep parser updated, isolate processing where possible, test hostile files |
| T-04 | Path traversal in import/export | Unauthorized file access | Managed paths and validation | Canonicalize paths and restrict operations to approved directories |
| T-05 | Sync replay or duplicate request | Duplicate or corrupted records | Idempotency/version checks | Stable operation IDs and replay tests |
| T-06 | Sync conflict overwrites newer data | User data loss | Version/conflict handling | Preserve pending changes and provide deterministic conflict policy |
| T-07 | Backup uploaded without informed consent | Privacy breach | Explicit backup action | Clear consent, scope display, and operation history |
| T-08 | Secrets included in app bundle or repository | Service compromise | Secret scanning | Remove client secrets; rotate exposed credentials |
| T-09 | Dependency compromise | Supply-chain compromise | Dependency review | Lock versions, monitor advisories, update and test |
| T-10 | Insecure reviewer/demo account | Unauthorized access | Review-account controls | Dedicated synthetic account, restricted data, expiry and monitoring |

Add threats discovered during code review, testing, or incident response.

## 5. Risk scoring

Use a consistent scale:
- Likelihood: 1 (rare) to 5 (almost certain).
- Impact: 1 (negligible) to 5 (critical).
- Risk score: likelihood × impact.

| Risk ID | Likelihood | Impact | Score | Owner | Treatment |
|---|---:|---:|---:|---|---|
| [ID] | [1-5] | [1-5] | [L×I] | [Name] | [Mitigate / Accept / Avoid / Transfer] |

Define local thresholds for Low, Medium, High, and Critical risk.

## 6. Security requirements
- Enforce authorization on the server for every user-owned resource.
- Validate uploaded and imported file metadata and content.
- Use TLS for production network traffic.
- Store credentials and tokens using platform-appropriate secure mechanisms.
- Never log passwords, access tokens, document contents, or private keys.
- Apply least privilege to integrations and cloud storage.
- Keep dependencies and PDF parsing libraries maintained.
- Test account deletion, export, and data isolation.
- Preserve user data during upgrades and migrations.

## 7. Verification plan
- Static analysis and dependency vulnerability scanning.
- API authorization tests using multiple accounts.
- Malformed, oversized, encrypted, and corrupted PDF tests.
- Path traversal and file URI tests.
- Sync replay, retry, conflict, and offline tests.
- Secret scanning of repository and release artifacts.
- Manual security review and independent penetration test where appropriate.

## 8. Risk acceptance and review
| Risk | Accepted by | Reason | Expiry / review date |
|---|---|---|---|
| [Risk] | [Owner] | [Reason] | [Date] |

Review this document before major releases and after significant architecture or threat changes.
