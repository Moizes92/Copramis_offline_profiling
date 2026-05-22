import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/sync_providers.dart';
import '../../error_resolution/providers/error_resolution_providers.dart';

/// Model for a grower summary displayed in the dashboard list
class GrowerSummary {
  final int id;
  final String firstName;
  final String lastName;
  final String phoneNumber;
  final String? email;
  final String? address;
  final String syncStatus;
  final String createdAt;
  final int farmCount;

  const GrowerSummary({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.phoneNumber,
    this.email,
    this.address,
    required this.syncStatus,
    required this.createdAt,
    this.farmCount = 0,
  });

  String get fullName => '$firstName $lastName';

  String get initials {
    final first = firstName.isNotEmpty ? firstName[0].toUpperCase() : '';
    final last = lastName.isNotEmpty ? lastName[0].toUpperCase() : '';
    return '$first$last';
  }
}

/// Provider for the list of registered growers with farm counts
final registeredGrowersProvider = FutureProvider<List<GrowerSummary>>((
  ref,
) async {
  final repo = ref.read(localRegistrationRepoProvider);
  final registrations = await repo.getAllRegistrationsWithFarmCount();

  return registrations.map((reg) {
    return GrowerSummary(
      id: reg['id'] as int,
      firstName: reg['first_name'] as String? ?? '',
      lastName: reg['last_name'] as String? ?? '',
      phoneNumber: reg['phone_number'] as String? ?? '',
      email: reg['email'] as String?,
      address: reg['address'] as String?,
      syncStatus: reg['sync_status'] as String? ?? 'PENDING',
      createdAt: reg['created_at'] as String? ?? '',
      farmCount: reg['farm_count'] as int? ?? 0,
    );
  }).toList();
});

/// Provider for total growers count (derived from the list)
final totalGrowersCountProvider = FutureProvider<int>((ref) async {
  final growers = await ref.watch(registeredGrowersProvider.future);
  return growers.length;
});

/// Provider for synced growers count
final syncedGrowersCountProvider = FutureProvider<int>((ref) async {
  final repo = ref.read(localRegistrationRepoProvider);
  return repo.getSyncedCount();
});

/// Provider for failed (ERROR) growers count.
/// Watches [errorRegistrationsProvider] so a single invalidate refreshes both.
final failedGrowersCountProvider = FutureProvider<int>((ref) async {
  final errors = await ref.watch(errorRegistrationsProvider.future);
  return errors.length;
});

/// Provider for full grower details (registration + farms + documents + dynamic fields)
final growerDetailsProvider = FutureProvider.family<Map<String, dynamic>?, int>(
  (ref, id) async {
    final repo = ref.read(localRegistrationRepoProvider);
    return repo.getRegistrationWithDetails(id);
  },
);

/// Lightweight provider for [GrowerFixPage].
///
/// Uses [LocalRegistrationRepository.getRegistrationForFix] which:
/// - Skips farm data (fix page does not display farms).
/// - Strips base64 photo blobs from dynamic field values before they are
///   transferred through the sqflite platform channel — the primary cause of
///   the 40+ frame jank on first open.
final growerFixDetailsProvider =
    FutureProvider.family<Map<String, dynamic>?, int>((ref, id) async {
      final repo = ref.read(localRegistrationRepoProvider);
      return repo.getRegistrationForFix(id);
    });
