import 'dart:io';

/// Increments the patch version and build number in pubspec.yaml.
///
/// Usage:
///   dart tools/increment_version.dart
Future<void> main() async {
  final pubspecFile = File('pubspec.yaml');

  if (!pubspecFile.existsSync()) {
    _fail('pubspec.yaml not found in current directory');
  }

  final lines = await pubspecFile.readAsLines();
  var currentVersion = '';
  var newVersion = '';

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (!line.startsWith('version:')) continue;

    currentVersion = line.substring(8).trim();
    final parts = currentVersion.split('+');
    if (parts.length != 2) {
      _fail('Invalid version format. Expected: MAJOR.MINOR.PATCH+BUILD');
    }

    final versionName = parts[0];
    final buildNumber = int.tryParse(parts[1]);
    if (buildNumber == null) {
      _fail('Invalid build number');
    }

    final versionSegments = versionName.split('.');
    if (versionSegments.length != 3) {
      _fail('Version name must be MAJOR.MINOR.PATCH');
    }

    final patch = int.tryParse(versionSegments[2]);
    if (patch == null) {
      _fail('Invalid patch version segment');
    }

    final newVersionName =
        '${versionSegments[0]}.${versionSegments[1]}.${patch + 1}';
    newVersion = '$newVersionName+${buildNumber + 1}';
    lines[i] = 'version: $newVersion';

    await pubspecFile.writeAsString(lines.join('\n'));
    stdout.writeln('Version incremented successfully!');
    stdout.writeln('   Old: $currentVersion');
    stdout.writeln('   New: $newVersion');
    stdout.writeln('');
    stdout.writeln('Ready to build release');
    return;
  }

  _fail('version line not found in pubspec.yaml');
}

Never _fail(String message) {
  stderr.writeln('Error: $message');
  exit(1);
}
