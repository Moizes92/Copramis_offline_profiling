import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/repositories/local/local_repositories.dart';
import 'package:copramis_tool/app/core/repositories/sync_repository.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/core/services/sync/push_sync_manager.dart';

/// Legacy queue facade that delegates to the production batch/session upload flow.
class SyncQueueProcessor {
  SyncQueueProcessor({
    PushSyncManager? pushManager,
    LocalRegistrationRepository? registrationRepo,
    SyncRepository? syncRepo,
    SecureStorageService? storage,
  }) : _pushManager = pushManager ?? PushSyncManager(),
       _registrationRepo = registrationRepo ?? LocalRegistrationRepository(),
       _syncRepo = syncRepo ?? SyncRepository(),
       _storage = storage ?? SecureStorageService();

  final PushSyncManager _pushManager;
  final LocalRegistrationRepository _registrationRepo;
  final SyncRepository _syncRepo;
  final SecureStorageService _storage;

  final _progressController = StreamController<QueueProgress>.broadcast();
  Stream<QueueProgress> get progressStream => _progressController.stream;

  bool _isProcessing = false;

  /// Process all pending registrations through the active realm upload flow.
  Future<QueueResult> processQueue() async {
    if (_isProcessing) {
      return const QueueResult(success: false, message: 'Already processing');
    }
    _isProcessing = true;

    final subscription = _pushManager.progressStream.listen((progress) {
      _emitProgress(progress.message, (progress.progress * 100).round());
    });

    try {
      final result = await _pushManager.pushPendingRegistrations(
        agentId: await _resolvePortalAgentId(),
      );
      _emitProgress('Queue processing complete', 100);
      return QueueResult(
        success: result.success && result.failedCount == 0,
        message:
            result.serverMessage ??
            'Processed: ${result.successCount} success, ${result.failedCount} failed',
        processed: result.successCount,
        failed: result.failedCount,
      );
    } catch (e, stackTrace) {
      debugPrint('[QueueProcessor] Queue processing failed: $e');
      debugPrint('[QueueProcessor] Stack trace: $stackTrace');
      return QueueResult(success: false, message: e.toString());
    } finally {
      await subscription.cancel();
      _isProcessing = false;
    }
  }

  Future<String?> _resolvePortalAgentId() async {
    if (!EnvironmentConfig.isPortalRealm) return null;

    final userId = await _storage.getUserId();
    if (userId == null || userId.isEmpty) {
      throw Exception('Could not identify the logged-in portal user');
    }

    final agent = await _syncRepo.getAgentInfo(userId);
    if (!agent.eligibleForSync) {
      throw Exception(agent.message ?? 'Agent is not eligible for sync');
    }
    return agent.agentId;
  }

  /// Get current queue status.
  Future<QueueStatus> getQueueStatus() async {
    final pending = await _registrationRepo.getPendingCount();
    final synced = await _registrationRepo.getSyncedCount();
    return QueueStatus(pending: pending, synced: synced);
  }

  void _emitProgress(String message, int percent) {
    _progressController.add(QueueProgress(message: message, percent: percent));
    debugPrint('[QueueProcessor] $message ($percent%)');
  }

  void dispose() {
    _progressController.close();
    _pushManager.dispose();
  }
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
