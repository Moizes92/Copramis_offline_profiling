import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../models/sync/push_sync_models.dart';
import '../../repositories/push_sync_repository.dart';
import '../../repositories/local/local_registration_repository.dart';
import './payload_transformer.dart';

/// Configuration for push sync operations
class PushSyncConfig {
  /// Maximum registrations per batch (default: 25)
  final int batchSize;

  /// Polling interval while waiting for server processing (default: 30 seconds)
  final Duration pollingInterval;

  /// Maximum polling duration before timeout (default: 10 minutes)
  final Duration maxPollingDuration;

  /// Maximum retry attempts for failed batches (default: 3)
  final int maxRetries;

  const PushSyncConfig({
    this.batchSize = 25,
    this.pollingInterval = const Duration(seconds: 30),
    this.maxPollingDuration = const Duration(minutes: 10),
    this.maxRetries = 3,
  });
}

/// Progress update for push sync operations
class PushSyncProgress {
  final String message;
  final int totalRecords;
  final int processedRecords;
  final int successCount;
  final int failedCount;
  final int currentBatch;
  final int totalBatches;
  final PushSyncState state;

  /// Seconds remaining before the next status poll.
  /// >0 during the post-upload countdown, 0 otherwise.
  final int countdownSeconds;

  const PushSyncProgress({
    required this.message,
    this.totalRecords = 0,
    this.processedRecords = 0,
    this.successCount = 0,
    this.failedCount = 0,
    this.currentBatch = 0,
    this.totalBatches = 0,
    this.state = PushSyncState.idle,
    this.countdownSeconds = 0,
  });

  double get progress {
    if (totalRecords == 0) return 0;
    return processedRecords / totalRecords;
  }

  bool get isComplete =>
      state == PushSyncState.completed ||
      state == PushSyncState.failed ||
      state == PushSyncState.cancelled;
}

/// Push sync state machine
enum PushSyncState {
  idle,
  preparing,
  uploading,
  polling,
  processing,
  completed,
  partialSuccess,
  failed,
  cancelled,
}

/// Result of a complete push sync operation
class PushSyncResult {
  final bool success;
  final int totalProcessed;
  final int successCount;
  final int failedCount;
  final List<FailedUpload> failedRecords;
  final String? error;

  /// True when all failures were caused by a server/network error (5xx or timeout).
  /// Records remain PENDING so the user can retry â€” the button stays active.
  final bool serverUnavailable;

  /// Message returned by the backend status response (e.g. from PushStatusResponse.message).
  /// Always prefer showing this to the user over any hardcoded string.
  final String? serverMessage;

  /// User-friendly error message to display in the UI
  final String? userFriendlyError;

  const PushSyncResult({
    this.success = false,
    this.totalProcessed = 0,
    this.successCount = 0,
    this.failedCount = 0,
    this.failedRecords = const [],
    this.error,
    this.serverUnavailable = false,
    this.serverMessage,
    this.userFriendlyError,
  });

  factory PushSyncResult.failed(String error, {String? userFriendlyError}) =>
      PushSyncResult(
        success: false,
        error: error,
        userFriendlyError: userFriendlyError ?? error,
      );

  factory PushSyncResult.success({
    int total = 0,
    int success = 0,
    int failed = 0,
    List<FailedUpload> failedRecords = const [],
    bool serverUnavailable = false,
    String? serverMessage,
    String? userFriendlyError,
  }) => PushSyncResult(
    success: true,
    totalProcessed: total,
    successCount: success,
    failedCount: failed,
    failedRecords: failedRecords,
    serverUnavailable: serverUnavailable,
    serverMessage: serverMessage,
    userFriendlyError: userFriendlyError,
  );
}

/// Manages push synchronization of offline registrations to server
///
/// Orchestrates the complete push sync flow:
/// 1. Fetch pending registrations from local DB
/// 2. Transform to API payload format
/// 3. Upload in batches
/// 4. Poll for processing status
/// 5. Update local DB with results
class PushSyncManager {
  final PushSyncRepository _pushRepo;
  final LocalRegistrationRepository _localRepo;
  final PayloadTransformer _transformer;
  final PushSyncConfig config;

