# ReadNext Spring Boot API

The backend is a Java 21 / Spring Boot 3.4 REST API. It listens on port `8086`
by default and uses Flyway migrations from `src/main/resources/db/migration/`.
The Flutter client can run offline without this service.

## Run with local H2

From the repository root:

```powershell
cd backend
.\mvnw.cmd spring-boot:run
```

The file-backed H2 database is stored under `backend/data/`. The health route is
`GET http://localhost:8086/api/health`.

## Run with PostgreSQL

Start a PostgreSQL database, then configure the backend environment:

```powershell
$env:SPRING_PROFILES_ACTIVE = "postgres"
$env:DATABASE_URL = "jdbc:postgresql://localhost:5432/readnext"
$env:DATABASE_USER = "readnext"
$env:DATABASE_PASSWORD = "your-local-password"
$env:READNEXT_TOKEN_SECRET = "use-a-random-secret-of-at-least-32-bytes"
.\mvnw.cmd spring-boot:run
```

The root `docker-compose.yml` can start PostgreSQL and build the backend
container together:

```powershell
docker compose up --build
```

Compose's default credentials and secret are for local development only. Set
strong values for `POSTGRES_USER`, `POSTGRES_PASSWORD`, and
`READNEXT_TOKEN_SECRET`, and restrict `READNEXT_CORS_ORIGINS` before deployment.
Use HTTPS outside local development.

## Tests and API details

```powershell
.\mvnw.cmd test
```

See [API documentation](../docs/04_API_DOCUMENTATION.md) for endpoint details
and [CI/CD guidance](../docs/CI_CD_GUIDE.md) for build automation.
