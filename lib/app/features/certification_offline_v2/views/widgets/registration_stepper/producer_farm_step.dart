import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/producer_farm_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:copramis_tool/app/features/grower_registration/views/widgets/farm_boundary_card.dart';
import 'package:copramis_tool/app/shared/widgets/buttons/shared_button.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/multi_select_dropdown_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/standard_dropdown_menu.dart';
import 'package:flutter/material.dart';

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
    this.showErrors = false,
    this.validationTrigger = 0,
  });

  final OfflineOperation operation;
  final List<RegistrationReferenceOption> crops;
  final List<RegistrationReferenceOption> villages;
  final List<RegistrationReferenceOption> wards;
  final List<ProducerFarmDraft> farms;
  final ValueChanged<List<ProducerFarmDraft>> onChanged;
  final bool showErrors;
  final int validationTrigger;

  @override
  State<ProducerFarmStep> createState() => _ProducerFarmStepState();
}

class _ProducerFarmStepState extends State<ProducerFarmStep>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _area = TextEditingController();
  final _cultivatedArea = TextEditingController();
  final _landTenureOther = TextEditingController();
  String? _wardId;
  String? _villageId;
  String _areaUnit = 'ACRES';
  String _landTenure = 'OWN';
  String? _farmingPractice;
  List<String> _cropIds = [];
  List<BoundaryPoint> _boundary = [];
  bool _showErrors = false;

  bool get _shouldShowErrors => _showErrors || widget.showErrors;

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
    final invalid =
        !(_formKey.currentState?.validate() ?? false) ||
        _wardId == null ||
        _villageId == null ||
        area == null ||
        area <= 0 ||
        _cropIds.isEmpty ||
        _farmingPractice == null ||
        (cultivated != null && cultivated > area) ||
        (_landTenure == 'OTHER' && _landTenureOther.text.trim().isEmpty);
    if (invalid) {
      setState(() => _showErrors = true);
      return;
    }
    final farm = ProducerFarmDraft(
      name: _name.text.trim(),
      wardId: _wardId!,
      villageId: _villageId,
      areaValue: area,
      areaUnit: _areaUnit,
      cultivatedAreaValue: cultivated,
      landTenureCode: _landTenure,
      landTenureOther: _landTenure == 'OTHER'
          ? _landTenureOther.text.trim()
          : null,
      farmingPractice: _farmingPractice,
      cropIds: _cropIds,
      locationIds: _locationIds,
      boundaryPoints: [
        for (final point in _boundary)
          {'latitude': point.latitude, 'longitude': point.longitude},
      ],
    );
    widget.onChanged([...widget.farms, farm]);
    _reset();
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

  void _reset() => setState(() {
    _name.clear();
    _area.clear();
    _cultivatedArea.clear();
    _landTenureOther.clear();
    _wardId = null;
    _villageId = null;
    _areaUnit = 'ACRES';
    _landTenure = 'OWN';
    _farmingPractice = null;
    _cropIds = [];
    _boundary = [];
    _showErrors = false;
  });

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RegistrationStepBody(
      title: 'Farm details',
      subtitle:
          'Add every farm for this producer. The farm must be in a ward assigned to your operation.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CustomTextField(
              controller: _name,
              labelText: 'Farm name',
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter the farm name'
                  : null,
              validationTrigger: widget.validationTrigger,
            ),
            const SizedBox(height: 14),
            StandardDropdownMenu(
              key: ValueKey(_wardId),
              initialSelection: _wardId,
              label: 'Farm location ward',
              hintText: 'Select ward',
              options: widget.wards
                  .map(
                    (ward) => DropdownOption(value: ward.id, label: ward.label),
                  )
                  .toList(),
              onSelected: (value) => setState(() {
                _wardId = value;
                _villageId = null;
              }),
              errorText: _shouldShowErrors && _wardId == null
                  ? 'Select the farm location ward.'
                  : null,
            ),
            const SizedBox(height: 14),
            StandardDropdownMenu(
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
              onSelected: (value) => setState(() => _villageId = value),
              errorText: _shouldShowErrors && _villageId == null
                  ? 'Select the village.'
                  : null,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: CustomTextField(
                    controller: _area,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    labelText: 'Farm area',
                    validator: (value) {
                      final area = double.tryParse(value?.trim() ?? '');
                      return area == null || area <= 0
                          ? 'Enter an area greater than zero.'
                          : null;
                    },
                    validationTrigger: widget.validationTrigger,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StandardDropdownMenu(
                    label: 'Unit',
                    hintText: 'Select unit',
                    initialSelection: _areaUnit,
                    options: const [
                      DropdownOption(value: 'ACRES', label: 'Acres'),
                      DropdownOption(value: 'HECTARES', label: 'Hectares'),
                    ],
                    onSelected: (value) =>
                        setState(() => _areaUnit = value ?? 'ACRES'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            CustomTextField(
              controller: _cultivatedArea,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              labelText: 'Cultivated area (optional)',
              validator: (value) {
                if (value == null || value.trim().isEmpty) return null;
                final cultivated = double.tryParse(value.trim());
                final area = double.tryParse(_area.text.trim());
                if (cultivated == null || cultivated < 0) {
                  return 'Enter a valid cultivated area.';
                }
                if (area != null && cultivated > area) {
                  return 'Cannot exceed the farm area.';
                }
                return null;
              },
              validationTrigger: widget.validationTrigger,
            ),
            const SizedBox(height: 14),
            StandardDropdownMenu(
              label: 'Land tenure',
              hintText: 'Select tenure',
              initialSelection: _landTenure,
              options: const [
                DropdownOption(value: 'OWN', label: 'Own'),
                DropdownOption(value: 'LEASE', label: 'Lease'),
                DropdownOption(value: 'COMMUNAL', label: 'Communal'),
                DropdownOption(value: 'OTHER', label: 'Other'),
              ],
              onSelected: (value) =>
                  setState(() => _landTenure = value ?? 'OWN'),
            ),
            if (_landTenure == 'OTHER') ...[
              const SizedBox(height: 14),
              CustomTextField(
                controller: _landTenureOther,
                labelText: 'Describe land tenure',
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Describe the land tenure.'
                    : null,
                validationTrigger: widget.validationTrigger,
              ),
            ],
            const SizedBox(height: 14),
            MultiSelectDropdownField(
              label: 'Crops',
              hintText: 'Select crops grown on this farm',
              options: widget.crops
                  .map(
                    (crop) => DropdownOption(value: crop.id, label: crop.label),
                  )
                  .toList(),
              selectedValues: _cropIds,
              onChanged: (value) => setState(() => _cropIds = value),
              errorText: _shouldShowErrors && _cropIds.isEmpty
                  ? 'Select at least one crop.'
                  : null,
            ),
            const SizedBox(height: 18),
            StandardDropdownMenu(
              label: 'Farming practice',
              hintText: 'Select the dominant farming practice',
              initialSelection: _farmingPractice,
              options: const [
                DropdownOption(
                  value: 'MONOCULTURE_FARMING',
                  label: 'Monoculture farming',
                ),
                DropdownOption(value: 'CROP_ROTATION', label: 'Crop rotation'),
                DropdownOption(value: 'MIXED_FARMING', label: 'Mixed farming'),
                DropdownOption(value: 'INTERCROPPING', label: 'Intercropping'),
                DropdownOption(
                  value: 'CONSERVATION_AGRICULTURE',
                  label: 'Conservation agriculture',
                ),
              ],
              onSelected: (value) => setState(() => _farmingPractice = value),
              errorText: _shouldShowErrors && _farmingPractice == null
                  ? 'Select the farming practice.'
                  : null,
            ),
            const SizedBox(height: 18),
            FarmBoundaryCard(
              points: _boundary,
              onBoundaryChanged: (points) => setState(() => _boundary = points),
            ),
            const SizedBox(height: 12),
            SharedButton(
              onPressed: _addFarm,
              label: const Text('Add farm'),
              type: ButtonType.outlined,
            ),
            if (widget.farms.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                'Added farms (${widget.farms.length})',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (var index = 0; index < widget.farms.length; index++)
                Card(
                  child: ListTile(
                    title: Text(widget.farms[index].name),
                    subtitle: Text(
                      '${widget.farms[index].areaValue} ${widget.farms[index].areaUnit} · ${widget.farms[index].cropIds.length} crop(s) · ${_practiceLabel(widget.farms[index].farmingPractice)}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Remove farm',
                      onPressed: () {
                        final farms = [...widget.farms]..removeAt(index);
                        widget.onChanged(farms);
                      },
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _practiceLabel(String? practice) => switch (practice) {
    'MONOCULTURE_FARMING' => 'Monoculture',
    'CROP_ROTATION' => 'Crop rotation',
    'MIXED_FARMING' => 'Mixed farming',
    'INTERCROPPING' => 'Intercropping',
    'CONSERVATION_AGRICULTURE' => 'Conservation',
    _ => 'Practice required',
  };
}
