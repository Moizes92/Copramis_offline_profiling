import 'package:material_ui/material_ui.dart';
import 'package:copramis_tool/app/core/themes/app_colors.dart';

import 'registration_issue.dart';

class RegistrationIssuesSheet extends StatelessWidget {
  const RegistrationIssuesSheet({
    super.key,
    required this.issues,
    required this.stepLabels,
  });

  final List<RegistrationIssue> issues;
  final List<String> stepLabels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppColors.surface,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 12, 16),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: AppColors.destructive,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Review ${issues.length} ${issues.length == 1 ? 'error' : 'errors'}',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  for (var step = 0; step < stepLabels.length; step++)
                    if (issues.any((issue) => issue.step == step))
                      _stepGroup(context, step),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepGroup(BuildContext context, int step) {
    final theme = Theme.of(context);
    final stepIssues = issues.where((issue) => issue.step == step).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Step ${step + 1} · ${stepLabels[step]}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${stepIssues.length} to fix',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.destructive,
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: const Color(0xFFFFF5F5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFF3C8C8)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var index = 0; index < stepIssues.length; index++) ...[
                  if (index > 0)
                    const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: Color(0xFFF3C8C8),
                    ),
                  ListTile(
                    leading: const Icon(
                      Icons.error_outline,
                      size: 20,
                      color: AppColors.destructive,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    title: Text(
                      stepIssues[index].message,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF9F2424),
                        height: 1.4,
                      ),
                    ),
                    trailing: Icon(
                      Icons.chevron_right,
                      color: AppColors.destructive,
                    ),
                    onTap: () => Navigator.pop(context, stepIssues[index]),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
