import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Initializes Firebase when platform configuration is available.
/// A configuration failure is non-fatal: offline work must remain available.
class FirebaseService {
  FirebaseService._();

  static bool _initialized = false;

  static bool get initialized => _initialized;

  static Future<void> initialize() async {
    if (_initialized) {
      debugPrint('[Firebase] Initialization already completed');
      return;
    }
    try {
      debugPrint('[Firebase] Initializing Firebase core...');
      await Firebase.initializeApp();
      _initialized = true;
      debugPrint('[Firebase] Firebase core initialized successfully');
    } on Object catch (error) {
      debugPrint('[Firebase] Initialization unavailable: $error');
    }
  }
}
