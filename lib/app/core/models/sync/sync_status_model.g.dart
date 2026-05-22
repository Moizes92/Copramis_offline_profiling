// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_status_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AgentSyncModel _$AgentSyncModelFromJson(Map<String, dynamic> json) =>
    AgentSyncModel(
      userId: json['userId'] as String,
      agentId: json['agentId'] as String,
      certificateId: json['certificateId'] as String,
      certificateNumber: json['certificateNumber'] as String?,
      name: json['name'] as String?,
      status: json['status'] as String? ?? 'ASSIGNED',
      eligibleForSync: json['eligibleForSync'] as bool? ?? false,
      message: json['message'] as String?,
    );

Map<String, dynamic> _$AgentSyncModelToJson(AgentSyncModel instance) =>
    <String, dynamic>{
      'userId': instance.userId,
      'agentId': instance.agentId,
      'certificateId': instance.certificateId,
      'certificateNumber': instance.certificateNumber,
      'name': instance.name,
      'status': instance.status,
      'eligibleForSync': instance.eligibleForSync,
      'message': instance.message,
    };

SyncSessionModel _$SyncSessionModelFromJson(Map<String, dynamic> json) =>
    SyncSessionModel(
      sessionId: json['sessionId'] as String?,
      sessionStatus: json['sessionStatus'] as String?,
      startTime: json['startTime'] == null
          ? null
          : DateTime.parse(json['startTime'] as String),
      endTime: json['endTime'] == null
          ? null
          : DateTime.parse(json['endTime'] as String),
      recordsSynced: (json['recordsSynced'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$SyncSessionModelToJson(SyncSessionModel instance) =>
    <String, dynamic>{
      'sessionId': instance.sessionId,
      'sessionStatus': instance.sessionStatus,
      'startTime': instance.startTime?.toIso8601String(),
      'endTime': instance.endTime?.toIso8601String(),
      'recordsSynced': instance.recordsSynced,
    };

SyncStatusModel _$SyncStatusModelFromJson(Map<String, dynamic> json) =>
    SyncStatusModel(
      agentId: json['agentId'] as String,
      agentName: json['agentName'] as String?,
      status: json['status'] as String? ?? 'ACTIVE',
      lastSyncDate: json['lastSyncDate'] == null
          ? null
          : DateTime.parse(json['lastSyncDate'] as String),
      lastLocationSync: json['lastLocationSync'] == null
          ? null
          : DateTime.parse(json['lastLocationSync'] as String),
      lastDocumentSync: json['lastDocumentSync'] == null
          ? null
          : DateTime.parse(json['lastDocumentSync'] as String),
      lastServiceSync: json['lastServiceSync'] == null
          ? null
          : DateTime.parse(json['lastServiceSync'] as String),
      assignedWard: json['assignedWard'] as String?,
      assignedService: json['assignedService'] as String?,
      requiresResync: json['requiresResync'] as bool? ?? false,
      pendingSyncTypes:
          (json['pendingSyncTypes'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      message: json['message'] as String?,
      currentSession: json['currentSession'] == null
          ? null
          : SyncSessionModel.fromJson(
              json['currentSession'] as Map<String, dynamic>,
            ),
      eligibleForSync: json['eligibleForSync'] as bool? ?? true,
    );

Map<String, dynamic> _$SyncStatusModelToJson(SyncStatusModel instance) =>
    <String, dynamic>{
      'agentId': instance.agentId,
      'agentName': instance.agentName,
      'status': instance.status,
      'lastSyncDate': instance.lastSyncDate?.toIso8601String(),
      'lastLocationSync': instance.lastLocationSync?.toIso8601String(),
      'lastDocumentSync': instance.lastDocumentSync?.toIso8601String(),
      'lastServiceSync': instance.lastServiceSync?.toIso8601String(),
      'assignedWard': instance.assignedWard,
      'assignedService': instance.assignedService,
      'requiresResync': instance.requiresResync,
      'pendingSyncTypes': instance.pendingSyncTypes,
      'message': instance.message,
      'currentSession': instance.currentSession,
      'eligibleForSync': instance.eligibleForSync,
    };
