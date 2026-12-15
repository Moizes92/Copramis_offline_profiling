import 'package:flutter/foundation.dart';

enum CorrectionSyncPhase { idle, loading, failed }

/// Display state only; payloads and pending acknowledgements remain in SQLite.
class CorrectionSyncStatus {
  const CorrectionSyncStatus({
    this.phase = CorrectionSyncPhase.idle,
    this.workspaceId,
    this.request,
    this.message,
  });

  final CorrectionSyncPhase phase;
  final String? workspaceId;
  final Object? request;
  final String? message;
}

final correctionSyncStatus = ValueNotifier(const CorrectionSyncStatus());

void resetCorrectionSyncStatus() {
  correctionSyncStatus.value = const CorrectionSyncStatus();
}
