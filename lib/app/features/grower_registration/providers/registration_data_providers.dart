import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:copramis_tool/app/core/repositories/local/local_repositories.dart';
import 'package:copramis_tool/app/core/models/sync/sync_models.dart';

/// Provider for LocalLocationRepository
final localLocationRepositoryProvider = Provider<LocalLocationRepository>((
  ref,
) {
  return LocalLocationRepository();
});

/// Provider for LocalServiceRepository
final localServiceRepositoryProvider = Provider<LocalServiceRepository>((ref) {
  return LocalServiceRepository();
});

/// Provider for LocalDocumentRepository
final localDocumentRepositoryProvider = Provider<LocalDocumentRepository>((
  ref,
) {
  return LocalDocumentRepository();
});

/// Provider to fetch all wards from local database
final wardsProvider = FutureProvider<List<LocationModel>>((ref) async {
  debugPrint('[Registration] ==========================================');
  debugPrint('[Registration] 📋 Fetching wards from SQLite...');
  final repo = ref.watch(localLocationRepositoryProvider);
  final wards = await repo.getWards();
  debugPrint('[Registration] ✅ Found ${wards.length} wards');
  if (wards.isNotEmpty) {
    debugPrint(
      '[Registration] Sample ward: ${wards.first.name} (${wards.first.serverId})',
    );
  }
  debugPrint('[Registration] ==========================================');
  return wards;
});

/// Provider to fetch villages by ward ID
final villagesByWardProvider = FutureProvider.family<List<LocationModel>, String?>((
  ref,
  wardId,
) async {
  if (wardId == null || wardId.isEmpty) {
    debugPrint(
      '[Registration] ⚠️ No ward ID provided, returning empty villages list',
    );
    return [];
  }

  debugPrint('[Registration] ==========================================');
  debugPrint('[Registration] 📋 Fetching villages for wardId: $wardId...');
  final repo = ref.watch(localLocationRepositoryProvider);
  final villages = await repo.getVillagesByWard(wardId);
  debugPrint('[Registration] ✅ Found ${villages.length} villages');
  if (villages.isNotEmpty) {
    debugPrint(
      '[Registration] Sample village: ${villages.first.name} (${villages.first.serverId})',
    );
  }
  debugPrint('[Registration] ==========================================');
  return villages;
});

/// Provider to fetch a location by its server ID
final locationByIdProvider = FutureProvider.family<LocationModel?, String?>((
  ref,
  locationId,
) async {
  if (locationId == null || locationId.isEmpty) {
    return null;
  }

  debugPrint('[Registration] 📋 Fetching location for ID: $locationId...');
  final repo = ref.watch(localLocationRepositoryProvider);
  final location = await repo.getLocationById(locationId);
  if (location != null) {
    debugPrint(
      '[Registration] ✅ Found location: ${location.name} (level: ${location.level})',
    );
  }
  return location;
});

/// Resolve a persisted dynamic LOCATION value to its selected village.
///
/// Dynamic service locations are stored as hierarchy names for the API, but the
/// ward/village selector still needs the village ID when editing a saved record.
final dynamicLocationVillageProvider =
    FutureProvider.family<LocationModel?, String?>((ref, storedValue) async {
      if (storedValue == null || storedValue.trim().isEmpty) {
        return null;
      }

      final repo = ref.watch(localLocationRepositoryProvider);
      return repo.resolveAdministrativeVillage(storedValue);
    });

/// Provider to fetch service fields from local database
final serviceFieldsProvider = FutureProvider<List<RequiredFieldModel>>((
  ref,
) async {
  debugPrint('[Registration] ==========================================');
  debugPrint('[Registration] 📋 Fetching service fields from SQLite...');
  final repo = ref.watch(localServiceRepositoryProvider);
  final fields = await repo.getActiveServiceFields();
  debugPrint('[Registration] ✅ Found ${fields.length} service fields');
  if (fields.isNotEmpty) {
    for (var i = 0; i < fields.length; i++) {
      final field = fields[i];
      debugPrint(
        '[Registration] Field ${i + 1}: ${field.name} (${field.fieldType}) - Required: ${field.required}',
      );
    }
  }
  debugPrint('[Registration] ==========================================');
  return fields;
});

/// Provider to fetch required documents by type
final requiredDocumentsProvider =
    FutureProvider.family<List<RequiredDocumentModel>, String>((
      ref,
      documentType,
    ) async {
      debugPrint('[Registration] ==========================================');
      debugPrint(
        '[Registration] 📋 Fetching required documents (type: $documentType) from SQLite...',
      );
      final repo = ref.watch(localDocumentRepositoryProvider);
      final documents = await repo.getDocumentsByType(documentType);
      debugPrint(
        '[Registration] ✅ Found ${documents.length} required documents',
      );
      if (documents.isNotEmpty) {
        for (var i = 0; i < documents.length; i++) {
          final doc = documents[i];
          debugPrint(
            '[Registration] Document ${i + 1}: ${doc.name} - Required: ${doc.required}',
          );
        }
      }
      debugPrint('[Registration] ==========================================');
      return documents;
    });
