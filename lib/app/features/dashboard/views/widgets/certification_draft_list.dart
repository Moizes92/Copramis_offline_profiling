import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_card.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_empty_state.dart';
import 'package:material_ui/material_ui.dart';

class CertificationDraftList extends StatelessWidget {
  const CertificationDraftList({
    required this.isLoading,
    required this.drafts,
    required this.operation,
    required this.isReady,
    required this.onRefresh,
    required this.onView,
    required this.onEdit,
    this.onSyncAction,
    this.syncingDraftId,
    this.loadError,
    super.key,
  });
  final bool isLoading;
  final List<Map<String, dynamic>> drafts;
  final OfflineOperation? operation;
  final bool isReady;
  final Future<void> Function() onRefresh;
  final ValueChanged<Map<String, dynamic>> onView;
  final ValueChanged<Map<String, dynamic>> onEdit;
  final ValueChanged<Map<String, dynamic>>? onSyncAction;
  final String? syncingDraftId;
  final String? loadError;

  @override
  Widget build(BuildContext context) {
    if (isLoading) return const Center(child: CircularProgressIndicator());
    if (loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline),
            const SizedBox(height: 12),
            Text(loadError!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            TextButton(onPressed: onRefresh, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (drafts.isEmpty) {
      return DashboardEmptyState(
        subjectPlural:
            operation?.registrationType ==
                OfflineRegistrationType.warehouseOwner
            ? 'Warehouse Owners'
            : 'Producers',
        canRegister: isReady,
        title: isReady
            ? null
            : operation == null
            ? 'Select an operation'
            : 'Operation data needs syncing',
        message: isReady
            ? null
            : operation == null
            ? 'Select an operation to view saved applications.'
            : 'Tap Pull Data to download reference data for this operation before starting registrations.',
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        itemCount: drafts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, index) => CertificationDraftCard(
          draft: drafts[index],
          onView: () => onView(drafts[index]),
          onEdit: () => onEdit(drafts[index]),
          onSyncAction: onSyncAction == null
              ? null
              : () => onSyncAction!(drafts[index]),
          isSyncing: syncingDraftId == drafts[index]['client_item_id'],
        ),
      ),
    );
  }
}
