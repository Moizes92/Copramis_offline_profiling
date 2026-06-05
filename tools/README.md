# Release tools

Use this wrapper for Play Store releases:

```bat
tools\build_release.bat aab
```

The script increments `pubspec.yaml` version/build, then builds:

```text
build\app\outputs\bundle\release\app-release.aab
```

For local APK testing, run:

```bat
tools\build_release.bat apk
```

To only increment the version without building:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\increment_version.ps1
```
