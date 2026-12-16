# ReadNext — Regression Testing Checklist

Run the relevant checks for every release candidate. Mark N/A only with a reason.

## Installation and startup
- [ ] Fresh install launches successfully.
- [ ] Existing installation upgrades successfully.
- [ ] App restart preserves expected state.
- [ ] Supported OS/device combinations are checked.

## Accounts and security
- [ ] Sign-in/sign-out behavior works as specified.
- [ ] Protected screens and APIs enforce authorization.
- [ ] Sensitive values are not exposed in logs or UI.
- [ ] Account deletion flow is tested if supported.

## Library and documents
- [ ] Import supported files.
- [ ] Unsupported/corrupt files fail safely.
- [ ] Open, rename, move, and delete documents.
- [ ] Folder and tag operations work.
- [ ] Search and sorting return expected results.

## Reader
- [ ] Page rendering and navigation.
- [ ] Zoom and scroll.
- [ ] Bookmarks and reading progress.
- [ ] Annotations, if implemented.
- [ ] Large and password-protected PDFs, if supported.

## Offline and synchronization
- [ ] Local reading works offline.
- [ ] Pending changes survive app restart.
- [ ] Retry does not duplicate records.
- [ ] Conflict behavior matches documented policy.

## Data and release
- [ ] Database migration tested.
- [ ] Backup/restore procedure tested where applicable.
- [ ] No unexpected data loss.
- [ ] Crash and critical error checks complete.
- [ ] Release notes and known issues updated.
