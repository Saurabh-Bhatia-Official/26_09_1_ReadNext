# Run the Flutter client

From this directory:

```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d chrome --web-port=8085 --dart-define=READNEXT_API_URL=http://localhost:8086/api
```

For Android emulator builds, the default API host is `10.0.2.2`. A physical
device needs a reachable host configured with `READNEXT_API_URL`. See the root
[README.md](../README.md) for running the backend and PostgreSQL.
