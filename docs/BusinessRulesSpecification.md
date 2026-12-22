# ReadNext — Business Rules Specification

## Purpose
Centralize product rules that affect user-visible behavior and stored data.

## Rule register

| Rule ID | Area | Rule | Validation / enforcement | Error or user feedback |
|---|---|---|---|---|
| RN-BR-001 | Documents | A document must have a stable identity within the library. | [Repository/database validation] | [Message] |
| RN-BR-002 | Import | Unsupported or unreadable files must not be reported as successfully imported. | [File validation] | [Message] |
| RN-BR-003 | Folders | A folder cannot be its own parent or a descendant of itself. | [Hierarchy validation] | [Message] |
| RN-BR-004 | Bookmarks | A bookmark must refer to a valid document and page. | [Database constraint/service validation] | [Message] |
| RN-BR-005 | Sync | Retrying a sync operation must not create duplicate logical records. | [Idempotency key/unique constraint] | [Status] |

## Areas requiring product decisions
- Duplicate document handling.
- Folder deletion and handling of contained documents.
- Tag deletion and whether tags are removed from associated documents.
- Trash retention and restore behavior.
- Conflict resolution for offline edits.
- Maximum supported file size and page count.
- Account deletion effects on locally stored and server-side data.
- Subscription entitlements, only if paid plans are offered.

## Change control
Every rule change must include a reason, affected screens/APIs/data, migration impact, and regression tests.
