# Android Kotlin compatibility patches

These are local copies of the versions recorded in `pubspec.lock`. Their
Android Gradle files are adapted for Android Gradle Plugin 9's built-in Kotlin;
the upstream package sources and licenses are retained. `pubspec.yaml`
overrides use these copies on all platforms.

When updating dependencies, check each upstream plugin for built-in Kotlin
support and remove its override and local copy once the upstream version has
been validated. Verify Android release builds and the platforms the application
supports before removing an override or upgrading a package.
