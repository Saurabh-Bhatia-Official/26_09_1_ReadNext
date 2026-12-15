# 10. Backup, Recovery & Rollback Guide

## Current backup behavior
`Repo.exportJson()` exports metadata JSON for docs, folders, tags, doc_tags, bookmarks and annotations. It does not include PDF bytes, settings, extracted text or activity. Do not describe this export as a complete backup.

## Full backup recommendation
A complete user backup must include:
1. `readnext.db` (or web database export) after a clean close/checkpoint.
2. The native `ReadNext/files` directory containing stored PDF files, or the web `readnext_files.db` blob database.
3. A manifest mapping document IDs to stored files and recording app/schema version.
4. Optional user-selected output files if they are part of the user's data policy.

## Recovery
1. Close the application.
2. Copy the existing database and file store to a safe location before attempting repair.
3. Restore database and file store from the same backup generation.
4. Launch the app and verify document count, sample PDF opening, bookmarks, annotations, tags and reading progress.
5. Preserve the original backup until verification is complete.

## Rollback
- Keep previous signed release artifacts and release notes.
- If a release causes a data issue, stop rollout and preserve affected databases.
- Prefer a code rollback that remains schema-compatible.
- If schema changes have been applied, provide a tested reverse/forward migration; do not simply replace the app binary and assume old schema compatibility.
- Restore user data only from a verified backup and with user consent.

## Retention and security
Encrypt backups at rest when stored outside the app sandbox, restrict access, and document retention/deletion. Test restore procedures regularly.
