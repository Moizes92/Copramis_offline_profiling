import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../config/environment_config.dart';
import '../storage/secure_storage_service.dart';
import 'database_service.dart';

/// Coordinates the authenticated account identity with its private SQLite file.
class LocalAccountWorkspaceService {
  LocalAccountWorkspaceService({
    DatabaseService? database,
    SecureStorageService? storage,
  }) : _database = database ?? DatabaseService(),
       _storage = storage ?? SecureStorageService();

  final DatabaseService _database;
  final SecureStorageService _storage;

  /// Builds a stable, non-identifying workspace key.
  ///
  /// Environment and realm are part of the scope so a Keycloak subject can
  /// never reuse demo data on live, or portal data in backoffice.
  static String workspaceIdFor({
    required String userId,
    required String realm,
    required Environment environment,
  }) {
    final normalizedUserId = userId.trim();
    final normalizedRealm = realm.trim().toLowerCase();
    if (normalizedUserId.isEmpty || normalizedRealm.isEmpty) {
      throw ArgumentError('User ID and authentication realm are required');
    }
    final scope = '${environment.name}|$normalizedRealm|$normalizedUserId';
    return sha256.convert(utf8.encode(scope)).toString();
  }

  /// Activates the account after online authentication.
  ///
  /// Returns true when the account/environment workspace changed.
  Future<bool> activateForAuthenticatedUser({
    required String userId,
    required String realm,
  }) async {
    final workspaceId = workspaceIdFor(
      userId: userId,
      realm: realm,
      environment: EnvironmentConfig.current,
    );
    final previousWorkspaceId = await _storage.getActiveLocalWorkspace();

    // An interactive login must never auto-claim the old shared database. Its
    // previous owner cannot be proven after the old app logged out.
    await _database.activateWorkspace(workspaceId);
    await _storage.saveActiveLocalAccount(
      userId: userId.trim(),
      workspaceId: workspaceId,
    );
    return previousWorkspaceId != workspaceId;
  }

  /// Restores the last account for offline app startup.
  ///
  /// On the first launch after upgrading, the durable local-account keys do
  /// not exist yet. A still-saved JWT can prove who owned the legacy database,
  /// so only that path is allowed to migrate it.
  Future<bool> restoreSavedWorkspace() async {
    var userId = await _storage.getActiveLocalUserId();
    var mayMigrateLegacyDatabase = false;

    if (userId == null || userId.trim().isEmpty) {
      userId = await _storage.getUserId();
      mayMigrateLegacyDatabase = userId != null && userId.trim().isNotEmpty;
    }
    if (userId == null || userId.trim().isEmpty) return false;

    final realm = await _storage.getActiveAuthRealm();
    if (realm == null || realm.trim().isEmpty) return false;
    EnvironmentConfig.setActiveAuthRealm(realm);

    final workspaceId = workspaceIdFor(
      userId: userId,
      realm: realm,
      environment: EnvironmentConfig.current,
    );
    await _database.activateWorkspace(
      workspaceId,
      migrateLegacyDatabase: mayMigrateLegacyDatabase,
    );
    await _storage.saveActiveLocalAccount(
      userId: userId.trim(),
      workspaceId: workspaceId,
    );
    return true;
  }

  Future<void> deactivate() async {
    await _database.deactivateWorkspace();
    await _storage.clearActiveLocalAccount();
  }
}
