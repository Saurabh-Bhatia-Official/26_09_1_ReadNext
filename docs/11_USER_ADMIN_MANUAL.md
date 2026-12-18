# 11. User & Admin Manual

## User guide

### Start ReadNext
Launch the application. On first launch, the local database is initialized.

### Import a PDF
Use the import/open action in the library or home workflow and choose a PDF. Valid files are copied into ReadNext's private file store and added to the library. A corrupt or password-protected file may be rejected by the current import service.

### Read and organize
Open a library item to read it. Use available reader controls and tools. Organize documents with folders, tags, favorites and pinned items. Search can use document names and extracted PDF text.

### Bookmarks and annotations
Use the reader's bookmark and annotation controls. Bookmark pages are 1-based in storage; annotation page indexes are 0-based internally.

### Trash
Move an item to trash to soft-delete it. Restore it from Trash if needed. Items older than 30 days are automatically purged when the app starts; permanent deletion also removes stored PDF bytes and associated metadata.

### Settings and app lock
Choose an available theme. If configuring a PIN, remember it: the current code does not provide a server-based account recovery process. The PIN lock is a local convenience control, not enterprise authentication.

### Export
The repository provides a metadata JSON export. It does not include the original PDF files, so keep separate copies of important PDFs.

## Administrator manual
There is no administrator account, admin console, user management, role management or backend administration in the current code. The `backend/` tree is a future scaffold only. Do not use this document as evidence of implemented admin capabilities.
