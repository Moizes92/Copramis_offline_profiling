import 'package:freezed_annotation/freezed_annotation.dart';

part 'registration_session_model.freezed.dart';
part 'registration_session_model.g.dart';

/// Tracks batch registration sessions created by agents during field visits.
///
/// Groups related registrations for progress tracking, analytics, and
/// session-based reporting. Useful for monitoring agent productivity
/// and handling incomplete sessions (e.g., app crash, network issues).
@freezed
sealed class RegistrationSessionModel with _$RegistrationSessionModel {
  const factory RegistrationSessionModel({
    /// Auto-increment primary key
    int? id,

    /// Unique session identifier (UUID v4)
    required String sessionId,

    /// Agent user ID
    String? agentId,

    /// Agent certificate ID
    String? certificateId,

    /// Session status: ACTIVE, COMPLETED, ABANDONED
    @Default('ACTIVE') String status,

    /// Total number of registrations in this session
    @Default(0) int totalRegistrations,

    /// Number of successfully synced registrations
    @Default(0) int syncedCount,

    /// Session start timestamp
    DateTime? startedAt,

    /// Session completion timestamp
    DateTime? completedAt,
  }) = _RegistrationSessionModel;

  factory RegistrationSessionModel.fromJson(Map<String, dynamic> json) =>
      _$RegistrationSessionModelFromJson(json);

  /// Creates a new active session
  factory RegistrationSessionModel.createNew({
    required String sessionId,
    String? agentId,
    String? certificateId,
  }) {
    return RegistrationSessionModel(
      sessionId: sessionId,
      agentId: agentId,
      certificateId: certificateId,
      status: SessionStatus.active,
      startedAt: DateTime.now(),
    );
  }

  /// Converts to database map (for SQLite inserts)
  static Map<String, dynamic> toDbMap(RegistrationSessionModel model) {
    return {
      if (model.id != null) 'id': model.id,
      'session_id': model.sessionId,
      'agent_id': model.agentId,
      'certificate_id': model.certificateId,
      'status': model.status,
      'total_registrations': model.totalRegistrations,
      'synced_count': model.syncedCount,
      'started_at': model.startedAt?.toIso8601String(),
      'completed_at': model.completedAt?.toIso8601String(),
    };
  }

  /// Creates from database map (for SQLite queries)
  static RegistrationSessionModel fromDbMap(Map<String, dynamic> map) {
    return RegistrationSessionModel(
      id: map['id'] as int?,
      sessionId: map['session_id'] as String,
      agentId: map['agent_id'] as String?,
      certificateId: map['certificate_id'] as String?,
      status: map['status'] as String? ?? 'ACTIVE',
      totalRegistrations: map['total_registrations'] as int? ?? 0,
      syncedCount: map['synced_count'] as int? ?? 0,
      startedAt: map['started_at'] != null
          ? DateTime.parse(map['started_at'] as String)
          : null,
      completedAt: map['completed_at'] != null
          ? DateTime.parse(map['completed_at'] as String)
          : null,
    );
  }
}

/// Session status values
class SessionStatus {
  static const String active = 'ACTIVE';
  static const String completed = 'COMPLETED';
  static const String abandoned = 'ABANDONED';
}
