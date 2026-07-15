/// Environment Configuration for Keycloak Authentication
///
/// Purpose: Centralized configuration for different environments
/// - Reads sensitive credentials from .env file
/// - Development and Production settings
/// - Session timeout configurations
library;

import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Environment types
enum Environment { development, production }

/// Environment Configuration
///
/// IMPORTANT: Call `await EnvironmentConfig.load()` in main() before runApp()
class EnvironmentConfig {
  static bool _isLoaded = false;

  /// Load environment variables from .env file
  /// Must be called before accessing any config values
  static Future<void> load() async {
    if (_isLoaded) return;
    await dotenv.load(fileName: '.env');
    _isLoaded = true;
  }

  /// Current environment - defaults to development
  static Environment get current {
    final envString = dotenv.env['ENVIRONMENT'] ?? 'development';
    return Environment.values.firstWhere(
      (e) => e.name == envString,
      orElse: () => Environment.development,
    );
  }

  /// Get environment-specific value with prefix (DEV_ or PROD_)
  static String _getEnvValue(String key) {
    final prefix = current == Environment.development ? 'DEV' : 'PROD';
    return dotenv.env['${prefix}_$key'] ?? '';
  }

  /// Keycloak base URL from .env
  static String get keycloakUrl => _getEnvValue('KEYCLOAK_URL');

  /// Backend API Base URL from .env
  static String get baseUrl => _getEnvValue('BASE_URL');

  /// Keycloak realm from .env
  static String get realm => _getEnvValue('KEYCLOAK_REALM');

  /// True when the app is configured for the legacy portal/agent realm.
  static bool get isPortalRealm => realm.toLowerCase() == 'portal';

  /// Keycloak client ID from .env
  static String get clientId => _getEnvValue('KEYCLOAK_CLIENT_ID');

  /// Keycloak client secret from .env
  static String get clientSecret => _getEnvValue('KEYCLOAK_CLIENT_SECRET');

  /// Token endpoint URL
  static String get tokenUrl =>
      '$keycloakUrl/realms/$realm/protocol/openid-connect/token';

  /// User info endpoint URL
  static String get userInfoUrl =>
      '$keycloakUrl/realms/$realm/protocol/openid-connect/userinfo';

  /// Logout endpoint URL
  static String get logoutUrl =>
      '$keycloakUrl/realms/$realm/protocol/openid-connect/logout';

  /// Session timeout
  static const Duration sessionTimeout = Duration(minutes: 5);

  /// Access token lifetime
  static const Duration accessTokenLifetime = Duration(minutes: 5);

  /// Refresh token lifetime
  static const Duration refreshTokenLifetime = Duration(days: 1);

  /// Maximum retry attempts for network requests
  static const int maxRetryAttempts = 3;

  /// Delay between retry attempts
  static const Duration retryDelay = Duration(seconds: 2);
}

