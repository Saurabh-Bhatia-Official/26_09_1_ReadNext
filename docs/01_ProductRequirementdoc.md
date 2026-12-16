# ReadNext — Product Requirements Document

**Product:** ReadNext
**Tagline:** Read. Manage. Move Forward.
**Document status:** Product specification; implementation status must be verified against the current source and test results.

## 1. Product overview
ReadNext is a PDF reading and document-management application. Its intended experience combines a local-first document library, PDF reading and editing utilities, organization tools, and optional account-backed services.

## 2. Product goals
- Import, store, organize, find, and read PDF documents.
- Make core library and reading workflows usable without an internet connection.
- Provide PDF utility workflows while preserving the original source file.
- Offer optional authenticated synchronization and Pro capabilities.
- Keep user data and files protected through ownership checks, secure authentication, and explicit backup actions.

## 3. Target users
- Students managing notes, textbooks, and study material.
- Professionals organizing reports and reference documents.
- Users who need reliable offline PDF reading and basic PDF operations.
- Pro or enterprise users who need optional cloud, collaboration, or administrative capabilities.

## 4. Core user journeys
1. Launch the app and view the dashboard.
2. Import a PDF from device storage.
3. Open it in the reader and resume from the last page.
4. Organize it into folders, favorites, and tags.
5. Add bookmarks and supported annotations.
6. Search the library or document text where indexing is available.
7. Run a PDF operation and save a validated output as a new file.
8. Use the app offline and synchronize metadata when authenticated connectivity returns.
9. Export or explicitly back up selected content where supported.

## 5. Functional requirements
### Library
- Import supported PDF files and retain file metadata.
- List recent documents, folders, favorites, and trash.
- Create, rename, move, and delete folders.
- Search and filter documents.
- Support tags and document-to-tag assignment.
- Support soft deletion, restore, and configurable/defined retention cleanup (the current project documentation describes a 30-day trash purge).

### Reader
- Open valid PDFs and display page navigation.
- Provide single-page and continuous reading modes where implemented.
- Remember reading position.
- Support bookmarks, text search/selection, and annotations only where the selected PDF engine and platform support them.
- Surface password-protected, corrupt, or unavailable-file errors clearly.

### PDF tools
- Provide the operations listed in the feature matrix, including merge, split, rotate, watermark, extraction, compression, page reorder/delete, image conversion, and protection.
- Never overwrite the source silently.
- Validate generated files before reporting success.

### Accounts and subscriptions
- Support registration, login, current-user profile, and password change.
- Enforce access to Pro endpoints on the server.
- Preserve user-owned content if a subscription is downgraded.

### Offline and synchronization
- Persist local changes before attempting network operations.
- Queue eligible metadata changes for synchronization.
- Retry failed synchronization without discarding pending work.
- Keep PDF binary backup separate and explicit; local PDF bytes are not automatically uploaded by metadata sync.

## 6. Non-functional requirements
- Local-first startup and reading.
- Responsive Material 3 interface.
- Clear loading, empty, success, and failure states.
- Secure password handling and authenticated API access.
- Stable identifiers and conflict-aware synchronization.
- Testable services and repository boundaries.
- No destructive database reset during routine upgrades.

## 7. Scope boundaries and open decisions
- The current technical notes state that local data is not synchronized between devices in the existing local-only implementation; verify the active branch before claiming cross-device sync.
- Integrations and MCP providers must remain optional until provider, permissions, data scope, and user consent are defined.
- OCR, office-format conversion, digital signatures, and enterprise capabilities require explicit engine/service validation.

## 8. Acceptance and release
A feature is accepted only when its UI, business logic, persistence, error handling, platform behavior, and automated tests pass. A feature listed in a roadmap or matrix is not proof of implementation.
