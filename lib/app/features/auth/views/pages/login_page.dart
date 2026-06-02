import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/features/auth/providers/auth_provider.dart';
import 'package:copramis_tool/app/features/auth/controllers/login_controller.dart';
import 'package:copramis_tool/app/features/auth/views/widgets/help_support_sheet.dart';
import 'package:copramis_tool/app/shared/widgets/buttons/shared_button.dart';
import 'package:copramis_tool/app/shared/widgets/forms/custom_text_field.dart';
import 'package:copramis_tool/app/core/utils/mixins/keyboard_mixin.dart';
import 'package:copramis_tool/app/core/services/navigation/app_router.dart';
import 'package:copramis_tool/app/shared/widgets/modals/modal_sheet.dart';
import 'package:copramis_tool/app/core/utils/validators/username_validator.dart';
import 'package:copramis_tool/app/core/utils/validators/password_validator.dart';
import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Agent Login Page
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> with KeyboardMixin {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final loginUiState = ref.watch(loginControllerProvider);
    final isLoading = loginUiState.isLoading || authState is AuthLoading;

    // Listen for auth state changes (success/error)
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next is AuthError && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.message),
            backgroundColor: AppTheme.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      } else if (next is AuthNotEligible && mounted) {
        // Show custom bottom sheet for ineligible users
        showCustomBottomSheet(
          context: context,
          isDismissible: false,
          showDragHandle: false,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Error icon
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppTheme.error.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.block,
                    size: 40,
                    color: AppTheme.error,
                  ),
                ),
                const SizedBox(height: 24),
                // Title
                const Text(
                  'Access Denied',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                // Message
                Text(
                  next.message,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppTheme.textSecondary,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                // OK button
                SharedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    // Clear credentials after dismissing
                    ref.read(authProvider.notifier).logout();
                  },
                  color: AppTheme.error,
                  label: const Text(
                    'OK',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        );
      } else if (next is AuthAuthenticated && mounted) {
        context.go(Routes.dashboard);
      }
    });

    // Listen for validation errors from controller
    ref.listen<LoginUiState>(loginControllerProvider, (previous, next) {
      if (next.validationError != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.validationError!),
            backgroundColor: AppTheme.warning,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    });

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      resizeToAvoidBottomInset: true,
      body: GestureDetector(
        onTap: () => dismissKeyboard(context),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 44),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 2),

                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _showHelpSupport,
                        icon: const Icon(Icons.help_outline, size: 18),
                        label: const Text('Help & Support'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 0,
                            vertical: 0,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Logo
                    Image.asset(
                      'assets/images/copra_logo_brand.jpeg',
                      width: 120,
                      height: 120,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 20),

                    // Header
                    const Text(
                      'Agent Login',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Login to start profiling growers and premises',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 40),

                    // Username Field
                    CustomTextField(
                      controller: _usernameController,
                      labelText: 'Username',
                      textInputAction: TextInputAction.next,
                      scrollPadding: const EdgeInsets.only(bottom: 88),
                      prefixIcon: Icon(
                        Icons.person_outline,
                        color: Colors.grey.shade600,
                        size: 20,
                      ),
                      validator: validateUsername,
                   
                    ),
                    const SizedBox(height: 16),

                    // Password Field
                    CustomTextField(
                      controller: _passwordController,
                      labelText: 'Password',
                      textInputAction: TextInputAction.done,
                      obscureText: loginUiState.obscurePassword,
                      scrollPadding: const EdgeInsets.only(bottom: 88),
                      prefixIcon: Icon(
                        Icons.lock_outline,
                        color: Colors.grey.shade600,
                        size: 20,
                      ),
                      validator: validatePassword,
                      suffixIcon: IconButton(
                        icon: Icon(
                          loginUiState.obscurePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: Colors.grey.shade600,
                          size: 20,
                        ),
                        onPressed: () {
                          ref
                              .read(loginControllerProvider.notifier)
                              .togglePasswordVisibility();
                        },
                      ),
                      onFieldSubmitted: (_) => _handleLogin(),
                    ),
                    const SizedBox(height: 24),

                    // Login Button
                    SharedButton(
                      onPressed: isLoading ? null : _handleLogin,
                      disabled: isLoading,
                      color: AppTheme.primary,
                      isLoading: isLoading,
                      label: const Text(
                        'Login',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailingIcon: isLoading
                          ? null
                          : const Icon(
                              Icons.arrow_forward,
                              color: Colors.white,
                              size: 20,
                            ),
                    ),

                    const SizedBox(height: 40),

                    // Offline notice
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.info.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.info.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: AppTheme.info,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Internet connection is required for login. '
                              'Once logged in, you can work offline.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleLogin() async {
    // Dismiss keyboard
    FocusScope.of(context).unfocus();

    // Validate form fields before proceeding
    if (!(_formKey.currentState?.validate() ?? false)) return;

    // Delegate to controller
    await ref
        .read(loginControllerProvider.notifier)
        .handleLogin(
          username: _usernameController.text,
          password: _passwordController.text,
        );
  }

  void _showHelpSupport() {
    showCustomBottomSheet(
      context: context,
      child: const HelpSupportSheet(),
    );
  }
}
