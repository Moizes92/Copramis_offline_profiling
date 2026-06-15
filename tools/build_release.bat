@echo off
REM Build release with auto-incremented version.
REM Usage:
REM   tools\build_release.bat          - Build APK (default)
REM   tools\build_release.bat apk      - Build APK
REM   tools\build_release.bat aab      - Build App Bundle (for Google Play)
REM
REM Google Play AAB builds force .env ENVIRONMENT=production before building.
REM
set BUILD_TYPE=%1
if "%BUILD_TYPE%"=="" set BUILD_TYPE=apk
set FLUTTER_RELEASE_FLAGS=--release --android-skip-build-dependency-validation --no-tree-shake-icons

echo ========================================
echo Building COPRA MIS Offline Release (%BUILD_TYPE%)
echo ========================================
echo.

if not exist android\key.properties (
    echo Missing android\key.properties for release signing.
    echo Copy android\key.properties.example to android\key.properties and fill in your upload key details.
    exit /b 1
)

if /i "%BUILD_TYPE%"=="aab" (
    echo [1/4] Ensuring .env uses production...
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\set_release_environment.ps1
    if errorlevel 1 (
        echo.
        echo Failed to set .env ENVIRONMENT=production
        exit /b 1
    )
    echo.
)

if /i "%BUILD_TYPE%"=="aab" (
    echo [2/4] Incrementing build number...
) else (
    echo [1/3] Incrementing build number...
)
powershell -NoProfile -ExecutionPolicy Bypass -File tools\increment_version.ps1
if %ERRORLEVEL% NEQ 0 (
    echo.
    echo Failed to increment version
    exit /b 1
)

echo.
if /i "%BUILD_TYPE%"=="aab" (
    echo [3/4] Building release App Bundle...
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\run_flutter_release_build.ps1 build appbundle %FLUTTER_RELEASE_FLAGS%
    if errorlevel 1 (
        echo.
        echo Build failed
        exit /b 1
    )
    set OUTPUT_FILE=build\app\outputs\bundle\release\app-release.aab
) else (
    echo [2/3] Building release APK...
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\run_flutter_release_build.ps1 build apk %FLUTTER_RELEASE_FLAGS%
    if errorlevel 1 (
        echo.
        echo Build failed
        exit /b 1
    )
    set OUTPUT_FILE=build\app\outputs\flutter-apk\app-release.apk
)

echo.
if /i "%BUILD_TYPE%"=="aab" (
    echo [4/4] Extracting version info...
) else (
    echo [3/3] Extracting version info...
)
for /f "tokens=2" %%a in ('findstr /B /C:"version:" pubspec.yaml') do set VERSION=%%a
for /f "tokens=2 delims=+" %%a in ("%VERSION%") do set BUILD_NUMBER=%%a

echo.
echo ========================================
echo Build Complete!
echo ========================================
echo Version: %VERSION%
echo Output: %OUTPUT_FILE%
echo ========================================
echo.

if /i "%BUILD_TYPE%"=="aab" (
    echo Next steps:
    echo 1. Upload %OUTPUT_FILE% to Google Play Console.
    echo 2. Use version %VERSION% / build %BUILD_NUMBER% in your release notes.
    echo 3. Send the release for review.
    echo.
)
