# ReadNext — Detailed Test Cases

## Instructions
Replace example cases with cases derived from approved requirements and actual application behavior. Record execution evidence for each release.

## Test case template
| Field | Description |
|---|---|
| Test Case ID | Stable identifier |
| Requirement ID | Linked requirement |
| Title | Short test objective |
| Preconditions | Required state/data |
| Steps | Numbered actions |
| Expected result | Observable expected behavior |
| Actual result | Execution result |
| Status | Pass / Fail / Blocked / Not Run |
| Evidence | Screenshot/log/build reference |

## Starter test cases

### TC-IMPORT-001 — Import a supported PDF
**Preconditions:** A valid supported PDF is available.
1. Open the document import flow.
2. Select the PDF.
3. Confirm import.
**Expected:** The document appears in the library and opens successfully.

### TC-IMPORT-002 — Import an unsupported file
**Preconditions:** A file type not supported by the current release is available.
1. Select the file for import.
**Expected:** The app rejects it clearly and does not create a false successful library entry.

### TC-READ-001 — Open and navigate a PDF
**Preconditions:** A valid multi-page PDF is in the library.
1. Open the document.
2. Navigate forward and backward.
3. Scroll and zoom.
**Expected:** Pages render correctly and controls respond without crash.

### TC-OFFLINE-001 — Open a locally available document offline
**Preconditions:** A document is stored locally.
1. Disable network connectivity.
2. Open the document.
**Expected:** The locally available document remains readable.

### TC-MIG-001 — Upgrade an existing local database
**Preconditions:** A copy of a supported previous-version database exists.
1. Install the new build using the documented upgrade path.
2. Launch the app.
3. Verify existing records and files.
**Expected:** Migration completes and existing user data remains accessible.

## Execution record
Release/build: [ ]
Device/OS: [ ]
Tester/date: [ ]
Result summary: [ ]
Defects: [ ]
