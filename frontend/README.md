# LetNote Flutter frontend

Offline-first Flutter client using Riverpod and SQLite. Local storage remains usable without a network. The optional Spring API transport is in `lib/core/network/letnote_api_client.dart`; it is not automatically syncing notes.

## Commands
```bash
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter run -d chrome --web-port=8085
```

For API URL configuration:
```bash
flutter run -d chrome --web-port=8085 --dart-define=LETNOTE_API_BASE_URL=http://localhost:8086
```

Login branding and copy can be configured per deployment without editing the
screen. Supported build-time values are `LETNOTE_APP_NAME`,
`LETNOTE_APP_TAGLINE`, `LETNOTE_AUTH_HEADLINE`,
`LETNOTE_AUTH_DESCRIPTION`, `LETNOTE_AUTH_OFFLINE_FEATURE`,
`LETNOTE_AUTH_PRIVACY_FEATURE`, `LETNOTE_AUTH_OVERVIEW_FEATURE`, and
`LETNOTE_DEMO_DISPLAY_NAME`. Pass them as `--dart-define=KEY=value` when running
or building the app. For example:

```bash
flutter build web --dart-define=LETNOTE_APP_NAME="Acme Notes" --dart-define=LETNOTE_APP_TAGLINE="Ideas, organised" --dart-define=LETNOTE_API_BASE_URL=https://api.example.com
```

See the repository root `START_HERE.md` and `backend/README.md`.

## Tables, slash commands, and highlighting

The shared note editor supports editable Markdown tables with row and column
controls, plus block commands such as `/h1`, `/h2`, `/list`, `/ordered-list`,
`/table`, and `/code` (press Enter to insert the block). Use the highlight
toolbar action on selected text; highlights are stored as `==text==` and render
in the editor preview, table cells, note snippets, and PDF export.

## Extract text from files

Use the extract icon in the notes toolbar to select files and create a separate
note for each readable file. Extraction runs on-device and keeps each note in
the current book, workspace, and tag context. Supported formats include
text-based PDF, DOCX/DOCM, XLSX/XLSM, PPTX/PPTM, ODT/ODS/ODP, CSV/TSV, TXT,
Markdown, HTML, JSON, XML, and RTF. Files are limited to 50 MB. PDF text is
read by a small built-in Dart parser (`lib/core/utils/pdf_text_extractor.dart`),
so import needs no native PDFium binary or C toolchain on any target, including
web. Scanned PDFs that contain only images need OCR, password-protected PDFs
must be unlocked first, and legacy `.doc`, `.xls`, and `.ppt` files need to be
converted to their modern Office formats before importing.
