import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_correction_sync.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_correction_sync_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:copramis_tool/app/features/auth/data/repositories/keycloak_repository.dart';
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/core/services/auth/session_expiration_service.dart';
import 'package:copramis_tool/app/core/providers/app_mode_provider.dart';
import 'package:copramis_tool/app/core/providers/account_cache_invalidator.dart';
import 'package:copramis_tool/app/core/services/database/local_account_workspace_service.dart';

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
  late final LocalAccountWorkspaceService _workspace;

  @override
  AuthState build() {
    _repository = KeycloakRepository();
    _storage = SecureStorageService();
    _workspace = LocalAccountWorkspaceService();
    return AuthInitial();
  }

  /// Login with username and password.
  ///
  /// Credentials are checked against portal and backoffice Keycloak realms in
  /// parallel. If both accept the credentials, backoffice is selected so staff
  /// users get the BBT/backoffice sync flow. A valid Portal account may enter
  /// the app; its assigned v2 operations decide available registration work.
  Future<void> login({
    required String username,
    required String password,
  }) async {
    debugPrint('[Auth] ==========================================');
    debugPrint('[Auth] STARTING PARALLEL REALM LOGIN FLOW');
    debugPrint('[Auth] ==========================================');
    state = AuthLoading();
    resetCorrectionSyncStatus();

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

      if (userId == null || userId.isEmpty) {
        await _storage.clearApiSession();
        state = AuthError(message: 'Could not identify the authenticated user');
        return;
      }
      final workspaceChanged = await _workspace.activateForAuthenticatedUser(
        userId: userId,
        realm: activeRealm,
      );
      if (workspaceChanged) {
        await ref.read(appModeProvider.notifier).clearMode();
      }
      invalidateAccountScopedProviders(ref);
      await _storage.markDeviceLoggedIn();

      // Staff/BBT authorization is validated by protected backoffice sync endpoints.
      state = AuthAuthenticated(accessToken: response.accessToken);
      // Fetch independently of the user's next action without holding the login
      // screen open while the server or network is unavailable. Never upload.
      unawaited(_refreshCorrections());
      debugPrint('[Auth] ==========================================');
      debugPrint('[Auth] LOGIN COMPLETE - User authenticated!');
      debugPrint('[Auth] ==========================================');
    } on AuthenticationException catch (e) {
      state = AuthError(message: e.message);
      debugPrint('[Auth] Login failed: ${e.message}');
    } catch (e, stackTrace) {
      state = AuthError(message: 'An unexpected error occurred');
      debugPrint('[Auth] Unexpected error: $e');
      debugPrint('[Auth] Stack trace: $stackTrace');
    }
  }

  Future<void> _refreshCorrections() async {
    try {
      await CertificationV2CorrectionSync().refresh();
    } catch (error) {
      debugPrint(
        '[Auth] Correction check failed; use Retry or manual sync: $error',
      );
    }
  }

  /// Logout
  Future<void> logout() async {
    resetCorrectionSyncStatus();
    try {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken != null) {
        await _repository.logout(refreshToken);
      }
    } catch (e) {
      debugPrint('[Auth] Logout error: $e');
    } finally {
      await _workspace.deactivate();
      await _storage.clearForLogout();
      await ref.read(appModeProvider.notifier).clearMode();

      invalidateAccountScopedProviders(ref);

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

    final workspaceRestored = await _workspace.restoreSavedWorkspace();
    if (!workspaceRestored) {
      debugPrint('[Auth] No verified local account workspace was found');
      state = AuthUnauthenticated();
      return false;
    }
    invalidateAccountScopedProviders(ref);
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
