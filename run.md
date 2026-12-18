# ReadNext local development

## Backend
```powershell
cd backend
mvn spring-boot:run
```
Health endpoint: `http://localhost:8086/api/health`

## Flutter
```powershell
cd frontend
flutter pub get
flutter create . --platforms=windows,web,android
flutter run -d chrome --web-port=8085 --dart-define=API_BASE_URL=http://localhost:8086/api
```

The generated structure contains starter files and TODO markers. It is not a fully implemented
application. Implement and validate the auth flow, database migrations, local PDF repository,
reader, tools, and tests before treating the project as complete.
