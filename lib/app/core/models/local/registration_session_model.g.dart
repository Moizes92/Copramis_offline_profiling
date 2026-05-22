// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'registration_session_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_RegistrationSessionModel _$RegistrationSessionModelFromJson(
  Map<String, dynamic> json,
) => _RegistrationSessionModel(
  id: (json['id'] as num?)?.toInt(),
  sessionId: json['sessionId'] as String,
  agentId: json['agentId'] as String?,
  certificateId: json['certificateId'] as String?,
  status: json['status'] as String? ?? 'ACTIVE',
  totalRegistrations: (json['totalRegistrations'] as num?)?.toInt() ?? 0,
  syncedCount: (json['syncedCount'] as num?)?.toInt() ?? 0,
  startedAt: json['startedAt'] == null
      ? null
      : DateTime.parse(json['startedAt'] as String),
  completedAt: json['completedAt'] == null
      ? null
      : DateTime.parse(json['completedAt'] as String),
);

Map<String, dynamic> _$RegistrationSessionModelToJson(
  _RegistrationSessionModel instance,
) => <String, dynamic>{
  'id': instance.id,
  'sessionId': instance.sessionId,
  'agentId': instance.agentId,
  'certificateId': instance.certificateId,
  'status': instance.status,
  'totalRegistrations': instance.totalRegistrations,
  'syncedCount': instance.syncedCount,
  'startedAt': instance.startedAt?.toIso8601String(),
  'completedAt': instance.completedAt?.toIso8601String(),
};
