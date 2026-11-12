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
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_state.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_upload_providers.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/pages/certification_registration_setup_page.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/certification_operation_sync_sheet.dart';
import 'package:copramis_tool/app/features/stock_traceability/views/widgets/stock_context_menu.dart';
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
  bool _openingCertificationRegistration = false;
  bool _loadingCertificationDrafts = true;
  List<Map<String, dynamic>> _certificationDrafts = const [];

  @override
  void initState() {
    super.initState();
    certificationOperationChanged.addListener(_restoreCertificationOperation);
    certificationDraftStatusChanged.addListener(
      _onCertificationDraftStatusChanged,
    );
    if (EnvironmentConfig.isPortalRealm) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openInitialOperationSheet(),
      );
      _loadCertificationDrafts();
    }
  }

  @override
  void dispose() {
    certificationOperationChanged.removeListener(
      _restoreCertificationOperation,
    );
    certificationDraftStatusChanged.removeListener(
      _onCertificationDraftStatusChanged,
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
    await _loadCertificationDrafts();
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
                Expanded(child: Text('Now working in $operationName.')),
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

  Future<void> _pullCertificationOperation() async {
    final operation = _certificationOperation;
    if (operation == null) {
      await _showOperationSync();
      return;
    }
    try {
      await _syncRepository.syncOperation(operation);
      await _restoreCertificationOperation();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${operation.name} is ready for offline work.'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } on CertificationV2SyncException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.statusCode == 0
                ? 'Connect to the internet to pull operation data.'
                : 'Unable to pull operation data. Please try again.',
          ),
          backgroundColor: AppColors.destructive,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to pull operation data. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openCertificationRegistration(
    OfflineOperation operation,
  ) async {
    if (_openingCertificationRegistration) return;
    setState(() => _openingCertificationRegistration = true);
    try {
      final references = await _localOperations.loadOperationReferenceBundle(
        operation.id,
      );
      if (!mounted) return;
      await context.push(
        Routes.certificationRegistrationSetup,
        extra: CertificationRegistrationLaunch(
          operation: operation,
          references: references,
        ),
      );
    } finally {
      if (mounted) setState(() => _openingCertificationRegistration = false);
      await _loadCertificationDrafts();
    }
  }

  Future<void> _loadCertificationDrafts() async {
    try {
      final operationId = _certificationOperation?.id;
      if (operationId == null) {
        if (mounted) setState(() => _certificationDrafts = const []);
        return;
      }
      final drafts = await _localOperations.loadDrafts(
        operationId: operationId,
      );
      if (!mounted) return;
      setState(() => _certificationDrafts = drafts);
    } finally {
      ref.invalidate(
        certificationV2DashboardCountsProvider(_certificationOperation?.id),
      );
      if (mounted) setState(() => _loadingCertificationDrafts = false);
    }
  }

  void _onCertificationDraftStatusChanged() {
    ref.invalidate(
      certificationV2DashboardCountsProvider(_certificationOperation?.id),
    );
    _loadCertificationDrafts();
  }

  Future<void> _continueCertificationDraft(Map<String, dynamic> draft) async {
    final operationId = draft['operation_id']?.toString();
    final operations = await _localOperations.loadOperations();
    final matches = operations.where((item) => item.id == operationId);
    if (!mounted) return;
    if (matches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sync this operation again before continuing the draft.',
          ),
        ),
      );
      return;
    }
    await context.push(
      Routes.certificationRegistrationSetup,
      extra: CertificationRegistrationLaunch(
        operation: matches.first,
        draft: draft,
      ),
    );
    await _loadCertificationDrafts();
  }

  Future<void> _showCertificationDraftDetails(
    Map<String, dynamic> draft,
  ) async {
    final canEdit = switch ('${draft['status'] ?? ''}') {
      'DRAFT' || 'READY_TO_SYNC' => true,
      _ => false,
    };
    final editRequested = await showCustomBottomSheet<bool>(
      context: context,
      child: _CertificationDraftDetailsSheet(draft: draft, canEdit: canEdit),
    );
    if (editRequested == true && mounted) {
      await _continueCertificationDraft(draft);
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
              DashboardStatsRow(operationId: _certificationOperation?.id),

              const SizedBox(height: 24),

              // Sync Section
              DashboardSyncSection(
                hasInternet: hasInternet,
                onPullCertificationData: EnvironmentConfig.isPortalRealm
                    ? _pullCertificationOperation
                    : null,
              ),

              const SizedBox(height: 24),

              // Error lock banner (shown when there are server-rejected records)
              if (isLocked) ...[
                _buildErrorLockBanner(context, errorCount),
                const SizedBox(height: 16),
              ],

              if (EnvironmentConfig.isPortalRealm) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      certificationOperation?.registrationType ==
                              OfflineRegistrationType.warehouseOwner
                          ? 'Registered Warehouse Owners'
                          : 'Registered Producers',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    if (!_loadingCertificationDrafts)
                      Text(
                        '${_certificationDrafts.length} total',
                        style: const TextStyle(fontSize: 14),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ] else if (hasRegistrationService) ...[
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

              // Certification v2 keeps its own local drafts. Legacy grower
              // records are intentionally not mixed into this list.
              Expanded(
                child: EnvironmentConfig.isPortalRealm
                    ? _buildCertificationDraftList()
                    : _buildRegistrationList(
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
                  ? _openingCertificationRegistration
                        ? null
                        : () => _openCertificationRegistration(
                            certificationOperation,
                          )
                  : _pullCertificationOperation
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
        icon:
            EnvironmentConfig.isPortalRealm && _openingCertificationRegistration
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Icon(
                EnvironmentConfig.isPortalRealm
                    ? certificationReady
                          ? Icons.person_add_alt_1_outlined
                          : Icons.cloud_download_outlined
                    : isLocked
                    ? Icons.lock_outline_rounded
                    : hasRegistrationService
                    ? Icons.person_add
                    : Icons.sync_problem_rounded,
                color: Colors.white,
              ),
        label: Text(
          EnvironmentConfig.isPortalRealm
              ? _openingCertificationRegistration
                    ? 'Opening…'
                    : certificationReady
                    ? certificationRegistrationLabel
                    : 'Pull data'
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

  Widget _buildCertificationDraftList() {
    if (_loadingCertificationDrafts) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_certificationDrafts.isEmpty) {
      return DashboardEmptyState(
        subjectPlural:
            _certificationOperation?.registrationType ==
                OfflineRegistrationType.warehouseOwner
            ? 'Warehouse Owners'
            : 'Producers',
        canRegister: _certificationReady,
      );
    }
    return RefreshIndicator(
      onRefresh: _loadCertificationDrafts,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        itemCount: _certificationDrafts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final draft = _certificationDrafts[index];
          final payload = draft['payload'] as Map<String, dynamic>? ?? const {};
          final party = payload['party'] as Map<String, dynamic>?;
          final account = payload['account'] as Map<String, dynamic>?;
          final name = party?['legalName']?.toString().trim();
          final accountName = [account?['firstName'], account?['lastName']]
              .whereType<String>()
              .where((value) => value.trim().isNotEmpty)
              .join(' ');
          final displayName = name?.isNotEmpty == true
              ? name!
              : accountName.isNotEmpty
              ? accountName
              : 'New application';
          final status = (draft['status']?.toString() ?? 'DRAFT').replaceAll(
            '_',
            ' ',
          );
          final isDraft = draft['status'] == 'DRAFT';
          final isReadyToSync = draft['status'] == 'READY_TO_SYNC';
          final canEdit =
              isDraft ||
              isReadyToSync ||
              draft['status'] == 'FAILED' ||
              draft['status'] == 'REJECTED';
          final phone =
              party?['phoneNumber']?.toString() ??
              account?['phone']?.toString() ??
              'No phone number';
          final farmCount =
              ((payload['producer'] as Map?)?['farms'] as List?)?.length ?? 0;
          return Container(
            margin: const EdgeInsets.only(bottom: 2),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.withValues(alpha: .15)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.primary.withValues(alpha: .8),
                        AppTheme.primary,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _initials(displayName),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.phone_outlined,
                            size: 13,
                            color: Colors.grey.shade500,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              phone,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            draft['registration_type'] == 'WAREHOUSE_OWNER'
                                ? Icons.warehouse_outlined
                                : Icons.grass_outlined,
                            size: 13,
                            color: Colors.grey.shade500,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            draft['registration_type'] == 'WAREHOUSE_OWNER'
                                ? 'Warehouse owner'
                                : '$farmCount farm${farmCount == 1 ? '' : 's'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade500,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            Icons.access_time,
                            size: 13,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            _formatDraftTime(draft['updated_at']?.toString()),
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 100,
                  height: 64,
                  child: Stack(
                    children: [
                      Align(
                        alignment: Alignment.topLeft,
                        child: _draftStatusBadge(status),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: StockContextMenu(
                          actions: [
                            StockMenuAction(
                              label: 'View details',
                              icon: Icons.visibility_outlined,
                              onTap: () =>
                                  _showCertificationDraftDetails(draft),
                            ),
                            if (canEdit)
                              StockMenuAction(
                                label: isDraft ? 'Continue editing' : 'Edit',
                                icon: Icons.edit_outlined,
                                onTap: () => _continueCertificationDraft(draft),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _initials(String value) => value
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word[0].toUpperCase())
      .join()
      .padRight(1, '?');

  String _formatDraftTime(String? value) {
    final date = value == null ? null : DateTime.tryParse(value);
    if (date == null) return 'Just now';
    final difference = DateTime.now().difference(date.toLocal());
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes}m ago';
    if (difference.inHours < 24) return '${difference.inHours}h ago';
    return '${difference.inDays}d ago';
  }

  Widget _draftStatusBadge(String status) {
    final (color, icon, label) = switch (status) {
      'APPLIED' => (AppColors.success, Icons.check_circle, 'Synced'),
      'PENDING' => (AppTheme.primary, Icons.sync, 'Syncing'),
      'CLASSIFIED' => (AppTheme.primary, Icons.sync, 'Syncing'),
      'NEEDS REVIEW' => (AppColors.success, Icons.check_circle, 'Synced'),
      'REJECTED' ||
      'FAILED' => (AppColors.destructive, Icons.error_outline, 'Failed'),
      'READY TO SYNC' => (
        AppTheme.warning,
        Icons.cloud_upload_outlined,
        'Ready',
      ),
      _ => (AppTheme.warning, Icons.cloud_upload_outlined, 'Draft'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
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

class _CertificationDraftDetailsSheet extends StatelessWidget {
  const _CertificationDraftDetailsSheet({
    required this.draft,
    required this.canEdit,
  });

  final Map<String, dynamic> draft;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final payload = draft['payload'] as Map<String, dynamic>? ?? const {};
    final registrationType = draft['registration_type'] == 'WAREHOUSE_OWNER'
        ? 'Warehouse owner'
        : 'Producer';
    final status = (draft['status']?.toString() ?? 'DRAFT').replaceAll(
      '_',
      ' ',
    );
    final party = payload['party'] as Map<String, dynamic>? ?? const {};
    final account = payload['account'] as Map<String, dynamic>? ?? const {};
    final name = party['legalName']?.toString().trim().isNotEmpty == true
        ? party['legalName'].toString()
        : [account['firstName'], account['lastName']]
              .whereType<String>()
              .where((value) => value.trim().isNotEmpty)
              .join(' ');
    final sections = <_DraftDetailSection>[
      _DraftDetailSection('Application', [
        MapEntry('Status', status),
        MapEntry('Registration type', registrationType),
        ..._rows({
          'accountStatus': payload['accountStatus'],
          'operationId': payload['operationId'],
          'wardId': payload['wardId'],
        }),
      ]),
      if (payload['account'] is Map)
        _DraftDetailSection('Account', _rows(payload['account'] as Map)),
      if (payload['partyIdentifiers'] is Map)
        _DraftDetailSection(
          'Existing profile lookup',
          _rows(payload['partyIdentifiers'] as Map),
        ),
      if (payload['party'] is Map)
        _DraftDetailSection('Profile', _rows(payload['party'] as Map)),
      if (payload['producer'] is Map)
        _DraftDetailSection(
          'Producer and farms',
          _rows(payload['producer'] as Map),
        ),
      if (payload['warehouse'] is Map)
        _DraftDetailSection('Warehouse', _rows(payload['warehouse'] as Map)),
      if (payload['attributes'] is List)
        _DraftDetailSection(
          'Additional details',
          _rows({'attributes': payload['attributes']}),
        ),
      if (payload['operationDetails']?.toString().trim().isNotEmpty == true)
        _DraftDetailSection(
          'Notes',
          _rows({'notes': payload['operationDetails']}),
        ),
    ].where((section) => section.rows.isNotEmpty).toList();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.primary.withValues(alpha: .8),
                        AppTheme.primary,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    _initials(name.isEmpty ? 'New application' : name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? 'New application' : name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _statusBadge(status),
                    ],
                  ),
                ),
                if (canEdit)
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    color: AppTheme.primary,
                    tooltip: 'Edit registration',
                    onPressed: () => Navigator.pop(context, true),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: sections.length,
                separatorBuilder: (_, _) => const SizedBox(height: 20),
                itemBuilder: (_, index) =>
                    _DraftDetailSectionView(section: sections[index]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static List<MapEntry<String, String>> _rows(
    Map<dynamic, dynamic> source, {
    String prefix = '',
  }) {
    final rows = <MapEntry<String, String>>[];
    source.forEach((rawKey, value) {
      final key = rawKey.toString();
      if (value == null || value.toString().trim().isEmpty) return;
      // The base64 file bytes are intentionally stored for upload, but should
      // never be rendered in a details screen.
      if (key.toLowerCase().contains('base64') || key == 'fileContent') return;
      final label = prefix.isEmpty ? _label(key) : '$prefix · ${_label(key)}';
      if (value is Map) {
        rows.addAll(_rows(Map<dynamic, dynamic>.from(value), prefix: label));
      } else if (value is List) {
        for (var index = 0; index < value.length; index++) {
          final itemLabel = '$label ${index + 1}';
          final item = value[index];
          if (item is Map) {
            rows.addAll(
              _rows(Map<dynamic, dynamic>.from(item), prefix: itemLabel),
            );
          } else if (item != null && item.toString().trim().isNotEmpty) {
            rows.add(MapEntry(itemLabel, item.toString()));
          }
        }
      } else {
        rows.add(MapEntry(label, value.toString()));
      }
    });
    return rows;
  }

  static String _label(String value) => value
      .replaceAllMapped(
        RegExp(r'([a-z])([A-Z])'),
        (match) => '${match[1]} ${match[2]}',
      )
      .replaceAll('_', ' ')
      .replaceFirstMapped(RegExp(r'^.'), (match) => match[0]!.toUpperCase());

  static String _initials(String value) => value
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word[0].toUpperCase())
      .join()
      .padRight(1, '?');

  static Widget _statusBadge(String status) {
    final (color, icon, label) = switch (status) {
      'APPLIED' => (AppColors.success, Icons.check_circle, 'Synced'),
      'PENDING' => (AppTheme.primary, Icons.sync, 'Syncing'),
      'REJECTED' ||
      'FAILED' => (AppColors.destructive, Icons.error_outline, 'Failed'),
      'READY TO SYNC' => (
        AppTheme.warning,
        Icons.cloud_upload_outlined,
        'Ready',
      ),
      _ => (AppTheme.warning, Icons.cloud_upload_outlined, 'Draft'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _DraftDetailSection {
  const _DraftDetailSection(this.title, this.rows);

  final String title;
  final List<MapEntry<String, String>> rows;
}

class _DraftDetailSectionView extends StatelessWidget {
  const _DraftDetailSectionView({required this.section});

  final _DraftDetailSection section;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        section.title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 10),
      ...section.rows.map(
        (detail) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  detail.key,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  detail.value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
