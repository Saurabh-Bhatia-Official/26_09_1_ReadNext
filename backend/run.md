# Run the backend

From this directory, start the API with the default file-backed H2 database:

```powershell
.\mvnw.cmd spring-boot:run
```

The API listens on port `8086`; check
`http://localhost:8086/api/health`. For PostgreSQL setup and tests, see
[README.md](README.md).
