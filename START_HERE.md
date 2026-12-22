# START HERE — ReadNext Setup & Walkthrough

Follow this guide to run ReadNext locally, verify both Free (35 modules) and Pro (all 50 modules) workflows, and configure offline/online sync.

## 1. Prerequisites
- **Flutter SDK**: 3.50.3+ (Dart 3.14+)
- **Java JDK**: 21+ & Apache Maven 3.9+
- **Browser / Runtime**: Google Chrome or Microsoft Edge for Web (`pdfjs-dist@4.6.82` configured in `frontend/web/index.html`)
- **Optional PostgreSQL**: PostgreSQL 18+ on `localhost:5432` database `readnext`
- **Optional Native Windows `.exe` Build**: Visual Studio 2022 with *"Desktop development with C++"* workload + Inno Setup (for installer generation)

## 2. Run Backend API
```powershell
cd backend
mvn spring-boot:run
```
- Uses embedded H2 (`mem`/`file`) by default on port `8086` (`/api` context path).
- To enable PostgreSQL mode:
  ```powershell
  $env:SPRING_PROFILES_ACTIVE="postgres"
  $env:DATABASE_URL="jdbc:postgresql://localhost:5432/readnext"
  $env:DATABASE_USER="postgres"
  $env:DATABASE_PASSWORD="<your-postgres-password>"
  $env:READNEXT_TOKEN_SECRET="<32+-char-random-secret>"
  mvn spring-boot:run
  ```

## 3. Run Flutter Client
```powershell
cd frontend
flutter pub get
flutter run -d chrome --web-port=8085 --dart-define=READNEXT_API_URL=http://localhost:8086/api
```

## 4. Using Offline Mode, Demo Account & Plan Switching
- **Demo Mode (`Try Offline Demo`)**: Unlocks all 50 modules offline with sample workspace data and local SQLite persistence.
- **Standard Account**: Starts on Free Tier (35 core modules). Use **Settings -> Subscription & Plan** to test Dummy Payment (Visa / UPI / Simulated Failure), upgrade to Monthly/Annual/Lifetime Pro, or downgrade back to Free without losing any local data.
- **App Lock PIN**: Configure a 4+ digit PIN in **Settings -> Security & App Lock PIN** to protect the local workspace on startup or on demand.
