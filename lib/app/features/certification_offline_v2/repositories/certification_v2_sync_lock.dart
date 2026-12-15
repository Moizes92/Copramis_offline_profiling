import 'dart:async';

/// Serialize server reconciliation and uploads across dashboard/auth instances.
class CertificationV2SyncLock {
  static Future<void> _tail = Future<void>.value();

  static Future<T> run<T>(Future<T> Function() action) {
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    return (() async {
      await previous;
      try {
        return await action();
      } finally {
        done.complete();
      }
    })();
  }
}
