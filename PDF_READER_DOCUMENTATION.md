# PDF Reader & Annotation Engine Documentation

## Rendering & Viewing Modes (`PdfCanvasView`, `ViewerScreen`, `NavigationSidebar`)
- **Layouts**: Single Page, Two-Page Book Spread, and Continuous Vertical scrolling.
- **Lazy Bounded Page Cache**: `_pageRenderCache` dynamically buckets width by multiples of 64px (`effectiveDpr * upscaleFactor`) and caps cached bitmaps at 60 entries to support large PDFs without unbounded RAM growth.
- **Zoom & Fit Modes**: Fit Width, Fit Content, Fit Page, custom zoom (`25%` to `500%`), Ctrl+MouseWheel zoom, and multi-touch / precision touchpad pinch-to-zoom.
- **Web PDF.js Support**: `frontend/web/index.html` loads `pdfjs-dist@4.6.82` so `pdfx` opens, renders, merges, splits, compresses, converts, and exports PDFs directly in browsers.
- **Fullscreen, Night Mode & Brightness**: `F11` hides header, toolbar, and rail while surfacing an exit pill; Corporate / Light / Dark / Sepia / System themes + per-reader brightness slider (`30%–100%`).
- **Reading Position Resume**: Every page change updates `lastPage` and `readingProgress` in SQLite (`LibraryRepository.updatePageProgress` / `AppDatabase`) so reopening any document jumps straight back to the last page read.

## Search, Outline, Bookmarks & Text Copy
- **Table of Contents (TOC)**: Parsed PDF outline destinations jump directly to target pages.
- **In-PDF Search (`SearchNotifier`)**: Case-sensitive and whole-word search with Next/Previous match jumping and live amber canvas highlighting via `_SearchHighlightPainter`.
- **Selectable Text Layer**: Mouse drag text selection with context actions: *Copy*, *Select All*, *Copy Page Text*, *Share Page Text*, and *Highlight Selection*.

## Annotations, Eraser, Stamps & Export
- **Ribbon Tools (`AnnotationRibbon`)**: Select/Hand, Highlight, Underline, Strikethrough, Text Box (with prompt dialog), Freehand Ink, Sticky Note (with prompt dialog), Rectangle, Circle, Line, Arrow, **Eraser** (tap/drag to erase strokes/annotations with full Undo/Redo support), **Stamps** (presets + custom text dialog), and Signature Pad.
- **PDF Export (`PdfExportService`)**: Renders pages and composites vector rectangles, circles, lines, arrows, freehand ink paths, highlights, text boxes, sticky notes, and stamps cleanly into downloadable PDFs.
