import 'package:copramis_tool/app/core/utils/validators/location_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/address_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/business_name_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/numeric_validator.dart';
import 'registration_issue.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/warehouse_draft.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/reference_option.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/registration_stepper/step_layout.dart';
import 'package:copramis_tool/app/features/grower_registration/views/widgets/location_capture_widget.dart';
import 'package:copramis_tool/app/shared/widgets/buttons/shared_button.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:copramis_tool/app/shared/widgets/forms/standard_dropdown_menu.dart';
import 'package:material_ui/material_ui.dart';
import 'package:copramis_tool/app/shared/widgets/modals/modal_sheet.dart';

/// Captures `WarehousePatch.rows` with the same reusable controls as farms.
class WarehouseStep extends StatefulWidget {
  const WarehouseStep({
    super.key,
    required this.wards,
    required this.villages,
    required this.activities,
    required this.warehouses,
    required this.onChanged,
    this.initialDraft = const {},
    this.onInputChanged,
    this.warehouseToEdit,
    this.onCancelEditing,
  });

  final List<RegistrationReferenceOption> wards;
  final List<RegistrationReferenceOption> villages;
  final List<RegistrationReferenceOption> activities;
  final List<WarehouseDraft> warehouses;
  final ValueChanged<List<WarehouseDraft>> onChanged;
  final Map<String, dynamic> initialDraft;
  final VoidCallback? onInputChanged;
  final WarehouseDraft? warehouseToEdit;
  final VoidCallback? onCancelEditing;

  @override
  State<WarehouseStep> createState() => _WarehouseStepState();
}

