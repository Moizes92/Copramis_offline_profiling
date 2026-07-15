import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/sync/sync_services.dart';
import '../services/sync/push_sync_manager.dart' as push;
import '../repositories/push_sync_repository.dart';
import '../repositories/sync_repository.dart';
import '../services/database/database_service.dart';
import '../repositories/local/local_repositories.dart';
import '../services/storage/secure_storage_service.dart';

/// User display name provider from Keycloak token
final agentNameProvider = FutureProvider<String?>((ref) async {
  final storage = SecureStorageService();
  return storage.getAgentName();
});

/// Sync manager singleton
final syncManagerProvider = Provider<SyncManager>((ref) => SyncManager());

/// Sync queue processor singleton
final syncQueueProcessorProvider = Provider<SyncQueueProcessor>(
  (ref) => SyncQueueProcessor(),
);

/// Sync repository (portal or staff/BBT pull sync)
final syncRepoProvider = Provider<SyncRepository>((ref) => SyncRepository());

/// Local repository providers
final localLocationRepoProvider = Provider((ref) => LocalLocationRepository());
final localServiceRepoProvider = Provider((ref) => LocalServiceRepository());
final localDocumentRepoProvider = Provider((ref) => LocalDocumentRepository());
final localRegistrationRepoProvider = Provider(
  (ref) => LocalRegistrationRepository(),
);

/// Sync state for UI
class SyncState {
  final bool isSyncing;
  final String? message;
  final int progress;
  final String? error;

  const SyncState({
    this.isSyncing = false,
    this.message,
    this.progress = 0,
    this.error,
  });

  SyncState copyWith({
    bool? isSyncing,
    String? message,
    int? progress,
    String? error,
  }) => SyncState(
    isSyncing: isSyncing ?? this.isSyncing,
    message: message ?? this.message,
    progress: progress ?? this.progress,
    error: error,
  );
}

class SyncStateNotifier extends Notifier<SyncState> {
  @override
  SyncState build() => const SyncState();

  void startSync(String message) => state = state.copyWith(
    isSyncing: true,
    message: message,
    progress: 0,
    error: null,
  );
  void updateProgress(String message, int progress) =>
      state = state.copyWith(message: message, progress: progress);
  void endSync({String? message, String? error}) =>
      state = SyncState(isSyncing: false, message: message, error: error);
}

final syncStateProvider = NotifierProvider<SyncStateNotifier, SyncState>(
  SyncStateNotifier.new,
);

/// Queue status provider
final queueStatusProvider = FutureProvider<QueueStatus>((ref) async {
  final processor = ref.read(syncQueueProcessorProvider);
  return processor.getQueueStatus();
});

/// Pending count provider (for UI badge)
final pendingCountProvider = FutureProvider<int>((ref) async {
  final repo = ref.read(localRegistrationRepoProvider);
  return repo.getPendingCount();
});

/// Storage stats provider
class StorageStats {
  final int dbSizeBytes;
  final Map<String, int> recordCounts;

  const StorageStats({this.dbSizeBytes = 0, this.recordCounts = const {}});

  String get dbSizeMb =>
      '${(dbSizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  int get pendingCount => recordCounts['PENDING'] ?? 0;
  int get syncedCount => recordCounts['SYNCED'] ?? 0;
  int get errorCount => recordCounts['ERROR'] ?? 0;
  int get totalCount => recordCounts.values.fold(0, (a, b) => a + b);
}

final storageStatsProvider = FutureProvider<StorageStats>((ref) async {
  final db = DatabaseService();
  final size = await db.getDatabaseSize();
  final counts = await db.getRecordCounts();
  return StorageStats(dbSizeBytes: size, recordCounts: counts);
});

// ============================================
// PUSH SYNC PROVIDERS
// ============================================

/// Push sync repository provider
final pushSyncRepoProvider = Provider((ref) => PushSyncRepository());

/// Payload transformer provider
final payloadTransformerProvider = Provider((ref) => PayloadTransformer());

/// Push sync manager provider
final pushSyncManagerProvider = Provider<push.PushSyncManager>((ref) {
  final pushRepo = ref.read(pushSyncRepoProvider);
  final localRepo = ref.read(localRegistrationRepoProvider);
  final transformer = ref.read(payloadTransformerProvider);

  return push.PushSyncManager(
    pushRepo: pushRepo,
    localRepo: localRepo,
    transformer: transformer,
  );
});

