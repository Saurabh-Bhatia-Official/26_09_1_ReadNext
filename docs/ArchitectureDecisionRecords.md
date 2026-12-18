# ReadNext Architecture Decision Records (ADR)

## Purpose
This document records significant technical decisions so that future contributors understand what was chosen, why it was chosen, what alternatives were considered, and what consequences follow.

An ADR records a decision; it does not prove that the implementation matches it. Verify each decision against the current repository before marking it accepted.

## Decision status
Use one of: `Proposed`, `Accepted`, `Superseded`, or `Rejected`.

## ADR index

| ADR | Decision | Status | Date |
|---|---|---|---|
| ADR-001 | Offline-first local data architecture | [Verify] | [Date] |
| ADR-002 | Flutter application frontend | [Verify] | [Date] |
| ADR-003 | Spring Boot backend and PostgreSQL service data | [Verify] | [Date] |
| ADR-004 | Local SQLite persistence | [Verify] | [Date] |
| ADR-005 | Explicit user-authorized document backup | [Verify] | [Date] |

## ADR template

### ADR-[number]: [Short decision title]

- **Status:** Proposed / Accepted / Superseded / Rejected
- **Date:** [YYYY-MM-DD]
- **Owners:** [Names]
- **Related documents / issues:** [Links]

#### Context
Describe the problem, constraints, affected users, and technical context. Include relevant requirements such as offline availability, preservation of existing user data, platform support, privacy, cost, and maintainability.

#### Decision
State the selected approach in one or two clear paragraphs. Identify which parts are implemented and which remain planned.

#### Alternatives considered
| Alternative | Advantages | Disadvantages | Reason not selected |
|---|---|---|---|
| [Option A] | [ ] | [ ] | [ ] |
| [Option B] | [ ] | [ ] | [ ] |

#### Consequences
- Positive consequences: [ ]
- Negative trade-offs: [ ]
- Operational impact: [ ]
- Security/privacy impact: [ ]
- Migration impact: [ ]

#### Implementation evidence
- Repository path / commit: [ ]
- Tests: [ ]
- Deployment evidence: [ ]
- Outstanding work: [ ]

## Current architecture decisions to verify

### Offline-first behavior
The project documentation describes local SQLite as the primary store for immediate offline application data and PostgreSQL as server-side storage for authenticated data and optional synchronization. Confirm the actual implementation, synchronization boundaries, and conflict behavior before accepting this ADR.

### Document storage
Confirm whether document bytes remain on-device, are uploaded only through explicit backup, or are synchronized through another workflow. Record the exact file-storage provider and retention behavior if remote storage exists.

### PDF engine
Record the selected PDF rendering/processing package, supported platforms, licensing, limitations, and reasons for selection after inspecting the lockfile and implementation.

## Governance
Create a new ADR for any major change to data storage, authentication, sync protocol, PDF engine, backend hosting, billing, or supported platforms. Do not silently rewrite an accepted ADR; mark it superseded and link the replacement.
