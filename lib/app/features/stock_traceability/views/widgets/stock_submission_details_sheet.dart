import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/themes/app_theme.dart';
import '../../models/stock_models.dart';
import '../../providers/stock_traceability_providers.dart';
import 'stock_status_badge.dart';

class StockSubmissionDetailsSheet extends ConsumerStatefulWidget {
  const StockSubmissionDetailsSheet({super.key, required this.item});
  final StockSubmissionSummary item;

  @override
  ConsumerState<StockSubmissionDetailsSheet> createState() =>
      _StockSubmissionDetailsSheetState();
}

class _StockSubmissionDetailsSheetState
    extends ConsumerState<StockSubmissionDetailsSheet> {
  late final Future<Map<String, dynamic>> _payload;

  @override
  void initState() {
    super.initState();
    _payload = ref
        .read(localStockTraceabilityRepoProvider)
        .buildPayloadForSubmission(widget.item.id);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _payload,
    builder: (context, snapshot) {
      if (!snapshot.hasData)
        return const SizedBox(
          height: 260,
          child: Center(child: CircularProgressIndicator()),
        );
      return _Details(item: widget.item, payload: snapshot.data!);
    },
  );
}

class _Details extends StatelessWidget {
  const _Details({required this.item, required this.payload});
  final StockSubmissionSummary item;
  final Map<String, dynamic> payload;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.of(context).size.height * .8,
    ),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.eventName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      item.growerName ?? 'Grower unavailable',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
              StockStatusBadge(status: item.syncStatus),
            ],
          ),
          const SizedBox(height: 20),
          _section('Event information', [
            _row('Trace code', item.traceCode),
            _row('Event date', item.eventDate.split('T').first),
            _row('Notes', item.notes),
          ]),
          ..._forms(),
          if (item.errorMessage?.isNotEmpty == true)
            _section('Sync issue', [_row('Message', item.errorMessage)]),
        ],
      ),
    ),
  );

  List<Widget> _forms() {
    final forms = payload['forms'] as List? ?? const [];
    return forms.whereType<Map>().map((form) {
      final data = form['formData'] is Map ? form['formData'] as Map : const {};
      return _section(
        'Form ${form['formNo'] ?? ''}',
        data.entries
            .map((entry) => _row(_label(entry.key), entry.value?.toString()))
            .toList(),
      );
    }).toList();
  }

  Widget _section(String title, List<Widget> rows) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        ...rows,
      ],
    ),
  );

  Widget _row(String label, String? value) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ),
        Expanded(
          child: Text(
            value?.isNotEmpty == true ? value! : 'â€”',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  String _label(Object value) => value
      .toString()
      .replaceAllMapped(
        RegExp(r'([a-z])([A-Z])'),
        (match) => '${match[1]} ${match[2]}',
      )
      .replaceFirstMapped(RegExp(r'^.'), (match) => match[0]!.toUpperCase());
}

