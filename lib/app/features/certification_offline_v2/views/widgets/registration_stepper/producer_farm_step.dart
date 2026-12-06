import 'package:copramis_tool/app/core/utils/validators/file_size_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/location_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/business_name_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/numeric_validator.dart';
import 'registration_issue.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/producer_farm_draft.dart';
import 'package:copramis_tool/app/core/services/file/file_upload_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/farm_boundary_capture_field.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:copramis_tool/app/features/grower_registration/views/widgets/farm_boundary_card.dart';
import 'package:copramis_tool/app/shared/widgets/buttons/shared_button.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/farmer_photo_capture_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/multi_select_dropdown_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/standard_dropdown_menu.dart';
import 'package:copramis_tool/app/shared/widgets/modals/modal_sheet.dart';
import 'package:material_ui/material_ui.dart';

/// Captures one or more farms using the v2 `ProducerPatch.farms` contract.
class ProducerFarmStep extends StatefulWidget {
  const ProducerFarmStep({
    super.key,
    required this.operation,
    required this.crops,
    required this.villages,
    required this.wards,
    required this.farms,
    required this.onChanged,
    this.initialDraft = const {},
    this.onInputChanged,
    this.farmToEdit,
    this.onCancelEditing,
  });

  final OfflineOperation operation;
  final List<RegistrationReferenceOption> crops;
  final List<RegistrationReferenceOption> villages;
  final List<RegistrationReferenceOption> wards;
  final List<ProducerFarmDraft> farms;
  final ValueChanged<List<ProducerFarmDraft>> onChanged;
  final Map<String, dynamic> initialDraft;
  final VoidCallback? onInputChanged;
  final ProducerFarmDraft? farmToEdit;
  final VoidCallback? onCancelEditing;

  @override
  State<ProducerFarmStep> createState() => _ProducerFarmStepState();
}

