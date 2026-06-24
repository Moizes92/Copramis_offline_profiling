import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/internet_status_stream_provider.dart';
import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_theme.dart';
import '../../../../shared/widgets/buttons/shared_button.dart';
import '../../../../shared/widgets/forms/custom_text_field.dart';
import '../../models/stock_schedule_models.dart';
import '../../providers/stock_schedule_providers.dart';
import '../widgets/stock_schedule_card.dart';

class StockScheduleCreatePage extends ConsumerStatefulWidget {
  const StockScheduleCreatePage({super.key});

  @override
  ConsumerState<StockScheduleCreatePage> createState() =>
      _StockScheduleCreatePageState();
}

class _StockScheduleCreatePageState
    extends ConsumerState<StockScheduleCreatePage> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  final _growersController = TextEditingController(text: '1');
  final _queue = <StockScheduleEntry>[];
  DateTime _plannedDate = DateTime.now();
  int? _editingIndex;

  @override
  void dispose() {
    _locationController.dispose();
    _growersController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasInternet = ref.watch(hasInternetConnectionProvider);
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      appBar: AppBar(
        title: const Text(
          'Create Visit Schedule',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
            children: [
              _OnlineNotice(hasInternet: hasInternet),
              const SizedBox(height: 16),
              _ScheduleStepCard(
                number: '1',
                title: 'Date',
                icon: Icons.calendar_month_outlined,
                child: _DateSelector(date: _plannedDate, onTap: _pickDate),
              ),
              const SizedBox(height: 14),
              _ScheduleStepCard(
                number: '2',
                title: 'Location',
                icon: Icons.place_outlined,
                child: CustomTextField(
                  controller: _locationController,
                  labelText: 'Visit location',
                  hintText: 'Dodoma, Chamwino, Makole',
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Visit location is required';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 14),
              _ScheduleStepCard(
                number: '3',
                title: 'Planned growers',
                icon: Icons.groups_2_outlined,
                child: CustomTextField(
                  controller: _growersController,
                  labelText: 'Number of planned growers',
                  hintText: '5',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textInputAction: TextInputAction.done,
                  validator: (value) {
                    final count = int.tryParse(value ?? '');
                    if (count == null || count < 1) {
                      return 'Enter at least 1 planned grower';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 14),
              _ScheduleStepCard(
                number: '4',
                title: 'Queue',
                icon: Icons.playlist_add_check_outlined,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SharedButton(
                      height: 46,
                      color: AppColors.primary,
                      disabled: !hasInternet,
                      onPressed: hasInternet ? _addOrUpdateEntry : null,
                      leadingIcon: Icon(
                        _editingIndex == null
                            ? Icons.add_rounded
                            : Icons.done_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      label: Text(
                        _editingIndex == null
                            ? 'Add schedule entry'
                            : 'Update schedule entry',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_queue.isEmpty)
                      Text(
                        'Add one or more visit entries before submitting.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: Colors.grey.shade600,
                        ),
                      )
                    else
                      ..._queue.indexed.map(
                        (item) => _QueuedScheduleTile(
                          index: item.$1,
                          entry: item.$2,
                          onEdit: () => _editEntry(item.$1),
                          onRemove: () => _removeEntry(item.$1),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: SharedButton(
          color: AppColors.primary,
          disabled: !hasInternet || _queue.isEmpty,
          onPressed: hasInternet && _queue.isNotEmpty ? _submitSchedules : null,
          leadingIcon: const Icon(Icons.cloud_upload_outlined),
          label: Text(
            _queue.length == 1
                ? 'Submit schedule'
                : 'Submit ${_queue.length} schedules',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _plannedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _plannedDate = picked);
    }
  }

  void _addOrUpdateEntry() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final entry = ref
        .read(stockScheduleProvider.notifier)
        .createDraft(
          plannedDate: _plannedDate,
          location: _locationController.text,
          plannedGrowers: int.tryParse(_growersController.text) ?? 1,
        );

    setState(() {
      if (_editingIndex == null) {
        _queue.add(entry);
      } else {
        _queue[_editingIndex!] = entry;
        _editingIndex = null;
      }
      _locationController.clear();
      _growersController.text = '1';
    });
  }

  void _editEntry(int index) {
    final entry = _queue[index];
    setState(() {
      _editingIndex = index;
      _plannedDate = entry.plannedDate;
      _locationController.text = entry.location;
      _growersController.text = entry.plannedGrowers.toString();
    });
  }

  void _removeEntry(int index) {
    setState(() {
      _queue.removeAt(index);
      if (_editingIndex == index) _editingIndex = null;
    });
  }

  void _submitSchedules() {
    ref.read(stockScheduleProvider.notifier).submitSchedules(_queue);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _queue.length == 1
              ? 'Schedule submitted'
              : '${_queue.length} schedules submitted',
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    Navigator.pop(context);
  }
}

class _OnlineNotice extends StatelessWidget {
  const _OnlineNotice({required this.hasInternet});

  final bool hasInternet;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: (hasInternet ? AppColors.success : AppColors.warning).withValues(
          alpha: 0.08,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (hasInternet ? AppColors.success : AppColors.warning)
              .withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        children: [
          Icon(
            hasInternet ? Icons.wifi_rounded : Icons.wifi_off_rounded,
            color: hasInternet ? AppColors.success : AppColors.warning,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              hasInternet
                  ? 'Schedules are submitted online. Queue one or more entries, then submit.'
                  : 'Planning requires internet. Stock tracing still works offline.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleStepCard extends StatelessWidget {
  const _ScheduleStepCard({
    required this.number,
    required this.title,
    required this.icon,
    required this.child,
  });

  final String number;
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  number,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Icon(icon, size: 18, color: AppColors.primary),
              const SizedBox(width: 7),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _DateSelector extends StatelessWidget {
  const _DateSelector({required this.date, required this.onTap});

  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.muted,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.event_outlined, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                formatScheduleDate(date),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const Icon(Icons.expand_more_rounded, color: AppTheme.textHint),
          ],
        ),
      ),
    );
  }
}

class _QueuedScheduleTile extends StatelessWidget {
  const _QueuedScheduleTile({
    required this.index,
    required this.entry,
    required this.onEdit,
    required this.onRemove,
  });

  final int index;
  final StockScheduleEntry entry;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.muted,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${formatScheduleDate(entry.plannedDate)} - ${entry.plannedGrowers} planned growers',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Edit',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
          IconButton(
            tooltip: 'Remove',
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}
