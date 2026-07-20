import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/themes/app_colors.dart';
import '../../../../core/themes/app_theme.dart';
import '../../../../shared/services/location_service.dart';
import '../../../../shared/widgets/buttons/shared_button.dart';
import '../../../../shared/widgets/forms/standard_dropdown_menu.dart';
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
  String? _selectedGrowerId;
  String? _selectedFarmId;
  String? _selectedCropId;
  String? _growerError;
  String? _farmError;
  String? _cropError;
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
    final growersAsync = ref.watch(stockBbtGrowersProvider);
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
                    growersAsync.when(
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      error: (error, _) => Text(error.toString()),
                      data: (growers) => _buildFarmContextSection(growers),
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

  Widget _buildFarmContextSection(List<Map<String, dynamic>> growers) {
    final farms = _selectedGrowerId == null
        ? const <Map<String, dynamic>>[]
        : _mapsFrom(
            growers.firstWhere(
              (grower) => grower['id']?.toString() == _selectedGrowerId,
              orElse: () => const <String, dynamic>{},
            )['farm'],
          );
    final crops = _selectedFarmId == null
        ? const <Map<String, dynamic>>[]
        : _mapsFrom(
            farms.firstWhere(
              (farm) => farm['farmId']?.toString() == _selectedFarmId,
              orElse: () => const <String, dynamic>{},
            )['crops'],
          );

    return StockFormSection(
      title: 'Farm Context',
      icon: Icons.agriculture_outlined,
      children: [
        StandardDropdownMenu(
          label: 'Grower *',
          hintText: 'Select grower',
          initialSelection: _selectedGrowerId,
          options: growers
              .where((grower) => _nonEmpty(grower['id']) != null)
              .map(
                (grower) => DropdownOption(
                  value: _nonEmpty(grower['id'])!,
                  label: _growerLabel(grower),
                ),
              )
              .toList(),
          errorText: _growerError,
          onSelected: (value) => setState(() {
            _selectedGrowerId = value;
            _selectedFarmId = null;
            _selectedCropId = null;
            _growerError = null;
            _farmError = null;
            _cropError = null;
          }),
        ),
        const SizedBox(height: 14),
        StandardDropdownMenu(
          key: ValueKey('farm-$_selectedGrowerId'),
          label: 'Farm *',
          hintText: _selectedGrowerId == null
              ? 'Select a grower first'
              : 'Select farm',
          initialSelection: _selectedFarmId,
          enabled: _selectedGrowerId != null,
          options: farms
              .asMap()
              .entries
              .where((entry) => _nonEmpty(entry.value['farmId']) != null)
              .map(
                (entry) => DropdownOption(
                  value: _nonEmpty(entry.value['farmId'])!,
                  label: _farmLabel(entry.key, entry.value),
                ),
              )
              .toList(),
          errorText: _farmError,
          onSelected: (value) => setState(() {
            _selectedFarmId = value;
            _selectedCropId = null;
            _farmError = null;
            _cropError = null;
          }),
        ),
        const SizedBox(height: 14),
        StandardDropdownMenu(
          key: ValueKey('crop-$_selectedGrowerId-$_selectedFarmId'),
          label: 'Crop *',
          hintText: _selectedFarmId == null
              ? 'Select a farm first'
              : 'Select crop',
          initialSelection: _selectedCropId,
          enabled: _selectedFarmId != null,
          options: crops
              .where((crop) => _cropId(crop) != null)
              .map(
                (crop) => DropdownOption(
                  value: _cropId(crop)!,
                  label: _nonEmpty(crop['cropName']) ?? 'Unnamed crop',
                ),
              )
              .toList(),
          errorText: _cropError,
          onSelected: (value) => setState(() {
            _selectedCropId = value;
            _cropError = null;
          }),
        ),
      ],
    );
  }

  List<Map<String, dynamic>> _mapsFrom(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  String? _nonEmpty(dynamic value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  String? _cropId(Map<String, dynamic> crop) =>
      _nonEmpty(crop['cropId']) ?? _nonEmpty(crop['id']);

  String _growerLabel(Map<String, dynamic> grower) {
    final name = _nonEmpty(grower['growerName']) ?? 'Unnamed grower';
    final phone = _nonEmpty(grower['phone']) ?? 'No phone';
    return '$name - $phone';
  }

  String _farmLabel(int index, Map<String, dynamic> farm) {
    final location = farm['location'] is Map
        ? Map<String, dynamic>.from(farm['location'] as Map)
        : const <String, dynamic>{};
    final ward = _locationName(location, 'ward', 'Ward unavailable');
    final village = _locationName(location, 'village', 'Village unavailable');
    final size = _nonEmpty(farm['totalFarmSize']) ?? 'Unknown size';
    return 'Farm ${String.fromCharCode(65 + index)} - $size ha - $ward - $village';
  }

  String _locationName(
    Map<String, dynamic> location,
    String key,
    String fallback,
  ) {
    final item = location[key];
    return item is Map ? _nonEmpty(item['name']) ?? fallback : fallback;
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
    if (_selectedGrowerId == null ||
        _selectedFarmId == null ||
        _selectedCropId == null) {
      setState(() {
        _growerError = _selectedGrowerId == null ? 'Select a grower' : null;
        _farmError = _selectedFarmId == null ? 'Select a farm' : null;
        _cropError = _selectedCropId == null ? 'Select a crop' : null;
      });
      return;
    }

    try {
      setState(() => _saving = true);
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
        growerId: _selectedGrowerId,
        farmId: _selectedFarmId,
        cropId: _selectedCropId,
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