class _ProducerFarmStepState
    extends RegistrationSiteEditorState<ProducerFarmStep>
    with AutomaticKeepAliveClientMixin {
  final _name = TextEditingController();
  final _area = TextEditingController();
  final _cultivatedArea = TextEditingController();
  final _landTenureOther = TextEditingController();
  String? _wardId;
  String? _villageId;
  String? _landTenure;
  String? _farmingPractice;
  List<String> _cropIds = [];
  List<BoundaryPoint> _boundary = [];
  String? _boundaryCaptureMethod;
  FileUploadResult? _surveyDocument;
  FileUploadResult? _farmPhoto;
  int _photoFieldVersion = 0;
  bool _showErrors = false;
  bool _openingEdit = false;
  final _fieldAnchors = <String, GlobalKey>{};

  @override
  Map<String, dynamic> get draftValues => {
    if (_name.text.isNotEmpty) 'name': _name.text,
    if (_area.text.isNotEmpty) 'area': _area.text,
    if (_cultivatedArea.text.isNotEmpty) 'cultivatedArea': _cultivatedArea.text,
    if (_landTenureOther.text.isNotEmpty)
      'landTenureOther': _landTenureOther.text,
    if (_wardId != null) 'wardId': _wardId,
    if (_villageId != null) 'villageId': _villageId,
    if (_landTenure != null) 'landTenure': _landTenure,
    if (_farmingPractice != null) 'farmingPractice': _farmingPractice,
    if (_cropIds.isNotEmpty) 'cropIds': _cropIds,
    if (_boundary.isNotEmpty)
      'boundary': _boundary.map((point) => point.toJson()).toList(),
    if (_boundaryCaptureMethod != null)
      'boundaryCaptureMethod': _boundaryCaptureMethod,
    if (_surveyDocument != null) 'surveyDocument': _surveyDocument!.toJson(),
    if (_farmPhoto != null) 'farmPhoto': _farmPhoto!.toJson(),
  };

  @override
  void initState() {
    super.initState();
    final farm = widget.farmToEdit;
    final draft = farm == null
        ? widget.initialDraft
        : <String, dynamic>{
            'name': farm.name,
            'area': farm.areaValue.toString(),
            'cultivatedArea': farm.cultivatedAreaValue?.toString() ?? '',
            'wardId': farm.wardId,
            'villageId': farm.villageId,
            'landTenure': farm.landTenureCode,
            'landTenureOther': farm.landTenureOther ?? '',
            'farmingPractice': farm.farmingPractice,
            'cropIds': [...farm.cropIds],
            'boundary': farm.boundaryPoints,
            'boundaryCaptureMethod': farm.boundaryCaptureMethod,
            if (farm.surveyDocument != null)
              'surveyDocument': farm.surveyDocument!.toJson(),
            if (farm.farmPhoto != null) 'farmPhoto': farm.farmPhoto!.toJson(),
          };
    _name.text = draft['name'] as String? ?? '';
    _area.text = draft['area'] as String? ?? '';
    _cultivatedArea.text = draft['cultivatedArea'] as String? ?? '';
    _landTenureOther.text = draft['landTenureOther'] as String? ?? '';
    _wardId = draft['wardId'] as String?;
    _villageId = draft['villageId'] as String?;
    _landTenure = draft['landTenure'] as String?;
    _farmingPractice = draft['farmingPractice'] as String?;
    _cropIds = (draft['cropIds'] as List? ?? const [])
        .whereType<String>()
        .toList();
    _boundary = (draft['boundary'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (point) => BoundaryPoint(
            latitude: (point['latitude'] as num).toDouble(),
            longitude: (point['longitude'] as num).toDouble(),
            order: point['order'] as int?,
          ),
        )
        .toList();
    _boundaryCaptureMethod = draft['boundaryCaptureMethod'] as String?;
    final survey = draft['surveyDocument'];
    if (survey is Map<String, dynamic>) {
      _surveyDocument = FileUploadResult.fromJson(survey);
    }
    final photo = draft['farmPhoto'];
    if (photo is Map<String, dynamic>) {
      _farmPhoto = FileUploadResult.fromJson(photo);
    }
    for (final field in [_name, _area, _cultivatedArea, _landTenureOther]) {
      field.addListener(() {
        setState(() {});
        _notifyInputChanged();
      });
    }
  }

  @override
  Map<String, String> get fieldIssues {
    final issues = <String, String>{};
    void check(String target, String? message) {
      if (message != null) issues[target] = message;
    }

    check('site.ward', validateWard(_wardId));
    check('site.village', validateVillage(_villageId));
    if (_wardId != null && !widget.wards.any((ward) => ward.id == _wardId)) {
      check('site.ward', 'Select a ward available for this operation.');
    }
    if (_villageId != null &&
        !_villagesForWard.any((village) => village.id == _villageId)) {
      check('site.village', 'Select a village within the selected ward.');
    }
    check(
      'site.name',
      validateBusinessName(_name.text, label: 'Farm name', required: false),
    );
    check(
      'site.area',
      validateNumeric(_area.text, label: 'Farm area', positive: true),
    );
    check(
      'site.cultivated',
      validateNumeric(
        _cultivatedArea.text,
        label: 'Cultivated area',
        required: false,
        positive: true,
        max: double.tryParse(_area.text),
      ),
    );
    if (!const ['OWN', 'LEASE', 'COMMUNAL', 'OTHER'].contains(_landTenure)) {
      check('site.tenure', 'Select the land ownership.');
    }
    if (_landTenure == 'OTHER' && _landTenureOther.text.trim().isEmpty) {
      check('site.other', 'Describe the land ownership.');
    }
    if (_cropIds.isEmpty ||
        _cropIds.any((id) => !widget.crops.any((crop) => crop.id == id))) {
      check('site.crops', 'Select at least one available crop.');
    }
    if (!_farmingPractices.any(
      (practice) => practice.value == _farmingPractice,
    )) {
      check('site.practice', 'Select a farming practice.');
    }
    if (_boundary.length < 3) {
      check('site.boundary', 'Capture at least three farm boundary corners.');
    } else if (_boundary.any(
      (point) => validateCoordinates(point.latitude, point.longitude) != null,
    )) {
      check('site.boundary', 'Capture valid farm boundary coordinates.');
    } else if (_boundaryCaptureMethod == 'MANUAL_ENTRY' &&
        _surveyDocument == null) {
      check('site.boundary', 'Attach evidence for the manual boundary.');
    } else {
      check('site.boundary', validateFileSize(_surveyDocument?.fileSize));
    }
    check(
      'site.photo',
      _farmPhoto == null
          ? 'Add a farm photo.'
          : validateFileSize(_farmPhoto!.fileSize),
    );
    return issues;
  }

  void _notifyInputChanged() => widget.onInputChanged?.call();

  void _updateEditor(VoidCallback fn) {
    super.setState(fn);
    _notifyInputChanged();
  }

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    _cultivatedArea.dispose();
    _landTenureOther.dispose();
    super.dispose();
  }

  List<RegistrationReferenceOption> get _villagesForWard => widget.villages
      .where((village) => village.wardId == null || village.wardId == _wardId)
      .toList();

  void _addFarm() {
    final area = double.tryParse(_area.text.trim());
    final cultivated = double.tryParse(_cultivatedArea.text.trim());
    if (fieldIssues.isNotEmpty) {
      _updateEditor(() {
        _showErrors = true;
      });
      return;
    }
    final farm = ProducerFarmDraft(
      name: _name.text.trim(),
      wardId: _wardId!,
      villageId: _villageId,
      areaValue: area!,
      areaUnit: widget.farmToEdit?.areaUnit ?? 'ACRES',
      cultivatedAreaValue: cultivated,
      landTenureCode: _landTenure!,
      landTenureOther: _landTenure == 'OTHER'
          ? _landTenureOther.text.trim()
          : null,
      farmingPractice: _farmingPractice,
      cropIds: _cropIds,
      locationIds:
          widget.farmToEdit != null &&
              _wardId == widget.farmToEdit!.wardId &&
              _villageId == widget.farmToEdit!.villageId
          ? Map<String, dynamic>.from(widget.farmToEdit!.locationIds)
          : _locationIds,
      boundaryPoints: [
        for (final point in _boundary)
          {'latitude': point.latitude, 'longitude': point.longitude},
      ],
      boundaryCaptureMethod: _boundaryCaptureMethod,
      surveyDocument: _surveyDocument,
      farmPhoto: _farmPhoto,
    );
    widget.onChanged([...widget.farms, farm]);
    if (widget.farmToEdit == null) _reset();
  }

  Future<void> _editFarm(int index) async {
    if (_openingEdit) return;
    _openingEdit = true;
    final original = widget.farms[index];
    try {
      final updated = await showCustomBottomSheet<ProducerFarmDraft>(
        context: context,
        fixedHeight: MediaQuery.sizeOf(context).height * .9,
        child: Builder(
          builder: (sheetContext) => ProducerFarmStep(
            operation: widget.operation,
            crops: widget.crops,
            villages: widget.villages,
            wards: widget.wards,
            farms: const [],
            farmToEdit: original,
            onChanged: (farms) => Navigator.of(sheetContext).pop(farms.single),
            onCancelEditing: () => Navigator.of(sheetContext).pop(),
          ),
        ),
      );
      if (!mounted || updated == null) return;
      final currentIndex = widget.farms.indexOf(original);
      if (currentIndex < 0) return;
      final farms = [...widget.farms];
      farms[currentIndex] = updated;
      widget.onChanged(farms);
    } finally {
      _openingEdit = false;
    }
  }

  Map<String, dynamic> get _locationIds {
    final village = _villagesForWard.where((item) => item.id == _villageId);
    if (village.isEmpty) return const {};
    final data = village.first.data;
    return {
      'regionId': data['regionId'],
      'districtId': data['districtId'],
      'councilId': data['councilId'],
    };
  }

  void _reset() => _updateEditor(() {
    _name.clear();
    _area.clear();
    _cultivatedArea.clear();
    _landTenureOther.clear();
    _wardId = null;
    _villageId = null;
    _landTenure = null;
    _farmingPractice = null;
    _cropIds = [];
    _boundary = [];
    _boundaryCaptureMethod = null;
    _surveyDocument = null;
    _farmPhoto = null;
    _photoFieldVersion++;
    _showErrors = false;
  });

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final body = RegistrationStepBody(
      title: widget.farmToEdit == null ? 'Farm details' : 'Edit farm',
      subtitle:
          'Add every farm for this producer. The farm must be in a ward assigned to your operation.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomTextField(controller: _name, labelText: 'Farm name (optional)'),
          const SizedBox(height: 14),
          RegistrationField(
            'site.ward',
            child: StandardDropdownMenu(
              key: ValueKey(_wardId),
              initialSelection: _wardId,
              label: 'Farm location ward',
              hintText: 'Select ward',
              options: widget.wards
                  .map(
                    (ward) => DropdownOption(value: ward.id, label: ward.label),
                  )
                  .toList(),
              onSelected: (value) => _updateEditor(() {
                _wardId = value;
                _villageId = null;
              }),
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'site.village',
            child: StandardDropdownMenu(
              key: ValueKey('${_wardId}_$_villageId'),
              initialSelection: _villageId,
              label: 'Village',
              hintText: 'Select village',
              options: _villagesForWard
                  .map(
                    (village) =>
                        DropdownOption(value: village.id, label: village.label),
                  )
                  .toList(),
              enabled: _wardId != null,
              onSelected: (value) => _updateEditor(() => _villageId = value),
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'site.area',
            child: CustomTextField(
              controller: _area,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              labelText:
                  'Farm area (${(widget.farmToEdit?.areaUnit ?? 'ACRES').toLowerCase()})',
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'site.cultivated',
            child: CustomTextField(
              controller: _cultivatedArea,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              labelText: 'Cultivated area (optional)',
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'site.tenure',
            child: StandardDropdownMenu(
              label: 'Land ownership',
              hintText: 'Select ownership',
              initialSelection: _landTenure,
              options: const [
                DropdownOption(value: 'OWN', label: 'Own'),
                DropdownOption(value: 'LEASE', label: 'Lease'),
                DropdownOption(value: 'COMMUNAL', label: 'Communal'),
                DropdownOption(value: 'OTHER', label: 'Other'),
              ],
              onSelected: (value) => _updateEditor(() => _landTenure = value),
            ),
          ),
          if (_landTenure == 'OTHER') ...[
            const SizedBox(height: 14),
            RegistrationField(
              'site.other',
              child: CustomTextField(
                controller: _landTenureOther,
                labelText: 'Describe land ownership',
              ),
            ),
          ],
          const SizedBox(height: 14),
          RegistrationField(
            'site.crops',
            child: MultiSelectDropdownField(
              label: 'Crops',
              hintText: 'Select crops grown on this farm',
              options: widget.crops
                  .map(
                    (crop) => DropdownOption(value: crop.id, label: crop.label),
                  )
                  .toList(),
              selectedValues: _cropIds,
              onChanged: (value) => _updateEditor(() => _cropIds = value),
            ),
          ),
          const SizedBox(height: 18),
          RegistrationField(
            'site.practice',
            child: StandardDropdownMenu(
              label: 'Farming practice',
              hintText: 'Select the dominant farming practice',
              initialSelection: _farmingPractice,
              options: _farmingPractices,
              onSelected: (value) =>
                  _updateEditor(() => _farmingPractice = value),
            ),
          ),
          const SizedBox(height: 18),
          RegistrationField(
            'site.boundary',
            child: FarmBoundaryCaptureField(
              value: FarmBoundaryCaptureValue(
                points: _boundary,
                method: _boundaryCaptureMethod,
                surveyDocument: _surveyDocument,
              ),
              onChanged: (value) => _updateEditor(() {
                _boundary = value.points;
                _boundaryCaptureMethod = value.method;
                _surveyDocument = value.surveyDocument;
              }),
            ),
          ),
          const SizedBox(height: 12),
          RegistrationField(
            'site.photo',
            child: FarmerPhotoCaptureField(
              key: ValueKey('farm-photo-$_photoFieldVersion'),
              labelText: 'Farm photo / Picha ya shamba',
              required: true,
              initialFile: _farmPhoto,
              onFileChanged: (photo) => _updateEditor(() => _farmPhoto = photo),
            ),
          ),
          const SizedBox(height: 12),
          RegistrationField(
            'site.add',
            child: SharedButton(
              onPressed: _addFarm,
              leadingIcon: Icon(
                widget.farmToEdit == null ? Icons.add : Icons.save_outlined,
              ),
              label: Text(
                widget.farmToEdit != null
                    ? 'Save changes'
                    : widget.farms.isEmpty
                    ? 'Add farm'
                    : 'Add another farm',
              ),
              type: ButtonType.outlined,
              borderColor: Theme.of(context).colorScheme.primary,
              height: 52,
            ),
          ),
          if (widget.farmToEdit != null)
            TextButton(
              onPressed: widget.onCancelEditing,
              child: const Text('Cancel'),
            ),
          if (widget.farmToEdit == null && draftValues.isNotEmpty)
            TextButton(
              onPressed: _reset,
              child: const Text('Clear unfinished farm'),
            ),
          if (widget.farmToEdit == null && widget.farms.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Add at least one farm before submitting.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
          if (widget.farms.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'Added farms (${widget.farms.length})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (var index = 0; index < widget.farms.length; index++)
              RegistrationField(
                'site.farm.$index',
                child: Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(widget.farms[index].name),
                        subtitle: Text(
                          '${widget.farms[index].areaValue} ${widget.farms[index].areaUnit} · ${widget.farms[index].cropIds.length} crop(s) · ${_practiceLabel(widget.farms[index].farmingPractice)}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              tooltip: 'Edit farm',
                              onPressed: () => _editFarm(index),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: 'Remove farm',
                              onPressed: () {
                                final farms = [...widget.farms]
                                  ..removeAt(index);
                                widget.onChanged(farms);
                              },
                            ),
                          ],
                        ),
                      ),
                      if (widget.farms[index].farmingPractice
                              ?.trim()
                              .isNotEmpty !=
                          true)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          child: StandardDropdownMenu(
                            label: 'Farming practice for Farm ${index + 1}',
                            initialSelection: null,
                            hintText: 'Select farming practice',
                            options: _farmingPractices,
                            onSelected: (value) {
                              if (value == null) return;
                              final farms = [...widget.farms];
                              farms[index] = farms[index].withFarmingPractice(
                                value,
                              );
                              widget.onChanged(farms);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
    final scope = RegistrationIssueScope.of(context);
    return RegistrationIssueScope(
      anchorFor:
          scope?.anchorFor ??
          (target) => _fieldAnchors.putIfAbsent(target, GlobalKey.new),
      showAll: _showErrors || (scope?.showAll ?? false),
      issues: {
        if (_showErrors || draftValues.isNotEmpty || widget.farms.isEmpty)
          ...fieldIssues,
        ...?scope?.issues,
      },
      child: body,
    );
  }

  static const _farmingPractices = [
    DropdownOption(value: 'MONOCULTURE_FARMING', label: 'Monoculture farming'),
    DropdownOption(value: 'CROP_ROTATION', label: 'Crop rotation'),
    DropdownOption(value: 'MIXED_FARMING', label: 'Mixed farming'),
    DropdownOption(value: 'INTERCROPPING', label: 'Intercropping'),
    DropdownOption(
      value: 'CONSERVATION_AGRICULTURE',
      label: 'Conservation agriculture',
    ),
  ];

  String _practiceLabel(String? practice) => switch (practice) {
    'MONOCULTURE_FARMING' => 'Monoculture',
    'CROP_ROTATION' => 'Crop rotation',
    'MIXED_FARMING' => 'Mixed farming',
    'INTERCROPPING' => 'Intercropping',
    'CONSERVATION_AGRICULTURE' => 'Conservation',
    _ => 'Practice required',
  };
}
