# ReadNext — Database Maintenance Guide

## Purpose
Document routine maintenance for local SQLite and any server-side database used by ReadNext.

## Maintenance activities
- Monitor database size and growth.
- Check integrity using database-native integrity checks.
- Review slow queries and indexes.
- Validate foreign keys and constraints.
- Monitor migration status.
- Verify backup completion and restoration procedures.
- Review retention and cleanup jobs before execution.

## SQLite considerations
- Follow the application's configured journal mode and connection strategy.
- Avoid copying a live database using unsafe file-copy methods; use a consistent backup approach.
- Test `PRAGMA integrity_check` and foreign-key checks on a copy or approved maintenance window.
- Do not run `VACUUM` or destructive maintenance without checking disk space and backup readiness.

## Server database considerations
Document database engine/version, connection limits, backup schedule, point-in-time recovery availability, monitoring, and access roles.

## Maintenance log
| Date | Database/environment | Activity | Result | Operator | Evidence |
|---|---|---|---|---|---|
| [Date] | [Environment] | [Activity] | [Result] | [Name] | [Link] |

## Safety
Never use production personal data in development or attach raw database files to public issue trackers.
