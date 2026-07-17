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
import 'package:copramis_tool/app/core/services/endpoints/api_endpoints.dart';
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
    final body = <String, String>{
      'grant_type': 'refresh_token',
      'client_id': EnvironmentConfig.clientId,
      'refresh_token': refreshToken,
    };
    final clientSecret = EnvironmentConfig.clientSecret;
    if (clientSecret.isNotEmpty) body['client_secret'] = clientSecret;
    try {
      final response = await _client
          .post(
            Uri.parse(ApiEndpoints.authentication.token),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: body,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final json = _decodeJsonObject(response.body);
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

  static Map<String, dynamic> _decodeJsonObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // Treat malformed token responses as refresh failure.
    }
    return const {};
  }
}
