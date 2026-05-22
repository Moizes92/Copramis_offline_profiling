import 'package:freezed_annotation/freezed_annotation.dart';

part 'id_mapping_model.freezed.dart';
part 'id_mapping_model.g.dart';

/// Tracks the mapping between local UUIDs and server-assigned IDs.
///
/// Essential for maintaining data integrity during offline-first synchronization.
/// Prevents duplicate submissions and enables relationship resolution after sync.
@freezed
sealed class IdMappingModel with _$IdMappingModel {
  const factory IdMappingModel({
    /// Auto-increment primary key
    int? id,

    /// Local UUID generated offline (v4 format)
    required String localId,

    /// Server-assigned ID (populated after successful sync)
    String? serverId,

    /// Entity type: REGISTRATION, FARM, DOCUMENT
    required String entityType,

    /// Foreign key to local table's primary key
    required int entityLocalPk,

    /// Sync status: PENDING, MAPPED, FAILED
    @Default('PENDING') String syncStatus,

    /// Timestamp when server ID was received
    DateTime? syncedAt,

    /// Record creation timestamp
    DateTime? createdAt,
  }) = _IdMappingModel;

  factory IdMappingModel.fromJson(Map<String, dynamic> json) =>
      _$IdMappingModelFromJson(json);

  /// Creates a mapping for database insert
  factory IdMappingModel.forInsert({
    required String localId,
    required String entityType,
    required int entityLocalPk,
  }) {
    return IdMappingModel(
      localId: localId,
      entityType: entityType,
      entityLocalPk: entityLocalPk,
      syncStatus: 'PENDING',
      createdAt: DateTime.now(),
    );
  }

  /// Converts to database map (for SQLite inserts)
  static Map<String, dynamic> toDbMap(IdMappingModel model) {
    return {
      if (model.id != null) 'id': model.id,
      'local_id': model.localId,
      'server_id': model.serverId,
      'entity_type': model.entityType,
      'entity_local_pk': model.entityLocalPk,
      'sync_status': model.syncStatus,
      'synced_at': model.syncedAt?.toIso8601String(),
      'created_at': model.createdAt?.toIso8601String(),
    };
  }

  /// Creates from database map (for SQLite queries)
  static IdMappingModel fromDbMap(Map<String, dynamic> map) {
    return IdMappingModel(
      id: map['id'] as int?,
      localId: map['local_id'] as String,
      serverId: map['server_id'] as String?,
      entityType: map['entity_type'] as String,
      entityLocalPk: map['entity_local_pk'] as int,
      syncStatus: map['sync_status'] as String? ?? 'PENDING',
      syncedAt: map['synced_at'] != null
          ? DateTime.parse(map['synced_at'] as String)
          : null,
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'] as String)
          : null,
    );
  }
}

/// Entity types for ID mapping
class EntityType {
  static const String registration = 'REGISTRATION';
  static const String farm = 'FARM';
  static const String document = 'DOCUMENT';
}

/// Sync status values for ID mapping
class MappingSyncStatus {
  static const String pending = 'PENDING';
  static const String mapped = 'MAPPED';
  static const String failed = 'FAILED';
}
