# Troubleshooting Guide — ReadNext

## 1. Web PDF Operations Fail with `pdf.js not added in web/index.html`
- Cause: Missing PDF.js scripts on Flutter Web builds or stale browser cache.
- Fix: Verified `pdfjs-dist@4.6.82` scripts are present in `frontend/web/index.html`. Hard-refresh browser (`Ctrl+Shift+R`) or clear site data after rebuilding.

## 2. Flutter Windows Native `.exe` Build Fails (`Visual Studio not installed`)
- Cause: `flutter build windows` requires Visual Studio with the **"Desktop development with C++"** workload (`cl.exe`, `msbuild.exe`, `cmake.exe`).
- Fix: Install Visual Studio 2022 Community/Build Tools with Desktop C++ selected, verify `flutter doctor`, then run:
  ```powershell
  cd frontend
  flutter build windows --release
  ```

## 3. PostgreSQL Profile Connection Refused or Auth Failure
- Cause: `postgresql-x64-18` credentials or `readnext` database mismatch.
- Fix: Ensure PostgreSQL service is running on port `5432`, database `readnext` exists, and `DATABASE_USER` / `DATABASE_PASSWORD` / `READNEXT_TOKEN_SECRET` env vars are set before running `mvn spring-boot:run -Dspring-boot.run.profiles=postgres`.

## 4. Sync Status Shows Pending Items Offline
- Cause: Backend server is unreachable or client is in Offline Demo Mode.
- Fix: All data remains safely stored in local SQLite (`sync_outbox`). Once signed into a server-backed account with the backend reachable on port `8086`, tap the Sync chip or **Settings -> Sync Now**.

## 5. Flutter Test Locks `sqlite3.dll` on Windows
- Cause: A previous `flutter_tester.exe` or `dart.exe` process is still holding native assets under `frontend/build/native_assets/windows/`.
- Fix: Close stale `flutter_tester`/`dart` processes before running `flutter test` again.
