# ReadNext Features

This feature list reflects the supplied source code and should be checked against UI behavior on the target build.

## Application
- Flutter cross-platform client structure.
- Light, dark, system and sepia theme settings.
- Local PIN lock screen flow.

## PDF library
- Import PDF files into private app storage.
- Store document metadata and reading progress.
- Organize with folders and tags.
- Favorite and pin documents.
- Search by file name and extracted PDF text.
- Recent activity tracking.
- Trash, restore and automatic purge after 30 days.

## Reading and markup
- PDF rendering through `pdfrx`.
- Bookmarks.
- Annotation model supports highlight, pen, line, rectangle, circle, stamp, text and note types.

## PDF services
- Page rendering to image.
- JPEG and PNG output helpers.
- PDF assembly from rendered pages.
- Split ranges and outline-derived page ranges.
- Convert selected pages to images and ZIP them.
- Convert images to PDF.
- Text overlay helper.

## Data and privacy
- Local SQLite metadata persistence.
- Native local file storage and browser blob storage.
- Offline text indexing.
- Metadata JSON export (not a complete file backup).

## Not currently implemented in supplied source
- Backend server or REST API.
- Cloud sync / multi-device sync.
- Cloud backup.
- User accounts or server-side RBAC.
- Admin dashboard.
- Biometric authentication.
