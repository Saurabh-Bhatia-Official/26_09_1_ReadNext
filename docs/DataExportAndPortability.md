# ReadNext Data Export and Portability

## 1. Purpose
Explain what users can export from ReadNext, in which formats, how to import it again, and what information is not included.

This document must reflect implemented functionality. Do not describe metadata export as a complete document backup if the PDF file bytes are not included.

## 2. Export inventory

| Data | Export format | Includes document bytes? | Available offline? | Status |
|---|---|---|---|---|
| Original PDF files | [Original files / ZIP / none] | Yes if included | [ ] | [Verify] |
| Document metadata | [JSON / CSV] | No | [ ] | [Verify] |
| Folders and tags | [JSON / CSV] | No | [ ] | [Verify] |
| Bookmarks | [JSON / other] | No | [ ] | [Verify] |
| Annotations | [JSON / PDF annotations / other] | [ ] | [ ] | [Verify] |
| Reading progress | [JSON / other] | No | [ ] | [Verify] |
| Account data | [Format / request process] | No | [ ] | [Verify] |

## 3. User export workflow
Document the exact screens and steps:
1. Open [Settings / Library].
2. Choose [Export].
3. Select the data categories and file format.
4. Review whether original files are included.
5. Choose a destination using the Android system file picker or share sheet.
6. Confirm export completion and verify the generated files.

## 4. Import and restore
Specify supported import formats, duplicate handling, identifier mapping, version compatibility, and error recovery. Explain whether imports merge with existing data or replace it. Never silently overwrite existing user data.

## 5. Portability and limitations
Clearly explain:
- Whether the export is complete or metadata-only.
- Whether encrypted/password-protected PDFs can be exported.
- Whether annotations are embedded in PDFs or stored separately.
- Whether account and subscription information is portable.
- Whether a user can move data to another device without a ReadNext account.
- Any platform-specific restrictions.

## 6. Integrity and security
- Keep export files in a user-selected destination.
- Avoid exposing exports through public URLs.
- Warn users that exported files may contain sensitive information.
- Use checksums or validation where implemented.
- Clean up temporary files safely.
- Do not upload exports to cloud storage without explicit consent.

## 7. Acceptance tests
- Export a library with folders, tags, bookmarks, and annotations.
- Verify whether source document bytes are included.
- Import into a clean installation.
- Test duplicate and conflicting identifiers.
- Interrupt export/import and verify no data corruption.
- Verify Unicode names and large files.
- Verify that export does not alter original documents.

## 8. Support
[Support email / help URL]
