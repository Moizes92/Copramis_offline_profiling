import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:copramis_tool/app/features/auth/data/repositories/keycloak_repository.dart';
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/repositories/sync_repository.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/core/providers/data_providers.dart'
    as core_data;
import 'package:copramis_tool/app/features/grower_registration/providers/registration_data_providers.dart'
    as reg_data;

/// Authentication state
sealed class AuthState {}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class AuthAuthenticated extends AuthState {
  final String accessToken;
  AuthAuthenticated({required this.accessToken});
}

class AuthError extends AuthState {
  final String message;
  AuthError({required this.message});
}

class AuthNotEligible extends AuthState {
  final String message;
  AuthNotEligible({required this.message});
}

class AuthUnauthenticated extends AuthState {}

/// Auth notifier managing authentication state
class AuthNotifier extends Notifier<AuthState> {
  late final KeycloakRepository _repository;
  late final SecureStorageService _storage;
  late final SyncRepository _syncRepository;

  @override
  AuthState build() {
    _repository = KeycloakRepository();
    _storage = SecureStorageService();
    _syncRepository = SyncRepository();
    return AuthInitial();
  }

  /// Login with username and password
  Future<void> login({
    required String username,
    required String password,
  }) async {
    debugPrint('[Auth] ==========================================');
    debugPrint('[Auth] ðŸš€ STARTING AUTH LOGIN FLOW');
    debugPrint('[Auth] ==========================================');
    state = AuthLoading();

    try {
      debugPrint('[Auth] Calling Keycloak repository...');
      final response = await _repository.loginWithCredentials(
        username: username,
        password: password,
      );

      debugPrint('[Auth] ------------------------------------------');
      debugPrint('[Auth] ðŸ’¾ Saving tokens to secure storage...');
      // Save tokens to secure storage
      await _storage.saveAccessToken(response.accessToken);
      debugPrint('[Auth] âœ… Access token saved');
      await _storage.saveRefreshToken(response.refreshToken);
      debugPrint('[Auth] âœ… Refresh token saved');
      await _storage.clearSavedCredentials();
      debugPrint('[Auth] Cleared legacy saved credentials');
      if (response.idToken != null) {
        await _storage.saveIdToken(response.idToken!);
        debugPrint('[Auth] âœ… ID token saved');

        // Debug: Show decoded ID token claims
        final userId = await _storage.getUserId();
        final agentName = await _storage.getAgentName();
        debugPrint('[Auth] ------------------------------------------');
        debugPrint('[Auth] ðŸ‘¤ User ID (sub): $userId');
        debugPrint('[Auth] ðŸ‘¤ User Name: $agentName');
      }

      // Save expiry
      final expiry = DateTime.now().add(Duration(seconds: response.expiresIn));
      await _storage.saveTokenExpiry(expiry);
      await _storage.updateLastActiveTime();
      debugPrint('[Auth] âœ… Token expiry saved: $expiry');
      if (EnvironmentConfig.isPortalRealm) {
        final userId = await _storage.getUserId();
        if (userId == null || userId.isEmpty) {
          state = AuthNotEligible(message: 'Could not identify portal user');
          return;
        }

        final agent = await _syncRepository.getAgentInfo(userId);
        if (!agent.eligibleForSync) {
          state = AuthNotEligible(
            message: agent.message ?? 'Agent is not eligible for sync',
          );
          return;
        }
      }


      // Staff/BBT authorization is validated by protected sync endpoints.
      state = AuthAuthenticated(accessToken: response.accessToken);
      debugPrint('[Auth] ==========================================');
      debugPrint('[Auth] âœ… LOGIN COMPLETE - User authenticated!');
      debugPrint('[Auth] ==========================================');
    } on AuthenticationException catch (e) {
      state = AuthError(message: e.message);
      debugPrint('[Auth] âŒ Login failed: ${e.message}');
    } on SyncException catch (e) {
      state = AuthNotEligible(message: e.message);
      debugPrint('[Auth] Portal eligibility failed: ${e.message}');
    } catch (e, stackTrace) {
      state = AuthError(message: 'An unexpected error occurred');
      debugPrint('[Auth] âŒ Unexpected error: $e');
      debugPrint('[Auth] Stack trace: $stackTrace');
    }
  }

  /// Logout
  Future<void> logout() async {
    try {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken != null) {
        await _repository.logout(refreshToken);
      }
    } catch (e) {
      debugPrint('[Auth] Logout error: $e');
    } finally {
      await _storage.clearAll();

      // Invalidate ALL cached reference-data providers so that stale data
      // from the previous session doesn't bleed into the next login.
      // Without this, the keepAlive FutureProviders survive across
      // logout/login because the ProviderScope is never recreated.
      ref.invalidate(reg_data.wardsProvider);
      ref.invalidate(reg_data.villagesByWardProvider);
      ref.invalidate(reg_data.locationByIdProvider);
      ref.invalidate(reg_data.serviceFieldsProvider);
      ref.invalidate(reg_data.requiredDocumentsProvider);
      ref.invalidate(core_data.wardsProvider);
      ref.invalidate(core_data.villagesByWardProvider);
      ref.invalidate(core_data.serviceFieldsProvider);
      ref.invalidate(core_data.activeServiceProvider);
      ref.invalidate(core_data.requiredDocumentsProvider);
      ref.invalidate(core_data.allVillagesProvider);
      ref.invalidate(core_data.allRequiredDocumentsProvider);
      ref.invalidate(core_data.cropsProvider);

      state = AuthUnauthenticated();
    }
  }

  /// Check if user is authenticated
  ///
  /// Only checks locally-stored tokens â€” does NOT make a network call.
  /// This ensures the app opens immediately when offline.
  /// Token validity (expiry) is handled lazily by [SecureStorageService.ensureValidToken]
  /// the first time an online feature (push/pull) is used.
  Future<bool> checkAuth() async {
    debugPrint('[Auth] ==========================================');
    debugPrint('[Auth] ðŸ” CHECKING AUTH STATUS (offline-safe)');
    debugPrint('[Auth] ==========================================');

    final hasTokens = await _storage.hasTokens();
    if (!hasTokens) {
      debugPrint('[Auth] âŒ No tokens stored â€” user must log in');
      state = AuthUnauthenticated();
      return false;
    }

    // Tokens are present. Trust them and let the user into the app.
    // If the token is expired it will be refreshed silently the next time
    // the user performs an online action (push/pull).
    final token = await _storage.getAccessToken();
    state = AuthAuthenticated(accessToken: token!);
    debugPrint('[Auth] âœ… Tokens found â€” user authenticated (offline-safe)');
    return true;
  }
}

/// Auth provider
final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);





