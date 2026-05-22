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

/// Storage keys for secure storage
class _StorageKeys {
  static const accessToken = 'access_token';
  static const refreshToken = 'refresh_token';
  static const idToken = 'id_token';
  static const tokenExpiry = 'token_expiry';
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
    accessibility: KeychainAccessibility.first_unlock,
  );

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

  /// Get user ID (sub claim) from ID token
  Future<String?> getUserId() async {
    debugPrint('[SecureStorage] Getting user ID from ID token...');
    final idToken = await getIdToken();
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
    final idToken = await getIdToken();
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

  /// Save login credentials for silent re-authentication
  Future<void> saveCredentials(String username, String password) async {
    await _storage.write(
      key: _StorageKeys.username,
      value: username,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
    await _storage.write(
      key: _StorageKeys.password,
      value: password,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Get saved username
  Future<String?> getSavedUsername() async {
    return _storage.read(
      key: _StorageKeys.username,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Get saved password
  Future<String?> getSavedPassword() async {
    return _storage.read(
      key: _StorageKeys.password,
      aOptions: _androidOptions,
      iOptions: _iosOptions,
    );
  }

  /// Clear all stored tokens (logout)
  Future<void> clearAll() async {
    await _storage.deleteAll(aOptions: _androidOptions, iOptions: _iosOptions);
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
        '[SecureStorage] ⚠️ No refresh token stored — using old access token',
      );
      return token;
    }

    RefreshedTokens? refreshed = await TokenRefreshService.refresh(
      storedRefreshToken,
    );

    if (refreshed == null) {
      // Refresh token expired or rejected — attempt silent re-auth with stored credentials.
      debugPrint(
        '[SecureStorage] ⚠️ Refresh failed — trying credential re-auth',
      );
      final savedUsername = await getSavedUsername();
      final savedPassword = await getSavedPassword();
      if (savedUsername != null && savedPassword != null) {
        refreshed = await TokenRefreshService.reAuthenticate(
          username: savedUsername,
          password: savedPassword,
        );
        if (refreshed == null) {
          debugPrint('[SecureStorage] ❌ Re-auth failed — keeping old token');
          return token;
        }
        debugPrint('[SecureStorage] ✅ Re-auth succeeded — new tokens obtained');
      } else {
        debugPrint(
          '[SecureStorage] ❌ No saved credentials — keeping old token',
        );
        return token;
      }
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
      debugPrint(
        '[SecureStorage] ⚠️ Refresh failed — trying credential re-auth',
      );
      final savedUsername = await getSavedUsername();
      final savedPassword = await getSavedPassword();
      if (savedUsername != null && savedPassword != null) {
        refreshed = await TokenRefreshService.reAuthenticate(
          username: savedUsername,
          password: savedPassword,
        );
      }
    }

    if (refreshed == null) {
      debugPrint(
        '[SecureStorage] ❌ Force-refresh failed — all methods exhausted',
      );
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
