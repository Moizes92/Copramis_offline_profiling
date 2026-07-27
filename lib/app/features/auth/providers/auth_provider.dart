import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:copramis_tool/app/features/auth/data/repositories/keycloak_repository.dart';
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/repositories/sync_repository.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/core/services/auth/session_expiration_service.dart';
import 'package:copramis_tool/app/core/providers/app_mode_provider.dart';
import 'package:copramis_tool/app/core/providers/data_providers.dart'
    as core_data;
import 'package:copramis_tool/app/features/grower_registration/providers/registration_data_providers.dart'
    as reg_data;
import 'package:copramis_tool/app/features/stock_traceability/providers/stock_traceability_providers.dart'
    as stock_data;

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

  /// Login with username and password.
  ///
  /// Credentials are checked against portal and backoffice Keycloak realms in
  /// parallel. If both accept the credentials, backoffice is selected so staff
  /// users get the BBT/backoffice sync flow. Portal users keep the legacy
  /// eligibility check and certification-only flow.
  Future<void> login({
    required String username,
    required String password,
  }) async {
    debugPrint('[Auth] ==========================================');
    debugPrint('[Auth] STARTING PARALLEL REALM LOGIN FLOW');
    debugPrint('[Auth] ==========================================');
    state = AuthLoading();

    try {
      SessionExpirationService.instance.reset();
      final result = await _repository.loginBothRealms(
        username: username,
        password: password,
      );
      final activeRealm = result.activeRealm;
      final response = result.activeToken;

      EnvironmentConfig.setActiveAuthRealm(activeRealm);
      await _storage.clearApiSession();
      await _storage.saveActiveAuthRealm(activeRealm);

      debugPrint('[Auth] Selected realm: $activeRealm');
      debugPrint('[Auth] Saving selected realm tokens...');
      await _storage.saveAccessToken(response.accessToken);
      await _storage.saveRefreshToken(response.refreshToken);
      await _storage.clearSavedCredentials();
      if (response.idToken != null) {
        await _storage.saveIdToken(response.idToken!);
      }

      final expiry = DateTime.now().add(Duration(seconds: response.expiresIn));
      await _storage.saveTokenExpiry(expiry);
      await _storage.updateLastActiveTime();

      final userId = await _storage.getUserId();
      final agentName = await _storage.getAgentName();
      debugPrint('[Auth] User ID (sub): $userId');
      debugPrint('[Auth] User Name: $agentName');
      debugPrint('[Auth] Token expiry saved: $expiry');

      if (EnvironmentConfig.isPortalRealm) {
        if (userId == null || userId.isEmpty) {
          await _storage.clearDeviceAccess();
          await ref.read(appModeProvider.notifier).clearMode();
          state = AuthNotEligible(message: 'Could not identify portal user');
          return;
        }

        final agent = await _syncRepository.getAgentInfo(userId);
        if (!agent.eligibleForSync) {
          await _storage.clearDeviceAccess();
          await ref.read(appModeProvider.notifier).clearMode();
          state = AuthNotEligible(
            message: agent.message ?? 'Agent is not eligible for sync',
          );
          return;
        }
      }

      await _storage.markDeviceLoggedIn();

      // Staff/BBT authorization is validated by protected backoffice sync endpoints.
      state = AuthAuthenticated(accessToken: response.accessToken);
      debugPrint('[Auth] ==========================================');
      debugPrint('[Auth] LOGIN COMPLETE - User authenticated!');
      debugPrint('[Auth] ==========================================');
    } on AuthenticationException catch (e) {
      state = AuthError(message: e.message);
      debugPrint('[Auth] Login failed: ${e.message}');
    } on SyncException catch (e) {
      state = AuthNotEligible(message: e.message);
      debugPrint('[Auth] Portal eligibility failed: ${e.message}');
    } catch (e, stackTrace) {
      state = AuthError(message: 'An unexpected error occurred');
      debugPrint('[Auth] Unexpected error: $e');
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
      await _storage.clearDeviceAccess();
      await ref.read(appModeProvider.notifier).clearMode();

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
      ref.invalidate(stock_data.stockCategoriesProvider);
      ref.invalidate(stock_data.stockRecentSubmissionsProvider);
      ref.invalidate(stock_data.stockCountsProvider);
      ref.invalidate(stock_data.stockHasConfigProvider);
      ref.invalidate(stock_data.stockBbtGrowersProvider);
      ref.invalidate(stock_data.stockSyncUiProvider);

      state = AuthUnauthenticated();
    }
  }

  /// Check if user is authenticated for offline app entry.
  ///
  /// This does not make a network call. The first successful online login marks
  /// the installed app as trusted for offline use; token validity is checked
  /// lazily only when an online API action is triggered.
  Future<bool> checkAuth() async {
    debugPrint('[Auth] ==========================================');
    debugPrint('[Auth] CHECKING AUTH STATUS (offline-safe)');
    debugPrint('[Auth] ==========================================');

    final activeRealm = await _storage.getActiveAuthRealm();
    EnvironmentConfig.setActiveAuthRealm(activeRealm);

    final isDeviceLoggedIn = await _storage.isDeviceLoggedIn();
    if (!isDeviceLoggedIn) {
      debugPrint('[Auth] Device has not completed first login');
      state = AuthUnauthenticated();
      return false;
    }

    final token = await _storage.getAccessToken();
    state = AuthAuthenticated(accessToken: token ?? '');
    debugPrint('[Auth] Device login found - authenticated for offline entry');
    return true;
  }
}

/// Auth provider
final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
