import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:copramis_tool/app/features/auth/data/repositories/keycloak_repository.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/core/repositories/sync_repository.dart';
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
    debugPrint('[Auth] 🚀 STARTING AUTH LOGIN FLOW');
    debugPrint('[Auth] ==========================================');
    state = AuthLoading();

    try {
      debugPrint('[Auth] Calling Keycloak repository...');
      final response = await _repository.loginWithCredentials(
        username: username,
        password: password,
      );

      debugPrint('[Auth] ------------------------------------------');
      debugPrint('[Auth] 💾 Saving tokens to secure storage...');
      // Save tokens to secure storage
      await _storage.saveAccessToken(response.accessToken);
      debugPrint('[Auth] ✅ Access token saved');
      await _storage.saveRefreshToken(response.refreshToken);
      debugPrint('[Auth] ✅ Refresh token saved');
      await _storage.clearSavedCredentials();
      debugPrint('[Auth] Cleared legacy saved credentials');
      if (response.idToken != null) {
        await _storage.saveIdToken(response.idToken!);
        debugPrint('[Auth] ✅ ID token saved');

        // Debug: Show decoded ID token claims
        final userId = await _storage.getUserId();
        final agentName = await _storage.getAgentName();
        debugPrint('[Auth] ------------------------------------------');
        debugPrint('[Auth] 👤 User ID (sub): $userId');
        debugPrint('[Auth] 👤 Agent Name: $agentName');
      }

      // Save expiry
      final expiry = DateTime.now().add(Duration(seconds: response.expiresIn));
      await _storage.saveTokenExpiry(expiry);
      await _storage.updateLastActiveTime();
      debugPrint('[Auth] ✅ Token expiry saved: $expiry');

      // Validate agent eligibility
      debugPrint('[Auth] ------------------------------------------');
      debugPrint('[Auth] 🔍 Validating agent eligibility...');
      try {
        final userId = await _storage.getUserId();
        if (userId == null || userId.isEmpty) {
          state = AuthNotEligible(
            message: 'Unable to retrieve user information from login token.',
          );
          debugPrint('[Auth] ❌ No user ID found in token');
          return;
        }

        debugPrint('[Auth] 📡 Calling agent API for userId: $userId');
        final agentInfo = await _syncRepository.getAgentInfo();

        debugPrint('[Auth] 🔍 Checking eligibleForSync field...');
        debugPrint('[Auth] Agent status: ${agentInfo.status}');
        debugPrint('[Auth] Eligible for sync: ${agentInfo.eligibleForSync}');

        if (!agentInfo.eligibleForSync) {
          state = AuthNotEligible(
            message:
                agentInfo.message ??
                'We detected you have an account but you have no permission to be a profiling agent.',
          );
          debugPrint('[Auth] ❌ Agent NOT eligible for profiling');
          debugPrint('[Auth] Message: ${agentInfo.message}');
          return;
        }

        debugPrint('[Auth] ✅ Agent eligible for profiling!');
        debugPrint('[Auth] Certificate ID: ${agentInfo.certificateId}');
      } on SyncException catch (e, stackTrace) {
        debugPrint('[Auth] ==========================================');
        debugPrint('[Auth] AGENT VALIDATION FAILED');
        debugPrint('[Auth] ==========================================');
        debugPrint('[Auth] Error Type: ${e.runtimeType}');
        debugPrint('[Auth] Error Details: ${e.message}');
        debugPrint('[Auth] Stack Trace: $stackTrace');
        debugPrint('[Auth] ==========================================');
        state = AuthNotEligible(message: e.message);
        return;
      } catch (e, stackTrace) {
        debugPrint('[Auth] ==========================================');
        debugPrint('[Auth] ❌ AGENT VALIDATION FAILED');
        debugPrint('[Auth] ==========================================');
        debugPrint('[Auth] Error Type: ${e.runtimeType}');
        debugPrint('[Auth] Error Details: $e');
        debugPrint('[Auth] Stack Trace: $stackTrace');
        debugPrint('[Auth] ==========================================');
        state = AuthNotEligible(
          message:
              'Unable to validate agent eligibility. Please contact support. Call: 0800117777',
        );
        return;
      }

      state = AuthAuthenticated(accessToken: response.accessToken);
      debugPrint('[Auth] ==========================================');
      debugPrint('[Auth] ✅ LOGIN COMPLETE - User authenticated!');
      debugPrint('[Auth] ==========================================');
    } on AuthenticationException catch (e) {
      state = AuthError(message: e.message);
      debugPrint('[Auth] ❌ Login failed: ${e.message}');
    } catch (e, stackTrace) {
      state = AuthError(message: 'An unexpected error occurred');
      debugPrint('[Auth] ❌ Unexpected error: $e');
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
  /// Only checks locally-stored tokens — does NOT make a network call.
  /// This ensures the app opens immediately when offline.
  /// Token validity (expiry) is handled lazily by [SecureStorageService.ensureValidToken]
  /// the first time an online feature (push/pull) is used.
  Future<bool> checkAuth() async {
    debugPrint('[Auth] ==========================================');
    debugPrint('[Auth] 🔍 CHECKING AUTH STATUS (offline-safe)');
    debugPrint('[Auth] ==========================================');

    final hasTokens = await _storage.hasTokens();
    if (!hasTokens) {
      debugPrint('[Auth] ❌ No tokens stored — user must log in');
      state = AuthUnauthenticated();
      return false;
    }

    // Tokens are present. Trust them and let the user into the app.
    // If the token is expired it will be refreshed silently the next time
    // the user performs an online action (push/pull).
    final token = await _storage.getAccessToken();
    state = AuthAuthenticated(accessToken: token!);
    debugPrint('[Auth] ✅ Tokens found — user authenticated (offline-safe)');
    return true;
  }
}

/// Auth provider
final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