  PushSyncManager({
    PushSyncRepository? pushRepo,
    LocalRegistrationRepository? localRepo,
    PayloadTransformer? transformer,
    this.config = const PushSyncConfig(),
  }) : _pushRepo = pushRepo ?? PushSyncRepository(),
       _localRepo = localRepo ?? LocalRegistrationRepository(),
       _transformer = transformer ?? PayloadTransformer();

  final _progressController = StreamController<PushSyncProgress>.broadcast();
  Stream<PushSyncProgress> get progressStream => _progressController.stream;

  bool _isCancelled = false;

  /// Cancel ongoing sync operation
  void cancel() {
    _isCancelled = true;
    _emitProgress('Sync cancelled', state: PushSyncState.cancelled);
  }

  void _emitProgress(
    String message, {
    int totalRecords = 0,
    int processedRecords = 0,
    int successCount = 0,
    int failedCount = 0,
    int currentBatch = 0,
    int totalBatches = 0,
    PushSyncState state = PushSyncState.processing,
    int countdownSeconds = 0,
  }) {
    _progressController.add(
      PushSyncProgress(
        message: message,
        totalRecords: totalRecords,
        processedRecords: processedRecords,
        successCount: successCount,
        failedCount: failedCount,
        currentBatch: currentBatch,
        totalBatches: totalBatches,
        state: state,
        countdownSeconds: countdownSeconds,
      ),
    );
  }

  Future<PushSyncResult> pushPendingRegistrations({String? agentId}) async {
    _isCancelled = false;

    try {
      _emitProgress(
        'Preparing registrations...',
        state: PushSyncState.preparing,
      );

      await _localRepo.resetStuckSyncingToPending();

      final pending = await _localRepo.getPendingRegistrations();
      if (pending.isEmpty) {
        _emitProgress(
          'No pending registrations',
          state: PushSyncState.completed,
        );
        return PushSyncResult.success();
      }

      final batches = _splitIntoBatches(pending);
      final totalBatches = batches.length;

      int totalSuccess = 0;
      int totalFailed = 0;
      int processedRecords = 0;
      final allFailedRecords = <FailedUpload>[];
      bool anyRecoverableFailure = false;
      String? lastServerMessage;
      String? firstUserFriendlyError;

      for (var i = 0; i < batches.length; i++) {
        if (_isCancelled) {
          return PushSyncResult.failed(
            'Sync cancelled',
            userFriendlyError: 'Upload cancelled by user',
          );
        }

        final batch = batches[i];
        final batchNum = i + 1;

        _emitProgress(
          'Uploading batch $batchNum of $totalBatches...',
          totalRecords: pending.length,
          processedRecords: processedRecords,
          successCount: totalSuccess,
          failedCount: totalFailed,
          currentBatch: batchNum,
          totalBatches: totalBatches,
          state: PushSyncState.uploading,
        );

        try {
          final result = await _processBatch(batch, agentId: agentId);

          totalSuccess += result.successCount;
          totalFailed += result.failedCount;
          processedRecords += batch.length;
          allFailedRecords.addAll(result.failedRecords);
          lastServerMessage = result.serverMessage ?? lastServerMessage;
        } catch (e) {
          final isRecoverable = e is PushSyncException && e.isRecoverable;
          final userFriendlyMsg = e is PushSyncException
              ? e.userFriendlyMessage
              : null;

          if (isRecoverable) {
            anyRecoverableFailure = true;
            firstUserFriendlyError ??= userFriendlyMsg;
          }

          totalFailed += batch.length;
          processedRecords += batch.length;

          for (final reg in batch) {
            final regId = reg['id'] as int;
            if (isRecoverable) {
              await _localRepo.updateSyncStatus(regId, SyncStatus.pending);
            } else {
              await _localRepo.updateSyncStatus(
                regId,
                SyncStatus.error,
                error: e.toString(),
              );
            }
            final errorMsg = e is PushSyncException ? e.message : e.toString();
            allFailedRecords.add(
              FailedUpload(offlineApplicationId: regId, errorMessage: errorMsg),
            );
          }
        }
      }

      final bool overallSuccess = totalFailed == 0;
      final state = overallSuccess
          ? PushSyncState.completed
          : (totalSuccess > 0
                ? PushSyncState.partialSuccess
                : PushSyncState.failed);

      _emitProgress(
        overallSuccess ? 'Sync complete!' : 'Sync completed with errors',
        totalRecords: pending.length,
        processedRecords: processedRecords,
        successCount: totalSuccess,
        failedCount: totalFailed,
        currentBatch: totalBatches,
        totalBatches: totalBatches,
        state: state,
      );

      return PushSyncResult.success(
        total: pending.length,
        success: totalSuccess,
        failed: totalFailed,
        failedRecords: allFailedRecords,
        serverUnavailable: anyRecoverableFailure && totalSuccess == 0,
        serverMessage: lastServerMessage,
        userFriendlyError: firstUserFriendlyError,
      );
    } catch (e, stackTrace) {
      debugPrint(
        '[PushSyncManager] ==========================================',
      );
      debugPrint('[PushSyncManager] âŒ PUSH SYNC FAILED');
      debugPrint('[PushSyncManager] Error: $e');
      debugPrint('[PushSyncManager] Stack: $stackTrace');
      debugPrint(
        '[PushSyncManager] ==========================================',
      );

      _emitProgress('Sync failed: $e', state: PushSyncState.failed);
      final userFriendlyError = e is PushSyncException
          ? e.userFriendlyMessage
          : 'An unexpected error occurred. Please try again.';
      return PushSyncResult.failed(
        e.toString(),
        userFriendlyError: userFriendlyError,
      );
    }
  }

