import 'package:json_annotation/json_annotation.dart';
part 'sync_status_model.g.dart';

/// Agent sync info from /agent/{userId} endpoint
@JsonSerializable()
class AgentSyncModel {
  final String userId;
  final String agentId;
  final String certificateId;
  final String? certificateNumber;
  final String? name;
  final String status;
  final bool eligibleForSync;
  final String? message;

  const AgentSyncModel({
    required this.userId,
    required this.agentId,
    required this.certificateId,
    this.certificateNumber,
    this.name,
    this.status = 'ASSIGNED',
    this.eligibleForSync = false,
    this.message,
  });

  factory AgentSyncModel.fromJson(Map<String, dynamic> json) =>
      _$AgentSyncModelFromJson(json);
  Map<String, dynamic> toJson() => _$AgentSyncModelToJson(this);
}

@JsonSerializable()
class SyncSessionModel {
  final String? sessionId;
  final String? sessionStatus;
  final DateTime? startTime;
  final DateTime? endTime;
  final int recordsSynced;

  const SyncSessionModel({
    this.sessionId,
    this.sessionStatus,
    this.startTime,
    this.endTime,
    this.recordsSynced = 0,
  });

  factory SyncSessionModel.fromJson(Map<String, dynamic> json) =>
      _$SyncSessionModelFromJson(json);
  Map<String, dynamic> toJson() => _$SyncSessionModelToJson(this);
}

@JsonSerializable()
class SyncStatusModel {
  final String agentId;
  final String? agentName;
  final String status;
  final DateTime? lastSyncDate;
  final DateTime? lastLocationSync;
  final DateTime? lastDocumentSync;
  final DateTime? lastServiceSync;
  final String? assignedWard;
  final String? assignedService;
  final bool requiresResync;
  final List<String> pendingSyncTypes;
  final String? message;
  final SyncSessionModel? currentSession;
  final bool eligibleForSync;

  const SyncStatusModel({
    required this.agentId,
    this.agentName,
    this.status = 'ACTIVE',
    this.lastSyncDate,
    this.lastLocationSync,
    this.lastDocumentSync,
    this.lastServiceSync,
    this.assignedWard,
    this.assignedService,
    this.requiresResync = false,
    this.pendingSyncTypes = const [],
    this.message,
    this.currentSession,
    this.eligibleForSync = true,
  });

  factory SyncStatusModel.fromJson(Map<String, dynamic> json) =>
      _$SyncStatusModelFromJson(json);
  Map<String, dynamic> toJson() => _$SyncStatusModelToJson(this);

  /// Convert to SQLite map for sync_metadata table
  Map<String, dynamic> toDbMap(String certificateId) => {
    'agent_id': agentId,
    'certificate_id': certificateId,
    'agent_name': agentName,
    'status': status,
    'assigned_ward': assignedWard,
    'assigned_service': assignedService,
    'last_sync_date': lastSyncDate?.toIso8601String(),
    'last_location_sync': lastLocationSync?.toIso8601String(),
    'last_document_sync': lastDocumentSync?.toIso8601String(),
    'last_service_sync': lastServiceSync?.toIso8601String(),
    'updated_at': DateTime.now().toIso8601String(),
  };
}
