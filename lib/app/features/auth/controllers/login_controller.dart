import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:copramis_tool/app/features/auth/providers/auth_provider.dart';

/// Login UI state
class LoginUiState {
  final bool isLoading;
  final String? validationError;
  final bool obscurePassword;

  const LoginUiState({
    this.isLoading = false,
    this.validationError,
    this.obscurePassword = true,
  });

  LoginUiState copyWith({
    bool? isLoading,
    String? validationError,
    bool? obscurePassword,
  }) {
    return LoginUiState(
      isLoading: isLoading ?? this.isLoading,
      validationError: validationError,
      obscurePassword: obscurePassword ?? this.obscurePassword,
    );
  }
}

/// Login controller managing UI-specific logic
class LoginController extends Notifier<LoginUiState> {
  @override
  LoginUiState build() {
    return const LoginUiState();
  }

  /// Toggle password visibility
  void togglePasswordVisibility() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  /// Validate login inputs
  bool validateInputs(String username, String password) {
    if (username.trim().isEmpty || password.trim().isEmpty) {
      state = state.copyWith(
        validationError: 'Please fill in all required fields',
      );
      return false;
    }

    state = state.copyWith(validationError: null);
    return true;
  }

  /// Handle login submission
  Future<void> handleLogin({
    required String username,
    required String password,
  }) async {
    // Validate inputs
    if (!validateInputs(username, password)) {
      return;
    }

    // Set loading state
    state = state.copyWith(isLoading: true, validationError: null);

    try {
      // Call auth provider to perform login
      await ref
          .read(authProvider.notifier)
          .login(username: username.trim(), password: password.trim());
    } finally {
      // Reset loading state
      state = state.copyWith(isLoading: false);
    }
  }

  /// Reset validation error
  void clearValidationError() {
    state = state.copyWith(validationError: null);
  }
}

/// Provider for login controller
final loginControllerProvider =
    NotifierProvider.autoDispose<LoginController, LoginUiState>(
      LoginController.new,
    );
