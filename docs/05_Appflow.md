# ReadNext — Application Flow

## 1. Startup
1. Initialize Flutter bindings and platform-specific services.
2. Load local configuration and open the local database.
3. Initialize local file/blob storage.
4. Apply safe maintenance tasks such as retention cleanup.
5. Restore the local session state and show the appropriate app shell or authentication screen.
6. Start connectivity monitoring and synchronization only when configured and authenticated.

## 2. First-time user
1. Open ReadNext.
2. Choose registration or local/offline usage if supported by the current build.
3. Complete required account fields.
4. Validate input and submit registration.
5. Store only secure session material; never store plaintext passwords.
6. Open the dashboard.

## 3. Import and read
1. Select Import PDF.
2. Choose a file using the platform picker.
3. Validate file type and PDF readability.
4. Copy bytes into app-managed local storage.
5. Save metadata through the repository.
6. Refresh library/dashboard providers.
7. Open the reader and save reading progress as the user navigates.

## 4. Organize
- Create or select a folder.
- Move documents where supported.
- Add/remove favorites and tags.
- Soft-delete a document to Trash.
- Restore it or permanently delete it after confirmation.

## 5. PDF operation
1. Choose a tool.
2. Select source document(s) and operation parameters.
3. Validate inputs.
4. Run processing with progress and error handling.
5. Write output to a new destination.
6. Validate generated output.
7. Add output to the library and operation history only after success.

## 6. Offline synchronization
1. User changes are committed locally.
2. A sync-outbox entry is recorded in the same logical mutation.
3. When online and authenticated, pending changes are pushed.
4. Server acknowledges or reports conflicts.
5. Client pulls server changes after the saved cursor.
6. Client merges changes and tombstones.
7. Failed items remain queued with retry/error metadata.

## 7. Pro workflow
1. User opens a Pro feature.
2. Client displays current plan status.
3. Server independently checks subscription entitlement.
4. If eligible, execute the operation.
5. If not eligible, return a clear upgrade-required response without losing user data.

## 8. Error paths
Network failure must not block local reading. Invalid PDFs must not be added as valid documents. Failed file operations must not show success. Authentication expiry must be handled without exposing protected data.
