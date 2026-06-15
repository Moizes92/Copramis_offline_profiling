# Release tools

Use this wrapper for Play Store releases:

```bat
tools\build_release.bat aab
```

The script first overwrites `.env` to `ENVIRONMENT=production`, increments
`pubspec.yaml` version/build, then builds:

```text
build\app\outputs\bundle\release\app-release.aab
```

For local APK testing, run:

```bat
tools\build_release.bat apk
```

APK builds do not change `.env`; only Google Play AAB builds force production.

To only increment the version without building:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\increment_version.ps1
```
