# ReadNext — Rollback and Recovery Runbook

## Purpose
Restore service or recover from a failed release while protecting user data.

## Decision and authority
Incident commander: [Role]
Release owner: [Role]
Database owner: [Role]
Approval required from: [Role]

## Trigger conditions
Examples include widespread startup failure, authentication outage, critical PDF rendering failure, data corruption, failed migration, or unacceptable error rates.

## Recovery principles
- Preserve evidence and logs.
- Do not delete or reset user databases as a first response.
- Prefer forward fixes when rollback would make the schema incompatible.
- Restore backups only under an approved data recovery plan.
- Communicate user impact and expected next update.

## Procedure
1. Declare incident and record start time.
2. Stop further rollout.
3. Identify affected app, API, and database versions.
4. Assess schema compatibility and data integrity.
5. Select the approved rollback or forward-recovery path.
6. Restore service using versioned artifacts and documented configuration.
7. Validate critical workflows and data consistency.
8. Monitor stability.
9. Document root cause and preventive actions.

## Recovery validation
Verify user authentication, document metadata, local files, folders, tags, bookmarks, annotations, sync queues, and server records where applicable.

## Incident record
Incident ID: [ ]
Timeline: [ ]
Decision and rationale: [ ]
Data impact: [ ]
Recovery result: [ ]
Follow-up owner/date: [ ]
