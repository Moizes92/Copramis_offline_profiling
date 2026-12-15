/// Secure Storage Service for Authentication Tokens
///
/// Purpose: Encrypted storage for sensitive authentication data
/// - Uses flutter_secure_storage (iOS Keychain / Android Keystore)
/// - Handles token storage, retrieval, and deletion
library;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:flutter/foundation.dart';
import 'package:copramis_tool/app/core/services/auth/token_refresh_service.dart';
import 'package:copramis_tool/app/core/services/auth/session_expiration_service.dart';

/// Storage keys for secure storage
class _StorageKeys {
  static const accessToken = 'access_token';
  static const refreshToken = 'refresh_token';
  static const idToken = 'id_token';
  static const tokenExpiry = 'token_expiry';
  static const activeAuthRealm = 'active_auth_realm';
  static const activeLocalUserId = 'active_local_user_id';
  static const activeLocalWorkspace = 'active_local_workspace';
  static const selectedCertificationOperationId =
      'selected_certification_operation_id';
  static const deviceLoggedIn = 'device_logged_in';
  static const lastActiveTime = 'last_active_time';
  static const username = 'saved_username';
  static const password = 'saved_password';
}

/// Secure Storage Service for managing authentication tokens
class SecureStorageService {
  SecureStorageService() : _storage = const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _androidOptions = AndroidOptions(
    encryptedSharedPreferences: true,
  );

