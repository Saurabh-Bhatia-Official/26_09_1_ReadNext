# ReadNext Feature Reference (50 Modules)

ReadNext implements all **50 modules** across 35 Free offline modules and 15 Pro advanced modules, aligned with both the core application capability specification and the `READNEXT - 50 MODULE CHECKLIST`.

## Free Version — 35 Core Offline Modules
1. **Dashboard & Home**: Quick Actions, Recent Documents, Daily Activity overview, Reading Progress card, reminder alerts, workspace quick nav, and customizable dashboard layout.
2. **Recent Documents**: Chronological reopen list, automatic last-page resume, and Clear Reading History control.
3. **My Library / Folders**: Folder CRUD (create, rename, color, delete), document import, drag/move between folders, rename, duplicate, export/download.
4. **Favorites & Pinning**: Star important PDFs, filter Favorites, and pin priority documents to the top.
5. **Global Search**: Unified instant search across filenames, tags, folders, and indexed PDF text content with snippet previews.
6. **Tags & Categories**: Create custom category tags with color swatches and filter library views by tag.
7. **Trash & Restore**: Soft delete to Trash, one-click restore, permanent delete, manual cleanup button, and automatic 30-day purge.
8. **PDF Reader — Single Page**: Single-page canvas with crisp supersampled rendering, page navigation, and Go-to-Page dialog.
9. **PDF Reader — Continuous Scroll**: Smooth vertical continuous scroll with reading-position persistence.
10. **Book View & Zoom**: Two-page book spread mode, trackpad/touch pinch-to-zoom, Ctrl+wheel zoom, zoom controls, Fit Width, Fit Content, and Fit Page.
11. **Fullscreen & Night Mode**: True distraction-free Fullscreen toggle (`F11`), Presentation mode (`F5`), Theme switcher (Corporate, Light, Dark, Sepia Eye-Care, System), and Reader Brightness dimmer overlay.
12. **Bookmarks**: Bookmark any page with custom title, view bookmarks list, jump to page, and delete (synced via SQLite & backend).
13. **Table of Contents**: Parsed PDF outline/TOC tree with nested levels and click-to-jump navigation.
14. **Text Search in PDF**: Case-sensitive and whole-word search with Next/Previous cycling and amber search match highlighting on the PDF page canvas.
15. **Text Selection & Copy**: Selectable text layer over PDF pages with Copy selection, Copy Page Text, and Share Page Text actions.
16. **Highlights**: Color-coded highlight annotations (drag region or context menu), adjustable opacity, persisted per page, and undo/redo.
17. **Notes & Comments**: On-page interactive sticky notes with custom prompt/comments plus full Document Notes CRUD dialog inside Library and Viewer.
18. **Draw & Shapes**: Freehand Ink pen, Line, Arrow, Rectangle, Circle, Text Box with text prompt, stroke width & color palette, Undo/Redo, and **Eraser tool**.
19. **Stamps**: Ready presets (`APPROVED`, `SIGNED`, `CONFIDENTIAL`, `DRAFT`, `URGENT`) plus custom text stamp dialog.
20. **Merge PDF**: Multi-PDF picker (Desktop & Web), drag/arrow reorder, per-PDF page range selection, live output page count, and save/open result.
21. **Split PDF**: Split every page, by custom page ranges, equal groups, extract selected pages, or split by PDF outline bookmarks; outputs folder or ZIP download on Web.
22. **Compress PDF**: Low, Medium, High, and Custom resolution/JPEG compression levels with before/after size and percentage reduction readout.
23. **Rotate PDF**: Rotate all pages or a validated page range by 90°, 180°, or 270°.
24. **Extract Pages & Images**: Extract selected pages as combined or individual PDFs and render pages to PNG/JPG images.
25. **Delete / Reorder Pages**: Interactive thumbnail Page Manager with drag reorder, rotate per page (applied on save), duplicate, reverse, and delete.
26. **Watermark**: Text or Image Logo watermark with color, opacity, font size/image scale, rotation, and 5 page positions.
27. **Page Numbers & Header/Footer**: Automatic `Page X of Y` numbering and custom header/footer text across 6 positions.
28. **Images to PDF**: Multi-image picker (Desktop & Web), reorder list with thumbnails, A4/Letter/Fit page size & Auto/Portrait/Landscape orientation.
29. **PDF to Images**: Render PDF pages to lossless PNG or JPG with live horizontal thumbnail previews and folder/ZIP export.
30. **Password Protect**: Set User/Document Open password and Owner password; unlock protected PDFs (128-bit PDFBox online when connected + SHA-256 ReadNext local protection offline).
31. **Permissions & Encryption**: Inspect PDF encryption/permissions (`Print`, `Copy`, `Modify`) and enforce restrictions.
32. **Offline Mode**: Complete SQLite persistence, offline text search indexing, offline PDF tools, and automatic online/offline detection.
33. **File Attachments & Share**: Attach supporting files to any library document, open/remove attachments, copy Share Bundle, or share via system share sheet.
34. **Settings & Security**: Light/Dark/Corporate/Sepia/System themes, accents, text scaling, local App Lock PIN (`AuthGate`), reading goals/reminders, dummy subscription controls, sync status, and diagnostics.
35. **PDF Export & History**: Export annotated PDFs preserving vector shapes/ink/highlights/stamps/notes, Save As, and searchable/filterable activity history log (`ExportHistoryScreen`).

## Paid Version — 15 Pro Modules (Modules 36–50)
36. **Advanced PDF Editor**: Add/overlay formatted text blocks and optional images at custom X/Y coordinates & font sizes.
37. **Digital Signature**: Hand-drawn signature pad or uploaded signature image stamped with signer/reason/timestamp, cryptographic PKCS#7 online (PDFBox + BouncyCastle) + local SHA-256 digest trailer + interactive verification panel.
38. **Smart OCR (English, Hindi, Marathi)**: On-device Tesseract CLI integration when available (plus backend OCR or embedded text fallback), copy extracted text, and export searchable PDF.
39. **PDF to Word / Excel / PowerPoint**: Pure Dart & PDFBox OOXML `.docx`, `.xlsx`, `.pptx` generation (Desktop + Web).
40. **Compare PDFs**: Side-by-side visual page comparison with accurate per-page `PdfTextExtractor` word diffs (added/removed words) and downloadable PDF comparison report.
41. **Repair PDF**: Server PDFBox structure rebuild + local deep page-by-page reconstruction fallback.
42. **Batch Process**: Run Compress, PDF-to-Images, Word/Excel/PowerPoint, Watermark, or OCR across multiple PDFs simultaneously (Desktop folder output + Web ZIP download).
43. **Form Fill & Create Forms**: Build dynamic field name/value pairs with required flags, flatten into printable PDFs offline, create interactive AcroForms online, and export form data JSON.
44. **Redact & Secure Pro**: Burn opaque permanent black pixel redaction rectangles into flattened PDF pages.
45. **Advanced Convert & Layout**: Re-layout PDFs onto A4, Letter, or Legal sheets with adjustable print margins.
46. **Unlimited Workspace & Cloud Backup**: Manage Pro workspaces, cloud binary backups, and full workspace JSON backup/restore.
47. **Collaboration & Sharing**: Share workspaces/documents with collaborators and viewer/editor permissions.
48. **Advanced Analytics & History**: Live document usage analytics, daily reading charts, and operation audit logs.
49. **Advanced Customization**: Customize quick actions, tool ordering, dashboard widgets, themes, and accessibility settings.
50. **Enterprise Tools**: Policy controls, organization governance toggles, and CSV audit log export.
