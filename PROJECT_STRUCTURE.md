# ReadNext Project Structure

`frontend/` is the only Flutter project in this repository. Keep Flutter source,
platform configuration, assets, and tests there; do not create a second
Flutter app at the repository root.

## Application source

```text
frontend/
├── lib/
│   ├── app/                 # App setup, routing, localization, and theme
│   ├── core/                # Config, database, network, storage, and services
│   ├── data/                # Data sources, models, mappers, repositories
│   ├── domain/              # Entities, repository contracts, use cases
│   ├── features/            # PDF library, reader, tools, auth, and Pro screens
│   └── presentation/        # Shared widgets, navigation, and providers
├── assets/                  # App images and other bundled assets
├── test/                    # Unit, widget, and integration tests
└── android/, ios/, web/, windows/, macos/, linux/
```

## Backend source

```text
backend/
├── src/main/java/com/readnext/
│   ├── config/              # Spring configuration and properties
│   ├── controller/          # REST controllers
│   ├── dto/                 # Request and response types
│   ├── entity/              # JPA entities
│   ├── repository/          # Persistence access
│   ├── security/            # JWT and authentication
│   ├── service/             # Application services
│   └── backend/             # Feature-oriented domain modules
├── src/main/resources/
│   ├── application*.yml     # H2 and PostgreSQL configuration
│   └── db/migration/        # Flyway migrations used by the API
├── src/test/                # Backend tests
└── pom.xml
```

## Supporting directories

- `database/sqlite/` and `database/postgresql/` contain reference schemas.
  The backend runs its own migrations from `backend/src/main/resources/db/migration/`.
- `docs/` contains product, architecture, API, database, and operations guides.
- `playstore/` contains store and release materials.
- `scripts/` is reserved for repository-level helper scripts.
- `.github/workflows/ci.yml` validates the Flutter and backend projects.

The Flutter client's local database and the backend database are separate.
Backend H2 files under `backend/data/` are local runtime data and are ignored by
Git; preserve or back them up separately when needed. Build/cache output is
generated and ignored.
