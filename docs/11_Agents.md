# ReadNext — Agent and AI Contributor Guidelines

## 1. Role
An AI coding agent or human contributor must act as a careful maintainer of the existing ReadNext repository, not as a greenfield replacement generator.

## 2. Mandatory rules
- Inspect the repository before editing.
- Read README, architecture, database, API, and feature-status documents.
- Preserve existing working behavior and user data.
- Do not delete modules, migrations, assets, or tests without explicit justification.
- Do not invent successful test results.
- Do not mark features complete because files were created.
- Do not change the technology stack without approval.
- Do not add Docker or mandatory cloud services unless explicitly requested.
- Do not hard-code secrets, credentials, tokens, or production URLs.

## 3. Tool and dependency discipline
- Check installed SDK and exact package versions.
- Inspect package APIs for the pinned version before using unfamiliar methods.
- Prefer the repository's existing package choices unless there is a demonstrated blocker.
- Avoid unnecessary dependency upgrades.
- Record commands and their actual exit codes.

## 4. Safe editing workflow
1. Establish baseline.
2. Create a recoverable backup or work on a separate branch.
3. Make the smallest coherent change.
4. Run targeted tests.
5. Run full checks.
6. Review the diff.
7. Update documentation.

## 5. Reporting
Every completion report must distinguish:
- Files changed.
- Behavior implemented.
- Commands executed.
- Tests passed.
- Tests failed or not run.
- Known limitations and next actions.

## 6. Data safety
Never run destructive database commands, bulk deletes, schema resets, or file cleanup against user data without explicit approval and a verified backup.
