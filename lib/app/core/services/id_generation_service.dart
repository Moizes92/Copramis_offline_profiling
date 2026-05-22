import 'package:uuid/uuid.dart';

/// Service for generating unique identifiers for offline entities.
///
/// Uses UUID v4 (random) for maximum entropy and collision avoidance
/// in distributed offline-first scenarios where multiple agents may
/// be creating records simultaneously without coordination.
class IdGenerationService {
  static const _uuid = Uuid();

  /// Generates a unique local ID for offline entities.
  ///
  /// Returns a UUID v4 string in lowercase format:
  /// Example: "550e8400-e29b-41d4-a716-446655440000"
  ///
  /// This ID is used for:
  /// - Local tracking before sync
  /// - Mapping to server-assigned IDs
  /// - Preventing duplicate submissions
  static String generateLocalId() {
    return _uuid.v4();
  }

  /// Generates a unique session ID for tracking batch operations.
  ///
  /// Used to group related registrations created in the same
  /// agent field visit or work session.
  ///
  /// Example: "7c9e6679-7425-40de-944b-e07fc1f90ae7"
  static String generateSessionId() {
    return _uuid.v4();
  }

  /// Validates if a string is a valid UUID format.
  ///
  /// Checks against standard UUID v4 pattern.
  /// Returns true if valid, false otherwise.
  static bool isValidUuid(String? value) {
    if (value == null || value.isEmpty) return false;

    // UUID v4 pattern: 8-4-4-4-12 hex characters
    final pattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      caseSensitive: false,
    );

    return pattern.hasMatch(value);
  }
}
