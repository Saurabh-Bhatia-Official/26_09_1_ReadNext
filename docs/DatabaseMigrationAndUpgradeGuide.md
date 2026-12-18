# ReadNext — Database Migration and Upgrade Guide

## Purpose
Safely evolve local SQLite and any configured server database without losing user data.

## Required migration record
| Field | Value |
|---|---|
| Migration ID | [Unique ID] |
| From schema version | [Version] |
| To schema version | [Version] |
| Date | [YYYY-MM-DD] |
| Author/reviewer | [Names] |
| Reversible? | [Yes/No and method] |
| Data impact | [Description] |

## Migration principles
- Back up data before destructive or high-risk transformations.
- Prefer additive changes before removing old columns or tables.
- Use transactions where supported.
- Make migrations deterministic and safe to rerun only when the migration framework supports it.
- Test upgrades from every supported prior schema version.
- Preserve document files and references; do not reset the database as a migration strategy.
- Provide recovery instructions for interrupted migrations.

## Release procedure
1. Identify supported starting schema versions.
2. Create and review migration scripts.
3. Test with representative copies of old databases.
4. Verify row counts, constraints, indexes, and sample records.
5. Test rollback or documented forward-recovery.
6. Monitor migration failures after release.

## Validation checklist
Login/profile data, documents, folders, tags, bookmarks, annotations, reading progress, sync queue, and settings are checked where those entities exist.
