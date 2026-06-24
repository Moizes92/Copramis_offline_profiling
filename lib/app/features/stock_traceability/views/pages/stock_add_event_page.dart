import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_theme.dart';
import '../../../../shared/services/location_service.dart';
import '../../../../shared/widgets/buttons/shared_button.dart';
import '../../models/stock_models.dart';
import '../../providers/stock_traceability_providers.dart';
import '../widgets/stock_activity_selector.dart';
import '../widgets/stock_add_event_banner.dart';
import '../widgets/stock_dynamic_form_field.dart';
import '../widgets/stock_form_section.dart';
import '../widgets/stock_location_capture.dart';
import '../widgets/stock_trace_details_section.dart';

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
  final _dynamicControllers = <String, TextEditingController>{};
  final _dropdownValues = <String, dynamic>{};
  final _checkboxValues = <String, bool>{};
  final _selectedActivityIds = <String>{};
  final _selectedMethodIds = <String>{};
  double? _latitude;
  double? _longitude;
  DateTime _eventDate = DateTime.now();
  bool _saving = false;
  bool _capturingLocation = false;

  @override
  void dispose() {
    _traceCodeController.dispose();
    _notesController.dispose();
    for (final controller in _dynamicControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final formsAsync = ref.watch(stockFormsProvider(widget.event.id));
    final activitiesAsync = ref.watch(stockActivitiesProvider(widget.event.id));

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      appBar: AppBar(
        title: const Text(
          'Add Stock Event',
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
        child: formsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text(error.toString())),
          data: (forms) {
            return activitiesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(child: Text(error.toString())),
              data: (activities) => Form(
                key: _formKey,
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                  children: [
                    StockAddEventBanner(event: widget.event),
                    const SizedBox(height: 18),
                    StockFormSection(
                      title: 'Trace Details',
                      icon: Icons.qr_code_2_outlined,
                      children: [
                        StockTraceDetailsSection(
                          traceCodeController: _traceCodeController,
                          notesController: _notesController,
                          eventDateLabel: _formatDate(_eventDate),
                          onPickDate: _pickDate,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    StockFormSection(
                      title: 'Activities',
                      icon: Icons.agriculture_outlined,
                      children: activities.isEmpty
                          ? [
                              Text(
                                'No activities configured for this event.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ]
                          : activities
                                .map(
                                  (activity) => StockActivitySelector(
                                    activity: activity,
                                    selectedActivityIds: _selectedActivityIds,
                                    selectedMethodIds: _selectedMethodIds,
                                    onChanged: () => setState(() {}),
                                  ),
                                )
                                .toList(),
                    ),
                    const SizedBox(height: 14),
                    if (forms.isEmpty) ...[
                      StockFormSection(
                        title: 'Dynamic Forms',
                        icon: Icons.dynamic_form_outlined,
                        children: [
                          Text(
                            'No dynamic form is configured for this event yet.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ] else
                      for (final form in forms) ...[
                        StockFormSection(
                          title: _formTitle(form),
                          icon: Icons.dynamic_form_outlined,
                          children: form.fields.isEmpty
                              ? [
                                  Text(
                                    'No fields configured for this form.',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ]
                              : form.fields
                                    .map((field) => _buildDynamicField(field))
                                    .toList(),
                        ),
                        const SizedBox(height: 14),
                      ],
                    StockFormSection(
                      title: 'Location',
                      icon: Icons.my_location_outlined,
                      children: [
                        StockLocationCapture(
                          latitude: _latitude,
                          longitude: _longitude,
                          isCapturing: _capturingLocation,
                          onCapture: _captureCurrentLocation,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(28, 8, 28, 0),
        child: SharedButton(
          isLoading: _saving,
          disabled: _saving,
          onPressed: _saving ? null : _save,
          color: AppColors.primary,
          leadingIcon: _saving
              ? null
              : const Icon(Icons.save_outlined, color: Colors.white),
          label: const Text(
            'Save ',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }

  Future<void> _captureCurrentLocation() async {
    setState(() => _capturingLocation = true);
    final result = await LocationService.getCurrentLocation();
    if (!mounted) return;
    setState(() {
      _capturingLocation = false;
      if (result.isSuccess) {
        _latitude = result.latitude;
        _longitude = result.longitude;
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isSuccess
              ? 'Coordinates captured'
              : result.error ?? 'Failed to capture coordinates',
        ),
        backgroundColor: result.isSuccess
            ? AppColors.success
            : AppColors.destructive,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildDynamicField(StockFormField field) {
    final fieldKey = '${field.formNo}.${field.name}';
    final controller = _dynamicControllers.putIfAbsent(
      fieldKey,
      () => TextEditingController(),
    );
    return StockDynamicFormField(
      field: field,
      controller: controller,
      dropdownValue: _dropdownValues[fieldKey],
      checkboxValue: _checkboxValues[fieldKey] ?? false,
      onDropdownChanged: (value) =>
          setState(() => _dropdownValues[fieldKey] = value),
      onCheckboxChanged: (value) =>
          setState(() => _checkboxValues[fieldKey] = value),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _eventDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _eventDate = picked);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);

    try {
      final forms = await ref.read(stockFormsProvider(widget.event.id).future);
      final formDataByNo = <int, Map<String, dynamic>>{};
      for (final form in forms) {
        final data = <String, dynamic>{};
        for (final field in form.fields) {
          final key = '${field.formNo}.${field.name}';
          final type = field.type.toLowerCase();
          if (type == 'dropdown' || type == 'select') {
            data[field.name] = _dropdownValues[key];
          } else if (type == 'checkbox' || type == 'boolean') {
            data[field.name] = _checkboxValues[key] ?? false;
          } else {
            final raw = _dynamicControllers[key]?.text.trim();
            data[field.name] = type == 'number' ? num.tryParse(raw ?? '') : raw;
          }
        }
        data.removeWhere((key, value) => value == null || value == '');
        formDataByNo[form.formNo] = data;
      }

      final activityDrafts = _selectedActivityIds.isEmpty
          ? <StockSubmissionActivityDraft>[]
          : [
              StockSubmissionActivityDraft(
                activityIds: _selectedActivityIds.toList(),
                operationMethodIds: _selectedMethodIds.toList(),
                activityDate: _formatDate(_eventDate),
              ),
            ];

      final draft = StockSubmissionDraft(
        eventTypeId: widget.event.id,
        eventCode: widget.event.eventCode,
        eventDate: _formatDate(_eventDate),
        traceCode: _traceCodeController.text.trim(),
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        latitude: _latitude,
        longitude: _longitude,
        activities: activityDrafts,
        formDataByNo: formDataByNo,
      );

      await ref.read(localStockTraceabilityRepoProvider).saveSubmission(draft);
      ref.invalidate(stockSubmissionsForEventProvider(widget.event.id));
      invalidateStockDashboard(ref);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Stock event saved offline'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _formatDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  String _formTitle(StockFormConfig form) {
    final name = form.name.trim().isEmpty ? 'Event Form' : form.name.trim();
    return '$name ${form.formNo}';
  }
}
