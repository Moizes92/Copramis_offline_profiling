import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/dashboard/providers/dashboard_providers.dart'
    as dashboard_data;
import '../../features/error_resolution/providers/error_resolution_providers.dart'
    as error_data;
import '../../features/grower_registration/providers/registration_data_providers.dart'
    as registration_data;
import '../../features/settings/views/pages/settings_page.dart'
    as settings_data;
import '../../features/stock_traceability/providers/stock_traceability_providers.dart'
    as stock_data;
import 'data_providers.dart' as core_data;
import 'sync_providers.dart' as sync_data;

/// Clears every provider that can retain account-scoped local data.
///
/// The ProviderScope lives for the lifetime of the application, so switching
/// SQLite files alone is not sufficient: completed FutureProviders may still
/// contain objects loaded for the previous account.
void invalidateAccountScopedProviders(Ref ref) {
  ref.invalidate(registration_data.wardsProvider);
  ref.invalidate(registration_data.villagesByWardProvider);
  ref.invalidate(registration_data.locationByIdProvider);
  ref.invalidate(registration_data.dynamicLocationVillageProvider);
  ref.invalidate(registration_data.serviceFieldsProvider);
  ref.invalidate(registration_data.requiredDocumentsProvider);

  ref.invalidate(core_data.wardsProvider);
  ref.invalidate(core_data.villagesByWardProvider);
  ref.invalidate(core_data.allVillagesProvider);
  ref.invalidate(core_data.locationHierarchyProvider);
  ref.invalidate(core_data.serviceFieldsProvider);
  ref.invalidate(core_data.activeServiceProvider);
  ref.invalidate(core_data.requiredDocumentsProvider);
  ref.invalidate(core_data.allRequiredDocumentsProvider);
  ref.invalidate(core_data.cropsProvider);

  ref.invalidate(sync_data.agentNameProvider);
  ref.invalidate(sync_data.syncStateProvider);
  ref.invalidate(sync_data.queueStatusProvider);
  ref.invalidate(sync_data.pendingCountProvider);
  ref.invalidate(sync_data.storageStatsProvider);
  ref.invalidate(sync_data.pushSyncStateProvider);

  ref.invalidate(dashboard_data.registeredGrowersProvider);
  ref.invalidate(dashboard_data.totalGrowersCountProvider);
  ref.invalidate(dashboard_data.syncedGrowersCountProvider);
  ref.invalidate(dashboard_data.failedGrowersCountProvider);
  ref.invalidate(dashboard_data.growerDetailsProvider);
  ref.invalidate(dashboard_data.growerFixDetailsProvider);
  ref.invalidate(error_data.errorRegistrationsProvider);

  ref.invalidate(stock_data.stockCategoriesProvider);
  ref.invalidate(stock_data.stockEventsByCategoryProvider);
  ref.invalidate(stock_data.stockEventProvider);
  ref.invalidate(stock_data.stockActivitiesProvider);
  ref.invalidate(stock_data.stockFormsProvider);
  ref.invalidate(stock_data.stockRecentSubmissionsProvider);
  ref.invalidate(stock_data.stockSubmissionsForEventProvider);
  ref.invalidate(stock_data.stockCountsProvider);
  ref.invalidate(stock_data.stockHasConfigProvider);
  ref.invalidate(stock_data.stockBbtGrowersProvider);
  ref.invalidate(stock_data.stockSyncUiProvider);
  ref.invalidate(settings_data.stockDataManagementStatsProvider);
}
