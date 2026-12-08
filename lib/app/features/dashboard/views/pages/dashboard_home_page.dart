import 'package:copramis_tool/app/core/services/navigation/app_router.dart';
import 'package:copramis_tool/app/core/providers/internet_status_stream_provider.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_queue.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_state.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_upload_providers.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_sync_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/pages/certification_registration_setup_page.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/views/widgets/certification_operation_sync_sheet.dart';
import 'package:copramis_tool/app/features/dashboard/controllers/certification_dashboard_controller.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/certification_draft_details_sheet.dart';
import 'package:copramis_tool/app/features/dashboard/views/widgets/dashboard_shell.dart';
import 'package:copramis_tool/app/shared/widgets/modals/modal_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class DashboardHomePage extends ConsumerStatefulWidget {
  const DashboardHomePage({super.key});

  @override
  ConsumerState<DashboardHomePage> createState() => _DashboardHomePageState();
}

class _DashboardHomePageState extends ConsumerState<DashboardHomePage> {
  final _controller = CertificationDashboardController();
  bool _initialOperationSheetShown = false;
  bool _openingRegistration = false;
  String? _syncingDraftId;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_refresh);
    certificationOperationChanged.addListener(_restoreOperation);
    certificationDraftStatusChanged.addListener(_refreshDrafts);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openInitialSheet());
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_refresh)
      ..dispose();
    certificationOperationChanged.removeListener(_restoreOperation);
    certificationDraftStatusChanged.removeListener(_refreshDrafts);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _restoreOperation() => _controller.restoreOperation();
  void _refreshDrafts() {
    final operationId = _controller.state.operation?.id;
    ref.invalidate(certificationV2DashboardCountsProvider(operationId));
    ref.invalidate(certificationV2ReadyDraftCountProvider(operationId));
    _controller.loadDrafts();
  }

  Future<void> _openInitialSheet() async {
    await _controller.restoreOperation();
    final state = _controller.state;
    if (!mounted ||
        state.loadError != null ||
        state.isReady ||
        _initialOperationSheetShown) {
      return;
    }
    _initialOperationSheetShown = true;
    await _showOperationSync();
  }

  Future<void> _showOperationSync() async {
    final name = await showCertificationOperationSyncSheet(context);
    if (name != null && mounted) {
      _showMessage('Now working in $name.', success: true);
    }
  }

  Future<void> _pullOperation() async {
    final operation = _controller.state.operation;
    if (operation == null) return _showOperationSync();
    try {
      await _controller.pullOperation();
      if (mounted) {
        _showMessage(
          '${operation.name} is ready for offline work.',
          success: true,
        );
      }
    } on CertificationV2SyncException catch (error) {
      if (mounted) {
        _showMessage(
          error.statusCode == 0
              ? 'Connect to the internet to pull operation data.'
              : 'Unable to pull operation data. Please try again.',
        );
      }
    } catch (_) {
      if (mounted) {
        _showMessage('Unable to pull operation data. Please try again.');
      }
    }
  }

  Future<void> _openRegistration(OfflineOperation operation) async {
    if (_openingRegistration) return;
    setState(() => _openingRegistration = true);
    try {
      final references = await _controller.references(operation.id);
      if (!mounted) return;
      final savedDraft = await context.push<bool>(
        Routes.certificationRegistrationSetup,
        extra: CertificationRegistrationLaunch(
          operation: operation,
          references: references,
        ),
      );
      if (savedDraft == true && mounted) {
        _showMessage('Draft saved on this device.', success: true);
      }
    } finally {
      if (mounted) setState(() => _openingRegistration = false);
      await _controller.loadDrafts();
    }
  }

  Future<void> _continueDraft(Map<String, dynamic> draft) async {
    if (_syncingDraftId != null) {
      _showMessage('Wait for the current application action to finish.');
      return;
    }
    final id = draft['operation_id']?.toString();
    final matches = (await _controller.operations()).where(
      (operation) => operation.id == id,
    );
    if (!mounted) return;
    if (matches.isEmpty) {
      _showMessage('Sync this operation again before continuing the draft.');
      return;
    }
    final savedDraft = await context.push<bool>(
      Routes.certificationRegistrationSetup,
      extra: CertificationRegistrationLaunch(
        operation: matches.first,
        draft: draft,
      ),
    );
    if (savedDraft == true && mounted) {
      _showMessage('Draft saved on this device.', success: true);
    }
    await _controller.loadDrafts();
  }

  Future<void> _viewDraft(Map<String, dynamic> draft) async {
    final status = '${draft['status'] ?? ''}';
    final edit = await showCustomBottomSheet<bool>(
      context: context,
      child: CertificationDraftDetailsSheet(
        draft: draft,
        canEdit:
            status == 'DRAFT' ||
            status == 'READY_TO_SYNC' ||
            status == 'REJECTED' ||
            status == 'NEEDS_CORRECTION',
      ),
    );
    if (edit == true && mounted) await _continueDraft(draft);
  }

  Future<void> _runDraftSyncAction(Map<String, dynamic> draft) async {
    if (_syncingDraftId != null) {
      _showMessage('An application action is already running. Please wait.');
      return;
    }
    if (!ref.read(hasInternetConnectionProvider)) {
      _showMessage('Connect to the internet and try again.');
      return;
    }
    final id = draft['client_item_id']?.toString();
    final operationId = draft['operation_id']?.toString();
    if (id == null || operationId == null) return;
    setState(() => _syncingDraftId = id);
    try {
      final result = await CertificationV2UploadQueue().runDraftAction(
        operationId: operationId,
        clientItemId: id,
      );
      if (!mounted) return;
      final success =
          result.failed == 0 && result.blocked == 0 && result.corrections == 0;
      final message =
          result.message ??
          (result.corrections > 0
              ? 'Open View details, correct the application, then upload again.'
              : result.blocked > 0
              ? 'Upload blocked. Open View details for the issue.'
              : result.failed > 0
              ? 'Receipt could not be confirmed. Open View details for the issue.'
              : result.submitted > 1
              ? 'The saved batch of ${result.submitted} applications was submitted for confirmation.'
              : 'Application submitted. The card shows its latest server status.');
      _showMessage(message, success: success);
    } catch (_) {
      if (mounted) {
        _showMessage('Could not complete this action. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _syncingDraftId = null);
        _refreshDrafts();
      }
    }
  }

  void _showMessage(String text, {bool success = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: success ? Colors.green : null,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = _controller.state;
    return DashboardShell(
      operation: state.operation,
      certificationReady: state.operation != null && state.isReady,
      openingRegistration: _openingRegistration,
      loadingDrafts: state.isLoadingDrafts,
      switchingOperation: state.isSwitching,
      drafts: state.drafts,
      loadError: state.loadError,
      onShowOperationSync: _showOperationSync,
      onPullCertificationData: _pullOperation,
      onOpenRegistration: _openRegistration,
      onRefreshDrafts: _controller.restoreOperation,
      onViewDraft: _viewDraft,
      onEditDraft: _continueDraft,
      onDraftSyncAction: _runDraftSyncAction,
      syncingDraftId: _syncingDraftId,
    );
  }
}
