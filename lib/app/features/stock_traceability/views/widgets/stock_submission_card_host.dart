import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/database/database_constants.dart';
import '../../../../shared/widgets/modals/modal_sheet.dart';
import '../../models/stock_models.dart';
import '../../providers/stock_traceability_providers.dart';
import '../pages/stock_add_event_page.dart';
import 'stock_submission_card.dart';

class StockSubmissionCardHost extends ConsumerWidget {
  const StockSubmissionCardHost({super.key, required this.item});
  final StockSubmissionSummary item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editable =
        item.syncStatus == SyncStatus.draft ||
        item.syncStatus == SyncStatus.pending ||
        item.syncStatus == SyncStatus.error;
    return StockSubmissionCard(
      item: item,
      onEdit: editable ? () => _edit(context, ref) : null,
      onDiscard: item.syncStatus == SyncStatus.draft
          ? () => _discard(context, ref)
          : null,
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final event = await ref.read(stockEventProvider(item.eventTypeId).future);
    if (!context.mounted) return;
    if (event == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This event configuration is unavailable.'),
        ),
      );
      return;
    }
    showCustomBottomSheet(
      context: context,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * .9,
        ),
        child: StockAddEventPage(event: event, editId: item.id),
      ),
    );
  }

  Future<void> _discard(BuildContext context, WidgetRef ref) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard draft?'),
        content: const Text(
          'This saved draft will be removed from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (approved != true) return;
    await ref.read(stockSubmissionEditorRepoProvider).discardDraft(item.id);
    _refresh(ref);
  }

  void _refresh(WidgetRef ref) {
    ref.invalidate(stockSubmissionsForEventProvider(item.eventTypeId));
    ref.invalidate(stockRecentSubmissionsProvider);
    ref.invalidate(stockCountsProvider);
    ref.invalidate(stockEventsByCategoryProvider(item.category));
  }
}
