enum AppUpdateStatus { current, optional, required, maintenance }

class AppUpdateConfig {
  const AppUpdateConfig({
    required this.status,
    required this.playStoreUrl,
    required this.updateTitle,
    required this.updateMessage,
    required this.maintenanceTitle,
    required this.maintenanceMessage,
  });

  final AppUpdateStatus status;
  final String playStoreUrl;
  final String updateTitle;
  final String updateMessage;
  final String maintenanceTitle;
  final String maintenanceMessage;

  bool get hasOptionalUpdate => status == AppUpdateStatus.optional;
  bool get requiresUpdate => status == AppUpdateStatus.required;
  bool get isInMaintenance => status == AppUpdateStatus.maintenance;
}
