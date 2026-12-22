# ReadNext — Environment Configuration Guide

## Purpose
Record how to configure local, test, staging, and production environments.

## Environments
| Environment | Purpose | API endpoint | Database | Secrets source |
|---|---|---|---|---|
| Local | Developer workstation | [URL] | Local SQLite / configured dev DB | Local ignored env file |
| Test | Automated/manual QA | [URL] | Isolated test DB | CI secret store |
| Staging | Release validation | [URL] | Staging DB | Deployment secret store |
| Production | Live users | [URL] | Production DB | Restricted secret manager |

## Configuration inventory
Document variable name, purpose, required/optional status, default behavior, and secret classification. Never place actual secret values in this file.

| Variable | Purpose | Required? | Secret? | Example placeholder |
|---|---|---|---|---|
| API_BASE_URL | Backend base URL | [Yes/No] | No | `https://api.example.invalid` |
| DATABASE_URL | Server database connection | [If applicable] | Yes | `[stored securely]` |
| AUTH_SECRET | Authentication signing/configuration | [If applicable] | Yes | `[stored securely]` |

## Setup procedure
1. Install the documented SDKs and runtimes.
2. Copy the approved example configuration.
3. Populate local-only values from an authorized source.
4. Start local dependencies.
5. Run migrations and seed only non-sensitive development data.
6. Verify health checks and application connectivity.

## Controls
Separate credentials by environment, rotate exposed secrets, restrict production access, and ensure logs do not print secret values.
