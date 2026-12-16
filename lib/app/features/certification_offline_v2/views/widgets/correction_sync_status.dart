import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/services/auth/session_expiration_service.dart';
import '../../../../core/services/database/database_service.dart';
import '../../../auth/providers/auth_provider.dart';
import '../../providers/certification_v2_correction_sync_state.dart';
import '../../repositories/certification_v2_correction_sync.dart';

/// Dashboard status only; operation-selection sheets appear above this banner.
class CorrectionSyncStatusBanner extends ConsumerWidget {
  const CorrectionSyncStatusBanner({
    required this.child,
    this.onRetry,
    super.key,
  });

  final Widget child;
  final Future<void> Function()? onRetry;

  Future<void> _retry() async {
    try {
      if (onRetry != null) {
        await onRetry!();
      } else {
        await CertificationV2CorrectionSync().refresh();
      }
    } catch (_) {
      // The coordinator publishes the error; never surface an unhandled Future.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authenticated = ref.watch(authProvider) is AuthAuthenticated;
    return AnimatedBuilder(
      animation: Listenable.merge([
        correctionSyncStatus,
        SessionExpirationService.instance,
      ]),
      child: child,
      builder: (context, child) {
        final status = correctionSyncStatus.value;
        final visible =
            authenticated &&
            !SessionExpirationService.instance.isExpired &&
            status.workspaceId == DatabaseService().activeWorkspaceId &&
            status.phase != CorrectionSyncPhase.idle;
        return Column(
          children: [
            Expanded(child: child!),
            if (visible)
              Material(
                color: status.phase == CorrectionSyncPhase.loading
                    ? Theme.of(context).colorScheme.surface
                    : Theme.of(context).colorScheme.errorContainer,
                elevation: 4,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Row(
                        children: [
                          if (status.phase == CorrectionSyncPhase.loading)
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            const Icon(Icons.info_outline),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  status.phase == CorrectionSyncPhase.loading
                                      ? 'Checking for returned applications…'
                                      : 'Couldn’t check returned applications',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (status.phase == CorrectionSyncPhase.failed)
                                  Text(
                                    status.message ?? 'Saved offline data is still available.',
                                  ),
                              ],
                            ),
                          ),
                          if (status.phase == CorrectionSyncPhase.failed) ...[
                            TextButton(
                              onPressed: _retry,
                              child: const Text('Retry'),
                            ),
                            Semantics(
                              label: 'Dismiss correction check',
                              button: true,
                              child: IconButton(
                                onPressed: resetCorrectionSyncStatus,
                                icon: const Icon(Icons.close),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
