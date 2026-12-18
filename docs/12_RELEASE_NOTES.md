# 12. Release Notes

## Version 1.0.0+1
**Status:** Version declared in `frontend/pubspec.yaml`. This entry summarizes source-level capabilities and is not a verified production release announcement.

### Included in supplied source
- Flutter application shell and screens for home, library, reader, tools, settings, trash and lock.
- Local SQLite repository for documents, folders, tags, bookmarks, annotations, extracted text, activity and settings.
- Local PDF import and storage abstraction for native and web.
- PDF rendering and transformation service based on `pdfrx` and PDF generation libraries.
- Theme settings and local PIN lock flow.
- Trash cleanup for entries older than 30 days.

### Limitations
- No backend server or REST API.
- No cross-device/cloud synchronization.
- No server-side RBAC or admin console.
- JSON export is metadata-only and excludes PDF file bytes.
- Automated test execution and production performance results have not been supplied.

### Change log process
For future releases, record date, build number, commit, new features, fixes, known issues, migration notes and artifact checksums.
