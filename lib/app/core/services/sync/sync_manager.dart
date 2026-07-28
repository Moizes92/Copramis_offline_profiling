import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/repositories/local/local_repositories.dart';
import 'package:copramis_tool/app/core/repositories/sync_repository.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';

/// Sync type identifiers from API
abstract class SyncType {
  static const locations = 'LOCATIONS';
  static const services = 'SERVICES';
  static const documents = 'DOCUMENTS';
  static const crops = 'CROPS';
}

/// Result of a sync operation
class SyncResult {
  final bool success;
  final String? message;
  final int recordsSynced;
  final List<String> syncedTypes;
  final String? error;
  final bool isEligibilityDenied;

  const SyncResult({
    this.success = false,
    this.message,
    this.recordsSynced = 0,
    this.syncedTypes = const [],
    this.error,
    this.isEligibilityDenied = false,
  });

  factory SyncResult.failed(String error) =>
      SyncResult(success: false, error: error);
  factory SyncResult.eligibilityDenied(String error) =>
      SyncResult(success: false, error: error, isEligibilityDenied: true);
  factory SyncResult.success({
    String? message,
    int records = 0,
    List<String> types = const [],
  }) => SyncResult(
    success: true,
    message: message,
    recordsSynced: records,
    syncedTypes: types,
  );
}

/// Manages offline reference-data synchronization for staff/BBT profiling.
class SyncManager {
  SyncManager({
    SyncRepository? syncRepo,
    LocalSyncRepository? localSync,
    LocalLocationRepository? localLocation,
    LocalServiceRepository? localService,
    LocalDocumentRepository? localDocument,
    LocalCropRepository? localCrop,
  }) : _syncRepo = syncRepo ?? SyncRepository(),
       _localSync = localSync ?? LocalSyncRepository(),
       _localLocation = localLocation ?? LocalLocationRepository(),
       _localService = localService ?? LocalServiceRepository(),
       _localDocument = localDocument ?? LocalDocumentRepository(),
       _localCrop = localCrop ?? LocalCropRepository();

  static const _staffSyncScopeId = 'staff-bbt-profile-sync';

  final SyncRepository _syncRepo;
  final LocalSyncRepository _localSync;
  final LocalLocationRepository _localLocation;
  final LocalServiceRepository _localService;
  final LocalDocumentRepository _localDocument;
  final LocalCropRepository _localCrop;
  final _storage = SecureStorageService();

  final _progressController = StreamController<SyncProgress>.broadcast();
  Stream<SyncProgress> get progressStream => _progressController.stream;

  /// Pull reference data from server.
  ///
  /// Portal realm keeps the legacy agent/certificate flow. Staff/BBT realms use
  /// the new security-context endpoints and surface authorization from 403s.
  Future<SyncResult> pullData() async {
    try {
      debugPrint('[SyncManager] Starting reference sync');
      _emitProgress('Preparing sync...', 0);

      final userId = await _storage.getUserId();
      if (userId == null || userId.isEmpty) {
        throw const SyncEligibilityException(
          'Could not identify the logged-in user',
        );
      }

      final agent = await _syncRepo.getAgentInfo(userId);
      if (!agent.eligibleForSync) {
        throw SyncEligibilityException(
          agent.message ??
              'You are not eligible to sync Grower / Premise data.',
        );
      }

      String? certificateId;
      var syncScopeId = _staffSyncScopeId;

      if (EnvironmentConfig.isPortalRealm) {
        certificateId = agent.certificateId;
        syncScopeId = certificateId;
        final status = await _syncRepo.getSyncStatus(certificateId);
        await _localSync.saveSyncStatus(status, certificateId);
      }

      final localEmpty = await isLocalDataEmpty();
      final types = const [
        SyncType.locations,
        SyncType.services,
        SyncType.documents,
        SyncType.crops,
      ];

      if (localEmpty) {
        debugPrint(
          '[SyncManager] Local reference data is incomplete; full sync required',
        );
      }

      var totalRecords = 0;
      final syncedTypes = <String>[];

      for (var i = 0; i < types.length; i++) {
        final type = types[i];
        final progress = 10 + ((i + 1) / types.length * 85).round();
        _emitProgress('Downloading ${_labelFor(type)}...', progress);
        final records = await _syncType(type, certificateId: certificateId);
        totalRecords += records;
        syncedTypes.add(type);
        await _localSync.updateLastSync(syncScopeId, type);
      }

      _emitProgress('Sync complete!', 100);
      return SyncResult.success(
        message: 'Synced ${syncedTypes.length} types',
        records: totalRecords,
        types: syncedTypes,
      );
    } on SyncEligibilityException catch (e) {
      debugPrint('[SyncManager] Eligibility check failed: $e');
      _emitProgress('Access denied', 0);
      return SyncResult.eligibilityDenied(e.message);
    } catch (e, stackTrace) {
      debugPrint('[SyncManager] Sync failed: $e');
      debugPrint('[SyncManager] Stack trace: $stackTrace');
      _emitProgress('Sync failed', 0);
      return SyncResult.failed(e.toString());
    }
  }

