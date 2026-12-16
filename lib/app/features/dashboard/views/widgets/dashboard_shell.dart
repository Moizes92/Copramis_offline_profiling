import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/providers/internet_status_stream_provider.dart';
import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/correction_sync_status.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_list.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_fab.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_list_header.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_operation_selector.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_stats_row.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_sync_section.dart';
import 'package:copramis_tool/app/shared/widgets/app_drawer.dart';
import 'package:copramis_tool/app/shared/widgets/workspace_switch_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DashboardShell extends ConsumerWidget {
  const DashboardShell({
    required this.operation,
    required this.certificationReady,
    required this.openingRegistration,
    required this.loadingDrafts,
    required this.switchingOperation,
    required this.drafts,
    required this.onShowOperationSync,
    required this.onPullCertificationData,
    required this.onOpenRegistration,
    required this.onRefreshDrafts,
    required this.onViewDraft,
    required this.onEditDraft,
    this.onDraftSyncAction,
    this.syncingDraftId,
    this.loadError,
    super.key,
  });

  final OfflineOperation? operation;
  final bool certificationReady;
  final bool openingRegistration;
  final bool loadingDrafts;
  final bool switchingOperation;
  final List<Map<String, dynamic>> drafts;
  final Future<void> Function() onShowOperationSync;
  final Future<void> Function() onPullCertificationData;
  final Future<void> Function(OfflineOperation) onOpenRegistration;
  final Future<void> Function() onRefreshDrafts;
  final ValueChanged<Map<String, dynamic>> onViewDraft;
  final ValueChanged<Map<String, dynamic>> onEditDraft;
  final ValueChanged<Map<String, dynamic>>? onDraftSyncAction;
  final String? syncingDraftId;
  final String? loadError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasInternet = ref.watch(hasInternetConnectionProvider);
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      drawer: const AppDrawer(),
      appBar: _appBar(context, ref, hasInternet),
      body: CorrectionSyncStatusBanner(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DashboardStatsRow(operationId: operation?.id),
                const SizedBox(height: 24),
                DashboardSyncSection(
                  hasInternet: hasInternet,
                  operationId: operation?.id,
                  onPullCertificationData: onPullCertificationData,
                ),
                const SizedBox(height: 24),
                DashboardListHeader(
                  operation: operation,
                  loadingDrafts: loadingDrafts || loadError != null,
                  draftCount: drafts.length,
                ),
                Expanded(
                  child: CertificationDraftList(
                    isLoading: loadingDrafts,
                    drafts: drafts,
                    operation: operation,
                    isReady: certificationReady,
                    onRefresh: onRefreshDrafts,
                    onView: onViewDraft,
                    onEdit: onEditDraft,
                    onSyncAction: onDraftSyncAction,
                    syncingDraftId: syncingDraftId,
                    loadError: loadError,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: DashboardFab(
        operation: operation,
        certificationReady: certificationReady,
        openingRegistration: openingRegistration,
        onShowOperationSync: onShowOperationSync,
        onOpenRegistration: onOpenRegistration,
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
        title: DashboardOperationSelector(
          operation: operation,
          onTap: onShowOperationSync,
          loading: switchingOperation,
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
            ),
        ],
      );
}
