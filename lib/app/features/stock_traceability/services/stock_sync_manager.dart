import 'package:flutter/foundation.dart';

import '../../../core/services/database/database_constants.dart';
import '../repositories/local_stock_traceability_repository.dart';
import '../repositories/stock_traceability_repository.dart';

class StockSyncResult {
  const StockSyncResult({
    required this.success,
    this.message,
    this.error,
    this.successCount = 0,
    this.failedCount = 0,
  });

  final bool success;
  final String? message;
  final String? error;
  final int successCount;
  final int failedCount;
}

class StockSyncManager {
  StockSyncManager({
    StockTraceabilityRepository? remoteRepo,
    LocalStockTraceabilityRepository? localRepo,
  }) : _remoteRepo = remoteRepo ?? StockTraceabilityRepository(),
       _localRepo = localRepo ?? LocalStockTraceabilityRepository();

  final StockTraceabilityRepository _remoteRepo;
  final LocalStockTraceabilityRepository _localRepo;

  Future<StockSyncResult> pullConfig() async {
    try {
      debugPrint(
        '[StockSyncManager] ==========================================',
      );
      debugPrint('[StockSyncManager] START PULL STOCK CONFIG');
      debugPrint(
        '[StockSyncManager] ==========================================',
      );
      final categories = await _remoteRepo.getOfflineConfig();
      await _localRepo.saveOfflineConfig(categories);
      final eventCount = categories.fold<int>(
        0,
        (sum, category) => sum + ((category['events'] as List?)?.length ?? 0),
      );
      debugPrint(
        '[StockSyncManager] Pull complete: ${categories.length} categories, $eventCount events',
      );
      return StockSyncResult(
        success: true,
        message: 'Pulled $eventCount stock event(s)',
        successCount: eventCount,
      );
    } catch (e) {
      debugPrint('[StockSyncManager] Pull failed: $e');
      return StockSyncResult(success: false, error: e.toString());
    }
  }

  Future<StockSyncResult> pushPending() async {
    debugPrint('[StockSyncManager] ==========================================');
    debugPrint('[StockSyncManager] START PUSH STOCK EVENTS');
    debugPrint('[StockSyncManager] ==========================================');
    await _localRepo.resetStuckSyncingToPending();
    final pending = await _localRepo.getPendingPayloadRows();
    debugPrint(
      '[StockSyncManager] Pending stock submissions: ${pending.length}',
    );
    if (pending.isEmpty) {
      return const StockSyncResult(success: true, message: 'Nothing to push');
    }

    var successCount = 0;
    var failedCount = 0;
    String? firstError;

    for (final row in pending) {
      final localId = row['id'] as int;
      debugPrint(
        '[StockSyncManager] Processing local stock submission id=$localId',
      );
      await _localRepo.updateSyncStatus(localId, SyncStatus.syncing);
      try {
        final payload = await _localRepo.buildPayloadForSubmission(localId);
        final response = await _remoteRepo.pushCropEvent(payload);
        final data = response['data'];
        final serverId = data is Map<String, dynamic>
            ? (data['cropEventId'] ?? data['id'])?.toString()
            : null;
        await _localRepo.updateSyncStatus(
          localId,
          SyncStatus.synced,
          serverCropEventId: serverId,
        );
        successCount++;
        debugPrint(
          '[StockSyncManager] Submission id=$localId synced successfully serverId=$serverId',
        );
      } catch (e) {
        final recoverable = e is StockTraceabilityException && e.isRecoverable;
        await _localRepo.updateSyncStatus(
          localId,
          recoverable ? SyncStatus.pending : SyncStatus.error,
          error: e.toString(),
        );
        firstError ??= e.toString();
        failedCount++;
        debugPrint(
          '[StockSyncManager] Submission id=$localId failed recoverable=$recoverable error=$e',
        );
      }
    }

    debugPrint(
      '[StockSyncManager] Push complete: success=$successCount failed=$failedCount',
    );
    return StockSyncResult(
      success: failedCount == 0 || successCount > 0,
      message: failedCount == 0
          ? 'Pushed $successCount stock event(s)'
          : 'Pushed $successCount, $failedCount need attention',
      error: failedCount > 0 && successCount == 0 ? firstError : null,
      successCount: successCount,
      failedCount: failedCount,
    );
  }
}

