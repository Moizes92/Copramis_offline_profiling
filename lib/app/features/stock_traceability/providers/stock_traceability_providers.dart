import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/stock_models.dart';
import '../repositories/local_stock_traceability_repository.dart';
import '../repositories/stock_traceability_repository.dart';
import '../repositories/stock_submission_editor_repository.dart';
import '../services/stock_sync_manager.dart';

final localStockTraceabilityRepoProvider =
    Provider<LocalStockTraceabilityRepository>(
      (ref) => LocalStockTraceabilityRepository(),
    );

final stockSubmissionEditorRepoProvider =
    Provider<StockSubmissionEditorRepository>(
      (ref) => StockSubmissionEditorRepository(),
    );

final stockTraceabilityRepoProvider = Provider<StockTraceabilityRepository>(
  (ref) => StockTraceabilityRepository(),
);

final stockSyncManagerProvider = Provider<StockSyncManager>((ref) {
  return StockSyncManager(
    remoteRepo: ref.read(stockTraceabilityRepoProvider),
    localRepo: ref.read(localStockTraceabilityRepoProvider),
  );
});

final stockCategoriesProvider = FutureProvider<List<StockCategory>>((
  ref,
) async {
  return ref.read(localStockTraceabilityRepoProvider).getCategories();
});

final stockEventsByCategoryProvider =
    FutureProvider.family<List<StockEventType>, String>((ref, category) async {
      return ref
          .read(localStockTraceabilityRepoProvider)
          .getEventsByCategory(category);
    });

final stockEventProvider = FutureProvider.family<StockEventType?, String>((
  ref,
  eventTypeId,
) async {
  return ref.read(localStockTraceabilityRepoProvider).getEventById(eventTypeId);
});

final stockActivitiesProvider =
    FutureProvider.family<List<StockActivity>, String>((ref, eventTypeId) {
      return ref
          .read(localStockTraceabilityRepoProvider)
          .getActivitiesForEvent(eventTypeId);
    });

final stockFormsProvider = FutureProvider.family<List<StockFormConfig>, String>(
  (ref, eventTypeId) {
    return ref
        .read(localStockTraceabilityRepoProvider)
        .getFormsForEvent(eventTypeId);
  },
);

final stockRecentSubmissionsProvider =
    FutureProvider<List<StockSubmissionSummary>>((ref) {
      return ref
          .read(localStockTraceabilityRepoProvider)
          .getRecentSubmissions();
    });

final stockSubmissionsForEventProvider =
    FutureProvider.family<List<StockSubmissionSummary>, String>((
      ref,
      eventTypeId,
    ) {
      return ref
          .read(localStockTraceabilityRepoProvider)
          .getSubmissionsForEvent(eventTypeId);
    });

final stockCountsProvider = FutureProvider<StockCounts>((ref) {
  return ref.read(localStockTraceabilityRepoProvider).getCounts();
});

final stockHasConfigProvider = FutureProvider<bool>((ref) {
  return ref.read(localStockTraceabilityRepoProvider).hasConfig();
});

final stockBbtGrowersProvider = FutureProvider<List<Map<String, dynamic>>>(
  (ref) => ref.read(localStockTraceabilityRepoProvider).getBbtGrowers(),
);

class StockSyncUiState {
  const StockSyncUiState({this.isSyncing = false, this.message, this.error});

  final bool isSyncing;
  final String? message;
  final String? error;
}

class StockSyncUiNotifier extends Notifier<StockSyncUiState> {
  @override
  StockSyncUiState build() => const StockSyncUiState();

  void start(String message) {
    state = StockSyncUiState(isSyncing: true, message: message);
  }

  void finish({String? message, String? error}) {
    state = StockSyncUiState(message: message, error: error);
  }
}

final stockSyncUiProvider =
    NotifierProvider<StockSyncUiNotifier, StockSyncUiState>(
      StockSyncUiNotifier.new,
    );

void invalidateStockDashboard(WidgetRef ref) {
  ref.invalidate(stockCategoriesProvider);
  ref.invalidate(stockRecentSubmissionsProvider);
  ref.invalidate(stockCountsProvider);
  ref.invalidate(stockHasConfigProvider);
}
