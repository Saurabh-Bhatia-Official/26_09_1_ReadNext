# ReadNext 35-module implementation matrix

This matrix is the acceptance plan for the complete product. Status is deliberately explicit.

| # | Module | Acceptance criteria | Status in this source |
|---|---|---|---|
| 01 | Dashboard & Home | Quick actions, recent docs, activity overview | UI shell started |
| 02 | Recent Documents | Recent list, reopen, clear history | Schema only |
| 03 | My Library / Folders | Create, move, folder view | Schema only |
| 04 | Favorites | Star, quick view, pin home | Schema only |
| 05 | Global Search | Filename and extracted-text offline search | Local query method |
| 06 | Tags & Categories | Add, filter, colors | Schema only |
| 07 | Trash & Restore | Soft delete, restore, 30-day purge | Schema only |
| 08 | Single Page Reader | Swipe, page jump | Not implemented |
| 09 | Continuous Reader | Smooth scroll, remember page | Schema only |
| 10 | Book View & Zoom | Two-page, pinch, fit modes | Not implemented |
| 11 | Fullscreen & Night Mode | Fullscreen, dark, brightness | Theme toggle only |
| 12 | Bookmarks | Add/list/jump | Schema only |
| 13 | Table of Contents | Outline and page navigation | Not implemented |
| 14 | Text Search in PDF | Find, next/previous, highlight matches | Search index schema only |
| 15 | Text Selection & Copy | Select, copy, share | Not implemented |
| 16 | Highlights | Yellow/green/pink, list, remove | Annotation schema only |
| 17 | Notes & Comments | Add, edit, delete | Annotation schema only |
| 18 | Draw & Shapes | Pen, line, rectangle, circle, eraser | Annotation schema only |
| 19 | Stamps | Built-in and custom stamps | Not implemented |
| 20 | Merge PDF | Merge/reorder/select pages | Not implemented |
| 21 | Split PDF | Ranges, single pages, bookmarks | Not implemented |
| 22 | Compress PDF | Quality presets and size report | Not implemented |
| 23 | Rotate PDF | Page/all pages and save | Not implemented |
| 24 | Extract Pages & Images | Export selected pages/images | Not implemented |
| 25 | Delete / Reorder Pages | Preview, drag reorder, save | Not implemented |
| 26 | Watermark | Text/image, opacity, position | Not implemented |
| 27 | Page Numbers & Header/Footer | Custom placement | Not implemented |
| 28 | Images to PDF | Select, reorder, page size | Not implemented |
| 29 | PDF to Images | PNG/JPG and save | Dependencies included; workflow not implemented |
| 30 | Password Protect | Open/permission password, remove | Not implemented |
| 31 | Permissions & Encryption | Print/copy/edit controls, encryption | Not implemented |
| 32 | Offline Mode | No upload, local tools, SQLite | Local DB foundation |
| 33 | Attachments & Share | Attach, WhatsApp/email, print | Not implemented |
| 34 | Settings & Security | PIN, themes, storage | Theme toggle only |
| 35 | PDF Export & History | Save as new, version history | Schema foundation only |

## Release gate
A module is complete only when its UI, domain logic, persistence, error handling, platform behavior and automated tests pass on macOS, Android and Linux. Never show a success message until the output file is written and validated.
