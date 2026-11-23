/// A locally captured warehouse row. The map matches `WarehousePatch.rows`.
class WarehouseDraft {
  const WarehouseDraft({
    required this.warehouseName,
    required this.physicalAddress,
    required this.wardId,
    required this.locationSnapshot,
    required this.latitude,
    required this.longitude,
    required this.capacityMt,
    required this.ownershipType,
    required this.warehouseDomainActivityId,
    required this.registeredWithOtherAuthority,
    this.regionId,
    this.districtId,
  });

  final String warehouseName;
  final String physicalAddress;
  final String wardId;
  final String locationSnapshot;
  final double latitude;
  final double longitude;
  final double capacityMt;
  final String ownershipType;
  final String warehouseDomainActivityId;
  final bool registeredWithOtherAuthority;
  final String? regionId;
  final String? districtId;

  factory WarehouseDraft.fromPayload(Map<String, dynamic> value) {
    double number(Object? raw) => raw is num
        ? raw.toDouble()
        : double.tryParse(raw?.toString() ?? '') ?? 0;
    return WarehouseDraft(
      warehouseName: value['warehouseName']?.toString() ?? '',
      physicalAddress: value['physicalAddress']?.toString() ?? '',
      wardId: value['wardId']?.toString() ?? '',
      locationSnapshot: value['locationSnapshot']?.toString() ?? '',
      latitude: number(value['latitude']),
      longitude: number(value['longitude']),
      capacityMt: number(value['capacityMt']),
      ownershipType: value['ownershipType']?.toString() ?? 'PRIVATE',
      warehouseDomainActivityId:
          value['warehouseDomainActivityId']?.toString() ?? '',
      registeredWithOtherAuthority:
          value['registeredWithOtherAuthority'] == true,
      regionId: value['regionId']?.toString(),
      districtId: value['districtId']?.toString(),
    );
  }

  Map<String, dynamic> toPayload() => {
    'changeAction': 'ADD',
    'warehouseName': warehouseName,
    'physicalAddress': physicalAddress,
    if (regionId != null) 'regionId': regionId,
    if (districtId != null) 'districtId': districtId,
    'wardId': wardId,
    'locationSnapshot': locationSnapshot,
    'latitude': latitude,
    'longitude': longitude,
    'capacityMt': capacityMt,
    'ownershipType': ownershipType,
    'warehouseDomainActivityId': warehouseDomainActivityId,
    'registeredWithOtherAuthority': registeredWithOtherAuthority,
  };
}
