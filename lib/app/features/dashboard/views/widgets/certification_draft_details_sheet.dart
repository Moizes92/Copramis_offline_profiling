import 'dart:convert';

import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_detail_data.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_detail_section.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_media_viewer.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_reference_names.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_status_badge.dart';
import 'package:material_ui/material_ui.dart';

class CertificationDraftDetailsSheet extends StatelessWidget {
  const CertificationDraftDetailsSheet({
    required this.draft,
    required this.canEdit,
    super.key,
  });

  final Map<String, dynamic> draft;
  final bool canEdit;

  Future<Map?> _serverItem() async {
    final operation = draft['operation_id'];
    final itemId = draft['client_item_id'];
    if (operation is! String || itemId is! String) return null;
    final upload = await CertificationV2LocalRepository().uploadForDraft(
      operationId: operation,
      clientItemId: itemId,
    );
    if (upload == null) return null;
    final response = jsonDecode(upload['response_json'] as String? ?? '{}');
    if (response is! Map || response['items'] is! List) return null;
    for (final item in (response['items'] as List).whereType<Map>()) {
      if (item['clientItemId'] == itemId &&
          item['supersededByItemId'] == null &&
          item['correctionStatus'] != 'RESUBMITTED') {
        return item;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final payload = CertificationDraftDetailData.map(draft['payload']);
    return FutureBuilder<CertificationDraftReferenceNames>(
      future: CertificationDraftReferenceNames.load(
        payload['operationId']?.toString(),
      ),
      builder: (context, snapshot) => FutureBuilder<Map?>(
        future: _serverItem(),
        builder: (context, item) => _DraftDetails(
          draft: {...draft, 'server_item': item.data},
          canEdit: canEdit,
          references: snapshot.data ?? const CertificationDraftReferenceNames(),
        ),
      ),
    );
  }
}

class _DraftDetails extends StatelessWidget {
  const _DraftDetails({
    required this.draft,
    required this.canEdit,
    required this.references,
  });

  final Map<String, dynamic> draft;
  final bool canEdit;
  final CertificationDraftReferenceNames references;

  @override
  Widget build(BuildContext context) {
    final payload = CertificationDraftDetailData.map(draft['payload']);
    final serverItem = CertificationDraftDetailData.map(draft['server_item']);
    final party = CertificationDraftDetailData.map(payload['party']);
    final account = CertificationDraftDetailData.map(payload['account']);
    final producer = CertificationDraftDetailData.map(payload['producer']);
    final warehouse = CertificationDraftDetailData.map(payload['warehouse']);
    final storedStatus = '${draft['status'] ?? 'DRAFT'}'.replaceAll('_', ' ');
    final underReview = storedStatus == 'NEEDS REVIEW';
    final status = underReview ? 'Needs officer review' : storedStatus;
    final name = CertificationDraftDetailData.name(party, account);
    final sections = <CertificationDraftDetailSection>[
      CertificationDraftDetailSection('Application', [
        MapEntry('Status', status),
        if (CertificationDraftDetailData.hasValue(draft['client_batch_id']))
          MapEntry('Upload reference', '${draft['client_batch_id']}'),
        if (CertificationDraftDetailData.hasValue(serverItem['applicationId']))
          MapEntry('Application ID', '${serverItem['applicationId']}'),
        if (CertificationDraftDetailData.hasValue(
          serverItem['applicationStatus'],
        ))
          MapEntry(
            'Application decision',
            '${serverItem['applicationStatus']}',
          ),
        if (underReview)
          MapEntry(
            'Submission status',
            'An officer needs to review this registration.',
          ),
        MapEntry(
          'Registration type',
          CertificationDraftDetailData.registrationType(draft),
        ),
        if (references.operationName != null)
          MapEntry('Operation', references.operationName!),
      ]),
      if (CertificationDraftDetailData.hasValue(draft['error_detail']))
        CertificationDraftDetailSection('Processing message', [
          MapEntry('Message', '${draft['error_detail']}'),
        ]),
      if (payload['uploadsToReattach'] is List &&
          (payload['uploadsToReattach'] as List).isNotEmpty)
        CertificationDraftDetailSection('Documents to reattach', [
          for (final document
              in (payload['uploadsToReattach'] as List).whereType<Map>())
            MapEntry(
              '${document['field'] ?? 'Document'}',
              '${document['documentName'] ?? document['name'] ?? document['documentId'] ?? 'Reattach this document'}',
            ),
        ]),
      if (account.isNotEmpty)
        CertificationDraftDetailSection(
          'Account',
          CertificationDraftDetailData.rowsFor(account),
        ),
      if (payload['partyIdentifiers'] is Map)
        CertificationDraftDetailSection(
          'Existing profile lookup',
          CertificationDraftDetailData.rowsFor(
            CertificationDraftDetailData.map(payload['partyIdentifiers']),
          ),
        ),
      if (party.isNotEmpty)
        CertificationDraftDetailSection(
          'Business profile',
          CertificationDraftDetailData.rowsFor(party),
        ),
      if (producer.isNotEmpty)
        CertificationDraftDetailSection(
          'Producer and farms',
          CertificationDraftDetailData.producerRows(producer, references),
        ),
      if (warehouse.isNotEmpty)
        CertificationDraftDetailSection(
          'Warehouses',
          CertificationDraftDetailData.warehouseRows(warehouse, references),
        ),
      if (CertificationDraftDetailData.hasValue(payload['operationDetails']))
        CertificationDraftDetailSection('Notes', [
          MapEntry('Notes', '${payload['operationDetails']}'),
        ]),
    ].where((section) => section.rows.isNotEmpty).toList();
    final media = CertificationDraftDetailData.media(
      party,
      producer,
      payload['attributes'],
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Header(name: name, status: storedStatus, canEdit: canEdit),
            const SizedBox(height: 20),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: sections.length + (media.isEmpty ? 0 : 1),
                separatorBuilder: (_, _) => const SizedBox(height: 20),
                itemBuilder: (_, index) => index == sections.length
                    ? CertificationDraftMediaList(media: media)
                    : CertificationDraftDetailSectionView(
                        section: sections[index],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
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
            CertificationDraftStatusBadge(status: status, compact: false),
          ],
        ),
      ),
      if (canEdit)
        IconButton(
          icon: const Icon(Icons.edit_outlined),
          color: AppTheme.primary,
          tooltip: 'Edit and correct',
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
