# ReadNext Project Structure

## Frontend
`frontend/` is the Flutter client. `features/` groups screens and feature-specific code;
`data/local/` owns SQLite and DAOs; `platform/` abstracts native/web file storage; `services/`
contains API and PDF services; `state/` contains Riverpod state.

## Backend
`backend/` is the Spring Boot API. Controllers expose REST endpoints, DTOs validate requests
and shape responses, services contain business logic, repositories access SQLite, entities map
tables, security handles bearer sessions, and config contains application configuration.

## Data boundary
The Flutter client retains local PDF bytes and the local library database. The backend stores
account credentials (BCrypt hashes) and session records. Do not upload PDF content as part of
the authentication API. Cloud sync and cloud backup are outside this scaffold.

## Exclusions
No biometric authentication, cloud synchronization, cloud backup, or admin/RBAC console is
included in this baseline structure.