/// Push sync state for UI
class PushSyncUIState {
  final bool isSyncing;
  final String? message;
  final double progress;
  final int totalRecords;
  final int processedRecords;
  final int successCount;
  final int failedCount;
  final push.PushSyncState syncState;
  final String? error;

  /// Seconds remaining in the post-upload countdown before first status poll.
  final int countdownSeconds;

  const PushSyncUIState({
    this.isSyncing = false,
    this.message,
    this.progress = 0,
    this.totalRecords = 0,
    this.processedRecords = 0,
    this.successCount = 0,
    this.failedCount = 0,
    this.syncState = push.PushSyncState.idle,
    this.error,
    this.countdownSeconds = 0,
  });

  PushSyncUIState copyWith({
    bool? isSyncing,
    String? message,
    double? progress,
    int? totalRecords,
    int? processedRecords,
    int? successCount,
    int? failedCount,
    push.PushSyncState? syncState,
    String? error,
    int? countdownSeconds,
  }) => PushSyncUIState(
    isSyncing: isSyncing ?? this.isSyncing,
    message: message ?? this.message,
    progress: progress ?? this.progress,
    totalRecords: totalRecords ?? this.totalRecords,
    processedRecords: processedRecords ?? this.processedRecords,
    successCount: successCount ?? this.successCount,
    failedCount: failedCount ?? this.failedCount,
    syncState: syncState ?? this.syncState,
    error: error,
    countdownSeconds: countdownSeconds ?? this.countdownSeconds,
  );
}

/// Push sync state notifier
class PushSyncStateNotifier extends Notifier<PushSyncUIState> {
  @override
  PushSyncUIState build() => const PushSyncUIState();

  void startSync(String message) => state = state.copyWith(
    isSyncing: true,
    message: message,
    progress: 0,
    syncState: push.PushSyncState.preparing,
    error: null,
  );

  void updateProgress(push.PushSyncProgress progress) => state = state.copyWith(
    message: progress.message,
    progress: progress.progress,
    totalRecords: progress.totalRecords,
    processedRecords: progress.processedRecords,
    successCount: progress.successCount,
    failedCount: progress.failedCount,
    syncState: progress.state,
    countdownSeconds: progress.countdownSeconds,
  );

  void endSync({String? message, String? error}) => state = PushSyncUIState(
    isSyncing: false,
    message: message,
    error: error,
    syncState: error != null
        ? push.PushSyncState.failed
        : push.PushSyncState.completed,
  );

  void setPartialSuccess(push.PushSyncResult result) => state = PushSyncUIState(
    isSyncing: false,
    message: 'Sync completed with ${result.failedCount} errors',
    successCount: result.successCount,
    failedCount: result.failedCount,
    totalRecords: result.totalProcessed,
    processedRecords: result.totalProcessed,
    progress: 1.0,
    syncState: push.PushSyncState.partialSuccess,
  );
}

final pushSyncStateProvider =
    NotifierProvider<PushSyncStateNotifier, PushSyncUIState>(
      PushSyncStateNotifier.new,
    );

/// Execute push sync and update state
Future<push.PushSyncResult> executePushSync(WidgetRef ref, {String? agentId}) async {
  final manager = ref.read(pushSyncManagerProvider);
  final notifier = ref.read(pushSyncStateProvider.notifier);

  notifier.startSync('Starting upload...');

  // Listen to progress stream
  final subscription = manager.progressStream.listen((progress) {
    notifier.updateProgress(progress);
  });

  try {
    final result = await manager.pushPendingRegistrations(agentId: agentId);

    if (result.success && result.failedCount == 0) {
      notifier.endSync(
        message:
            result.serverMessage ??
            'Upload complete! ${result.successCount} record(s) synced.',
      );
    } else if (result.success && result.failedCount > 0) {
      notifier.setPartialSuccess(result);
    } else {
      notifier.endSync(error: result.error ?? 'Upload failed');
    }

    // Refresh pending count
    ref.invalidate(pendingCountProvider);
    ref.invalidate(storageStatsProvider);

    return result;
  } catch (e) {
    notifier.endSync(error: e.toString());
    rethrow;
  } finally {
    await subscription.cancel();
  }
}

