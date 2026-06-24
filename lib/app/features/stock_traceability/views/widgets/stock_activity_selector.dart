import 'package:flutter/material.dart';

import '../../../../core/themes/app_colors.dart';
import '../../models/stock_models.dart';

class StockActivitySelector extends StatelessWidget {
  const StockActivitySelector({
    super.key,
    required this.activity,
    required this.selectedActivityIds,
    required this.selectedMethodIds,
    required this.onChanged,
  });

  final StockActivity activity;
  final Set<String> selectedActivityIds;
  final Set<String> selectedMethodIds;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = selectedActivityIds.contains(activity.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: selected
            ? AppColors.primary.withValues(alpha: 0.06)
            : AppColors.muted.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          CheckboxListTile(
            value: selected,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            title: Text(
              activity.activityName,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (value) {
              if (value == true) {
                selectedActivityIds.add(activity.id);
              } else {
                selectedActivityIds.remove(activity.id);
                for (final method in activity.methods) {
                  selectedMethodIds.remove(method.id);
                }
              }
              onChanged();
            },
          ),
          if (selected && activity.methods.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: activity.methods.map((method) {
                  final methodSelected = selectedMethodIds.contains(method.id);
                  return FilterChip(
                    label: Text(method.methodName),
                    selected: methodSelected,
                    onSelected: (value) {
                      if (value) {
                        selectedMethodIds.add(method.id);
                      } else {
                        selectedMethodIds.remove(method.id);
                      }
                      onChanged();
                    },
                    selectedColor: AppColors.primary.withValues(alpha: 0.18),
                    checkmarkColor: AppColors.primary,
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
