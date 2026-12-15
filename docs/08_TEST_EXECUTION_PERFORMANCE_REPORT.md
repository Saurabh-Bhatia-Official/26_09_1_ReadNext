# 8. Test Execution & Performance Report

**Execution status: Not run / no test evidence supplied.** This document is a test plan and results template, not a pass report.

## Build/test baseline
- App version: `1.0.0+1` (from `pubspec.yaml`; verify actual build)
- Commit: to be recorded
- Flutter/Dart versions: to be recorded
- OS/device/browser: to be recorded
- Test date/tester: to be recorded
- Sample PDFs: record file size, page count, encryption and content characteristics

## Functional test matrix
| ID | Scenario | Expected result | Status |
|---|---|---|---|
| RN-001 | Launch app | Home/library loads without crash | Not run |
| RN-002 | Import valid PDF | Document is stored and listed | Not run |
| RN-003 | Import corrupt/password-protected PDF | Import rejected with clear feedback | Not run |
| RN-004 | Open imported PDF | Correct pages render | Not run |
| RN-005 | Search PDF text | Relevant document results returned | Not run |
| RN-006 | Create folder and tag | Metadata persists after restart | Not run |
| RN-007 | Bookmark a page | Bookmark reappears and opens correct page | Not run |
| RN-008 | Add annotation | Annotation persists and renders on correct page | Not run |
| RN-009 | Favorite/pin document | State persists | Not run |
| RN-010 | Trash and restore document | Document can be restored | Not run |
| RN-011 | Trash retention | Items older than 30 days are purged at startup | Not run |
| RN-012 | Export metadata JSON | Valid JSON is produced; no PDF bytes implied | Not run |
| RN-013 | PDF utility output | Output opens and page/content expectations pass | Not run |
| RN-014 | Offline use | Local workflows work with network disabled | Not run |
| RN-015 | Web storage | PDF blobs survive browser reload as expected | Not run |

## Performance measurements to capture
Cold start, import duration by file size, time-to-first-page, page render latency (median/p95), memory use while scrolling, text-indexing throughput, PDF transformation time, output size and peak memory.

## Defect register
| ID | Description | Severity | Priority | Build | Status |
|---|---|---|---|---|---|
| — | No executed test results provided | — | — | — | Not assessed |

## Release acceptance
Set measurable performance thresholds before execution. Require no critical/high unresolved defects, correct source preservation, correct PDF outputs, persistence across restart, and passing smoke/regression tests on each declared target platform. Attach logs/screenshots and actual measurements before sign-off.
