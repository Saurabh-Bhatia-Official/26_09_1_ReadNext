# ReadNext feature overview

ReadNext is an offline-first Flutter PDF application with an optional Spring
Boot API. The Flutter module catalog covers 35 Free and 15 Pro modules; the
widget test verifies that catalog count.

## Flutter client

- Local PDF library, folders, tags, favorites, recent documents, trash, and
  search.
- PDF reading, bookmarks, annotations, and document tools.
- Local persistence and file storage, with no backend required for offline use.
- Account, subscription, sync, and selected Pro flows can use the configured
  backend.

## Backend

- Authentication and profile endpoints.
- Document, folder, tag, bookmark, annotation, and synchronization endpoints.
- PDF operations, subscription, and Pro endpoints.
- H2 for local development or PostgreSQL through the `postgres` profile.

For authoritative behavior and setup, refer to the implementation and tests in
`frontend/` and `backend/`, plus the API and setup guides under `docs/`.
