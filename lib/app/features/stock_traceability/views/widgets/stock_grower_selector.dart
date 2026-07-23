import 'package:flutter/material.dart';

import 'stock_field_decoration.dart';

class StockGrowerSelection {
  const StockGrowerSelection({
    required this.growerId,
    required this.farmId,
    required this.cropId,
    this.traceCode,
    this.traceabilityMasterId,
  });

  final String growerId;
  final String farmId;
  final String cropId;
  final String? traceCode;
  final String? traceabilityMasterId;
}

class StockGrowerSelector extends StatefulWidget {
  const StockGrowerSelector({
    super.key,
    required this.growers,
    required this.onChanged,
  });

  final List<Map<String, dynamic>> growers;
  final ValueChanged<StockGrowerSelection?> onChanged;

  @override
  State<StockGrowerSelector> createState() => _StockGrowerSelectorState();
}

class _StockGrowerSelectorState extends State<StockGrowerSelector> {
  Map<String, dynamic>? _grower;
  Map<String, dynamic>? _farm;
  Map<String, dynamic>? _crop;

  @override
  Widget build(BuildContext context) {
    final farms = _maps(_grower?['farm']);
    final crops = _maps(_farm?['crops']);
    return Column(
      children: [
        DropdownButtonFormField<Map<String, dynamic>>(
          initialValue: _grower,
          isExpanded: true,
          decoration: stockFieldDecoration(context, 'Grower'),
          items: widget.growers
              .map(
                (grower) => DropdownMenuItem(
                  value: grower,
                  child: Text(_growerLabel(grower)),
                ),
              )
              .toList(),
          onChanged: (value) => setState(() {
            _grower = value;
            _farm = null;
            _crop = null;
            widget.onChanged(null);
          }),
          validator: (value) => value == null ? 'Select a grower' : null,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<Map<String, dynamic>>(
          initialValue: _farm,
          isExpanded: true,
          decoration: stockFieldDecoration(context, 'Farm'),
          items: farms
              .map(
                (farm) => DropdownMenuItem(
                  value: farm,
                  child: Text(_farmLabel(farm, farms.indexOf(farm))),
                ),
              )
              .toList(),
          onChanged: _grower == null
              ? null
              : (value) => setState(() {
                  _farm = value;
                  _crop = null;
                  widget.onChanged(null);
                }),
          validator: (value) => value == null ? 'Select a farm' : null,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<Map<String, dynamic>>(
          initialValue: _crop,
          isExpanded: true,
          decoration: stockFieldDecoration(context, 'Crop'),
          items: crops
              .map(
                (crop) => DropdownMenuItem(
                  value: crop,
                  child: Text(crop['cropName']?.toString() ?? 'Unnamed crop'),
                ),
              )
              .toList(),
          onChanged: _farm == null
              ? null
              : (value) => setState(() {
                  _crop = value;
                  widget.onChanged(_selection);
                }),
          validator: (value) => value == null ? 'Select a crop' : null,
        ),
      ],
    );
  }

  StockGrowerSelection? get _selection {
    if (_grower == null || _farm == null || _crop == null) return null;
    final growerId = _grower!['id']?.toString();
    final farmId = _farm!['farmId']?.toString() ?? _farm!['id']?.toString();
    final cropId = _crop!['cropId']?.toString() ?? _crop!['id']?.toString();
    if (growerId == null || farmId == null || cropId == null) return null;
    return StockGrowerSelection(
      growerId: growerId,
      farmId: farmId,
      cropId: cropId,
      traceCode: _crop!['traceCode']?.toString(),
      traceabilityMasterId: _crop!['traceabilityMasterId']?.toString(),
    );
  }

  List<Map<String, dynamic>> _maps(Object? value) => value is List
      ? value.whereType<Map>().map(Map<String, dynamic>.from).toList()
      : const [];

  String _growerLabel(Map<String, dynamic> grower) {
    final name = grower['growerName']?.toString() ?? 'Unnamed grower';
    final certificate = grower['certificateId']?.toString();
    return certificate == null || certificate.isEmpty
        ? name
        : '$name — $certificate';
  }

  String _farmLabel(Map<String, dynamic> farm, int index) {
    final location = farm['location'] as Map?;
    final ward = (location?['ward'] as Map?)?['name'];
    final village = (location?['village'] as Map?)?['name'];
    final place = [ward, village].whereType<String>().join(', ');
    final size = farm['totalFarmSize'];
    final unit = farm['sizeUnit'];
    final sizeLabel = size == null
        ? ''
        : ' — $size${unit == null ? '' : ' $unit'}';
    return 'Farm ${index + 1}${place.isEmpty ? '' : ' — $place'}$sizeLabel';
  }
}