  Future<int> _syncType(String type, {String? certificateId}) async {
    switch (type) {
      case SyncType.locations:
        final response = await _syncRepo.getLocations(
          certificateId: certificateId,
        );
        await _localLocation.clearAndSaveLocations(response.allLocations);
        return response.allLocations.length;

      case SyncType.services:
        final response = await _syncRepo.getServiceFields(
          certificateId: certificateId,
        );
        await _localService.saveServiceWithFields(response);
        return response.requiredFields.length + 1;

      case SyncType.documents:
        final response = await _syncRepo.getRequiredDocuments(
          certificateId: certificateId,
        );
        await _localDocument.clearAndSaveDocuments(response.documents);
        return response.documents.length;

      case SyncType.crops:
        final cropResponse = await _syncRepo.getCrops(
          certificateId: certificateId,
        );
        await _localCrop.clearAndSaveCrops(cropResponse.crops);
        return cropResponse.crops.length;

      default:
        debugPrint('[SyncManager] Unknown sync type: $type');
        return 0;
    }
  }

  /// Returns true if ANY critical reference-data table is empty.
  Future<bool> isLocalDataEmpty() async {
    final locationsEmpty = await _localLocation.isEmpty();
    final servicesEmpty = await _localService.isEmpty();
    final documentsEmpty = await _localDocument.isEmpty();
    final activeService = await _localService.getActiveService();
    final cropsRequired = activeService?.requiresFarmCapture ?? true;
    final cropsEmpty = cropsRequired ? await _localCrop.isEmpty() : false;
    final anyEmpty =
        locationsEmpty || servicesEmpty || documentsEmpty || cropsEmpty;
    debugPrint(
      '[SyncManager] isLocalDataEmpty: $anyEmpty '
      '(locations=$locationsEmpty, services=$servicesEmpty, '
      'documents=$documentsEmpty, crops=$cropsEmpty, '
      'cropsRequired=$cropsRequired)',
    );
    return anyEmpty;
  }

  String _labelFor(String type) {
    switch (type) {
      case SyncType.locations:
        return 'locations';
      case SyncType.services:
        return 'service fields';
      case SyncType.documents:
        return 'required documents';
      case SyncType.crops:
        return 'crops';
      default:
        return type.toLowerCase();
    }
  }

  void _emitProgress(String message, int percent) {
    _progressController.add(SyncProgress(message: message, percent: percent));
    debugPrint('[SyncManager] $message ($percent%)');
  }

  void dispose() => _progressController.close();
}

class SyncProgress {
  final String message;
  final int percent;
  const SyncProgress({required this.message, required this.percent});
}

class SyncEligibilityException implements Exception {
  const SyncEligibilityException(this.message);

  final String message;

  @override
  String toString() => message;
}
