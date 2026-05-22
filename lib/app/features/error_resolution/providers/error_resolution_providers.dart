import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:copramis_tool/app/core/repositories/local/local_repositories.dart';

/// Provides the list of all ERROR-status registrations from local DB.
///
/// Invalidate this provider after any fix or dismiss action to refresh
/// both the failed-growers list and the stats card count.
final errorRegistrationsProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final repo = LocalRegistrationRepository();
  return repo.getErrorRegistrations();
});
