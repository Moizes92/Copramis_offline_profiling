import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_theme.dart';
import '../../../../shared/widgets/modals/modal_sheet.dart';
import '../../models/stock_models.dart';
import '../../providers/stock_traceability_providers.dart';
import 'stock_status_badge.dart';

class StockSubmissionCard extends StatelessWidget {
  const StockSubmissionCard({super.key, required this.item, this.onEdit});

  final StockSubmissionSummary item;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GrowerAvatar(name: item.growerName),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.eventName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.growerName?.trim().isNotEmpty == true
                      ? item.growerName!
                      : 'Grower unavailable',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 9),
                Text(
                  '${_date(item.eventDate)}  •  ${item.traceCode ?? 'No trace code'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StockStatusBadge(status: item.syncStatus),
              const SizedBox(height: 8),
              PopupMenuButton<String>(
                icon: const Icon(
                  Icons.more_vert,
                  color: AppTheme.textSecondary,
                ),
                onSelected: (value) {
                  if (value == 'view') _showDetails(context);
                  if (value == 'edit') onEdit?.call();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'view',
                    child: Text('View details'),
                  ),
                  if (onEdit != null)
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                ],
              ),
              InkWell(
                onTap: () => _showDetails(context),
                borderRadius: BorderRadius.circular(20),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showDetails(BuildContext context) {
    showCustomBottomSheet(
      context: context,
      child: StockSubmissionDetailsSheet(item: item),
    );
  }

  static String _date(String value) => value.split('T').first;
}

class StockSubmissionDetailsSheet extends ConsumerStatefulWidget {
  const StockSubmissionDetailsSheet({super.key, required this.item});

  final StockSubmissionSummary item;

  @override
  ConsumerState<StockSubmissionDetailsSheet> createState() =>
      _StockSubmissionDetailsSheetState();
}

class _StockSubmissionDetailsSheetState
    extends ConsumerState<StockSubmissionDetailsSheet> {
  late final Future<_SubmissionDetails> _details;

  @override
  void initState() {
    super.initState();
    final repo = ref.read(localStockTraceabilityRepoProvider);
    _details =
        Future.wait([
          repo.buildPayloadForSubmission(widget.item.id),
          repo.getActivitiesForEvent(widget.item.eventTypeId),
        ]).then(
          (result) => _SubmissionDetails(
            payload: result[0] as Map<String, dynamic>,
            activities: result[1] as List<StockActivity>,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_SubmissionDetails>(
      future: _details,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox(
            height: 260,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return _DetailsBody(item: widget.item, details: snapshot.data!);
      },
    );
  }
}

class _DetailsBody extends StatelessWidget {
  const _DetailsBody({required this.item, required this.details});

  final StockSubmissionSummary item;
  final _SubmissionDetails details;

  @override
  Widget build(BuildContext context) {
    final forms = (details.payload['forms'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    return ConstrainedBox(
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
                _GrowerAvatar(name: item.growerName, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.eventName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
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
            _DetailSection('Event information', [
              _DetailRow('Trace code', item.traceCode),
              _DetailRow('Event date', item.eventDate.split('T').first),
              _DetailRow('Notes', item.notes),
            ]),
            if (details.activityLabels.isNotEmpty)
              _DetailSection(
                'Activities',
                details.activityLabels
                    .map((value) => _DetailRow('Selection', value))
                    .toList(),
              ),
            ...forms.map(_formSection),
            if (item.errorMessage?.isNotEmpty == true)
              _DetailSection('Sync issue', [
                _DetailRow('Message', item.errorMessage),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _formSection(Map form) {
    final values = form['formData'] is Map ? form['formData'] as Map : const {};
    return _DetailSection(
      'Form ${form['formNo'] ?? ''}',
      values.entries
          .map(
            (entry) => _DetailRow(_label(entry.key), entry.value?.toString()),
          )
          .toList(),
    );
  }

  String _label(Object value) => value
      .toString()
      .replaceAllMapped(
        RegExp(r'([a-z])([A-Z])'),
        (match) => '${match[1]} ${match[2]}',
      )
      .replaceFirstMapped(RegExp(r'^.'), (match) => match[0]!.toUpperCase());
}

class _DetailSection extends StatelessWidget {
  const _DetailSection(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.muted,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 108,
          child: Text(
            label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            value?.isNotEmpty == true ? value! : '—',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
        ),
      ],
    ),
  );
}

class _GrowerAvatar extends StatelessWidget {
  const _GrowerAvatar({required this.name, this.size = 46});

  final String? name;
  final double size;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: size / 2,
    backgroundColor: AppColors.primary.withValues(alpha: .12),
    child: Text(
      _initials(name),
      style: const TextStyle(
        fontWeight: FontWeight.w800,
        color: AppColors.primary,
      ),
    ),
  );

  String _initials(String? value) =>
      value
          ?.trim()
          .split(RegExp(r'\s+'))
          .where((part) => part.isNotEmpty)
          .take(2)
          .map((part) => part[0].toUpperCase())
          .join() ??
      '—';
}

class _SubmissionDetails {
  const _SubmissionDetails({required this.payload, required this.activities});

  final Map<String, dynamic> payload;
  final List<StockActivity> activities;

  List<String> get activityLabels {
    final selections = (payload['activities'] as List? ?? const [])
        .whereType<Map>();
    return selections
        .map((selection) {
          final activity = activities
              .where((item) => item.id == selection['activityTypeId'])
              .firstOrNull;
          final method = activity?.methods
              .where((item) => item.id == selection['operationMethodId'])
              .firstOrNull;
          return [
            activity?.activityName,
            method?.methodName,
          ].whereType<String>().join(' — ');
        })
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();
  }
}
