import 'package:copramis_tool/app/core/themes/app_colors.dart';
import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:flutter/material.dart';

class DashboardOperationSelector extends StatelessWidget {
  const DashboardOperationSelector({
    required this.operation,
    required this.onTap,
    super.key,
  });

  final OfflineOperation? operation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: AppColors.success,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          const Icon(
            Icons.assignment_outlined,
            size: 18,
            color: AppTheme.textPrimary,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              operation?.name ?? 'Sync operation',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppTheme.textSecondary,
          ),
        ],
      ),
    ),
  );
}
