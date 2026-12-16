# ReadNext Data Retention and Disposal Schedule

## 1. Purpose
Define how long each category of ReadNext data is retained, where it is stored, how it is deleted, and how deletion is verified.

All periods below must be completed from actual product behavior, provider contracts, and applicable legal requirements. Do not publish guessed retention periods.

## 2. Retention schedule

| Data category | Storage location | Retention period | Deletion trigger | Deletion method | Owner |
|---|---|---|---|---|---|
| Account profile | [Backend / none] | [Period] | Account deletion | [Process] | [Owner] |
| Authentication records | [Backend] | [Period] | [Trigger] | [Process] | [Owner] |
| Local document files | [Device] | User-controlled / [policy] | User deletes file / app data removal | [Process] | User |
| Cloud document copies | [Provider / none] | [Period] | User deletes backup / account deletion | [Process] | [Owner] |
| Bookmarks and annotations | [SQLite / PostgreSQL] | [Period] | User deletion / account deletion | [Process] | [Owner] |
| Reading history | [Location] | [Period] | [Trigger] | [Process] | [Owner] |
| Trash items | [Location] | [Period; verify configured value] | Expiry / user purge | [Process] | [Owner] |
| Sync outbox and conflicts | [Location] | [Period] | Acknowledgement / expiry | [Process] | [Owner] |
| Security and audit logs | [Provider] | [Period] | Schedule / legal requirement | [Process] | [Owner] |
| Crash and diagnostics data | [Provider] | [Provider retention] | Provider policy / deletion request | [Process] | [Owner] |
| Support requests | [System] | [Period] | Closure / expiry | [Process] | [Owner] |
| Purchase records | [Google Play / backend] | [Legal/provider period] | Legal retention expiry | [Process] | [Owner] |
| Backups | [Provider / device] | [Period] | Backup expiry | [Lifecycle policy] | [Owner] |

## 3. Deletion principles
- Delete only the intended user's records and associated content.
- Apply ownership checks to deletion requests.
- Coordinate metadata deletion with stored document bytes.
- Preserve tombstones long enough to propagate deletion to synchronized devices where required.
- Ensure deletion does not accidentally remove unrelated users' data.
- Explain data that remains in backups until the documented backup expiry.
- Retain legally required records only for the required purpose and period.

## 4. Local and cloud distinction
Explain separately:
- What happens when a user deletes a document inside ReadNext.
- What happens when a user deletes a file through Android file management.
- What happens when the app is uninstalled.
- Whether Android device backup can include app data.
- Whether cloud sync or explicit cloud backup exists.
- Whether account deletion removes server-side files and metadata.

## 5. Automated disposal controls
Document scheduled jobs, database cleanup queries, object-storage lifecycle policies, and audit events. Include safeguards such as dry-run mode, batch limits, ownership constraints, and pre-deletion backup where appropriate.

## 6. Verification
Test:
- User-initiated deletion.
- Trash expiry.
- Account deletion.
- Deletion propagation across devices.
- Backup expiry.
- Failure and retry behavior.
- Recovery from accidental deletion, if supported.

## 7. Approval
Prepared by: [Name]
Reviewed by: [Privacy / engineering owner]
Last reviewed: [Date]
Next review: [Date]
