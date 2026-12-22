# Build Status — ReadNext

| Target / Component | Command | Result | Output / Notes |
|---|---|---|---|
| Frontend Static Analysis | `cd frontend; flutter analyze` | **PASS** | `No issues found!` |
| Frontend Automated Tests | `cd frontend; flutter test` | **PASS** | `104` passed, `0` failed, `0` skipped |
| Flutter Web Release Build | `cd frontend; flutter build web --release` | **PASS** | Built `frontend/build/web` (includes `pdfjs-dist@4.6.82` & `sqlite3.wasm`) |
| Backend Maven Clean Test | `cd backend; mvn clean test` | **PASS** | `14` passed, `0` failed (`BUILD SUCCESS`) |
| Backend Executable JAR | `cd backend; mvn package -DskipTests` | **PASS** | `backend/target/readnext-backend-1.0.0.jar` |
| Windows Desktop `.exe` Build | `cd frontend; flutter build windows --release` | **BLOCKED (Host Toolchain)** | Fails with `Unable to find suitable Visual Studio toolchain`. Install Visual Studio with "Desktop development with C++" to compile `read_next.exe`, then optionally run `frontend/packaging/windows/inno_setup.iss`. |
| PostgreSQL 18 Live Connection | `psql -h localhost -U postgres -c "\l"` | **BLOCKED (Host Credentials)** | Local `postgresql-x64-18` rejects default password `postgres`; Flyway V1/V2 migrations verified via H2 test suite. |
