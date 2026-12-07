import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/services/remote_config/app_update_config.dart';
import 'package:copramis_tool/app/core/services/third_party/firebase_service.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

class ProfilingRemoteConfigKeys {
  const ProfilingRemoteConfigKeys._();

  static const latestBuild = 'profiling_android_latest_build';
  static const minimumBuild = 'profiling_android_min_supported_build';
  static const forceUpdate = 'profiling_android_force_update';
  static const playStoreUrl = 'profiling_android_play_store_url';
  static const updateTitle = 'profiling_update_title';
  static const updateMessage = 'profiling_update_message';
  static const maintenanceEnabled = 'profiling_maintenance_enabled';
  static const maintenanceTitle = 'profiling_maintenance_title';
  static const maintenanceMessage = 'profiling_maintenance_message';
}

class ProfilingRemoteConfigService {
  ProfilingRemoteConfigService._();

  static const defaultPlayStoreUrl =
      'https://play.google.com/store/apps/details?id=tz.go.copramis_offline';
  static final _config = FirebaseRemoteConfig.instance;
  static bool _configured = false;

  static Future<AppUpdateConfig> getAppUpdateConfig() async {
    if (!EnvironmentConfig.isLive) {
      debugPrint(
        '[RemoteConfig] Skipping update and maintenance checks for DEMO',
      );
      return _fallback();
    }

    final info = await PackageInfo.fromPlatform();
    final currentBuild = int.tryParse(info.buildNumber) ?? 0;
    debugPrint(
      '[RemoteConfig] Checking update configuration for '
      'version=${info.version}, build=$currentBuild',
    );
    if (!FirebaseService.initialized) {
      debugPrint('[RemoteConfig] Firebase unavailable; using local fallback');
      return _fallback();
    }

    try {
      await _configure(currentBuild);
      final activated = await _config.fetchAndActivate();
      final latest = _config.getInt(ProfilingRemoteConfigKeys.latestBuild);
      final minimum = _config.getInt(ProfilingRemoteConfigKeys.minimumBuild);
      final force = _config.getBool(ProfilingRemoteConfigKeys.forceUpdate);
      final maintenance = _config.getBool(
        ProfilingRemoteConfigKeys.maintenanceEnabled,
      );
      final status = maintenance
          ? AppUpdateStatus.maintenance
          : currentBuild < minimum || (force && currentBuild < latest)
          ? AppUpdateStatus.required
          : currentBuild < latest
          ? AppUpdateStatus.optional
          : AppUpdateStatus.current;
      debugPrint(
        '[RemoteConfig] fetchAndActivate=$activated current=$currentBuild '
        'min=$minimum latest=$latest force=$force '
        'maintenance=$maintenance status=${status.name}',
      );
      return AppUpdateConfig(
        status: status,
        playStoreUrl: _config.getString(ProfilingRemoteConfigKeys.playStoreUrl),
        updateTitle: _config.getString(ProfilingRemoteConfigKeys.updateTitle),
        updateMessage: _config.getString(
          ProfilingRemoteConfigKeys.updateMessage,
        ),
        maintenanceTitle: _config.getString(
          ProfilingRemoteConfigKeys.maintenanceTitle,
        ),
        maintenanceMessage: _config.getString(
          ProfilingRemoteConfigKeys.maintenanceMessage,
        ),
      );
    } on Object catch (error) {
      debugPrint('[RemoteConfig] Fetch unavailable: $error');
      return _fallback();
    }
  }

  static Future<void> _configure(int currentBuild) async {
    if (_configured) return;
    debugPrint(
      '[RemoteConfig] Applying defaults; fetch interval is '
      '${kDebugMode ? 'immediate (debug)' : '15 minutes (release)'}',
    );
    await _config.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 5),
        minimumFetchInterval: kDebugMode
            ? Duration.zero
            : const Duration(minutes: 15),
      ),
    );
    await _config.setDefaults({
      ProfilingRemoteConfigKeys.latestBuild: currentBuild,
      ProfilingRemoteConfigKeys.minimumBuild: 1,
      ProfilingRemoteConfigKeys.forceUpdate: false,
      ProfilingRemoteConfigKeys.playStoreUrl: defaultPlayStoreUrl,
      ProfilingRemoteConfigKeys.updateTitle: 'Update COPRA Profiling',
      ProfilingRemoteConfigKeys.updateMessage:
          'A new version is available. Update for the latest improvements.',
      ProfilingRemoteConfigKeys.maintenanceEnabled: false,
      ProfilingRemoteConfigKeys.maintenanceTitle:
          'Service temporarily unavailable',
      ProfilingRemoteConfigKeys.maintenanceMessage:
          'COPRA Profiling is undergoing maintenance. Please try again later.',
    });
    _configured = true;
  }

  static AppUpdateConfig _fallback() => const AppUpdateConfig(
    status: AppUpdateStatus.current,
    playStoreUrl: defaultPlayStoreUrl,
    updateTitle: 'Update COPRA Profiling',
    updateMessage:
        'A new version is available. Update for the latest improvements.',
    maintenanceTitle: 'Service temporarily unavailable',
    maintenanceMessage:
        'COPRA Profiling is undergoing maintenance. Please try again later.',
  );
}