  /// Process a single batch of registrations
  Future<_BatchResult> _processBatch(
    List<Map<String, dynamic>> batch, {
    String? agentId,
  }) async {
    // 1. Mark as syncing
    for (final reg in batch) {
      await _localRepo.updateSyncStatus(reg['id'] as int, SyncStatus.syncing);
    }

    // 2. Get full registration details
    final fullRegistrations = <Map<String, dynamic>>[];
    for (final reg in batch) {
      final details = await _localRepo.getRegistrationWithDetails(
        reg['id'] as int,
      );
      if (details != null) {
        fullRegistrations.add(details);
      }
    }

    if (fullRegistrations.isEmpty) {
      throw PushSyncException('No registration details found', 0);
    }

    // 3. Transform to API payload
    final payloads = await _transformer.transformBatch(fullRegistrations);

    // 4. Submit batch to server
    final submitResponse = await _pushRepo.submitBatch(
      applications: payloads,
      agentId: agentId,
    );

    debugPrint(
      '[PushSyncManager] ðŸ“¨ Batch submitted, session: ${submitResponse.sessionId}',
    );
    debugPrint(
      '[PushSyncManager] ðŸ“¨ Server upload message: ${submitResponse.message}',
    );

    // 5. Show server's upload-accepted message while waiting before first poll
    final uploadMsg =
        submitResponse.message ??
        'Upload sent! Please wait while we process your results...';

    // Wait 10 seconds before first status poll so the server has time to process.
    // Emit a countdown tick each second so the UI can show a live countdown.
    const initialWaitSeconds = 15;
    debugPrint(
      '[PushSyncManager] â³ Waiting ${initialWaitSeconds}s before first status poll...',
    );
    for (var i = initialWaitSeconds; i > 0; i--) {
      if (_isCancelled) {
        throw PushSyncException('Sync cancelled during initial wait', 0);
      }
      _emitProgress(
        uploadMsg,
        state: PushSyncState.polling,
        countdownSeconds: i,
      );
      await Future.delayed(const Duration(seconds: 1));
    }

    // 6. Poll for completion
    _emitProgress(
      'Checking results with server...',
      state: PushSyncState.polling,
    );
    final statusResponse = await _pollForCompletion(
      submitResponse.sessionId,
      agentId: agentId,
    );

    // 7. Update local DB based on results
    return await _processStatusResponse(
      statusResponse,
      batch.map((reg) => reg['id'] as int).toList(),
    );
  }

