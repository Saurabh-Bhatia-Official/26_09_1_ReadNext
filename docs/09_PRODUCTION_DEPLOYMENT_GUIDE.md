# 9. Installation, Setup & Production Deployment Guide

## Prerequisites
- Flutter 3.47+ (Dart 3.12+)
- Java 21 LTS (`JAVA_HOME` configured)
- Maven 3.9+ (or included `./mvnw` / `mvnw.cmd`)
- PostgreSQL 16–18 (or Docker Compose)
- Optional: Tesseract OCR (`eng`, `hin`, `mar` traineddata) for scanned image OCR

## 1. PostgreSQL Database Setup
```sql
CREATE DATABASE readnext;
CREATE USER readnext WITH PASSWORD 'change-this-password';
GRANT ALL PRIVILEGES ON DATABASE readnext TO readnext;
```
Flyway automatically applies `backend/src/main/resources/db/migration/V1__init.sql` when the Spring Boot backend starts.

## 2. Backend Launch (PostgreSQL Profile)
```powershell
cd backend
$env:SPRING_PROFILES_ACTIVE="postgres"
$env:DATABASE_URL="jdbc:postgresql://localhost:5432/readnext"
$env:DATABASE_USER="readnext"
$env:DATABASE_PASSWORD="change-this-password"
$env:READNEXT_TOKEN_SECRET="generate-a-long-random-32-plus-byte-secret"
.\mvnw.cmd spring-boot:run
```
Or run with Docker Compose:
```bash
docker compose up --build -d
```

## 3. Frontend Launch
```powershell
cd frontend
flutter pub get
flutter run -d chrome --web-port=8085 --dart-define=READNEXT_API_URL=http://localhost:8086/api
```
For Windows / Android / iOS / macOS / Linux:
```powershell
flutter run -d windows --dart-define=READNEXT_API_URL=http://localhost:8086/api
flutter build web --release --dart-define=READNEXT_API_URL=https://api.yourdomain.com/api
```
