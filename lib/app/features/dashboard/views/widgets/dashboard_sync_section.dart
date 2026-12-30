import 'dart:async';

import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:copramis_tool/app/core/services/sync/push_sync_manager.dart'
    as push;
import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/core/themes/app_colors.dart';
import 'package:copramis_tool/app/core/providers/sync_providers.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/providers/certification_v2_upload_providers.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_upload_queue.dart';
import 'package:copramis_tool/app/shared/widgets/buttons/shared_button.dart';

/// Dashboard Sync Section - Connected to sync functionality
class DashboardSyncSection extends ConsumerStatefulWidget {
  final bool hasInternet;
  final String? operationId;
  final Future<void> Function()? onPullCertificationData;

  const DashboardSyncSection({
    super.key,
    required this.hasInternet,
    this.operationId,
    this.onPullCertificationData,
  });

  @override
  ConsumerState<DashboardSyncSection> createState() =>
      _DashboardSyncSectionState();
}

class _DashboardSyncSectionState extends ConsumerState<DashboardSyncSection>
    with WidgetsBindingObserver {
  Timer? _processingTimer;
  bool _checkingProcessing = false;
  bool _pullingCertificationData = false;
  DateTime? _nextReceiptCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _processingTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _pollProcessingBatches(),
    );
    _pollProcessingBatches();
  }

  @override
  void didUpdateWidget(covariant DashboardSyncSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!oldWidget.hasInternet && widget.hasInternet) ||
        oldWidget.operationId != widget.operationId) {
      _nextReceiptCheck = null;
      _pollProcessingBatches();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _pollProcessingBatches();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _processingTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollProcessingBatches() async {
    if (!widget.hasInternet || _checkingProcessing) return;
    _checkingProcessing = true;
    try {
      final queue = CertificationV2UploadQueue();
      final now = DateTime.now();
      if (_nextReceiptCheck == null || !now.isBefore(_nextReceiptCheck!)) {
        _nextReceiptCheck = now.add(const Duration(minutes: 2));
        await queue.recoverOutstandingReceipts();
      }
      await queue.pollProcessingBatches();
      ref.invalidate(
        certificationV2ReadyDraftCountProvider(widget.operationId),
      );
    } finally {
      _checkingProcessing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasInternet = widget.hasInternet;
    final syncState = ref.watch(syncStateProvider);
    final v2ReadyAsync = ref.watch(
      certificationV2ReadyDraftCountProvider(widget.operationId),
    );
    final pendingCount = v2ReadyAsync.value ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: hasInternet
            ? LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.15),
                  AppColors.primary.withValues(alpha: 0.05),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : LinearGradient(
                colors: [
                  AppColors.destructive.withValues(alpha: 0.08),
                  AppColors.destructive.withValues(alpha: 0.03),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasInternet
              ? AppColors.primary.withValues(alpha: 0.03)
              : AppColors.destructive.withValues(alpha: 0.03),
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          _buildStatusRow(hasInternet, syncState, pendingCount),
          if (syncState.isSyncing) ...[
            const SizedBox(height: 12),
            _buildProgressIndicator(syncState),
          ],
          const SizedBox(height: 12),
          _buildButtonRow(context, ref, hasInternet, syncState, pendingCount),
        ],
      ),
    );
  }

  Widget _buildStatusRow(
    bool hasInternet,
    SyncState syncState,
    int pendingCount,
  ) {
    final statusText = syncState.isSyncing
        ? syncState.message ?? 'Syncing...'
        : hasInternet
        ? 'Online - Ready to Sync'
        : 'Offline Mode';
    final subtitleText = hasInternet
        ? '$pendingCount records pending sync'
        : 'Data saved locally. Sync when online.';

    return Row(
      children: [
        Icon(
          hasInternet ? Icons.cloud_done : Icons.cloud_off,
          color: hasInternet ? AppColors.primary : AppColors.destructive,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                statusText,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  // color: hasInternet
                  //     ? AppColors.success
                  //     : AppColors.destructive,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitleText,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProgressIndicator(SyncState syncState) {
    return Column(
      children: [
        LinearProgressIndicator(
          value: syncState.progress / 100,
          backgroundColor: Colors.grey.shade200,
          valueColor: AlwaysStoppedAnimation(AppColors.primary),
        ),
        const SizedBox(height: 4),
        Text(
          '${syncState.progress}%',
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  Widget _buildButtonRow(
    BuildContext context,
    WidgetRef ref,
    bool hasInternet,
    SyncState syncState,
    int pendingCount,
  ) {
    final canPull =
        hasInternet &&
        !syncState.isSyncing &&
        !_pullingCertificationData &&
        widget.onPullCertificationData != null;
    final canPush =
        hasInternet &&
        !syncState.isSyncing &&
        !_pullingCertificationData &&
        pendingCount > 0;

    return Row(
      children: [
        Expanded(
          child: SharedButton(
            onPressed: canPull ? () => _handlePullData(context, ref) : null,
            disabled: !canPull,
            color: Colors.white,
            height: 44,
            leadingIcon: _pullingCertificationData
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    Icons.cloud_download,
                    color: canPull ? AppTheme.primary : Colors.grey.shade400,
                    size: 18,
                  ),
            label: Text(
              _pullingCertificationData ? 'Pulling…' : 'Pull Data',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: canPull ? AppTheme.primary : Colors.grey.shade400,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SharedButton(
            onPressed: canPush ? () => _handlePushData(context, ref) : null,
            disabled: !canPush,
            color: Colors.white,
            height: 44,
            leadingIcon: Icon(
              Icons.cloud_upload,
              color: canPush ? AppTheme.secondary : Colors.grey.shade400,
              size: 18,
            ),
            label: Text(
              'Push Data',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: canPush ? AppTheme.secondary : Colors.grey.shade400,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _handlePullData(BuildContext context, WidgetRef ref) async {
    final pull = widget.onPullCertificationData;
    if (pull == null) return;
    setState(() => _pullingCertificationData = true);
    try {
      await pull();
    } finally {
      if (mounted) setState(() => _pullingCertificationData = false);
    }
  }

  Future<void> _handlePushData(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(syncStateProvider.notifier);
    final pushNotifier = ref.read(pushSyncStateProvider.notifier);

    notifier.startSync('Preparing upload...');
    pushNotifier.startSync('Preparing upload...');

    if (context.mounted) {
      showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierLabel: 'push-overlay',
        barrierColor: Colors.transparent,
        transitionDuration: Duration.zero,
        pageBuilder: (ctx, a1, a2) => const _PushProgressOverlay(),
      );
      // Yield one frame so the overlay paints before any async work starts.
      await Future.delayed(Duration.zero);
    }

    notifier.startSync('Uploading registrations...');

    try {
      final readyV2 = await ref.read(
        certificationV2ReadyDraftCountProvider(widget.operationId).future,
      );
      CertificationV2QueueResult? v2Result;
      if (readyV2 > 0) {
        final operationId = widget.operationId;
        if (operationId == null || operationId.isEmpty) {
          throw Exception('Select an operation before pushing data');
        }
        notifier.updateProgress(
          'Uploading and checking offline registrations...',
          20,
        );
        v2Result = await CertificationV2UploadQueue().pushReadyDrafts(
          operationId: operationId,
        );
        ref.invalidate(certificationV2ReadyDraftCountProvider(operationId));
      }
      final result = v2Result ?? const CertificationV2QueueResult();
      final message = uploadSummaryMessage(result);
      notifier.endSync(message: message);
      pushNotifier.endSync(message: message);
      if (context.mounted) {
        final blockedOnly =
            result.blocked > 0 &&
            result.submitted +
                    result.checked +
                    result.failed +
                    result.corrections ==
                0;
        final hasIssues =
            result.blocked + result.failed + result.corrections > 0;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message, style: const TextStyle(color: Colors.white)),
            backgroundColor: blockedOnly
                ? AppColors.destructive
                : hasIssues
                ? const Color(0xFF934600)
                : const Color(0xFF21643A),
            duration: const Duration(seconds: 6),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      notifier.endSync(error: e.toString());
      pushNotifier.endSync(error: e.toString());
      if (context.mounted) {
        final errorMessage = (e is Exception)
            ? e.toString().replaceFirst('Exception: ', '')
            : 'An unexpected error occurred. Please try again.';

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    errorMessage,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.destructive,
            duration: const Duration(seconds: 6),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
  }
}

String uploadSummaryMessage(CertificationV2QueueResult result) {
  final counts = [
    if (result.submitted > 0) '${result.submitted} submitted',
    if (result.checked > 0) '${result.checked} checked for updates',
    if (result.corrections > 0) '${result.corrections} requiring correction',
    if (result.blocked > 0) '${result.blocked} blocked',
    if (result.failed > 0) '${result.failed} awaiting confirmation',
  ];
  if (counts.isEmpty) {
    return 'No unsynced applications to push for this operation.';
  }
  final issues = result.corrections + result.blocked + result.failed;
  final title = issues == 0
      ? 'Upload completed'
      : counts.length == 1 && result.blocked > 0
      ? 'Upload blocked'
      : counts.length == 1 && result.failed > 0
      ? 'Awaiting confirmation'
      : 'Upload completed with issues';
  return [
    title,
    counts.join(' • '),
    if (issues > 0) 'Open View details for affected applications.',
  ].join('\n');
}

// ---------------------------------------------------------------------------
// Full-screen blur overlay shown during push sync
// ---------------------------------------------------------------------------

class _PushProgressOverlay extends ConsumerStatefulWidget {
  const _PushProgressOverlay();

  @override
  ConsumerState<_PushProgressOverlay> createState() =>
      _PushProgressOverlayState();
}

class _PushProgressOverlayState extends ConsumerState<_PushProgressOverlay> {
  @override
  Widget build(BuildContext context) {
    // Auto-dismiss when sync finishes (completed, failed, partialSuccess).
    ref.listen<PushSyncUIState>(pushSyncStateProvider, (prev, next) {
      if (!next.isSyncing &&
          next.syncState != push.PushSyncState.idle &&
          mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    });

    final state = ref.watch(pushSyncStateProvider);
    final syncState = state.syncState;
    final isPolling = syncState == push.PushSyncState.polling;
    final isPreparing = syncState == push.PushSyncState.preparing;
    final countdown = state.countdownSeconds;
    final serverMessage = state.message;

    // â”€â”€ Determine heading + subtext based on current phase â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
    const totalWait = 15;
    const cycleSubtexts = [
      null, // slot 0 â†’ replaced by serverMessage
      'Processing your records on the server\u2026',
      'Making sure everything is in order\u2026',
      'Almost done, hang tight\u2026',
    ];
    final msgIndex = (isPolling && countdown > 0)
        ? ((totalWait - countdown) ~/ 4).clamp(0, cycleSubtexts.length - 1)
        : 0;

    final String heading;
    final String subtext;

    if (isPreparing) {
      heading = 'Processing\u2026';
      subtext = 'Please wait a moment.';
    } else if (!isPolling) {
      heading = 'Uploading Records';
      subtext = 'Sending your data to the server\u2026';
    } else if (countdown > 0) {
      heading = 'Upload Received!';
      subtext = msgIndex == 0
          ? (serverMessage ?? 'Your upload was received. Processing now\u2026')
          : cycleSubtexts[msgIndex]!;
    } else {
      heading = 'Almost There\u2026';
      subtext = 'Checking in with the server for your results.';
    }

    return PopScope(
      canPop: false,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.50),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 300),
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 32,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.22),
                      blurRadius: 32,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Animated spinner inside a coloured circle
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppTheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      heading,
                      style: const TextStyle(
                        color: Color(0xFF1A1A1A),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.none,
                        letterSpacing: -0.2,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtext,
                      style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 13.5,
                        height: 1.55,
                        decoration: TextDecoration.none,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (isPolling && countdown > 0) ...[
                      const SizedBox(height: 16),
                      Text(
                        'Checking results in ${countdown}s',
                        style: TextStyle(
                          color: Colors.grey.shade400,
                          fontSize: 12,
                          decoration: TextDecoration.none,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
