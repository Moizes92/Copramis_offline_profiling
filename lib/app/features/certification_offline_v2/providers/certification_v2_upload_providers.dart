import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CertificationV2DashboardCounts {
  const CertificationV2DashboardCounts({
    required this.pending,
    required this.synced,
    required this.failed,
  });
  final int pending;
  final int synced;
  final int failed;
}

/// Counts registrations ready to upload and records accepted by the backend
/// but still being processed there.
final certificationV2ReadyDraftCountProvider = FutureProvider<int>((ref) {
  return CertificationV2LocalRepository().activeSyncCount();
});

final certificationV2DashboardCountsProvider =
    FutureProvider.family<CertificationV2DashboardCounts, String?>((
      ref,
      operationId,
    ) async {
      final counts = await CertificationV2LocalRepository().draftStatusCounts(
        operationId: operationId,
      );
      int count(String status) => counts[status] ?? 0;
      return CertificationV2DashboardCounts(
        pending:
            count('READY_TO_SYNC') +
            count('RETRY') +
            count('PENDING') +
            count('CLASSIFIED'),
        // NEEDS_REVIEW is submitted to COPRA and does not require agent action.
        synced: count('APPLIED') + count('NEEDS_REVIEW'),
        failed: count('REJECTED') + count('FAILED'),
      );
    });
