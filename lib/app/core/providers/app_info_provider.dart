import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AppInfo {
  const AppInfo({
    required this.appName,
    required this.version,
    required this.buildNumber,
    required this.packageName,
  });

  final String appName;
  final String version;
  final String buildNumber;
  final String packageName;

  String get buildString => 'Build $buildNumber';
  String get fullVersion => '$version ($buildString)';

  static const fallback = AppInfo(
    appName: 'COPRA MIS Offline',
    version: '0.0.0',
    buildNumber: '0',
    packageName: '',
  );
}

final appInfoProvider = FutureProvider<AppInfo>((ref) async {
  try {
    final packageInfo = await PackageInfo.fromPlatform();
    return AppInfo(
      appName: packageInfo.appName,
      version: packageInfo.version,
      buildNumber: packageInfo.buildNumber,
      packageName: packageInfo.packageName,
    );
  } catch (_) {
    return AppInfo.fallback;
  }
});

final appVersionProvider = Provider<String>((ref) {
  final appInfo = ref.watch(appInfoProvider);
  return appInfo.maybeWhen(
    data: (info) => info.fullVersion,
    orElse: () => 'Loading...',
  );
});
