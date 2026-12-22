# 5. Business Workflow Documentation

## Import PDF
1. User selects a PDF using the app's import workflow.
2. `ImportService` attempts to open the bytes using `pdfrx`.
3. If valid, it counts pages and stores bytes through the platform adapter.
4. A `DocItem` is inserted into SQLite with name, size, page count, storage key and timestamp.
5. Activity is logged and text indexing is started asynchronously for offline search.

## Read and track progress
1. User opens a library document.
2. Reader obtains stored bytes and renders pages through `pdfrx`.
3. Reading progress is represented by `last_page`; open activity is recorded through repository methods.
4. User can continue reading from the saved position where the UI flow supports it.

## Organize library
- Create, rename and delete folders.
- Create tags and associate tags with documents.
- Mark documents as favorite or pinned.
- Search document names and extracted PDF text.
- Move documents to trash, restore them, or permanently delete them.

## Bookmark and annotate
- Bookmarks store a document ID, 1-based page number, title and creation timestamp.
- Annotations store document ID, 0-based page index, annotation type, color, width, normalized points, optional text and creation timestamp.

## PDF utilities
User selects an available tool, provides input files/options, and the PDF service generates output bytes. Output is saved/downloaded through the platform adapter. The exact supported operations should be confirmed against the current tool screens before release.

## Trash and retention
Trash is soft deletion using `deleted_at`. At application startup, entries older than 30 days are permanently purged, including stored PDF bytes and associated metadata.

## Exceptions
Invalid/password-protected PDFs are rejected by import. Missing stored files, storage permission failures and PDF processing exceptions must be displayed clearly. Do not claim a file was saved if the platform save operation was cancelled or failed.
