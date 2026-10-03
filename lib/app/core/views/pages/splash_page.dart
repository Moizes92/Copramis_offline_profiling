import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/services/navigation/app_router.dart';
import 'package:copramis_tool/app/core/services/device_security/device_security_service.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/core/services/database/local_account_workspace_service.dart';
import 'package:copramis_tool/app/core/providers/app_mode_provider.dart';

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 5),
      vsync: this,
    );
    _controller.forward();
    _navTimer = Timer(const Duration(seconds: 5), _navigate);
  }

  Future<void> _navigate() async {
    if (!mounted) return;
    ref.read(deviceSecurityStartupProvider.notifier).completeSplash();

    try {
      final storage = SecureStorageService();
      final isDeviceLoggedIn = await storage.isDeviceLoggedIn().timeout(
        const Duration(seconds: 4),
      );
      if (!mounted) return;
      if (!isDeviceLoggedIn) {
        context.go(Routes.login);
        return;
      }

      final activeRealm = await storage.getActiveAuthRealm();
      EnvironmentConfig.setActiveAuthRealm(activeRealm);

      final workspaceRestored = await LocalAccountWorkspaceService()
          .restoreSavedWorkspace();
      if (!mounted) return;
      if (!workspaceRestored) {
        context.go(Routes.login);
        return;
      }
      if (EnvironmentConfig.isPortalRealm) {
        await ref.read(appModeProvider.notifier).setMode(AppMode.growerPremise);
        if (!mounted) return;
        context.go(Routes.dashboard);
        return;
      }

      final hasSavedMode = await ref
          .read(appModeProvider.notifier)
          .hasSavedMode();
      if (!mounted) return;
      if (!hasSavedMode) {
        context.go(Routes.workspaceSelection);
        return;
      }

      final mode = await ref.read(appModeProvider.future);
      if (!mounted) return;
      context.go(
        mode == AppMode.stockTraceability
            ? Routes.stockDashboard
            : Routes.dashboard,
      );
    } catch (_) {
      if (mounted) context.go(Routes.login);
    }
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo
              Image.asset(
                'assets/images/copra_logo_brand.jpeg',
                width: 220,
                height: 220,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
