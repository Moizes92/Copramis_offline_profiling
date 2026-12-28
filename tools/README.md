# Release tools

Use the appropriate wrapper for Play Store releases.

On Windows:

```bat
tools\build_release.bat aab
```

The Windows release wrapper uses the project's ignored `.pub-cache` directory.
Keeping Flutter plugins on the same drive as the Android project avoids
cross-drive Gradle path errors. For other Flutter commands in PowerShell, set
the cache before resolving dependencies and building:

```powershell
$env:PUB_CACHE = Join-Path (Get-Location) '.pub-cache'
flutter pub get
powershell -NoProfile -ExecutionPolicy Bypass -File tools\run_flutter_release_build.ps1 build appbundle --release
```

Run these commands from the project root. A fresh cache needs network access.

Android release builds require JDK 21. The Windows wrapper checks
`COPRA_JAVA_HOME`, `JAVA_HOME`, and common JDK installation folders. Set
`COPRA_JAVA_HOME` to a JDK 21 directory if it is installed elsewhere. The
wrapper sets the Gradle JDK for that build without changing Flutter's global
JDK setting.

On macOS:

```bash
./tools/build_release.sh aab
```

The script first overwrites `.env` to `ENVIRONMENT=production`, increments
`pubspec.yaml` version/build, then builds:

```text
build\app\outputs\bundle\release\app-release.aab
```

For local APK testing on Windows, run:

```bat
tools\build_release.bat apk
```

On macOS, run:

```bash
./tools/build_release.sh apk
```

APK builds do not change `.env`; only Google Play AAB builds force production.

To only increment the version without building:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\increment_version.ps1
```
