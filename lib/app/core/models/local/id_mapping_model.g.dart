// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'id_mapping_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_IdMappingModel _$IdMappingModelFromJson(Map<String, dynamic> json) =>
    _IdMappingModel(
      id: (json['id'] as num?)?.toInt(),
      localId: json['localId'] as String,
      serverId: json['serverId'] as String?,
      entityType: json['entityType'] as String,
      entityLocalPk: (json['entityLocalPk'] as num).toInt(),
      syncStatus: json['syncStatus'] as String? ?? 'PENDING',
      syncedAt: json['syncedAt'] == null
          ? null
          : DateTime.parse(json['syncedAt'] as String),
      createdAt: json['createdAt'] == null
          ? null
          : DateTime.parse(json['createdAt'] as String),
    );

Map<String, dynamic> _$IdMappingModelToJson(_IdMappingModel instance) =>
    <String, dynamic>{
      'id': instance.id,
      'localId': instance.localId,
      'serverId': instance.serverId,
      'entityType': instance.entityType,
      'entityLocalPk': instance.entityLocalPk,
      'syncStatus': instance.syncStatus,
      'syncedAt': instance.syncedAt?.toIso8601String(),
      'createdAt': instance.createdAt?.toIso8601String(),
    };
