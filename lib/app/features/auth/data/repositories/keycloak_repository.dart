/// Keycloak Repository
///
/// Purpose: Handles all HTTP communication with Keycloak server
/// - Login with username/password
/// - Token refresh
/// - Includes retry logic for network resilience
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:retry/retry.dart';

/// Exception thrown when authentication fails
class AuthenticationException implements Exception {
  AuthenticationException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'AuthenticationException: $message';
}

/// Token response from Keycloak
class TokenResponse {
  final String accessToken;
  final String refreshToken;
  final String? idToken;
  final int expiresIn;
  final int refreshExpiresIn;

  TokenResponse({
    required this.accessToken,
    required this.refreshToken,
    this.idToken,
    required this.expiresIn,
    required this.refreshExpiresIn,
  });

  factory TokenResponse.fromJson(Map<String, dynamic> json) {
    return TokenResponse(
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      idToken: json['id_token'] as String?,
      expiresIn: json['expires_in'] as int? ?? 300,
      refreshExpiresIn: json['refresh_expires_in'] as int? ?? 86400,
    );
  }
}

/// Repository for Keycloak authentication operations
class KeycloakRepository {
  KeycloakRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Login with username and password (OAuth2 password grant)
  Future<TokenResponse> loginWithCredentials({
    required String username,
    required String password,
  }) async {
    debugPrint('[Keycloak] ==========================================');
    debugPrint('[Keycloak] 🔐 STARTING LOGIN');
    debugPrint('[Keycloak] ==========================================');
    debugPrint('[Keycloak] Username: $username');
    debugPrint('[Keycloak] Token URL: ${EnvironmentConfig.tokenUrl}');
    debugPrint('[Keycloak] Client ID: ${EnvironmentConfig.clientId}');

    final r = RetryOptions(
      maxAttempts: EnvironmentConfig.maxRetryAttempts,
      delayFactor: EnvironmentConfig.retryDelay,
    );

    try {
      debugPrint('[Keycloak] 📡 Making token request...');
      final response = await r.retry(
        () => _makeTokenRequest(username: username, password: password),
        retryIf: (e) {
          debugPrint('[Keycloak] Retry check for error: $e');
          return e is SocketException || e is TimeoutException;
        },
      );

      debugPrint('[Keycloak] ------------------------------------------');
      debugPrint('[Keycloak] Response status: ${response.statusCode}');
      debugPrint('[Keycloak] Response headers: ${response.headers}');

      if (response.statusCode == 200) {
        final json = _decodeJsonObject(response.body);
        debugPrint('[Keycloak] ✅ LOGIN SUCCESSFUL!');
        debugPrint('[Keycloak] ID Token present: ${json['id_token'] != null}');
        debugPrint('[Keycloak] Expires in: ${json['expires_in']} seconds');
        debugPrint('[Keycloak] ==========================================');
        return TokenResponse.fromJson(json);
      } else {
        final errorDescription =
            _extractErrorMessage(response.body) ?? 'Login failed';
        debugPrint('[Keycloak] ❌ LOGIN FAILED!');
        debugPrint('[Keycloak] Error: $errorDescription');
        debugPrint('[Keycloak] ==========================================');
        throw AuthenticationException(
          errorDescription,
          statusCode: response.statusCode,
        );
      }
    } on SocketException {
      debugPrint('[Keycloak] ❌ No internet connection');
      throw AuthenticationException(
        'No internet connection. Please check your network.',
      );
    } on TimeoutException {
      debugPrint('[Keycloak] ❌ Connection timed out');
      throw AuthenticationException('Connection timed out. Please try again.');
    }
  }

  Future<http.Response> _makeTokenRequest({
    required String username,
    required String password,
  }) {
    return _client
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
  }

  Map<String, dynamic> _decodeJsonObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      // Use a generic auth error when Keycloak returns non-JSON content.
    }
    throw AuthenticationException(
      'Invalid response from authentication server',
    );
  }

  String? _extractErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;

      for (final key in const [
        'error_description',
        'message',
        'error',
        'detail',
        'title',
      ]) {
        final value = decoded[key];
        if (value is String && value.trim().isNotEmpty) {
          return value.trim();
        }
      }
    } catch (_) {
      // Keep the fallback when Keycloak returns non-JSON content.
    }
    return null;
  }

  /// Refresh token
  Future<TokenResponse> refreshToken(String refreshToken) async {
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
        .timeout(const Duration(seconds: 20));

    if (response.statusCode == 200) {
      final json = _decodeJsonObject(response.body);
      return TokenResponse.fromJson(json);
    } else {
      throw AuthenticationException(
        _extractErrorMessage(response.body) ?? 'Token refresh failed',
        statusCode: response.statusCode,
      );
    }
  }

  /// Logout from Keycloak
  Future<void> logout(String refreshToken) async {
    try {
      await _client.post(
        Uri.parse(EnvironmentConfig.logoutUrl),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: {
          'client_id': EnvironmentConfig.clientId,
          'client_secret': EnvironmentConfig.clientSecret,
          'refresh_token': refreshToken,
        },
      );
    } catch (e) {
      debugPrint('[Keycloak] Logout error: $e');
    }
  }
}