  /// Poll server until batch processing is complete
  Future<PushStatusResponse> _pollForCompletion(
    String sessionId, {
    String? agentId,
  }) async {
    final startTime = DateTime.now();
    final maxEndTime = startTime.add(config.maxPollingDuration);

    debugPrint('[PushSyncManager] â±ï¸ Starting polling for session: $sessionId');
    debugPrint(
      '[PushSyncManager] Max wait: ${config.maxPollingDuration.inMinutes} minutes',
    );

    while (DateTime.now().isBefore(maxEndTime)) {
      if (_isCancelled) {
        throw PushSyncException('Sync cancelled during polling', 0);
      }

      final status = await _pushRepo.checkStatus(
        sessionId: sessionId,
        agentId: agentId,
      );

      if (status.isComplete) {
        debugPrint('[PushSyncManager] âœ… Polling complete: ${status.status}');
        return status;
      }

      debugPrint(
        '[PushSyncManager] â³ Still processing... waiting ${config.pollingInterval.inSeconds}s',
      );
      await Future.delayed(config.pollingInterval);
    }

    // Timeout - return partial status
    debugPrint(
      '[PushSyncManager] â° Polling timeout after ${config.maxPollingDuration.inMinutes} minutes',
    );
    throw PushSyncException('Server processing timed out', 0);
  }

  /// Process status response and update local DB
  Future<_BatchResult> _processStatusResponse(
    PushStatusResponse status,
    List<int> batchIds,
  ) async {
    debugPrint(
      '[PushSyncManager] ðŸ“Š Processing status response: ${status.status}',
    );

    int successCount = 0;
    int failedCount = 0;
    final failedRecords = <FailedUpload>[];

    // Handle successful uploads
    if (status.successfulUploads != null) {
      for (final success in status.successfulUploads!) {
        await _localRepo.updateSyncStatus(
          success.offlineApplicationId,
          SyncStatus.synced,
          serverId: success.serverId,
        );
        successCount++;
      }
    }

    // Handle failed uploads
    if (status.failedUploads != null) {
      for (final failed in status.failedUploads!) {
        await _localRepo.updateSyncStatus(
          failed.offlineApplicationId,
          SyncStatus.error,
          error: failed.errorMessage,
        );
        failedCount++;
        failedRecords.add(failed);
      }
    }

    if (successCount == 0 && failedCount == 0 && batchIds.isNotEmpty) {
      final message =
          status.message ??
          'Server did not return per-record upload results. Please contact support before retrying.';
      for (final id in batchIds) {
        await _localRepo.updateSyncStatus(
          id,
          SyncStatus.error,
          error: message,
        );
        failedCount++;
        failedRecords.add(
          FailedUpload(offlineApplicationId: id, errorMessage: message),
        );
      }
    }

    return _BatchResult(
      successCount: successCount,
      failedCount: failedCount,
      failedRecords: failedRecords,
      serverMessage: status.message,
    );
  }

  /// Split registrations into batches of configured size
  List<List<Map<String, dynamic>>> _splitIntoBatches(
    List<Map<String, dynamic>> items,
  ) {
    final batches = <List<Map<String, dynamic>>>[];
    for (var i = 0; i < items.length; i += config.batchSize) {
      final end = (i + config.batchSize < items.length)
          ? i + config.batchSize
          : items.length;
      batches.add(items.sublist(i, end));
    }
    return batches;
  }

  /// Get count of pending registrations
  Future<int> getPendingCount() => _localRepo.getPendingCount();

  /// Dispose of resources
  void dispose() {
    _progressController.close();
    _pushRepo.dispose();
  }
}

/// Internal batch result
class _BatchResult {
  final int successCount;
  final int failedCount;
  final List<FailedUpload> failedRecords;
  final String? serverMessage;

  const _BatchResult({
    required this.successCount,
    required this.failedCount,
    required this.failedRecords,
    this.serverMessage,
  });
}

/// Sync status constants (matching local_registration_repository)
class SyncStatus {
  static const pending = 'PENDING';
  static const syncing = 'SYNCING';
  static const synced = 'SYNCED';
  static const error = 'ERROR';
}

