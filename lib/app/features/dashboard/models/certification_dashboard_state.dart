import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';

class CertificationDashboardState {
  const CertificationDashboardState({
    this.operation,
    this.isReady = false,
    this.isSwitching = false,
    this.isLoadingDrafts = true,
    this.drafts = const [],
  });

  final OfflineOperation? operation;
  final bool isReady;
  final bool isSwitching;
  final bool isLoadingDrafts;
  final List<Map<String, dynamic>> drafts;

  CertificationDashboardState copyWith({
    OfflineOperation? operation,
    bool? isReady,
    bool? isSwitching,
    bool? isLoadingDrafts,
    List<Map<String, dynamic>>? drafts,
  }) => CertificationDashboardState(
    operation: operation ?? this.operation,
    isReady: isReady ?? this.isReady,
    isSwitching: isSwitching ?? this.isSwitching,
    isLoadingDrafts: isLoadingDrafts ?? this.isLoadingDrafts,
    drafts: drafts ?? this.drafts,
  );

  CertificationDashboardState withoutOperation() =>
      const CertificationDashboardState(
        isReady: false,
        isSwitching: false,
        isLoadingDrafts: false,
      );
}
