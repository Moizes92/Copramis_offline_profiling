import 'package:copramis_tool/app/core/themes/app_colors.dart';
import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:flutter/material.dart';

class CertificationDraftDetailsSheet extends StatelessWidget {
  const CertificationDraftDetailsSheet({
    required this.draft,
    required this.canEdit,
    super.key,
  });

  final Map<String, dynamic> draft;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final payload = draft['payload'] as Map<String, dynamic>? ?? const {};
    final registrationType = draft['registration_type'] == 'WAREHOUSE_OWNER'
        ? 'Warehouse owner'
        : 'Producer';
    final status = (draft['status']?.toString() ?? 'DRAFT').replaceAll(
      '_',
      ' ',
    );
    final party = payload['party'] as Map<String, dynamic>? ?? const {};
    final account = payload['account'] as Map<String, dynamic>? ?? const {};
    final name = party['legalName']?.toString().trim().isNotEmpty == true
        ? party['legalName'].toString()
        : [account['firstName'], account['lastName']]
              .whereType<String>()
              .where((value) => value.trim().isNotEmpty)
              .join(' ');
    final sections = <_DetailSection>[
      _DetailSection('Application', [
        MapEntry('Status', status),
        MapEntry('Registration type', registrationType),
        ..._rows({
          'accountStatus': payload['accountStatus'],
          'operationId': payload['operationId'],
          'wardId': payload['wardId'],
        }),
      ]),
      if (payload['account'] is Map)
        _DetailSection('Account', _rows(payload['account'] as Map)),
      if (payload['partyIdentifiers'] is Map)
        _DetailSection(
          'Existing profile lookup',
          _rows(payload['partyIdentifiers'] as Map),
        ),
      if (payload['party'] is Map)
        _DetailSection('Profile', _rows(payload['party'] as Map)),
      if (payload['producer'] is Map)
        _DetailSection('Producer and farms', _rows(payload['producer'] as Map)),
      if (payload['warehouse'] is Map)
        _DetailSection('Warehouse', _rows(payload['warehouse'] as Map)),
      if (payload['attributes'] is List)
        _DetailSection(
          'Additional details',
          _rows({'attributes': payload['attributes']}),
        ),
      if (payload['operationDetails']?.toString().trim().isNotEmpty == true)
        _DetailSection('Notes', _rows({'notes': payload['operationDetails']})),
    ].where((section) => section.rows.isNotEmpty).toList();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Header(
              name: name.isEmpty ? 'New application' : name,
              status: status,
              canEdit: canEdit,
            ),
            const SizedBox(height: 20),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: sections.length,
                separatorBuilder: (_, _) => const SizedBox(height: 20),
                itemBuilder: (_, index) =>
                    _DetailSectionView(section: sections[index]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static List<MapEntry<String, String>> _rows(
    Map<dynamic, dynamic> source, {
    String prefix = '',
  }) {
    final rows = <MapEntry<String, String>>[];
    source.forEach((rawKey, value) {
      final key = rawKey.toString();
      if (value == null ||
          value.toString().trim().isEmpty ||
          key.toLowerCase().contains('base64') ||
          key == 'fileContent') {
        return;
      }
      final label = prefix.isEmpty ? _label(key) : '$prefix · ${_label(key)}';
      if (value is Map) {
        rows.addAll(_rows(Map<dynamic, dynamic>.from(value), prefix: label));
      } else if (value is List) {
        for (var index = 0; index < value.length; index++) {
          final item = value[index];
          final itemLabel = '$label ${index + 1}';
          if (item is Map) {
            rows.addAll(
              _rows(Map<dynamic, dynamic>.from(item), prefix: itemLabel),
            );
          }
          if (item is! Map &&
              item != null &&
              item.toString().trim().isNotEmpty) {
            rows.add(MapEntry(itemLabel, item.toString()));
          }
        }
      } else {
        rows.add(MapEntry(label, value.toString()));
      }
    });
    return rows;
  }

  static String _label(String value) => value
      .replaceAllMapped(
        RegExp(r'([a-z])([A-Z])'),
        (match) => '${match[1]} ${match[2]}',
      )
      .replaceAll('_', ' ')
      .replaceFirstMapped(RegExp(r'^.'), (match) => match[0]!.toUpperCase());
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.status,
    required this.canEdit,
  });
  final String name;
  final String status;
  final bool canEdit;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.primary.withValues(alpha: .8), AppTheme.primary],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          _initials(name),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            _StatusBadge(status: status),
          ],
        ),
      ),
      if (canEdit)
        IconButton(
          icon: const Icon(Icons.edit_outlined),
          color: AppTheme.primary,
          tooltip: 'Edit registration',
          onPressed: () => Navigator.pop(context, true),
        ),
    ],
  );

  static String _initials(String value) => value
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word[0].toUpperCase())
      .join()
      .padRight(1, '?');
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailSection {
  const _DetailSection(this.title, this.rows);
  final String title;
  final List<MapEntry<String, String>> rows;
}

class _DetailSectionView extends StatelessWidget {
  const _DetailSectionView({required this.section});
  final _DetailSection section;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        section.title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      ...section.rows.map(
        (detail) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  detail.key,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  detail.value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
