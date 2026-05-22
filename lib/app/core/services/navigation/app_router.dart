import 'package:copramis_tool/app/core/views/pages/splash_page.dart';
import 'package:copramis_tool/app/features/auth/views/pages/login_page.dart';
import 'package:copramis_tool/app/features/dashboard/views/pages/dashboard_page.dart';
import 'package:copramis_tool/app/features/grower_registration/views/pages/grower_registration_page.dart';
import 'package:copramis_tool/app/features/settings/views/pages/settings_page.dart';
import 'package:copramis_tool/app/features/error_resolution/views/pages/error_resolution_page.dart';
import 'package:copramis_tool/app/features/error_resolution/views/pages/failed_growers_page.dart';
import 'package:copramis_tool/app/features/error_resolution/views/pages/grower_fix_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Route path constants
abstract class Routes {
  static const String splash = '/';
  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String growerRegistration = '/grower-registration';
  static const String settings = '/settings';
  static const String errorResolution = '/error-resolution';

  /// List of all ERROR-status grower registrations.
  static const String failedGrowers = '/failed-growers';

  /// Single-page form to fix a specific ERROR registration.
  /// Pass the registration [int] id via GoRouter `extra`.
  static const String growerFix = '/grower-fix';
}

/// GoRouter provider
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: Routes.splash,
    debugLogDiagnostics: true,
    routes: [
      GoRoute(
        path: Routes.splash,
        name: 'splash',
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: Routes.login,
        name: 'login',
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: Routes.dashboard,
        name: 'dashboard',
        builder: (context, state) => const DashboardPage(),
      ),
      GoRoute(
        path: Routes.growerRegistration,
        name: 'grower-registration',
        builder: (context, state) =>
            GrowerRegistrationPage(editRegistrationId: state.extra as int?),
      ),
      GoRoute(
        path: Routes.settings,
        name: 'settings',
        builder: (context, state) => const SettingsPage(),
      ),
      GoRoute(
        path: Routes.errorResolution,
        name: 'error-resolution',
        builder: (context, state) => const ErrorResolutionPage(),
      ),
      GoRoute(
        path: Routes.failedGrowers,
        name: 'failed-growers',
        builder: (context, state) => const FailedGrowersPage(),
      ),
      GoRoute(
        path: Routes.growerFix,
        name: 'grower-fix',
        builder: (context, state) {
          final id = state.extra as int;
          return GrowerFixPage(registrationId: id);
        },
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text(
          'Page not found: ${state.uri}',
          style: const TextStyle(fontSize: 16),
        ),
      ),
    ),
  );
});
