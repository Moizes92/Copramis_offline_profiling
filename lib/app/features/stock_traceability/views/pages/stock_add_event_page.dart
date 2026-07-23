import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_theme.dart';
import '../../../../shared/widgets/buttons/shared_button.dart';
import '../../models/stock_models.dart';
import '../../providers/stock_traceability_providers.dart';
import '../widgets/stock_dynamic_form_field.dart';
import '../widgets/stock_form_section.dart';
import '../widgets/stock_trace_details_section.dart';

/// Records one stock event locally, ready for the next sync.
class StockAddEventPage extends ConsumerStatefulWidget {
  const StockAddEventPage({super.key, required this.event});

  final StockEventType event;

  @override
  ConsumerState<StockAddEventPage> createState() => _StockAddEventPageState();
}

class _StockAddEventPageState extends ConsumerState<StockAddEventPage> {
  final _formKey = GlobalKey<FormState>();
  final _traceCodeController = TextEditingController();
  final _notesController = TextEditingController();
  final _controllers = <String, TextEditingController>{};
  final _selections = <String, dynamic>{};
  DateTime _eventDate = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _traceCodeController.dispose();
    _notesController.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final forms = ref.watch(stockFormsProvider(widget.event.id));
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      appBar: AppBar(
        title: Text(widget.event.eventName),
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppTheme.textPrimary),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: forms.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _LoadError(
          message: error.toString(),
          onRetry: () => ref.invalidate(stockFormsProvider(widget.event.id)),
        ),
        data: (items) => items.isEmpty
            ? _LoadError(
                message:
                    'No form configuration was found for this event. Pull the latest stock config and try again.',
                onRetry: () =>
                    ref.invalidate(stockFormsProvider(widget.event.id)),
              )
            : _formBody(forms: items),
      ),
    );
  }

  Widget _formBody({required List<StockFormConfig> forms}) {
    return SafeArea(
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                children: [
                  StockFormSection(
                    title: 'Event details',
                    icon: Icons.event_note_outlined,
                    children: [
                      StockTraceDetailsSection(
                        traceCodeController: _traceCodeController,
                        notesController: _notesController,
                        eventDateLabel: _dateLabel,
                        onPickDate: _pickDate,
                      ),
                    ],
                  ),
                  ...forms.map(_buildForm),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: SharedButton(
                onPressed: _saving ? null : () => _save(forms),
                isLoading: _saving,
                color: AppColors.primary,
                leadingIcon: const Icon(Icons.save_outlined),
                label: const Text(
                  'Save Offline Event',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(StockFormConfig form) {
    return StockFormSection(
      title: form.name,
      icon: Icons.assignment_outlined,
      children: form.fields.map((field) {
        final key = _fieldKey(form, field);
        return StockDynamicFormField(
          field: field,
          controller: _controllers.putIfAbsent(key, TextEditingController.new),
          dropdownValue: _selections[key],
          checkboxValue: _selections[key] as bool? ?? false,
          onDropdownChanged: (value) =>
              setState(() => _selections[key] = value),
          onCheckboxChanged: (value) =>
              setState(() => _selections[key] = value),
        );
      }).toList(),
    );
  }

  String get _dateLabel =>
      MaterialLocalizations.of(context).formatMediumDate(_eventDate);

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _eventDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (date != null) setState(() => _eventDate = date);
  }

  Future<void> _save(List<StockFormConfig> forms) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(localStockTraceabilityRepoProvider)
          .saveSubmission(
            StockSubmissionDraft(
              eventTypeId: widget.event.id,
              eventCode: widget.event.eventCode,
              eventDate: _eventDate.toIso8601String(),
              traceCode: _traceCodeController.text.trim(),
              notes: _notesController.text.trim(),
              formDataByNo: {
                for (final form in forms) form.formNo: _formValues(form),
              },
            ),
          );
      ref.invalidate(stockSubmissionsForEventProvider(widget.event.id));
      ref.invalidate(stockRecentSubmissionsProvider);
      ref.invalidate(stockCountsProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stock event saved for offline sync.')),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save this stock event.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Map<String, dynamic> _formValues(StockFormConfig form) => {
    for (final field in form.fields)
      field.name: _valueFor(_fieldKey(form, field), field),
  };

  dynamic _valueFor(String key, StockFormField field) {
    if (field.type == 'select' || field.type == 'boolean') {
      return _selections[key];
    }
    return _controllers[key]?.text.trim();
  }

  String _fieldKey(StockFormConfig form, StockFormField field) =>
      '${form.formNo}:${field.name}';
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.assignment_late_outlined, size: 48),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          SharedButton(
            onPressed: onRetry,
            mainAxisSize: MainAxisSize.min,
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}
