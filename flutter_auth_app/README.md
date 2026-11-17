# Flutter authentication app

The app connects to the Spring Boot authentication API at `/api/auth/register`
and `/api/auth/login`. Start the backend on port `8080` before using the app.

The default API base URL is selected for each target:

- Android emulator: `http://10.0.2.2:8080/api/auth`
- iOS simulator and desktop: `http://localhost:8080/api/auth`

For a physical device or a different backend host, override the URL:

```powershell
flutter run --dart-define=AUTH_API_BASE_URL=http://192.168.1.10:8080/api/auth
```

Use your development machine's LAN address instead of `192.168.1.10`. The
backend must be reachable on that interface. For production, configure an
HTTPS backend and supply its HTTPS API base URL. Android permits cleartext
connections only in debug builds; release builds require HTTPS. The iOS
simulator may also require an HTTPS endpoint or a narrowly scoped local
development App Transport Security exception. Web is not configured as a
Flutter platform in this project yet.

Run checks from this project directory:

```powershell
flutter pub get
flutter analyze
flutter test
```
