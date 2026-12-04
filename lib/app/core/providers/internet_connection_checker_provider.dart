import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:copramis_tool/app/core/services/internet_connection/internet_connection_checker.dart';

/// Provider for the internet connection checker instance
/// HYBRID EVENT-DRIVEN APPROACH:
/// - Listens to OS network change events (INSTANT, zero battery drain)
/// - Verifies with TCP check when network changes
/// - Fallback polling every 5 minutes for edge cases
final internetConnectionCheckerProvider = Provider<InternetConnectionChecker>((
  ref,
) {
  const fallbackCheckInterval = Duration(minutes: 5);

  const hosts = [
    InternetCheckOption(host: '1.1.1.1', timeout: Duration(seconds: 2)),
    InternetCheckOption(host: '8.8.8.8', timeout: Duration(seconds: 2)),
    InternetCheckOption(host: '9.9.9.9', timeout: Duration(seconds: 2)),
  ];

  debugPrint(
    '[Internet] creating HYBRID checker; '
    'event-driven + fallback=${fallbackCheckInterval.inMinutes}min, '
    'hosts=${hosts.map((h) => h.host).toList()}',
  );

  final checker = InternetConnectionChecker.createInstance(
    checkInterval: fallbackCheckInterval,
    options: hosts,
  );
  ref.onDispose(checker.dispose);
  return checker;
});
