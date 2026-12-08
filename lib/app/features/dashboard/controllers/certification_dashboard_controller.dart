import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_local_repository.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_sync_repository.dart';
import 'package:copramis_tool/app/features/dashboard/models/certification_dashboard_state.dart';
import 'package:flutter/foundation.dart';

class CertificationDashboardController extends ChangeNotifier {
  CertificationDashboardController({
    SecureStorageService? storage,
    CertificationV2LocalRepository? local,
    CertificationV2SyncRepository? sync,
  }) : _storage = storage ?? SecureStorageService(),
       _local = local ?? CertificationV2LocalRepository(),
       _sync = sync ?? CertificationV2SyncRepository();

  final SecureStorageService _storage;
  final CertificationV2LocalRepository _local;
  final CertificationV2SyncRepository _sync;
  CertificationDashboardState _state = const CertificationDashboardState();

  CertificationDashboardState get state => _state;

  void _set(CertificationDashboardState value) {
    _state = value;
    notifyListeners();
  }

  Future<void> restoreOperation() async {
    _set(
      _state.copyWith(
        isSwitching: true,
        isLoadingDrafts: true,
        clearLoadError: true,
      ),
    );
    try {
      final operationId = await _storage.getSelectedCertificationOperationId();
      if (operationId == null) {
        _set(_state.withoutOperation());
        return;
      }
      final operations = await _local.loadOperations();
      final matches = operations.where((item) => item.id == operationId);
      final operation = matches.isEmpty ? null : matches.first;
      if (operation == null) {
        _set(_state.withoutOperation());
        return;
      }
      final isReady = await _sync.isOperationReady(operationId);
      _set(
        _state.copyWith(
          operation: operation,
          isReady: isReady,
          drafts: _state.operation?.id == operation.id ? null : const [],
        ),
      );
      await loadDrafts();
    } catch (_) {
      _set(
        _state.copyWith(
          loadError: 'Could not load saved applications. Please try again.',
        ),
      );
    } finally {
      _set(_state.copyWith(isSwitching: false, isLoadingDrafts: false));
    }
  }

  Future<void> loadDrafts() async {
    final operationId = _state.operation?.id;
    if (operationId == null) {
      _set(_state.copyWith(isLoadingDrafts: false, drafts: const []));
      return;
    }
    _set(_state.copyWith(isLoadingDrafts: true, clearLoadError: true));
    try {
      final drafts = await _local.loadDrafts(operationId: operationId);
      _set(_state.copyWith(drafts: drafts));
    } catch (_) {
      _set(
        _state.copyWith(
          loadError: 'Could not load saved applications. Please try again.',
        ),
      );
    } finally {
      _set(_state.copyWith(isLoadingDrafts: false));
    }
  }

  Future<void> pullOperation() async {
    final operation = _state.operation;
    if (operation == null) return;
    await _sync.syncOperation(operation);
    await restoreOperation();
  }

  Future<List<OfflineOperation>> operations() => _local.loadOperations();

  Future<Map<String, dynamic>> references(String operationId) =>
      _local.loadOperationReferenceBundle(operationId);
}
