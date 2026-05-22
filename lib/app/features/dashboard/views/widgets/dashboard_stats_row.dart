import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/core/themes/app_colors.dart';
import 'package:copramis_tool/app/core/providers/sync_providers.dart';
import 'package:copramis_tool/app/features/dashboard/providers/dashboard_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Dashboard Stats Row Widget
/// Minimalist: numbers row on top, labels row below, separated by vertical lines.
///   0  |  1  |  1
/// Pending | Synced | Failed
class DashboardStatsRow extends ConsumerWidget {
  const DashboardStatsRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingAsync = ref.watch(pendingCountProvider);
    final syncedAsync = ref.watch(syncedGrowersCountProvider);
    final failedAsync = ref.watch(failedGrowersCountProvider);

    final pending = pendingAsync.when(
      data: (v) => v,
      loading: () => 0,
      error: (e, st) => 0,
    );
    final synced = syncedAsync.when(
      data: (v) => v,
      loading: () => 0,
      error: (e, st) => 0,
    );
    final failed = failedAsync.when(
      data: (v) => v,
      loading: () => 0,
      error: (e, st) => 0,
    );

    const divider = VerticalDivider(
      width: 1,
      thickness: 1,
      indent: 4,
      endIndent: 4,
      color: Color(0xFFDDDDDD),
    );

    return IntrinsicHeight(
      child: Row(
        children: [
          Expanded(
            child: _StatItem(
              value: '$pending',
              label: 'Pending Sync',
              color: AppTheme.primary,
            ),
          ),
          divider,
          Expanded(
            child: _StatItem(
              value: '$synced',
              label: 'Synced',
              color: AppColors.success,
            ),
          ),
          divider,
          Expanded(
            child: _StatItem(
              value: '$failed',
              label: 'Failed',
              color: AppColors.destructive,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _StatItem({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 0),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }
}
