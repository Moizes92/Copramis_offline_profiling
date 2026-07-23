import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_theme.dart';
import '../../../../shared/widgets/buttons/shared_button.dart';
import '../../models/stock_models.dart';
import '../../providers/stock_traceability_providers.dart';
import '../widgets/stock_activity_section.dart';
import '../widgets/stock_load_error.dart';
import '../widgets/stock_dynamic_form_field.dart';
import '../widgets/stock_form_section.dart';
import '../widgets/stock_grower_selector.dart';
import '../widgets/stock_trace_details_section.dart';

class StockAddEventPage extends ConsumerStatefulWidget {
  const StockAddEventPage({super.key, required this.event});

  final StockEventType event;

  @override
  ConsumerState<StockAddEventPage> createState() => _StockAddEventPageState();
}

class _StockAddEventPageState extends ConsumerState<StockAddEventPage> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();
  final _controllers = <String, TextEditingController>{};
  final _selections = <String, dynamic>{};
  final _methodIds = <String>{};
  DateTime _eventDate = DateTime.now();
  StockGrowerSelection? _growerSelection;
  String? _activityId;
  bool _saving = false;

  @override
  void dispose() {
    _notesController.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final forms = ref.watch(stockFormsProvider(widget.event.id));
    final growers = ref.watch(stockBbtGrowersProvider);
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
        error: (error, _) =>
            StockLoadError(message: error.toString(), onRetry: _retry),
        data: (items) => growers.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) =>
              StockLoadError(message: error.toString(), onRetry: _retry),
          data: (savedGrowers) => items.isEmpty || savedGrowers.isEmpty
              ? StockLoadError(
                  message: items.isEmpty
                      ? 'No form configuration was found. Pull stock data and try again.'
                      : 'No BBT growers were found. Pull stock data and try again.',
                  onRetry: _retry,
                )
              : _formBody(items, savedGrowers),
        ),
      ),
    );
  }

  void _retry() {
    ref.invalidate(stockFormsProvider(widget.event.id));
    ref.invalidate(stockBbtGrowersProvider);
  }

  Widget _formBody(
    List<StockFormConfig> forms,
    List<Map<String, dynamic>> growers,
  ) {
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
                    title: 'Grower and crop',
                    icon: Icons.agriculture_outlined,
                    children: [
                      StockGrowerSelector(
                        growers: growers,
                        onChanged: (value) => setState(() {
                          _growerSelection = value;
                        }),
                      ),
                    ],
                  ),
                  StockFormSection(
                    title: 'Event details',
                    icon: Icons.event_note_outlined,
                    children: [
                      StockTraceDetailsSection(
                        notesController: _notesController,
                        eventDateLabel: _dateLabel,
                        onPickDate: _pickDate,
                      ),
                    ],
                  ),
                  ...forms.map(_buildForm),
                  StockActivitySection(
                    eventTypeId: widget.event.id,
                    selectedActivityId: _activityId,
                    selectedMethodIds: _methodIds,
                    onActivityChanged: (value) => setState(() {
                      _activityId = value;
                      _methodIds.clear();
                    }),
                    onMethodChanged: (id) => setState(() {
                      _methodIds.contains(id)
                          ? _methodIds.remove(id)
                          : _methodIds.add(id);
                    }),
                  ),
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

  Widget _buildForm(StockFormConfig form) => StockFormSection(
    title: form.name,
    icon: Icons.assignment_outlined,
    children: form.fields.map((field) {
      final key = _fieldKey(form, field);
      return StockDynamicFormField(
        field: field,
        controller: _controllers.putIfAbsent(key, TextEditingController.new),
        dropdownValue: _selections[key],
        checkboxValue: _selections[key] == true,
        onDropdownChanged: (value) => setState(() => _selections[key] = value),
        onCheckboxChanged: (value) => setState(() => _selections[key] = value),
      );
    }).toList(),
  );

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
    if (!(_formKey.currentState?.validate() ?? false) ||
        _growerSelection == null) {
      return;
    }
    final selection = _growerSelection!;
    setState(() => _saving = true);
    try {
      await ref
          .read(localStockTraceabilityRepoProvider)
          .saveSubmission(
            StockSubmissionDraft(
              eventTypeId: widget.event.id,
              eventCode: widget.event.eventCode,
              eventDate: _eventDate.toIso8601String(),
              growerId: selection.growerId,
              farmId: selection.farmId,
              cropId: selection.cropId,
              traceCode: selection.traceCode,
              traceabilityMasterId: selection.traceabilityMasterId,
              notes: _notesController.text.trim(),
              activities: _activityId == null
                  ? const []
                  : [
                      StockSubmissionActivityDraft(
                        activityIds: [_activityId!],
                        operationMethodIds: _methodIds.toList(),
                      ),
                    ],
              formDataByNo: {
                for (final form in forms) form.formNo: _formValues(form),
              },
            ),
          );
      ref.invalidate(stockSubmissionsForEventProvider(widget.event.id));
      ref.invalidate(stockRecentSubmissionsProvider);
      ref.invalidate(stockCountsProvider);
      ref.invalidate(stockEventsByCategoryProvider(widget.event.category));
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
      field.name: field.type == 'select' || field.type == 'boolean'
          ? _selections[_fieldKey(form, field)]
          : _controllers[_fieldKey(form, field)]?.text.trim(),
  };

  String _fieldKey(StockFormConfig form, StockFormField field) =>
      '${form.formNo}:${field.name}';
}
