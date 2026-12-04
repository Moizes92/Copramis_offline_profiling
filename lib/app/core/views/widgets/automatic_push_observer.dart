import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/certification_offline_v2/providers/certification_v2_state.dart';
import '../../../features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import '../../../features/certification_offline_v2/views/widgets/certification_operation_sync_sheet.dart';
import '../../providers/internet_status_stream_provider.dart';
import '../../services/auth/session_expiration_service.dart';
import '../../services/database/database_service.dart';
import '../../services/storage/secure_storage_service.dart';
import '../../services/sync/automatic_push_sync.dart';

/// Owns foreground triggers for the app lifetime, independent of dashboard
/// navigation. Android owns execution once this Flutter UI is suspended.
class AutomaticPushObserver extends ConsumerStatefulWidget {
  const AutomaticPushObserver({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<AutomaticPushObserver> createState() =>
      _AutomaticPushObserverState();
}

class _AutomaticPushObserverState extends ConsumerState<AutomaticPushObserver>
    with WidgetsBindingObserver {
  Timer? _timer;
  Timer? _debounce;
  bool _running = false;
  bool _rerun = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    if (!AutomaticPushSync.supported) return;
    WidgetsBinding.instance.addObserver(this);
    certificationPushRequested.addListener(_request);
    certificationOperationChanged.addListener(_request);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _request());
    WidgetsBinding.instance.addPostFrameCallback((_) => _request());
  }

  void _request() {
    if (!mounted || !AutomaticPushSync.supported) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _run);
  }

  Future<void> _run() async {
    if (_running) {
      _rerun = true;
      return;
    }
    if (!mounted || !DatabaseService().hasActiveWorkspace) return;
    _running = true;
    try {
      // Persist network-constrained work even if the device is currently offline.
      try {
        final local = CertificationV2LocalRepository();
        final pending =
            await local.activeSyncCount() > 0 ||
            (await local.pendingUploads()).isNotEmpty;
        await AutomaticPushSync.schedule(enqueueNow: pending);
      } catch (error) {
        debugPrint('[AutoPush] Background scheduling deferred: $error');
      }
      if (mounted && _foreground && ref.read(hasInternetConnectionProvider)) {
        final storage = SecureStorageService();
        if (await storage.isDeviceLoggedIn() &&
            await storage.getAccessToken() == null) {
          SessionExpirationService.instance.expire();
          return;
        }
        await runAutomaticPush();
      }
    } catch (error) {
      // Offline/busy/session-changed attempts leave the durable queue intact.
      debugPrint('[AutoPush] Foreground attempt deferred: $error');
    } finally {
      _running = false;
      if (_rerun) {
        _rerun = false;
        _request();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      // Notifiers cannot cross isolates; reload background SQLite changes.
      if (DatabaseService().hasActiveWorkspace) {
        notifyCertificationDraftStatusChanged();
      }
      _request();
    } else {
      _request();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    certificationPushRequested.removeListener(_request);
    certificationOperationChanged.removeListener(_request);
    _timer?.cancel();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AutomaticPushSync.supported) {
      ref.listen(hasInternetConnectionProvider, (previous, online) {
        if (online && previous != true) _request();
      });
    }
    return widget.child;
  }
}
