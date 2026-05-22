/// Token Refresh Service
///
/// Performs a silent OAuth2 refresh-token grant against Keycloak.
/// Lives in core so it can be used by any repository without creating
/// a dependency on the features/auth layer.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Holds the new access-token and related fields returned by a refresh.
class RefreshedTokens {
  const RefreshedTokens({
    required this.accessToken,
    this.refreshToken,
    this.idToken,
    required this.expiresIn,
  });

  final String accessToken;
  final String? refreshToken;
  final String? idToken;
  final int expiresIn;
}

/// Thin service that performs a single refresh-token HTTP call.
///
/// Returns `null` when:
/// - The device is offline (SocketException / TimeoutException)
/// - The refresh token is expired or rejected by the server (401/400)
///
/// The caller should keep using the old access token when `null` is returned,
/// so the app stays functional offline.
class TokenRefreshService {
  static final http.Client _client = http.Client();

  /// Attempt a silent token refresh.
  /// Returns [RefreshedTokens] on success, `null` on any recoverable failure.
  static Future<RefreshedTokens?> refresh(String refreshToken) async {
    debugPrint('[TokenRefresh] 🔄 Attempting silent token refresh...');
    try {
      final response = await _client
          .post(
            Uri.parse(EnvironmentConfig.tokenUrl),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: {
              'grant_type': 'refresh_token',
              'client_id': EnvironmentConfig.clientId,
              'client_secret': EnvironmentConfig.clientSecret,
              'refresh_token': refreshToken,
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        debugPrint('[TokenRefresh] ✅ Token refreshed successfully');
        return RefreshedTokens(
          accessToken: json['access_token'] as String,
          refreshToken: json['refresh_token'] as String?,
          idToken: json['id_token'] as String?,
          expiresIn: json['expires_in'] as int? ?? 300,
        );
      }

      debugPrint(
        '[TokenRefresh] ⚠️ Refresh rejected (${response.statusCode}) '
        '— keeping existing token',
      );
      return null;
    } on SocketException {
      debugPrint('[TokenRefresh] 📵 Offline — kept existing token');
      return null;
    } on TimeoutException {
      debugPrint('[TokenRefresh] ⏱ Refresh timed out — kept existing token');
      return null;
    } catch (e) {
      debugPrint('[TokenRefresh] ❌ Unexpected refresh error: $e');
      return null;
    }
  }

  /// Attempt a full re-authentication using stored username/password (password grant).
  /// Used as a fallback when the refresh token is also expired/rejected.
  /// Returns [RefreshedTokens] on success, `null` on any failure.
  static Future<RefreshedTokens?> reAuthenticate({
    required String username,
    required String password,
  }) async {
    debugPrint(
      '[TokenRefresh] 🔑 Attempting re-auth with stored credentials...',
    );
    try {
      final response = await _client
          .post(
            Uri.parse(EnvironmentConfig.tokenUrl),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: {
              'grant_type': 'password',
              'client_id': EnvironmentConfig.clientId,
              'client_secret': EnvironmentConfig.clientSecret,
              'username': username,
              'password': password,
              'scope': 'openid',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        debugPrint('[TokenRefresh] ✅ Re-auth successful');
        return RefreshedTokens(
          accessToken: json['access_token'] as String,
          refreshToken: json['refresh_token'] as String?,
          idToken: json['id_token'] as String?,
          expiresIn: json['expires_in'] as int? ?? 300,
        );
      }

      debugPrint(
        '[TokenRefresh] ⚠️ Re-auth rejected (${response.statusCode}) — credentials may be invalid',
      );
      return null;
    } on SocketException {
      debugPrint('[TokenRefresh] 📵 Offline — cannot re-auth');
      return null;
    } on TimeoutException {
      debugPrint('[TokenRefresh] ⏱ Re-auth timed out');
      return null;
    } catch (e) {
      debugPrint('[TokenRefresh] ❌ Unexpected re-auth error: $e');
      return null;
    }
  }
}
