import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../repositories/local/local_repositories.dart';

/// Tracks whether the app is in a "locked" state after a failed sync.
///
/// When there are ERROR-status registrations in the local DB (i.e., the server
/// rejected specific records), the registration screen is locked to prevent
/// adding more growers until the existing errors are resolved.
class ErrorLockState {
  final bool isLocked;
  final int errorCount;
  final List<String> errorMessages;

  const ErrorLockState({
    this.isLocked = false,
    this.errorCount = 0,
    this.errorMessages = const [],
  });
}

class ErrorLockNotifier extends AsyncNotifier<ErrorLockState> {
  @override
  Future<ErrorLockState> build() async {
    return _computeState();
  }

  Future<ErrorLockState> _computeState() async {
    try {
      final repo = LocalRegistrationRepository();
      final errorRegs = await repo.getErrorRegistrations();
      if (errorRegs.isEmpty) {
        return const ErrorLockState(isLocked: false, errorCount: 0);
      }
      final messages = errorRegs
          .map((r) => r['error_message'] as String? ?? 'Unknown error')
          .where((m) => m.isNotEmpty)
          .toList();
      return ErrorLockState(
        isLocked: true,
        errorCount: errorRegs.length,
        errorMessages: messages,
      );
    } catch (_) {
      return const ErrorLockState(isLocked: false, errorCount: 0);
    }
  }

  /// Re-check the lock state from the DB (call after sync completes)
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_computeState);
  }

  /// Clear lock (called after user resolves errors)
  void unlock() {
    state = const AsyncData(ErrorLockState(isLocked: false, errorCount: 0));
  }
}

final errorLockProvider =
    AsyncNotifierProvider<ErrorLockNotifier, ErrorLockState>(
      ErrorLockNotifier.new,
    );
