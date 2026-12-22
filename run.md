# Running & Building ReadNext

## 1. Backend (Spring Boot 3.4 + Java 21)
```powershell
cd backend
mvn clean test
mvn spring-boot:run
```
- Default local profile runs on `http://localhost:8086/api` using H2 file storage (`backend/data/readnext`).
- Verify health endpoint:
  ```powershell
  Invoke-RestMethod http://localhost:8086/api/health
  ```
- PostgreSQL profile (`backend/src/main/resources/application-postgres.yml`):
  ```powershell
  $env:SPRING_PROFILES_ACTIVE="postgres"
  $env:DATABASE_URL="jdbc:postgresql://localhost:5432/readnext"
  $env:DATABASE_USER="postgres"
  $env:DATABASE_PASSWORD="<your-postgres-password>"
  $env:READNEXT_TOKEN_SECRET="<32+-char-secret>"
  mvn spring-boot:run
  ```

## 2. Frontend (Flutter + Riverpod)
```powershell
cd frontend
flutter clean
flutter pub get
flutter analyze
flutter test
```
Run in Chrome Web (`pdfjs-dist@4.6.82` is bundled in `frontend/web/index.html`):
```powershell
flutter run -d chrome --web-port=8085 --dart-define=READNEXT_API_URL=http://localhost:8086/api
```

## 3. Windows `.exe` Desktop Build
Building a native Windows `.exe` requires **Visual Studio with the "Desktop development with C++" workload**:
```powershell
cd frontend
flutter build windows --release
```
The compiled executable outputs to `frontend/build/windows/x64/runner/Release/read_next.exe` and can be packaged into `ReadNext-Setup-v1.0.0.exe` using `frontend/packaging/windows/inno_setup.iss` (`iscc.exe`).
*(See `BUILD_STATUS.md` for current host toolchain status.)*
