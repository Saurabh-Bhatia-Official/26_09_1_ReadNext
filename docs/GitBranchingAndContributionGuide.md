# ReadNext — Git Branching and Contribution Guide

## Purpose
Describe the team's source-control workflow. Adapt branch names and protections to the actual repository configuration.

## Branch conventions
- `main` or the configured production branch: releasable code.
- `develop` or the configured integration branch: optional shared integration branch.
- `feature/<short-description>`: feature work.
- `fix/<short-description>`: bug fixes.
- `hotfix/<short-description>`: urgent production corrections.
- `docs/<short-description>`: documentation-only changes.

## Workflow
1. Pull the latest target branch.
2. Create a focused working branch.
3. Make small, logically grouped commits.
4. Run formatting, analysis, and relevant tests.
5. Push the branch and open a pull request.
6. Describe the change, risks, migration impact, and test evidence.
7. Obtain required review and resolve comments.
8. Merge using the repository's approved strategy.

## Commit guidance
Use clear imperative messages, for example: `Fix bookmark page validation`.

## Safety
Never force-push shared branches without team approval. Do not commit `.env` files, signing credentials, database dumps containing personal data, or generated secrets.

## Repository-specific settings
Repository URL: [URL]
Default branch: [branch]
Required reviewers: [number/team]
CI checks: [list]
Merge strategy: [squash/merge/rebase]