  static const _iosOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  );

  static const _legacyIosOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock,
  );

  /// Rewrites credentials created by older releases as device-only items.
  Future<void> migrateIosKeychainItemsToDeviceOnly() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;

    final legacyItems = await _storage.readAll(iOptions: _legacyIosOptions);
    for (final entry in legacyItems.entries) {
      await _storage.write(
        key: entry.key,
        value: entry.value,
        iOptions: _iosOptions,
      );
    }
  }

  /// Save access token
  Future<void> saveAccessToken(String token) async {
    await _storage.write(
      key: _StorageKeys.accessToken,
      value: token,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Save refresh token
  Future<void> saveRefreshToken(String token) async {
    await _storage.write(
      key: _StorageKeys.refreshToken,
      value: token,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Save ID token
  Future<void> saveIdToken(String token) async {
    await _storage.write(
      key: _StorageKeys.idToken,
      value: token,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Get access token
  Future<String?> getAccessToken() async {
    return _storage.read(
      key: _StorageKeys.accessToken,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Get refresh token
  Future<String?> getRefreshToken() async {
    return _storage.read(
      key: _StorageKeys.refreshToken,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Get ID token
  Future<String?> getIdToken() async {
    return _storage.read(
      key: _StorageKeys.idToken,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  Future<void> saveActiveAuthRealm(String realm) async {
    await _storage.write(
      key: _StorageKeys.activeAuthRealm,
      value: realm,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  Future<String?> getActiveAuthRealm() async {
    return _storage.read(
      key: _StorageKeys.activeAuthRealm,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Persists the account identity needed to reopen its private database even
  /// when expired API tokens have been cleared.
  Future<void> saveActiveLocalAccount({
    required String userId,
    required String workspaceId,
  }) async {
    await _storage.write(
      key: _StorageKeys.activeLocalUserId,
      value: userId,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
    await _storage.write(
      key: _StorageKeys.activeLocalWorkspace,
      value: workspaceId,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }
    // this is used to get the active local user id and workspace id for offline access
  Future<String?> getActiveLocalUserId() async {
    return _storage.read(
      key: _StorageKeys.activeLocalUserId,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  Future<String?> getActiveLocalWorkspace() async {
    return _storage.read(
      key: _StorageKeys.activeLocalWorkspace,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  Future<void> clearActiveLocalAccount() async {
    for (final key in const [
      _StorageKeys.activeLocalUserId,
      _StorageKeys.activeLocalWorkspace,
    ]) {
      await _storage.delete(
        key: key,
        aOptions: _androidOptions,
        iOptions: _iosOptions,
      );
    }
  }

  /// Keeps the active certification operation separate from the app session.
  /// The operation is revalidated against the server whenever the user syncs.
  Future<void> saveSelectedCertificationOperationId(String operationId) async {
    await _storage.write(
      key: await _selectedCertificationOperationKey(),
      value: operationId,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  Future<String?> getSelectedCertificationOperationId() {
    return _readSelectedCertificationOperationId();
  }

  Future<String?> _readSelectedCertificationOperationId() async {
    return _storage.read(
      key: await _selectedCertificationOperationKey(),
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  Future<void> clearSelectedCertificationOperationId() async {
    await _storage.delete(
      key: await _selectedCertificationOperationKey(),
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  Future<String> _selectedCertificationOperationKey() async {
    // API credentials may be cleared while offline access and saved records
    // remain available. Use the same durable identity as workspace restoration.
    final localUserId = await getActiveLocalUserId();
    final userId = localUserId?.trim().isNotEmpty == true
        ? localUserId!.trim()
        : await getUserId();
    return userId == null || userId.isEmpty
        ? _StorageKeys.selectedCertificationOperationId
        : '${_StorageKeys.selectedCertificationOperationId}_$userId';
  }

  /// Marks this installed app as having completed its first online login.
  ///
  /// This is intentionally separate from token presence so the app can still
  /// open offline after the API session expires. Online API actions will
  /// re-authenticate lazily when the stored tokens can no longer be refreshed.
  Future<void> markDeviceLoggedIn() async {
    await _storage.write(
      key: _StorageKeys.deviceLoggedIn,
      value: 'true',
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  Future<bool> isDeviceLoggedIn() async {
    final value = await _storage.read(
      key: _StorageKeys.deviceLoggedIn,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
    return value == 'true';
  }

  /// Save token expiry time
  Future<void> saveTokenExpiry(DateTime expiry) async {
    await _storage.write(
      key: _StorageKeys.tokenExpiry,
      value: expiry.toIso8601String(),
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Get token expiry time
  Future<DateTime?> getTokenExpiry() async {
    final expiryStr = await _storage.read(
      key: _StorageKeys.tokenExpiry,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
    if (expiryStr != null) {
      return DateTime.tryParse(expiryStr);
    }
    return null;
  }

  /// Update last active time (for session timeout tracking)
  Future<void> updateLastActiveTime() async {
    await _storage.write(
      key: _StorageKeys.lastActiveTime,
      value: DateTime.now().toIso8601String(),
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Get last active time
  Future<DateTime?> getLastActiveTime() async {
    final timeStr = await _storage.read(
      key: _StorageKeys.lastActiveTime,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
    if (timeStr != null) {
      return DateTime.tryParse(timeStr);
    }
    return null;
  }

  /// Check if user has stored tokens (is authenticated)
  Future<bool> hasTokens() async {
    final token = await getAccessToken();
    return token != null && token.isNotEmpty;
  }

  Future<String?> _getIdentityToken() async {
    final idToken = await getIdToken();
    if (idToken != null && idToken.isNotEmpty) return idToken;
    return getAccessToken();
  }

  /// Get user ID (sub claim) from ID token, falling back to access token
  Future<String?> getUserId() async {
    debugPrint('[SecureStorage] Getting user ID from ID token...');
    final idToken = await _getIdentityToken();
    if (idToken == null || idToken.isEmpty) {
      debugPrint('[SecureStorage] ❌ No ID token found');
      return null;
    }
    try {
      debugPrint('[SecureStorage] Decoding ID token...');
      final decoded = JwtDecoder.decode(idToken);
      final userId = decoded['sub'] as String?;
      debugPrint('[SecureStorage] ✅ User ID (sub): $userId');
      debugPrint('[SecureStorage] Token claims: ${decoded.keys.toList()}');
      return userId;
    } catch (e) {
      debugPrint('[SecureStorage] ❌ Failed to decode ID token: $e');
      return null;
    }
  }

  /// Get user name from ID token (preferred_username or name claim)
  Future<String?> getAgentName() async {
    debugPrint('[SecureStorage] Getting agent name from ID token...');
    final idToken = await _getIdentityToken();
    if (idToken == null || idToken.isEmpty) {
      debugPrint('[SecureStorage] ❌ No ID token for agent name');
      return null;
    }
    try {
      final decoded = JwtDecoder.decode(idToken);
      // Try different claim names used by Keycloak
      final name =
          decoded['name'] ??
          decoded['preferred_username'] ??
          decoded['given_name'];
      debugPrint('[SecureStorage] ✅ Agent name: $name');
      return name as String?;
    } catch (e) {
      debugPrint('[SecureStorage] ❌ Failed to get agent name: $e');
      return null;
    }
  }

  Future<void> clearSavedCredentials() async {
    await _storage.delete(
      key: _StorageKeys.username,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
    await _storage.delete(
      key: _StorageKeys.password,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Clears only API session credentials while preserving offline app access.
  ///
  /// Used when an API action discovers that the access/refresh token can no
  /// longer be used. The device remains recognized as previously logged in, so
  /// offline work and the saved workspace choice remain available after the
  /// user re-authenticates.
  Future<void> clearApiSession() async {
    for (final key in const [
      _StorageKeys.accessToken,
      _StorageKeys.refreshToken,
      _StorageKeys.idToken,
      _StorageKeys.tokenExpiry,
      _StorageKeys.lastActiveTime,
    ]) {
      await _storage.delete(
        key: key,
        aOptions: _androidOptions,
        iOptions: _iosOptions,
      );
    }
    await clearSavedCredentials();
  }

  /// Clears login access while retaining account-specific operation preferences.
  Future<void> clearForLogout() async {
    await clearApiSession();
    await clearActiveLocalAccount();
    for (final key in const [
      _StorageKeys.activeAuthRealm,
      _StorageKeys.deviceLoggedIn,
    ]) {
      await _storage.delete(
        key: key,
        aOptions: _androidOptions,
        iOptions: _iosOptions,
      );
    }
  }

  /// Clears all secure data, including preferences, for an explicit full reset.
  Future<void> clearDeviceAccess() async {
    await _storage.deleteAll(aOptions: _androidOptions, iOptions: _iosOptions);
  }

  /// Clear all stored secure data.
  Future<void> clearAll() async {
    await clearDeviceAccess();
  }

  /// Clears the unusable session and tells the router to return to login.
  Future<void> _expireSession() async {
    debugPrint(
      '[SecureStorage] Session expired; clearing tokens and redirecting to login',
    );
    await clearApiSession();
    SessionExpirationService.instance.expire();
  }

  // ---------------------------------------------------------------------------
  // Token refresh helper
  // ---------------------------------------------------------------------------

  /// Returns a valid access token.
  ///
  /// If the stored token is within 1 minute of expiry (or already expired) and
  /// the device is online, a silent refresh is performed and the new token is
  /// persisted and returned.
  ///
  /// If the device is offline, or the refresh fails for any reason, the
  /// existing stored token is returned as-is so the app keeps working.
  Future<String?> ensureValidToken() async {
    final token = await getAccessToken();
    if (token == null || token.isEmpty) return null;

    final expiry = await getTokenExpiry();
    final isExpiredOrExpiringSoon =
        expiry != null &&
        DateTime.now().isAfter(expiry.subtract(const Duration(minutes: 1)));

    if (!isExpiredOrExpiringSoon) {
      debugPrint('[SecureStorage] ✅ Token still valid — no refresh needed');
      return token;
    }

    debugPrint('[SecureStorage] ⏰ Token expired/expiring — attempting refresh');
    final storedRefreshToken = await getRefreshToken();
    if (storedRefreshToken == null || storedRefreshToken.isEmpty) {
      debugPrint(
        '[SecureStorage] No refresh token stored; using existing token until API rejects it',
      );
      return token;
    }

    RefreshedTokens? refreshed = await TokenRefreshService.refresh(
      storedRefreshToken,
    );

    if (refreshed == null) {
      debugPrint(
        '[SecureStorage] Refresh failed; using existing token until API rejects it',
      );
      return token;
    }

    // Persist the new credentials.
    await saveAccessToken(refreshed.accessToken);
    if (refreshed.refreshToken != null) {
      await saveRefreshToken(refreshed.refreshToken!);
    }
    if (refreshed.idToken != null) {
      await saveIdToken(refreshed.idToken!);
    }
    await saveTokenExpiry(
      DateTime.now().add(Duration(seconds: refreshed.expiresIn)),
    );
    await updateLastActiveTime();
    debugPrint(
      '[SecureStorage] 💾 New token saved, expires in ${refreshed.expiresIn}s',
    );
    return refreshed.accessToken;
  }

  /// Force a token refresh regardless of expiry — used after receiving a 401.
  /// Tries refresh-token grant first, then falls back to credential re-auth.
  Future<String?> forceRefreshToken() async {
    debugPrint('[SecureStorage] 🔄 Force-refreshing token after 401...');
    final storedRefreshToken = await getRefreshToken();
    RefreshedTokens? refreshed;

    if (storedRefreshToken != null && storedRefreshToken.isNotEmpty) {
      refreshed = await TokenRefreshService.refresh(storedRefreshToken);
    }

    if (refreshed == null) {
      debugPrint('[SecureStorage] Refresh failed after 401');
    }

    if (refreshed == null) {
      debugPrint(
        '[SecureStorage] ❌ Force-refresh failed — all methods exhausted',
      );
      await _expireSession();
      return null;
    }

    await saveAccessToken(refreshed.accessToken);
    if (refreshed.refreshToken != null) {
      await saveRefreshToken(refreshed.refreshToken!);
    }
    if (refreshed.idToken != null) await saveIdToken(refreshed.idToken!);
    await saveTokenExpiry(
      DateTime.now().add(Duration(seconds: refreshed.expiresIn)),
    );
    await updateLastActiveTime();
    debugPrint('[SecureStorage] ✅ Force-refresh succeeded — new token saved');
    return refreshed.accessToken;
  }
}
