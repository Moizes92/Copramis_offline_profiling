import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../repositories/local/local_repositories.dart';
import '../models/sync/sync_models.dart';

/// Ward list provider (cached)
final wardsProvider = FutureProvider<List<LocationModel>>((ref) async {
  final repo = LocalLocationRepository();
  return repo.getWards();
});

/// Villages by ward provider
final villagesByWardProvider =
    FutureProvider.family<List<LocationModel>, String>((ref, wardId) async {
      final repo = LocalLocationRepository();
      return repo.getVillagesByWard(wardId);
    });

/// All villages provider
final allVillagesProvider = FutureProvider<List<LocationModel>>((ref) async {
  final repo = LocalLocationRepository();
  return repo.getVillages();
});

/// Location hierarchy for a given location
final locationHierarchyProvider =
    FutureProvider.family<List<LocationModel>, String>((ref, locationId) async {
      final repo = LocalLocationRepository();
      return repo.getHierarchyPath(locationId);
    });

/// Active service dynamic fields provider
final serviceFieldsProvider = FutureProvider<List<RequiredFieldModel>>((
  ref,
) async {
  final repo = LocalServiceRepository();
  return repo.getActiveServiceFields();
});

/// Active service info provider
final activeServiceProvider = FutureProvider<ServiceModel?>((ref) async {
  final repo = LocalServiceRepository();
  return repo.getActiveService();
});

/// Required documents by applicant type
final requiredDocumentsProvider =
    FutureProvider.family<List<RequiredDocumentModel>, String>((
      ref,
      applicantType,
    ) async {
      final repo = LocalDocumentRepository();
      return repo.getDocumentsByType(applicantType);
    });

/// All required documents
final allRequiredDocumentsProvider =
    FutureProvider<List<RequiredDocumentModel>>((ref) async {
      final repo = LocalDocumentRepository();
      return repo.getAllDocuments();
    });

/// All crops provider — used by CropsSelectionField so that sync invalidations
/// are reflected in the form without needing hot-restart.
final cropsProvider = FutureProvider<List<CropModel>>((ref) async {
  final repo = LocalCropRepository();
  return repo.getAllCrops();
});
