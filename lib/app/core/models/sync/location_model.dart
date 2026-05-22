import 'package:json_annotation/json_annotation.dart';
part 'location_model.g.dart';

@JsonSerializable()
class LocationModel {
  @JsonKey(name: 'id')
  final String serverId;
  final String name;
  final String? code;
  final String level;
  final String? parentId;
  final String? countryId;
  final String? zoneId;
  final String? regionId;
  final String? districtId;
  final String? councilId;
  final String? wardId;
  final String? locationPath;
  final int levelNumber;

  const LocationModel({
    required this.serverId,
    required this.name,
    this.code,
    required this.level,
    this.parentId,
    this.countryId,
    this.zoneId,
    this.regionId,
    this.districtId,
    this.councilId,
    this.wardId,
    this.locationPath,
    this.levelNumber = 0,
  });

  factory LocationModel.fromJson(Map<String, dynamic> json) =>
      _$LocationModelFromJson(json);
  Map<String, dynamic> toJson() => _$LocationModelToJson(this);

  /// Convert to SQLite map
  Map<String, dynamic> toDbMap() => {
    'server_id': serverId,
    'name': name,
    'code': code,
    'level': level,
    'parent_id': parentId,
    'country_id': countryId,
    'zone_id': zoneId,
    'region_id': regionId,
    'district_id': districtId,
    'council_id': councilId,
    'ward_id': wardId,
    'location_path': locationPath,
    'level_number': levelNumber,
  };

  factory LocationModel.fromDbMap(Map<String, dynamic> map) => LocationModel(
    serverId: map['server_id'] as String,
    name: map['name'] as String,
    code: map['code'] as String?,
    level: map['level'] as String,
    parentId: map['parent_id'] as String?,
    countryId: map['country_id'] as String?,
    zoneId: map['zone_id'] as String?,
    regionId: map['region_id'] as String?,
    districtId: map['district_id'] as String?,
    councilId: map['council_id'] as String?,
    wardId: map['ward_id'] as String?,
    locationPath: map['location_path'] as String?,
    levelNumber: map['level_number'] as int? ?? 0,
  );
}

@JsonSerializable(createToJson: false)
class LocationSyncResponse {
  final List<LocationModel> wardHierarchy;
  final List<LocationModel> villages;
  final String? wardName;
  final int totalVillages;
  final bool hasChanges;
  final DateTime? lastSyncDate;

  const LocationSyncResponse({
    this.wardHierarchy = const [],
    this.villages = const [],
    this.wardName,
    this.totalVillages = 0,
    this.hasChanges = false,
    this.lastSyncDate,
  });

  factory LocationSyncResponse.fromJson(Map<String, dynamic> json) =>
      _$LocationSyncResponseFromJson(json);

  List<LocationModel> get allLocations => [...wardHierarchy, ...villages];
}
