// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'location_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

LocationModel _$LocationModelFromJson(Map<String, dynamic> json) =>
    LocationModel(
      serverId: json['id'] as String,
      name: json['name'] as String,
      code: json['code'] as String?,
      level: json['level'] as String,
      parentId: json['parentId'] as String?,
      countryId: json['countryId'] as String?,
      zoneId: json['zoneId'] as String?,
      regionId: json['regionId'] as String?,
      districtId: json['districtId'] as String?,
      councilId: json['councilId'] as String?,
      wardId: json['wardId'] as String?,
      locationPath: json['locationPath'] as String?,
      levelNumber: (json['levelNumber'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$LocationModelToJson(LocationModel instance) =>
    <String, dynamic>{
      'id': instance.serverId,
      'name': instance.name,
      'code': instance.code,
      'level': instance.level,
      'parentId': instance.parentId,
      'countryId': instance.countryId,
      'zoneId': instance.zoneId,
      'regionId': instance.regionId,
      'districtId': instance.districtId,
      'councilId': instance.councilId,
      'wardId': instance.wardId,
      'locationPath': instance.locationPath,
      'levelNumber': instance.levelNumber,
    };

LocationSyncResponse _$LocationSyncResponseFromJson(
  Map<String, dynamic> json,
) => LocationSyncResponse(
  wardHierarchy:
      (json['wardHierarchy'] as List<dynamic>?)
          ?.map((e) => LocationModel.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  villages:
      (json['villages'] as List<dynamic>?)
          ?.map((e) => LocationModel.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  wardName: json['wardName'] as String?,
  totalVillages: (json['totalVillages'] as num?)?.toInt() ?? 0,
  hasChanges: json['hasChanges'] as bool? ?? false,
  lastSyncDate: json['lastSyncDate'] == null
      ? null
      : DateTime.parse(json['lastSyncDate'] as String),
);
