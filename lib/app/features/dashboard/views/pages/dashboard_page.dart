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
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_sync_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/certification_operation_sync_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Main Dashboard Page for Grower Profiling
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  final _storage = SecureStorageService();
  final _localOperations = CertificationV2LocalRepository();
  final _syncRepository = CertificationV2SyncRepository();
  OfflineOperation? _certificationOperation;
  bool _certificationReady = false;
  bool _initialOperationSheetShown = false;

  @override
  void initState() {
    super.initState();
    certificationOperationChanged.addListener(_restoreCertificationOperation);
    if (EnvironmentConfig.isPortalRealm) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openInitialOperationSheet(),
      );
    }
  }

  @override
  void dispose() {
    certificationOperationChanged.removeListener(
      _restoreCertificationOperation,
    );
    super.dispose();
  }

  Future<void> _restoreCertificationOperation() async {
    final selectedId = await _storage.getSelectedCertificationOperationId();
    if (selectedId == null) {
      if (mounted) {
        setState(() {
          _certificationOperation = null;
          _certificationReady = false;
        });
      }
      return;
    }
    final operations = await _localOperations.loadOperations();
    final selected = operations.where((item) => item.id == selectedId).toList();
    final isReady =
        selected.isNotEmpty &&
        await _syncRepository.isOperationReady(selectedId);
    if (!mounted) return;
    setState(() {
      _certificationOperation = selected.isEmpty ? null : selected.first;
      _certificationReady = isReady;
    });
  }

  Future<void> _openInitialOperationSheet() async {
    await _restoreCertificationOperation();
    final selectedId = await _storage.getSelectedCertificationOperationId();
    final isReady =
        selectedId != null &&
        await _syncRepository.isOperationReady(selectedId);
    if (!mounted || isReady || _initialOperationSheetShown) return;
    _initialOperationSheetShown = true;
    await _showOperationSync();
  }

  Future<void> _showOperationSync() async {
    final operationName = await showCertificationOperationSyncSheet(context);
    await _restoreCertificationOperation();
    if (operationName != null && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('$operationName is ready for offline work.'),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasInternet = ref.watch(hasInternetConnectionProvider);
    final certificationOperation = _certificationOperation;
    final certificationReady =
        certificationOperation != null && _certificationReady;
    final certificationRegistrationLabel =
        certificationOperation?.registrationType ==
            OfflineRegistrationType.warehouseOwner
        ? 'Register Warehouse Owner'
        : 'Register Producer';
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
        title: EnvironmentConfig.isPortalRealm
            ? _OperationSelector(
                operation: _certificationOperation,
                onTap: _showOperationSync,
              )
            : const Text(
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
        onPressed: EnvironmentConfig.isPortalRealm
            ? certificationReady
                  ? () => context.push(
                      Routes.certificationRegistrationSetup,
                      extra: certificationOperation,
                    )
                  : _showOperationSync
            : isLocked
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
        backgroundColor: EnvironmentConfig.isPortalRealm
            ? AppTheme.primary
            : isLocked || !hasRegistrationService
            ? Colors.grey.shade400
            : AppTheme.primary,
        icon: Icon(
          EnvironmentConfig.isPortalRealm
              ? certificationReady
                    ? Icons.person_add_alt_1_outlined
                    : Icons.sync_rounded
              : isLocked
              ? Icons.lock_outline_rounded
              : hasRegistrationService
              ? Icons.person_add
              : Icons.sync_problem_rounded,
          color: Colors.white,
        ),
        label: Text(
          EnvironmentConfig.isPortalRealm
              ? certificationReady
                    ? certificationRegistrationLabel
                    : 'Sync operation'
              : isLocked
              ? 'Registration Locked'
              : registrationLabel,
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

class _OperationSelector extends StatelessWidget {
  const _OperationSelector({required this.operation, required this.onTap});
  final OfflineOperation? operation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: AppColors.success,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          const Icon(
            Icons.assignment_outlined,
            size: 18,
            color: AppTheme.textPrimary,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              operation?.name ?? 'Sync operation',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppTheme.textSecondary,
          ),
        ],
      ),
    ),
  );
}
