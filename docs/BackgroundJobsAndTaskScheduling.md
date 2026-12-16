# ReadNext — Background Jobs and Task Scheduling

## Purpose
Document background work such as synchronization, cleanup, indexing, notifications, and maintenance where implemented.

## Job inventory
| Job | Trigger | Frequency | Network required? | Retry policy | Data impact |
|---|---|---|---|---|---|
| Sync pending changes | [Event/scheduler] | [Policy] | Usually yes | [Backoff/limit] | [Description] |
| Search indexing | [Import/update] | [Policy] | No | [Policy] | [Description] |
| Trash cleanup | [Scheduler/action] | [Policy] | No/depends | [Policy] | [Description] |

## Design requirements
- Jobs must be safe to retry and avoid duplicate effects.
- Respect operating-system background execution limits.
- Handle app termination, device restart, and network changes.
- Persist job state when work must survive process termination.
- Apply bounded retries with backoff and clear terminal failure states.
- Do not run destructive cleanup until retention and restore rules are confirmed.

## Observability
Record job ID, start/end time, outcome, retry count, and non-sensitive failure reason.

## Platform notes
Document actual Android/iOS scheduling mechanisms and any platform restrictions. Do not promise exact execution times when the operating system controls scheduling.
