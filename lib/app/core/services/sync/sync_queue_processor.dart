import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:copramis_tool/app/core/services/database/database_constants.dart';
import 'package:copramis_tool/app/core/repositories/sync_repository.dart';
import 'package:copramis_tool/app/core/repositories/local/local_repositories.dart';

/// Processes pending registrations and pushes to server
class SyncQueueProcessor {
  SyncQueueProcessor({
    SyncRepository? syncRepo,
    LocalRegistrationRepository? registrationRepo,
  }) : _syncRepo = syncRepo ?? SyncRepository(),
       _registrationRepo = registrationRepo ?? LocalRegistrationRepository();

  final SyncRepository _syncRepo;
  final LocalRegistrationRepository _registrationRepo;

  final _progressController = StreamController<QueueProgress>.broadcast();
  Stream<QueueProgress> get progressStream => _progressController.stream;

  bool _isProcessing = false;

  /// Process all pending registrations
  Future<QueueResult> processQueue() async {
    if (_isProcessing) {
      return QueueResult(success: false, message: 'Already processing');
    }
    _isProcessing = true;

    try {
      final pending = await _registrationRepo.getPendingRegistrations();
      if (pending.isEmpty) {
        _isProcessing = false;
        return QueueResult(
          success: true,
          message: 'No pending registrations',
          processed: 0,
        );
      }

      var successCount = 0;
      var failCount = 0;

      for (var i = 0; i < pending.length; i++) {
        final reg = pending[i];
        final id = reg['id'] as int;
        final progress = ((i + 1) / pending.length * 100).round();

        _emitProgress(
          'Processing registration ${i + 1}/${pending.length}',
          progress,
        );

        try {
          await _registrationRepo.updateSyncStatus(id, SyncStatus.syncing);
          final details = await _registrationRepo.getRegistrationWithDetails(
            id,
          );
          if (details == null) continue;

          final response = await _syncRepo.pushRegistration(details);
          final serverId = response['id']?.toString();
          await _registrationRepo.updateSyncStatus(
            id,
            SyncStatus.synced,
            serverId: serverId,
          );
          successCount++;
        } catch (e) {
          debugPrint('[QueueProcessor] Failed to push registration $id: $e');
          await _registrationRepo.updateSyncStatus(
            id,
            SyncStatus.error,
            error: e.toString(),
          );
          failCount++;
        }
      }

      _emitProgress('Queue processing complete', 100);
      _isProcessing = false;

      return QueueResult(
        success: failCount == 0,
        message: 'Processed: $successCount success, $failCount failed',
        processed: successCount,
        failed: failCount,
      );
    } catch (e) {
      _isProcessing = false;
      return QueueResult(success: false, message: e.toString());
    }
  }

  /// Get current queue status
  Future<QueueStatus> getQueueStatus() async {
    final pending = await _registrationRepo.getPendingCount();
    final synced = await _registrationRepo.getSyncedCount();
    return QueueStatus(pending: pending, synced: synced);
  }

  void _emitProgress(String message, int percent) {
    _progressController.add(QueueProgress(message: message, percent: percent));
    debugPrint('[QueueProcessor] $message ($percent%)');
  }

  void dispose() => _progressController.close();
}

class QueueResult {
  final bool success;
  final String? message;
  final int processed;
  final int failed;

  const QueueResult({
    this.success = false,
    this.message,
    this.processed = 0,
    this.failed = 0,
  });
}

class QueueStatus {
  final int pending;
  final int synced;
  const QueueStatus({this.pending = 0, this.synced = 0});
}

class QueueProgress {
  final String message;
  final int percent;
  const QueueProgress({required this.message, required this.percent});
}
