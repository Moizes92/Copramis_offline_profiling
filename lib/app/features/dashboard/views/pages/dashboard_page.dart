import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/core/themes/app_colors.dart';
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/providers/internet_status_stream_provider.dart';
import 'package:copramis_tool/app/features/auth/providers/auth_provider.dart';
import 'package:copramis_tool/app/core/services/navigation/app_router.dart';
import 'package:copramis_tool/app/core/services/navigation/error_lock_guard.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_stats_row.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_sync_section.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_empty_state.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/grower_card.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/grower_detail_sheet.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/logout_confirmation_sheet.dart';
import 'package:copramis_tool/app/features/dashboard/providers/dashboard_providers.dart';
import 'package:copramis_tool/app/core/providers/sync_providers.dart';
import 'package:copramis_tool/app/core/providers/data_providers.dart';
import 'package:copramis_tool/app/shared/widgets/modals/modal_sheet.dart';
import 'package:copramis_tool/app/shared/widgets/modals/failed_sync_bottom_sheet.dart';
import 'package:copramis_tool/app/shared/widgets/app_drawer.dart';
import 'package:copramis_tool/app/shared/widgets/workspace_switch_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Main Dashboard Page for Grower Profiling
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasInternet = ref.watch(hasInternetConnectionProvider);
    final growersAsync = ref.watch(registeredGrowersProvider);
    final activeServiceAsync = ref.watch(activeServiceProvider);
    final activeService = activeServiceAsync.value;
    final lockAsync = ref.watch(errorLockProvider);
    final isLocked = lockAsync.value?.isLocked ?? false;
    final errorCount = lockAsync.value?.errorCount ?? 0;
    final hasRegistrationService = activeService != null;
    final registrationTarget = activeService?.registrationTarget;
    final registrationTargetPlural = activeService?.registrationTargetPlural;
    final registrationLabel = hasRegistrationService
        ? 'Register $registrationTarget'
        : activeServiceAsync.isLoading
        ? 'Loading Service...'
        : 'Sync Required';

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        elevation: 0,
        centerTitle: true,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, color: AppTheme.textPrimary),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: const Text(
          'COPRA MIS Profiling',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        actions: [
          // Connection status indicator
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(
              hasInternet ? Icons.wifi_rounded : Icons.wifi_off_rounded,
              color: hasInternet ? AppColors.success : AppColors.destructive,
              size: 20,
            ),
          ),
          if (EnvironmentConfig.isBackofficeRealm)
            IconButton(
              tooltip: 'Switch workspace',
              icon: const Icon(
                Icons.swap_horiz_rounded,
                color: AppTheme.textSecondary,
              ),
              onPressed: () => showWorkspaceSwitchSheet(context, ref),
            )
          else
            IconButton(
              icon: const Icon(Icons.logout, color: AppTheme.textSecondary),
              onPressed: () => _showLogoutDialog(context, ref),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Stats Cards Row
              const DashboardStatsRow(),

              const SizedBox(height: 24),

              // Sync Section
              DashboardSyncSection(hasInternet: hasInternet),

              const SizedBox(height: 24),

              // Error lock banner (shown when there are server-rejected records)
              if (isLocked) ...[
                _buildErrorLockBanner(context, errorCount),
                const SizedBox(height: 16),
              ],

              if (hasRegistrationService) ...[
                // Registration List Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Registered $registrationTargetPlural',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    growersAsync.when(
                      data: (growers) => Text(
                        '${growers.length} total',
                        style: const TextStyle(fontSize: 14),
                      ),
                      loading: () => const SizedBox.shrink(),
                      error: (e, st) => const SizedBox.shrink(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],

              // Registration list
              Expanded(
                child: _buildRegistrationList(
                  context,
                  ref,
                  growersAsync,
                  subjectPlural: registrationTargetPlural,
                  canRegister: hasRegistrationService,
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isLocked
            ? () {
                showFailedSyncBottomSheetFromMessages(
                  context,
                  failedCount: errorCount,
                  rawMessages: lockAsync.value?.errorMessages ?? [],
                  onFixPressed: () => context.push(Routes.failedGrowers),
                );
              }
            : hasRegistrationService
            ? () => context.push(Routes.growerRegistration)
            : null,
        backgroundColor: isLocked || !hasRegistrationService
            ? Colors.grey.shade400
            : AppTheme.primary,
        icon: Icon(
          isLocked
              ? Icons.lock_outline_rounded
              : hasRegistrationService
              ? Icons.person_add
              : Icons.sync_problem_rounded,
          color: Colors.white,
        ),
        label: Text(
          isLocked ? 'Registration Locked' : registrationLabel,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorLockBanner(BuildContext context, int errorCount) {
    return GestureDetector(
      onTap: () => context.push(Routes.failedGrowers),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.destructive.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.destructive.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.lock_outline, color: AppColors.destructive, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Registration locked: $errorCount record(s) were rejected by the server. Tap to review.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.destructive,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: AppColors.destructive.withValues(alpha: 0.6),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegistrationList(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<GrowerSummary>> growersAsync, {
    required String? subjectPlural,
    required bool canRegister,
  }) {
    return growersAsync.when(
      data: (growers) {
        if (growers.isEmpty) {
          return DashboardEmptyState(
            subjectPlural: subjectPlural,
            canRegister: canRegister,
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(registeredGrowersProvider);
            ref.invalidate(totalGrowersCountProvider);
            ref.invalidate(syncedGrowersCountProvider);
            ref.invalidate(failedGrowersCountProvider);
            ref.invalidate(pendingCountProvider);
          },
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            itemCount: growers.length,
            itemBuilder: (context, index) {
              return GrowerCard(
                grower: growers[index],
                onTap: () => showGrowerDetailSheet(context, growers[index]),
              );
            },
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              'Failed to load ${(subjectPlural ?? 'registrations').toLowerCase()}',
              style: TextStyle(fontSize: 16, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => ref.invalidate(registeredGrowersProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showLogoutDialog(BuildContext context, WidgetRef ref) async {
    final confirmed = await showCustomBottomSheet<bool>(
      context: context,
      child: LogoutConfirmationSheet(
        onConfirm: () => ref.read(authProvider.notifier).logout(),
      ),
    );
    if (confirmed == true && context.mounted) {
      context.go(Routes.login);
    }
  }
}
