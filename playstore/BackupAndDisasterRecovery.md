# ReadNext Backup and Disaster Recovery Plan

## 1. Scope

Document recovery for:
- Local user database and document files.
- Backend database, if used.
- Uploaded document storage, if used.
- Authentication and configuration.
- Signing and deployment assets.

Separate device-local recovery from developer-operated server recovery.

## 2. Data classification

| Data | Primary location | Backup method | Encryption | Retention |
|---|---|---|---|---|
| Local database | [device path / app-private storage] | [Android backup / export / none] | [ ] | [ ] |
| Local documents | [device storage] | [user-managed / app backup / none] | [ ] | [ ] |
| Server database | [provider] | [provider backup / snapshots] | [ ] | [ ] |
| Uploaded files | [object storage] | [replication / backup] | [ ] | [ ] |
| Configuration | [secret manager] | [secure backup] | [ ] | [ ] |

## 3. Local data recovery

Explain what happens when:
- The app is uninstalled.
- The device is lost or reset.
- Android backup is disabled or unavailable.
- A database migration fails.
- A local document is moved or deleted.

Provide supported export/import steps. Do not promise recovery of files that exist only on a device and have no backup.

## 4. Server backup strategy

If a backend exists, document:
- Backup frequency.
- Recovery point objective (RPO): [target].
- Recovery time objective (RTO): [target].
- Backup encryption and access control.
- Geographic location and replication.
- Retention and deletion propagation.
- Restoration procedure and responsible owner.

If no backend data exists, mark this section not applicable rather than inventing infrastructure.

## 5. Recovery procedure

1. Declare the incident and assign an incident owner.
2. Identify affected services and data.
3. Stop destructive jobs or unsafe deployments.
4. Select a verified backup and restore target.
5. Restore in an isolated environment.
6. Validate schema, record counts, file integrity, and access controls.
7. Reopen service gradually.
8. Communicate material user impact.
9. Document root cause and preventive actions.

## 6. Testing

Perform scheduled restore tests. Record date, backup identifier, duration, validation result, and corrective actions.

| Test date | System | Backup point | Restore duration | Result | Owner |
|---|---|---|---|---|---|
| [date] | [system] | [id] | [time] | [pass/fail] | [name] |

## 7. Contacts

Incident lead: [name / contact]
Hosting provider: [support route]
Database owner: [name]
Escalation: [contact]
