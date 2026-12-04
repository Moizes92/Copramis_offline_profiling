import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:copramis_tool/app/core/providers/app_lifecycle_provider.dart';
import 'package:copramis_tool/app/core/providers/internet_connection_checker_provider.dart';
import 'package:copramis_tool/app/core/services/internet_connection/internet_connection_checker.dart';

/// Notifier to track the last known internet status
class _LastInternetStatusNotifier extends Notifier<InternetStatus?> {
  @override
  InternetStatus? build() => null;

  void setStatus(InternetStatus status) {
    state = status;
  }
}

final _lastInternetStatusProvider =
    NotifierProvider<_LastInternetStatusNotifier, InternetStatus?>(
      _LastInternetStatusNotifier.new,
    );

/// Stream provider for internet status that is lifecycle-aware
final internetStatusStreamProvider = StreamProvider<InternetStatus>((ref) {
  final lifecycleState = ref.watch(appLifecycleProvider);

  if (lifecycleState != AppLifecycleState.resumed) {
    final previousStatus = ref.read(_lastInternetStatusProvider);

    if (previousStatus == InternetStatus.connected) {
      return Stream.value(InternetStatus.pausedAfterConnected);
    } else if (previousStatus == InternetStatus.disconnected) {
      return Stream.value(InternetStatus.pausedAfterDisconnected);
    }

    return const Stream.empty();
  }

  // Return the mapped subscription directly so lifecycle changes cancel the
  // checker immediately, even if its last status has not changed.
  return ref.watch(internetConnectionCheckerProvider).onStatusChange.map((
    status,
  ) {
    if (ref.mounted) {
      ref.read(_lastInternetStatusProvider.notifier).setStatus(status);
    }
    return status;
  });
});

/// Boolean provider for simple connectivity checks
final hasInternetConnectionProvider = Provider<bool>((ref) {
  final status = ref.watch(internetStatusStreamProvider).value;
  return status == InternetStatus.connected ||
      status == InternetStatus.pausedAfterConnected;
});

/// Provider to check if currently reconnecting
final isReconnectingProvider = Provider<bool>((ref) {
  final status = ref.watch(internetStatusStreamProvider).value;
  return status == InternetStatus.reconnecting;
});
