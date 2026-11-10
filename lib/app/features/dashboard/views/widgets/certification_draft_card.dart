import 'package:copramis_tool/app/core/themes/app_colors.dart';
import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/features/stock_traceability/views/widgets/stock_context_menu.dart';
import 'package:flutter/material.dart';

class CertificationDraftCard extends StatelessWidget {
  const CertificationDraftCard({
    required this.draft,
    required this.onView,
    required this.onEdit,
    super.key,
  });

  final Map<String, dynamic> draft;
  final VoidCallback onView;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final payload = draft['payload'] as Map<String, dynamic>? ?? const {};
    final party = payload['party'] as Map<String, dynamic>?;
    final account = payload['account'] as Map<String, dynamic>?;
    final name = party?['legalName']?.toString().trim();
    final accountName = [
      account?['firstName'],
      account?['lastName'],
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' ');
    final displayName = name?.isNotEmpty == true
        ? name!
        : accountName.isNotEmpty
        ? accountName
        : 'New application';
    final status = (draft['status']?.toString() ?? 'DRAFT').replaceAll(
      '_',
      ' ',
    );
    final isDraft = draft['status'] == 'DRAFT';
    final isReady = draft['status'] == 'READY_TO_SYNC';
    final phone =
        party?['phoneNumber']?.toString() ??
        account?['phone']?.toString() ??
        'No phone number';
    final farmCount =
        ((payload['producer'] as Map?)?['farms'] as List?)?.length ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.withValues(alpha: .15)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Avatar(initials: _initials(displayName)),
          const SizedBox(width: 14),
          Expanded(
            child: _DraftSummary(
              name: displayName,
              phone: phone,
              isWarehouse: draft['registration_type'] == 'WAREHOUSE_OWNER',
              farmCount: farmCount,
              updatedAt: draft['updated_at']?.toString(),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              DraftStatusBadge(status: status),
              const SizedBox(height: 8),
              StockContextMenu(
                actions: [
                  StockMenuAction(
                    label: 'View details',
                    icon: Icons.visibility_outlined,
                    onTap: onView,
                  ),
                  if (isDraft || isReady)
                    StockMenuAction(
                      label: isDraft ? 'Continue editing' : 'Edit',
                      icon: Icons.edit_outlined,
                      onTap: onEdit,
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _initials(String value) => value
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word[0].toUpperCase())
      .join()
      .padRight(1, '?');
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials});
  final String initials;

  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 48,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [AppTheme.primary.withValues(alpha: .8), AppTheme.primary],
      ),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      initials,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _DraftSummary extends StatelessWidget {
  const _DraftSummary({
    required this.name,
    required this.phone,
    required this.isWarehouse,
    required this.farmCount,
    required this.updatedAt,
  });
  final String name;
  final String phone;
  final bool isWarehouse;
  final int farmCount;
  final String? updatedAt;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimary,
        ),
      ),
      const SizedBox(height: 4),
      _MetaRow(icon: Icons.phone_outlined, text: phone),
      const SizedBox(height: 3),
      Row(
        children: [
          _MetaRow(
            icon: isWarehouse ? Icons.warehouse_outlined : Icons.grass_outlined,
            text: isWarehouse
                ? 'Warehouse owner'
                : '$farmCount farm${farmCount == 1 ? '' : 's'}',
          ),
          const SizedBox(width: 10),
          _MetaRow(
            icon: Icons.access_time,
            text: _formatTime(updatedAt),
            compact: true,
          ),
        ],
      ),
    ],
  );

  static String _formatTime(String? value) {
    final date = value == null ? null : DateTime.tryParse(value);
    if (date == null) return 'Just now';
    final difference = DateTime.now().difference(date.toLocal());
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
    if (difference.inHours < 24) return '${difference.inHours}h ago';
    return '${difference.inDays}d ago';
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.text,
    this.compact = false,
  });
  final IconData icon;
  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        icon,
        size: 13,
        color: compact ? Colors.grey.shade400 : Colors.grey.shade500,
      ),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: compact ? 11 : 12,
            color: compact ? Colors.grey.shade400 : Colors.grey.shade500,
          ),
        ),
      ),
    ],
  );
}

class DraftStatusBadge extends StatelessWidget {
  const DraftStatusBadge({required this.status, super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (color, icon, label) = switch (status) {
      'APPLIED' => (AppColors.success, Icons.check_circle, 'Synced'),
      'PENDING' => (AppTheme.primary, Icons.sync, 'Syncing'),
      'REJECTED' ||
      'FAILED' => (AppColors.destructive, Icons.error_outline, 'Failed'),
      'READY TO SYNC' => (
        AppTheme.warning,
        Icons.cloud_upload_outlined,
        'Ready',
      ),
      _ => (AppTheme.warning, Icons.cloud_upload_outlined, 'Draft'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
