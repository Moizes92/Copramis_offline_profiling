import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/core/themes/app_colors.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_upload_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Dashboard Stats Row Widget
/// Minimalist: numbers row on top, labels row below, separated by vertical lines.
///   0  |  1  |  1
/// Pending | Synced | Failed
class DashboardStatsRow extends ConsumerWidget {
  const DashboardStatsRow({super.key, this.operationId});

  final String? operationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = ref
        .watch(certificationV2DashboardCountsProvider(operationId))
        .value;
    final pending = counts?.pending ?? 0;
    final synced = counts?.synced ?? 0;
    final failed = counts?.failed ?? 0;
    const divider = SizedBox(
      height: 42,
      child: VerticalDivider(width: 1, thickness: 1, color: Color(0xFFDDDDDD)),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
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