class _WarehouseStepState extends RegistrationSiteEditorState<WarehouseStep>
    with AutomaticKeepAliveClientMixin {
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _capacity = TextEditingController();
  String? _wardId;
  String? _villageId;
  String? _ownershipType;
  String? _domainId;
  String? _activityId;
  bool _registeredWithOtherAuthority = false;
  double? _latitude;
  double? _longitude;
  bool _showErrors = false;
  bool _openingEdit = false;
  final _fieldAnchors = <String, GlobalKey>{};

  @override
  Map<String, dynamic> get draftValues => {
    if (_name.text.isNotEmpty) 'name': _name.text,
    if (_address.text.isNotEmpty) 'address': _address.text,
    if (_capacity.text.isNotEmpty) 'capacity': _capacity.text,
    if (_wardId != null) 'wardId': _wardId,
    if (_villageId != null) 'villageId': _villageId,
    if (_ownershipType != null) 'ownershipType': _ownershipType,
    if (_domainId != null) 'domainId': _domainId,
    if (_activityId != null) 'activityId': _activityId,
    if (_registeredWithOtherAuthority) 'registeredWithOtherAuthority': true,
    if (_latitude != null) 'latitude': _latitude,
    if (_longitude != null) 'longitude': _longitude,
  };

  @override
  void initState() {
    super.initState();
    final warehouse = widget.warehouseToEdit;
    final matchingVillages = widget.villages
        .where(
          (village) =>
              (village.wardId == null || village.wardId == warehouse?.wardId) &&
              village.label == warehouse?.locationSnapshot,
        )
        .toList();
    final matchingActivities = widget.activities.where(
      (activity) => activity.id == warehouse?.warehouseDomainActivityId,
    );
    final draft = warehouse == null
        ? widget.initialDraft
        : <String, dynamic>{
            'name': warehouse.warehouseName,
            'address': warehouse.physicalAddress,
            'capacity': warehouse.capacityMt.toString(),
            'wardId': warehouse.wardId,
            if (matchingVillages.length == 1)
              'villageId': matchingVillages.single.id,
            'ownershipType': warehouse.ownershipType,
            if (matchingActivities.isNotEmpty)
              'domainId': matchingActivities.first.data['domainId']?.toString(),
            'activityId': warehouse.warehouseDomainActivityId,
            'registeredWithOtherAuthority':
                warehouse.registeredWithOtherAuthority,
            'latitude': warehouse.latitude,
            'longitude': warehouse.longitude,
          };
    _name.text = draft['name'] as String? ?? '';
    _address.text = draft['address'] as String? ?? '';
    _capacity.text = draft['capacity'] as String? ?? '';
    _wardId = draft['wardId'] as String?;
    _villageId = draft['villageId'] as String?;
    _ownershipType = draft['ownershipType'] as String?;
    _domainId = draft['domainId'] as String?;
    _activityId = draft['activityId'] as String?;
    _registeredWithOtherAuthority =
        draft['registeredWithOtherAuthority'] == true;
    _latitude = (draft['latitude'] as num?)?.toDouble();
    _longitude = (draft['longitude'] as num?)?.toDouble();
    for (final field in [_name, _address, _capacity]) {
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
      validateBusinessName(_name.text, label: 'Warehouse name'),
    );
    check('site.address', validateAddress(_address.text));
    check(
      'site.capacity',
      validateNumeric(
        _capacity.text,
        label: 'Storage capacity',
        positive: true,
      ),
    );
    if (!const ['PRIVATE', 'GOVERNMENT'].contains(_ownershipType)) {
      check('site.ownership', 'Select the warehouse ownership.');
    }
    if (_domainId == null ||
        !widget.activities.any(
          (activity) => activity.data['domainId']?.toString() == _domainId,
        )) {
      check('site.domain', 'Select an available warehouse domain.');
    }
    if (_activityId == null ||
        !widget.activities.any(
          (activity) =>
              activity.id == _activityId &&
              activity.data['domainId']?.toString() == _domainId,
        )) {
      check('site.activity', 'Select an available warehouse activity.');
    }
    check('site.gps', validateCoordinates(_latitude, _longitude));
    return issues;
  }

  void _notifyInputChanged() => widget.onInputChanged?.call();

  void _updateEditor(VoidCallback fn) {
    super.setState(fn);
    _notifyInputChanged();
  }

  List<RegistrationReferenceOption> get _villagesForWard => widget.villages
      .where((village) => village.wardId == null || village.wardId == _wardId)
      .toList();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _capacity.dispose();
    super.dispose();
  }

  void _addWarehouse() {
    final capacity = double.tryParse(_capacity.text.trim());
    if (fieldIssues.isNotEmpty) {
      _updateEditor(() {
        _showErrors = true;
      });
      return;
    }

    final village = _villagesForWard.where((item) => item.id == _villageId);
    final location = village.isEmpty
        ? const <String, dynamic>{}
        : village.first.data;
    final selectedWards = widget.wards.where((ward) => ward.id == _wardId);
    final snapshot = village.isEmpty
        ? (selectedWards.isEmpty
              ? 'Warehouse location'
              : selectedWards.first.label)
        : village.first.label;
    widget.onChanged([
      ...widget.warehouses,
      WarehouseDraft(
        warehouseName: _name.text.trim(),
        physicalAddress: _address.text.trim(),
        wardId: _wardId!,
        locationSnapshot: snapshot,
        latitude: _latitude!,
        longitude: _longitude!,
        capacityMt: capacity!,
        ownershipType: _ownershipType!,
        warehouseDomainActivityId: _activityId!,
        registeredWithOtherAuthority: _registeredWithOtherAuthority,
        regionId:
            location['regionId']?.toString() ??
            (_sameLocation(snapshot) ? widget.warehouseToEdit?.regionId : null),
        districtId:
            location['districtId']?.toString() ??
            (_sameLocation(snapshot)
                ? widget.warehouseToEdit?.districtId
                : null),
      ),
    ]);
    if (widget.warehouseToEdit == null) _reset();
  }

  bool _sameLocation(String snapshot) =>
      _wardId == widget.warehouseToEdit?.wardId &&
      snapshot == widget.warehouseToEdit?.locationSnapshot;

  Future<void> _editWarehouse(int index) async {
    if (_openingEdit) return;
    _openingEdit = true;
    final original = widget.warehouses[index];
    try {
      final updated = await showCustomBottomSheet<WarehouseDraft>(
        context: context,
        fixedHeight: MediaQuery.sizeOf(context).height * .9,
        child: Builder(
          builder: (sheetContext) => WarehouseStep(
            wards: widget.wards,
            villages: widget.villages,
            activities: widget.activities,
            warehouses: const [],
            warehouseToEdit: original,
            onChanged: (warehouses) =>
                Navigator.of(sheetContext).pop(warehouses.single),
            onCancelEditing: () => Navigator.of(sheetContext).pop(),
          ),
        ),
      );
      if (!mounted || updated == null) return;
      final currentIndex = widget.warehouses.indexOf(original);
      if (currentIndex < 0) return;
      final warehouses = [...widget.warehouses];
      warehouses[currentIndex] = updated;
      widget.onChanged(warehouses);
    } finally {
      _openingEdit = false;
    }
  }

  void _reset() => _updateEditor(() {
    _name.clear();
    _address.clear();
    _capacity.clear();
    _wardId = null;
    _villageId = null;
    _ownershipType = null;
    _domainId = null;
    _activityId = null;
    _registeredWithOtherAuthority = false;
    _latitude = null;
    _longitude = null;
    _showErrors = false;
  });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final body = RegistrationStepBody(
      title: widget.warehouseToEdit == null
          ? 'Warehouse details'
          : 'Edit warehouse',
      subtitle:
          'Add every warehouse for this owner. Each warehouse must be in a ward assigned to your operation.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RegistrationField(
            'site.name',
            child: CustomTextField(
              controller: _name,
              labelText: 'Warehouse name',
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'site.address',
            child: CustomTextField(
              controller: _address,
              labelText: 'Warehouse physical address',
              maxLines: 2,
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'site.ward',
            child: StandardDropdownMenu(
              key: ValueKey('warehouse_ward_$_wardId'),
              initialSelection: _wardId,
              label: 'Warehouse ward',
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
              key: ValueKey('warehouse_village_${_wardId}_$_villageId'),
              initialSelection: _villageId,
              label: 'Warehouse village',
              hintText: 'Select village',
              enabled: _wardId != null,
              options: _villagesForWard
                  .map(
                    (village) =>
                        DropdownOption(value: village.id, label: village.label),
                  )
                  .toList(),
              onSelected: (value) => _updateEditor(() => _villageId = value),
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'site.capacity',
            child: CustomTextField(
              controller: _capacity,
              labelText: 'Storage capacity (MT)',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'site.ownership',
            child: StandardDropdownMenu(
              key: ValueKey('warehouse_ownership_$_ownershipType'),
              initialSelection: _ownershipType,
              label: 'Ownership',
              hintText: 'Select ownership',
              options: const [
                DropdownOption(value: 'PRIVATE', label: 'Private'),
                DropdownOption(value: 'GOVERNMENT', label: 'Government'),
              ],
              onSelected: (value) =>
                  _updateEditor(() => _ownershipType = value),
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'site.domain',
            child: StandardDropdownMenu(
              key: ValueKey('warehouse_domain_$_domainId'),
              initialSelection: _domainId,
              label: 'Domain',
              hintText: 'Select domain',
              options:
                  {
                        for (final activity in widget.activities)
                          if (activity.data['domainId'] != null)
                            activity.data['domainId'].toString():
                                activity.data['domainName']?.toString() ??
                                'Warehouse',
                      }.entries
                      .map(
                        (domain) => DropdownOption(
                          value: domain.key,
                          label: domain.value,
                        ),
                      )
                      .toList(),
              onSelected: (value) => _updateEditor(() {
                _domainId = value;
                _activityId = null;
              }),
            ),
          ),
          const SizedBox(height: 14),
          RegistrationField(
            'site.activity',
            child: StandardDropdownMenu(
              key: ValueKey('warehouse_activity_${_domainId}_$_activityId'),
              initialSelection: _activityId,
              label: 'Warehouse activity',
              hintText: 'Select activity',
              enabled: _domainId != null,
              options: widget.activities
                  .where(
                    (activity) =>
                        activity.data['domainId']?.toString() == _domainId,
                  )
                  .map(
                    (activity) => DropdownOption(
                      value: activity.id,
                      label:
                          activity.data['activityName']?.toString() ??
                          activity.label,
                    ),
                  )
                  .toList(),
              onSelected: (value) => _updateEditor(() => _activityId = value),
            ),
          ),
          const SizedBox(height: 8),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Registered with another authority'),
              value: _registeredWithOtherAuthority,
              onChanged: (value) =>
                  _updateEditor(() => _registeredWithOtherAuthority = value),
            ),
          ),
          const SizedBox(height: 8),
          RegistrationField(
            'site.gps',
            child: LocationCaptureWidget(
              key: ValueKey((_latitude, _longitude)),
              initialLatitude: _latitude,
              initialLongitude: _longitude,
              label: 'Warehouse GPS location',
              onLocationCaptured: (latitude, longitude) => _updateEditor(() {
                _latitude = latitude;
                _longitude = longitude;
              }),
            ),
          ),
          const SizedBox(height: 18),
          RegistrationField(
            'site.add',
            child: SharedButton(
              leadingIcon: Icon(
                widget.warehouseToEdit == null
                    ? Icons.add
                    : Icons.save_outlined,
              ),
              label: Text(
                widget.warehouseToEdit != null
                    ? 'Save changes'
                    : widget.warehouses.isEmpty
                    ? 'Add warehouse'
                    : 'Add another warehouse',
              ),
              onPressed: _addWarehouse,
              type: ButtonType.outlined,
              borderColor: Theme.of(context).colorScheme.primary,
              height: 52,
            ),
          ),
          if (widget.warehouseToEdit != null)
            TextButton(
              onPressed: widget.onCancelEditing,
              child: const Text('Cancel'),
            ),
          if (widget.warehouseToEdit == null && draftValues.isNotEmpty)
            TextButton(
              onPressed: _reset,
              child: const Text('Clear unfinished warehouse'),
            ),
          if (widget.warehouses.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'Added warehouses (${widget.warehouses.length})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...widget.warehouses.asMap().entries.map(
              (entry) => RegistrationField(
                'site.warehouse.${entry.key}',
                child: _WarehouseSummary(
                  index: entry.key,
                  warehouse: entry.value,
                  wardLabel: _labelFor(widget.wards, entry.value.wardId),
                  activityLabel: _labelFor(
                    widget.activities,
                    entry.value.warehouseDomainActivityId,
                  ),
                  onEdit: () => _editWarehouse(entry.key),
                  onRemove: () {
                    final warehouses = [...widget.warehouses]
                      ..removeAt(entry.key);
                    widget.onChanged(warehouses);
                  },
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
        if (_showErrors || draftValues.isNotEmpty || widget.warehouses.isEmpty)
          ...fieldIssues,
        ...?scope?.issues,
      },
      child: body,
    );
  }

  String _labelFor(List<RegistrationReferenceOption> options, String id) {
    for (final option in options) {
      if (option.id == id) return option.label;
    }
    return id;
  }
}

class _WarehouseSummary extends StatelessWidget {
  const _WarehouseSummary({
    required this.index,
    required this.warehouse,
    required this.wardLabel,
    required this.activityLabel,
    required this.onRemove,
    required this.onEdit,
  });

  final int index;
  final WarehouseDraft warehouse;
  final String wardLabel;
  final String activityLabel;
  final VoidCallback onRemove;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Card(
    child: ExpansionTile(
      leading: const Icon(Icons.warehouse_outlined),
      title: Text('Warehouse ${index + 1}: ${warehouse.warehouseName}'),
      subtitle: Text(
        '${warehouse.capacityMt} MT · ${warehouse.locationSnapshot}',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Edit warehouse',
            icon: const Icon(Icons.edit_outlined),
            onPressed: onEdit,
          ),
          IconButton(
            tooltip: 'Remove warehouse ${index + 1}',
            icon: const Icon(Icons.delete_outline),
            onPressed: onRemove,
          ),
        ],
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        _detail('Physical address', warehouse.physicalAddress),
        _detail('Ward', wardLabel),
        _detail('Village / location', warehouse.locationSnapshot),
        _detail(
          'GPS coordinates',
          '${warehouse.latitude.toStringAsFixed(6)}, ${warehouse.longitude.toStringAsFixed(6)}',
        ),
        _detail('Capacity', '${warehouse.capacityMt} MT'),
        _detail(
          'Ownership',
          warehouse.ownershipType == 'GOVERNMENT' ? 'Government' : 'Private',
        ),
        _detail('Warehouse activity', activityLabel),
        _detail(
          'Registered with another authority',
          warehouse.registeredWithOtherAuthority ? 'Yes' : 'No',
        ),
      ],
    ),
  );

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 142,
          child: Text(label, style: const TextStyle(color: Colors.black54)),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}
