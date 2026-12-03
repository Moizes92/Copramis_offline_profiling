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

/// Counts fresh records and uncertain uploads recoverable by a manual push.
/// Server-side
/// processing records are deliberately excluded: they are polled globally but
/// cannot be uploaded again.
final certificationV2ReadyDraftCountProvider =
    FutureProvider.family<int, String?>((ref, operationId) {
      if (operationId == null || operationId.isEmpty) return 0;
      return CertificationV2LocalRepository().readyDraftCount(
        operationId: operationId,
      );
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
            count('AWAITING_CONFIRMATION') +
            count('UPLOAD_BLOCKED') +
            count('PENDING') +
            count('CLASSIFIED'),
        synced: count('APPLIED') + count('NEEDS_REVIEW'),
        failed: count('REJECTED') + count('FAILED') + count('NEEDS_CORRECTION'),
      );
    });
