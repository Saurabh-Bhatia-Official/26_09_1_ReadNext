# ReadNext Flutter client

`frontend/` is the repository's canonical Flutter project. It provides the
offline-first PDF library, reader and tools, local persistence, and optional
transport to the Spring Boot API.

## Development

```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port=8085 --dart-define=READNEXT_API_URL=http://localhost:8086/api
```

Web and desktop use `http://localhost:8086/api` by default. Android emulator
builds use `http://10.0.2.2:8086/api`; for a physical device or another
deployment, configure the API base URL at build/run time:

```powershell
flutter run --dart-define=READNEXT_API_URL=https://api.example.com/api
```

`READNEXT_API_URL` is the supported define. `API_BASE_URL` remains accepted as a
legacy alias. Deployed builds should use HTTPS.
