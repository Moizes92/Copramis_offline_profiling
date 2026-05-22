import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:copramis_tool/app/core/models/sync/sync_models.dart';
import 'package:copramis_tool/app/core/repositories/sync_repository.dart';
import 'package:copramis_tool/app/core/repositories/local/local_repositories.dart';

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

  const SyncResult({
    this.success = false,
    this.message,
    this.recordsSynced = 0,
    this.syncedTypes = const [],
    this.error,
  });

  factory SyncResult.failed(String error) =>
      SyncResult(success: false, error: error);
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

/// Manages offline data synchronization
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

  final SyncRepository _syncRepo;
  final LocalSyncRepository _localSync;
  final LocalLocationRepository _localLocation;
  final LocalServiceRepository _localService;
  final LocalDocumentRepository _localDocument;
  final LocalCropRepository _localCrop;

  final _progressController = StreamController<SyncProgress>.broadcast();
  Stream<SyncProgress> get progressStream => _progressController.stream;

  /// Get agent info and certificate ID from server
  Future<AgentSyncModel?> getAgentInfo() async {
    try {
      return await _syncRepo.getAgentInfo();
    } catch (e) {
      debugPrint('[SyncManager] Failed to get agent info: $e');
      return null;
    }
  }

  /// Check if sync is required
  Future<SyncStatusModel?> checkSyncStatus(String certificateId) async {
    try {
      return await _syncRepo.getSyncStatus(certificateId);
    } catch (e) {
      debugPrint('[SyncManager] Failed to check sync status: $e');
      return null;
    }
  }

  /// Pull all pending data from server.
  ///
  /// If certificateId is null, fetches from agent endpoint.
  Future<SyncResult> pullData([String? certificateId]) async {
    try {
      debugPrint('[SyncManager] ==========================================');
      debugPrint('[SyncManager] \ud83d\ude80 STARTING PULL DATA SYNC');
      debugPrint('[SyncManager] ==========================================');

      _emitProgress('Getting agent info...', 0);

      // Get certificate ID from agent endpoint if not provided
      String certId;
      if (certificateId != null) {
        debugPrint(
          '[SyncManager] Using provided certificateId: $certificateId',
        );
        certId = certificateId;
      } else {
        debugPrint(
          '[SyncManager] Fetching certificateId from agent endpoint...',
        );
        final agent = await _syncRepo.getAgentInfo();
        certId = agent.certificateId;
        debugPrint(
          '[SyncManager] \u2705 Got certificateId: $certId from agent: ${agent.name}',
        );
      }

      _emitProgress('Checking sync status...', 5);
      debugPrint('[SyncManager] Checking sync status for certificate: $certId');
      final status = await _syncRepo.getSyncStatus(certId);
      debugPrint(
        '[SyncManager] Sync status - RequiresResync: ${status.requiresResync}, PendingTypes: ${status.pendingSyncTypes}',
      );
      await _localSync.saveSyncStatus(status, certId);
      debugPrint('[SyncManager] \u2705 Saved sync status to local DB');

      // Check if local DB is empty (fresh install / new device / uninstall-reinstall)
      final localEmpty = await isLocalDataEmpty();
      if (localEmpty) {
        debugPrint('[SyncManager] ==========================================');
        debugPrint('[SyncManager] ⚠️  LOCAL DB IS EMPTY - FORCING FULL SYNC');
        debugPrint(
          '[SyncManager] Server says up-to-date, but local data missing',
        );
        debugPrint('[SyncManager] ==========================================');
      } else if (!status.requiresResync && status.pendingSyncTypes.isEmpty) {
        debugPrint('[SyncManager] ==========================================');
        debugPrint('[SyncManager] ✅ ALREADY UP TO DATE - NO SYNC NEEDED');
        debugPrint('[SyncManager] Last sync: ${status.lastSyncDate}');
        debugPrint('[SyncManager] Status: ${status.status}');
        debugPrint('[SyncManager] Message: ${status.message}');
        debugPrint('[SyncManager] ==========================================');
        return SyncResult.success(message: 'Already up to date');
      }

      final syncedTypes = <String>[];
      var totalRecords = 0;
      // Force all types when: local DB empty or server reported pending
      // types is empty but requiresResync is set.
      final types = (localEmpty || status.pendingSyncTypes.isEmpty)
          ? [
              SyncType.locations,
              SyncType.services,
              SyncType.documents,
              SyncType.crops,
            ]
          : status.pendingSyncTypes;

      debugPrint(
        '[SyncManager] \ud83d\udce6 Will sync ${types.length} types: $types',
      );

      for (var i = 0; i < types.length; i++) {
        final type = types[i];
        final progress = 10 + ((i + 1) / types.length * 85).round();

        debugPrint('[SyncManager] ------------------------------------------');
        debugPrint(
          '[SyncManager] \ud83d\udd04 Syncing type ${i + 1}/${types.length}: $type',
        );
        _emitProgress('Syncing $type...', progress);
        final records = await _syncType(type, certId);
        debugPrint('[SyncManager] \u2705 Synced $records records for $type');
        totalRecords += records;
        syncedTypes.add(type);
        await _localSync.updateLastSync(certId, type);
        debugPrint(
          '[SyncManager] \u2705 Updated last sync timestamp for $type',
        );
      }

      debugPrint('[SyncManager] ==========================================');
      debugPrint('[SyncManager] \ud83c\udf89 SYNC COMPLETE!');
      debugPrint('[SyncManager] Total types: ${syncedTypes.length}');
      debugPrint('[SyncManager] Total records: $totalRecords');
      debugPrint('[SyncManager] ==========================================');
      _emitProgress('Sync complete!', 100);
      return SyncResult.success(
        message: 'Synced ${syncedTypes.length} types',
        records: totalRecords,
        types: syncedTypes,
      );
    } catch (e, stackTrace) {
      debugPrint('[SyncManager] ==========================================');
      debugPrint('[SyncManager] \u274c SYNC FAILED');
      debugPrint('[SyncManager] Error: $e');
      debugPrint('[SyncManager] Stack trace: $stackTrace');
      debugPrint('[SyncManager] ==========================================');
      _emitProgress('Sync failed', 0);
      return SyncResult.failed(e.toString());
    }
  }

  Future<int> _syncType(String type, String certificateId) async {
    debugPrint('[SyncManager] ==========================================');
    debugPrint('[SyncManager] 🔄 SYNCING TYPE: $type');
    debugPrint('[SyncManager] Certificate ID: $certificateId');
    debugPrint('[SyncManager] ==========================================');

    switch (type) {
      case SyncType.locations:
        debugPrint('[SyncManager] 📡 Fetching locations from API...');
        final response = await _syncRepo.getLocations(certificateId);
        debugPrint(
          '[SyncManager] ✅ API returned ${response.allLocations.length} locations',
        );
        debugPrint('[SyncManager] 💾 Saving to SQLite database...');
        await _localLocation.clearAndSaveLocations(response.allLocations);
        debugPrint('[SyncManager] ==========================================');
        return response.allLocations.length;

      case SyncType.services:
        debugPrint('[SyncManager] 📡 Fetching service fields from API...');
        final response = await _syncRepo.getServiceFields(certificateId);
        debugPrint(
          '[SyncManager] ✅ API returned service with ${response.requiredFields.length} fields',
        );
        debugPrint('[SyncManager] 💾 Saving to SQLite database...');
        await _localService.saveServiceWithFields(response);
        debugPrint('[SyncManager] ==========================================');
        return response.requiredFields.length + 1;

      case SyncType.documents:
        debugPrint('[SyncManager] 📡 Fetching required documents from API...');
        final response = await _syncRepo.getRequiredDocuments(certificateId);
        debugPrint(
          '[SyncManager] ✅ API returned ${response.documents.length} documents',
        );
        debugPrint('[SyncManager] 💾 Saving to SQLite database...');
        await _localDocument.clearAndSaveDocuments(response.documents);
        debugPrint('[SyncManager] ==========================================');
        return response.documents.length;

      case SyncType.crops:
        debugPrint('[SyncManager] 📡 Fetching crops from API...');
        final cropResponse = await _syncRepo.getCrops(certificateId);
        debugPrint(
          '[SyncManager] ✅ API returned ${cropResponse.crops.length} crops',
        );
        debugPrint('[SyncManager] 💾 Saving to SQLite database...');
        await _localCrop.clearAndSaveCrops(cropResponse.crops);
        debugPrint('[SyncManager] ==========================================');
        return cropResponse.crops.length;

      default:
        debugPrint('[SyncManager] ❌ Unknown sync type: $type');
        debugPrint('[SyncManager] ==========================================');
        return 0;
    }
  }

  /// Returns true if ANY critical reference-data table is empty.
  ///
  /// Checking only locations was insufficient: a partial sync failure (e.g.
  /// network timeout after locations succeeded but before services/documents/
  /// crops) left the other tables empty while the server continued to report
  /// "up to date", causing dynamic form fields, required documents, and grower
  /// crops to never render.  Non-grower services can legitimately have no
  /// crops configured, so crops only participate in this guard when the active
  /// service still requires farm capture.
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
