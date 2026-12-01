# DocScanner Flutter app

Register an account, then log in with the registered credentials to access
the document scanner. Registration saves the user but does not log the user
in. The authenticated app can scan pages on Android, upload PDF/image/text
files, convert supported files to PDF, view a user's PDF history, download
PDFs for offline access, and delete documents.

On launch, the app restores the dashboard when a saved JWT is still valid.
Expired or unusable tokens are cleared and the login screen is shown instead.
The session is checked again when returning to the app from the background.

The Flutter app connects to the Spring Boot backend in `../docscanner`. Its
document API uses the saved JWT token:

- `POST /api/documents/convert` (up to 20 repeated multipart `files` fields;
  one legacy `file` field is also accepted)
- `GET /api/documents`
- `GET /api/documents/{id}/download`
- `DELETE /api/documents/{id}`

The backend stores the PDF on disk and saves its path, owner, title, size,
page count, and creation time in MySQL. Uploads support PDF, PNG, JPG, JPEG,
and TXT files; conversions accept up to 20 files, with a 20 MB per-file and
100 MB total request limit. The Google ML Kit scanner plugin is currently
Android-only.

On Android, use **Select up to 20 files** to open the system file
picker, then open the picker menu to switch between phone folders (such as
Downloads or Internal storage) and cloud locations such as Google Drive.
Choose up to 20 supported files, then tap **Convert to PDF** to merge them in
selection order. To test with an emulator, drag supported files from your
computer onto the running emulator; Android places them in Downloads. Select
them in the picker and tap **Convert to PDF**.

Configure MySQL using `DB_URL`, `DB_USERNAME`, and `DB_PASSWORD` for the
backend. Start it on port `8080` before launching Flutter.

For a local MySQL database named `docscanner`, start the backend from
`../docscanner` in PowerShell:

```powershell
$env:DB_URL = "jdbc:mysql://localhost:3306/docscanner"
$env:DB_USERNAME = "root"
$env:DB_PASSWORD = "your-mysql-password"
.\mvnw.cmd spring-boot:run
```

Create the `docscanner` database in MySQL before starting the backend. Its
converted PDFs are stored in the backend's `uploads` directory.

The default API base URL (the backend host root) is selected for each target.
The app adds `/api/auth` for authentication and `/api/documents` for document
operations:

- Android emulator: `http://10.0.2.2:8080`
- iOS simulator and desktop: `http://localhost:8080`

For a physical device or a different backend host, override the URL:

```powershell
flutter run --dart-define=AUTH_API_BASE_URL=http://192.168.1.10:8080
```

Use your development machine's LAN address instead of `192.168.1.10`. The
phone and computer must be on the same Wi-Fi network, the backend must be
running, and Windows Firewall must allow inbound connections to port `8080`.
The URL is embedded when the app is built; changing the backend address
requires rebuilding/restarting the Flutter app. For production, configure an
HTTPS backend and supply its HTTPS API base URL. Release builds fail fast if
`AUTH_API_BASE_URL` is missing or does not use HTTPS:

```powershell
flutter build apk --release --dart-define=AUTH_API_BASE_URL=https://your-domain.example
```

Android permits cleartext connections only in debug builds; release builds require HTTPS. The iOS
simulator may also require an HTTPS endpoint or a narrowly scoped local
development App Transport Security exception. Web is not configured as a
Flutter platform in this project yet.

Run checks from this directory:

```powershell
flutter pub get
flutter analyze
flutter test
```
