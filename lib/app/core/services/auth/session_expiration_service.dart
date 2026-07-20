import 'package:flutter/foundation.dart';

/// Broadcasts a forced logout caused by an unrecoverable authentication refresh.
class SessionExpirationService extends ChangeNotifier {
  SessionExpirationService._();

  static final SessionExpirationService instance = SessionExpirationService._();

  bool _isExpired = false;

  bool get isExpired => _isExpired;

  void expire() {
    if (_isExpired) return;
    _isExpired = true;
    notifyListeners();
  }

  void reset() {
    if (!_isExpired) return;
    _isExpired = false;
    notifyListeners();
  }
}
