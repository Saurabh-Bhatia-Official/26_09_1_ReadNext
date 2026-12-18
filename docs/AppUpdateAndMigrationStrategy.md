# ReadNext — App Update and Migration Strategy

## Purpose
Explain how ReadNext releases evolve while protecting existing user data and settings.

## Compatibility policy
Document supported upgrade paths for:
- Current and previous app versions.
- Local SQLite schema versions.
- Backend API versions.
- Server database schema versions.
- File formats and annotation metadata.

## Release strategy
1. Identify schema and API changes.
2. Prefer backward-compatible additions.
3. Test upgrade from supported older versions.
4. Validate migration on representative data.
5. Release in stages where the distribution platform supports it.
6. Monitor crashes, migration failures, and support reports.

## Data preservation requirements
Preserve documents, folder hierarchy, tags, bookmarks, annotations, reading progress, preferences, and pending sync operations where those features exist.

## Incompatible changes
Provide a migration path, user communication, backup guidance, and a recovery option. Do not silently reset user data.

## Version compatibility matrix
| App version | Local schema | API version | Upgrade supported from | Notes |
|---|---|---|---|---|
| [Version] | [Version] | [Version] | [Versions] | [Notes] |

## Verification
Record migration test results, rollback/forward-recovery decision, and release sign-off.
