#!/bin/sh

# Build a release with an automatically incremented version.
# Usage:
#   ./tools/build_release.sh          Build an APK (default)
#   ./tools/build_release.sh apk      Build an APK
#   ./tools/build_release.sh aab      Build an App Bundle for Google Play

set -eu

BUILD_TYPE="${1:-apk}"

case "$BUILD_TYPE" in
  apk|aab)
    ;;
  *)
    echo "Usage: ./tools/build_release.sh [apk|aab]" >&2
    exit 1
    ;;
esac

if [ ! -f "pubspec.yaml" ]; then
  echo "Run this command from the project root." >&2
  exit 1
fi

if [ ! -f "android/key.properties" ]; then
  echo "Missing android/key.properties for release signing." >&2
  echo "Copy android/key.properties.example to android/key.properties and add your upload key details." >&2
  exit 1
fi

echo "Building COPRA MIS Offline Release ($BUILD_TYPE)"

if [ "$BUILD_TYPE" = "aab" ]; then
  echo "[1/4] Setting .env to production..."

  if [ ! -f ".env" ]; then
    echo ".env file not found. Create it before building a Google Play App Bundle." >&2
    exit 1
  fi

  if grep -Eq '^[[:space:]]*ENVIRONMENT[[:space:]]*=' .env; then
    sed -i '' 's/^[[:space:]]*ENVIRONMENT[[:space:]]*=.*/ENVIRONMENT=production/' .env
  else
    printf '\nENVIRONMENT=production\n' >> .env
  fi

  echo "[2/4] Incrementing version..."
else
  echo "[1/3] Incrementing version..."
fi

dart tools/increment_version.dart

if [ "$BUILD_TYPE" = "aab" ]; then
  echo "[3/4] Building release App Bundle..."
  flutter build appbundle --release --android-skip-build-dependency-validation --no-tree-shake-icons
  OUTPUT_FILE="build/app/outputs/bundle/release/app-release.aab"
  echo "[4/4] Reading version information..."
else
  echo "[2/3] Building release APK..."
  flutter build apk --release --android-skip-build-dependency-validation --no-tree-shake-icons
  OUTPUT_FILE="build/app/outputs/flutter-apk/app-release.apk"
  echo "[3/3] Reading version information..."
fi

VERSION="$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml | head -n 1)"

echo ""
echo "Build complete"
echo "Version: $VERSION"
echo "Output: $OUTPUT_FILE"

if [ "$BUILD_TYPE" = "aab" ]; then
  echo "Upload $OUTPUT_FILE to Google Play Console."
fi
