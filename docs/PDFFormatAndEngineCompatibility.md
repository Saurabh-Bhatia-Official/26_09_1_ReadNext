# ReadNext PDF Format and Engine Compatibility

## 1. Purpose
Describe the document formats ReadNext accepts, the PDF engine capabilities used by the app, platform support, known limitations, and safe handling requirements.

This document must be completed against the exact PDF package and version in the repository lockfile. Do not infer support from a package name alone.

## 2. Supported formats matrix

| Format | Import | View | Search text | Annotate | Export / convert | Status / notes |
|---|---|---|---|---|---|---|
| PDF | [Yes/No] | [Yes/No] | [Yes/No] | [Yes/No] | [Yes/No] | [Verify] |
| PNG | [Yes/No] | [Yes/No] | N/A | [ ] | [ ] | [Verify] |
| JPG / JPEG | [ ] | [ ] | N/A | [ ] | [ ] | [Verify] |
| DOC / DOCX | [ ] | [ ] | [ ] | [ ] | [ ] | [Verify] |
| TXT | [ ] | [ ] | [ ] | [ ] | [ ] | [Verify] |
| EPUB | [ ] | [ ] | [ ] | [ ] | [ ] | [Verify] |
| Other | [ ] | [ ] | [ ] | [ ] | [ ] | [Specify] |

Do not list a format as supported unless the current app can import and correctly process it.

## 3. PDF engine inventory
- Package name: [Exact package]
- Version: [Lockfile version]
- Rendering implementation: [Native / Dart / platform-specific]
- Supported platforms: [Verified list]
- License: [Verified license]
- Repository path / wrapper: [Path]
- Known upstream limitations: [Links / notes]

## 4. PDF capability matrix

| Capability | Implemented? | Engine support | ReadNext implementation | Test evidence |
|---|---|---|---|---|
| Open and render | [ ] | [ ] | [ ] | [ ] |
| Single / continuous page view | [ ] | [ ] | [ ] | [ ] |
| Zoom and navigation | [ ] | [ ] | [ ] | [ ] |
| Text selection and copy | [ ] | [ ] | [ ] | [ ] |
| Text search | [ ] | [ ] | [ ] | [ ] |
| Table of contents / outlines | [ ] | [ ] | [ ] | [ ] |
| Bookmarks | [ ] | [ ] | [ ] | [ ] |
| Highlight / underline / notes | [ ] | [ ] | [ ] | [ ] |
| Rotate pages | [ ] | [ ] | [ ] | [ ] |
| Merge / split | [ ] | [ ] | [ ] | [ ] |
| Watermark | [ ] | [ ] | [ ] | [ ] |
| Password-protected PDFs | [ ] | [ ] | [ ] | [ ] |
| Print / share / export | [ ] | [ ] | [ ] | [ ] |

## 5. File handling limits
Define and test:
- Maximum import file size: [Value]
- Maximum page count tested: [Value]
- Supported encryption/password behavior: [Details]
- Storage space requirements: [Details]
- Temporary-file cleanup: [Details]
- Corrupt-file behavior: [Details]
- Large image / scanned PDF behavior: [Details]

## 6. Security and privacy
- Treat imported files as untrusted input.
- Avoid executing embedded scripts or external actions.
- Validate file paths and content types.
- Use safe temporary storage and cleanup.
- Do not transmit document bytes to external OCR, AI, or conversion services without explicit user consent.
- Keep source documents unchanged when an operation fails.
- Verify exported files can be reopened.

## 7. Cross-platform test matrix
| Platform | OS version | Engine version | Sample PDF | Result | Known issue |
|---|---|---|---|---|---|
| Android | [ ] | [ ] | [ ] | [ ] | [ ] |
| iOS | [ ] | [ ] | [ ] | [ ] | [ ] |
| Web | [ ] | [ ] | [ ] | [ ] | [ ] |
| Desktop, if supported | [ ] | [ ] | [ ] | [ ] | [ ] |

## 8. Test corpus
Maintain non-sensitive, legally distributable test PDFs covering:
- Text-only documents.
- Scanned/image-only documents.
- Mixed text and images.
- Large page counts.
- Rotated pages.
- Embedded fonts.
- Unicode and multilingual text.
- Password-protected files.
- Corrupt and malformed files.
- Forms and annotations.

## 9. Sign-off
PDF engine owner: [Name]
QA reviewer: [Name]
Build / commit: [Version / hash]
Last verified: [Date]
