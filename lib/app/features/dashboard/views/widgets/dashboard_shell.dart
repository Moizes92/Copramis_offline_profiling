import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/providers/data_providers.dart';
import 'package:copramis_tool/app/core/providers/internet_status_stream_provider.dart';
import 'package:copramis_tool/app/core/services/navigation/app_router.dart';
import 'package:copramis_tool/app/core/services/navigation/error_lock_guard.dart';
import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/dashboard/providers/dashboard_providers.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_list.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_error_lock_banner.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_legacy_registration_list.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_operation_selector.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_stats_row.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_sync_section.dart';
import 'package:copramis_tool/app/shared/widgets/app_drawer.dart';
import 'package:copramis_tool/app/shared/widgets/modals/failed_sync_bottom_sheet.dart';
import 'package:copramis_tool/app/shared/widgets/workspace_switch_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class DashboardShell extends ConsumerWidget {
  const DashboardShell({
    required this.operation,
    required this.certificationReady,
    required this.openingRegistration,
    required this.loadingDrafts,
    required this.drafts,
    required this.onShowOperationSync,
    required this.onOpenRegistration,
    required this.onRefreshDrafts,
    required this.onViewDraft,
    required this.onEditDraft,
    required this.onLogout,
    super.key,
  });

  final OfflineOperation? operation;
  final bool certificationReady;
  final bool openingRegistration;
  final bool loadingDrafts;
  final List<Map<String, dynamic>> drafts;
  final Future<void> Function() onShowOperationSync;
  final Future<void> Function(OfflineOperation) onOpenRegistration;
  final Future<void> Function() onRefreshDrafts;
  final ValueChanged<Map<String, dynamic>> onViewDraft;
  final ValueChanged<Map<String, dynamic>> onEditDraft;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasInternet = ref.watch(hasInternetConnectionProvider);
    final growers = ref.watch(registeredGrowersProvider);
    final activeServiceAsync = ref.watch(activeServiceProvider);
    final activeService = activeServiceAsync.value;
    final lockAsync = ref.watch(errorLockProvider);
    final isLocked = lockAsync.value?.isLocked ?? false;
    final errorCount = lockAsync.value?.errorCount ?? 0;
    final hasService = activeService != null;
    final target = activeService?.registrationTarget;
    final targetPlural = activeService?.registrationTargetPlural;
    final registrationLabel = hasService
        ? 'Register $target'
        : activeServiceAsync.isLoading
        ? 'Loading Service...'
        : 'Sync Required';

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      drawer: const AppDrawer(),
      appBar: _appBar(context, ref, hasInternet),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const DashboardStatsRow(),
              const SizedBox(height: 24),
              DashboardSyncSection(hasInternet: hasInternet),
              const SizedBox(height: 24),
              if (isLocked) ...[
                DashboardErrorLockBanner(errorCount: errorCount),
                const SizedBox(height: 16),
              ],
              _listHeader(growers, hasService, targetPlural),
              Expanded(
                child: EnvironmentConfig.isPortalRealm
                    ? CertificationDraftList(
                        isLoading: loadingDrafts,
                        drafts: drafts,
                        operation: operation,
                        isReady: certificationReady,
                        onRefresh: onRefreshDrafts,
                        onView: onViewDraft,
                        onEdit: onEditDraft,
                      )
                    : DashboardLegacyRegistrationList(
                        growers: growers,
                        subjectPlural: targetPlural,
                        canRegister: hasService,
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: _fab(
        context: context,
        isLocked: isLocked,
        errorCount: errorCount,
        errorMessages: lockAsync.value?.errorMessages ?? [],
        hasService: hasService,
        registrationLabel: registrationLabel,
      ),
    );
  }

  AppBar _appBar(BuildContext context, WidgetRef ref, bool hasInternet) =>
      AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        elevation: 0,
        centerTitle: true,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, color: AppTheme.textPrimary),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: EnvironmentConfig.isPortalRealm
            ? DashboardOperationSelector(
                operation: operation,
                onTap: onShowOperationSync,
              )
            : const Text(
                'COPRA MIS Profiling',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(
              hasInternet ? Icons.wifi_rounded : Icons.wifi_off_rounded,
              color: hasInternet ? Colors.green : Colors.red,
              size: 20,
            ),
          ),
          if (EnvironmentConfig.isBackofficeRealm)
            IconButton(
              tooltip: 'Switch workspace',
              icon: const Icon(
                Icons.swap_horiz_rounded,
                color: AppTheme.textSecondary,
              ),
              onPressed: () => showWorkspaceSwitchSheet(context, ref),
            )
          else
            IconButton(
              icon: const Icon(Icons.logout, color: AppTheme.textSecondary),
              onPressed: onLogout,
            ),
        ],
      );

  Widget _listHeader(
    AsyncValue<List<GrowerSummary>> growers,
    bool hasService,
    String? targetPlural,
  ) {
    if (EnvironmentConfig.isPortalRealm) {
      final isWarehouse =
          operation?.registrationType == OfflineRegistrationType.warehouseOwner;
      return _header(
        isWarehouse ? 'Registered Warehouse Owners' : 'Registered Producers',
        loadingDrafts ? null : '${drafts.length} total',
      );
    }
    if (!hasService) return const SizedBox.shrink();
    final items = growers.asData?.value;
    return _header(
      'Registered $targetPlural',
      items == null ? null : '${items.length} total',
    );
  }

  Widget _header(String title, String? total) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        if (total != null) Text(total, style: const TextStyle(fontSize: 14)),
      ],
    ),
  );

  Widget _fab({
    required BuildContext context,
    required bool isLocked,
    required int errorCount,
    required List<String> errorMessages,
    required bool hasService,
    required String registrationLabel,
  }) => FloatingActionButton.extended(
    onPressed: EnvironmentConfig.isPortalRealm
        ? certificationReady
              ? openingRegistration
                    ? null
                    : () => onOpenRegistration(operation!)
              : onShowOperationSync
        : isLocked
        ? () => showFailedSyncBottomSheetFromMessages(
            context,
            failedCount: errorCount,
            rawMessages: errorMessages,
            onFixPressed: () => context.push(Routes.failedGrowers),
          )
        : hasService
        ? () => context.push(Routes.growerRegistration)
        : null,
    backgroundColor:
        EnvironmentConfig.isPortalRealm || (!isLocked && hasService)
        ? AppTheme.primary
        : Colors.grey.shade400,
    icon: openingRegistration && EnvironmentConfig.isPortalRealm
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              color: Colors.white,
              strokeWidth: 2,
            ),
          )
        : Icon(
            EnvironmentConfig.isPortalRealm
                ? certificationReady
                      ? Icons.person_add_alt_1_outlined
                      : Icons.sync_rounded
                : isLocked
                ? Icons.lock_outline_rounded
                : hasService
                ? Icons.person_add
                : Icons.sync_problem_rounded,
            color: Colors.white,
          ),
    label: Text(
      EnvironmentConfig.isPortalRealm
          ? openingRegistration
                ? 'Opening…'
                : certificationReady
                ? (operation?.registrationType ==
                          OfflineRegistrationType.warehouseOwner
                      ? 'Register Warehouse Owner'
                      : 'Register Producer')
                : 'Sync operation'
          : isLocked
          ? 'Registration Locked'
          : registrationLabel,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
    ),
  );
}
