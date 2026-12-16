import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/services/endpoints/api_endpoints.dart';
import 'package:copramis_tool/app/core/services/endpoints/api_logger.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';

import '../models/offline_operation.dart';
import 'certification_v2_local_repository.dart';
import 'certification_v2_correction_sync.dart';

class CertificationV2SyncRepository {
  CertificationV2SyncRepository({
    http.Client? client,
    CertificationV2LocalRepository? localRepository,
  }) : _client = client ?? http.Client(),
       _localRepository = localRepository ?? CertificationV2LocalRepository();
  final http.Client _client;
  final _storage = SecureStorageService();
  final CertificationV2LocalRepository _localRepository;
  // Login correction sync and the first-login operation picker use separate
  // repository instances. Share only active requests, scoped to account/API.
  static final Map<String, Future<List<OfflineOperation>>> _operationRequests =
      {};
  String get _base => EnvironmentConfig.isPortalRealm
      ? ApiEndpoints.portal.certificationOfflineV2Base
      : ApiEndpoints.backoffice.certificationOfflineV2Base;
  Future<List<OfflineOperation>> loadOperations() {
    final workspace = _localRepository.activeWorkspaceId;
    final key = '$_base|$workspace';
    return _operationRequests.putIfAbsent(key, () {
      return _fetchOperations(workspace).whenComplete(() {
        _operationRequests.remove(key);
      });
    });
  }

  Future<List<OfflineOperation>> _fetchOperations(String? workspace) async {
    final decoded = await _getJson('$_base/sync/operations');
    if (workspace != _localRepository.activeWorkspaceId) {
      throw StateError('Account changed during operation sync');
    }
    final rows = decoded is List
        ? decoded
        : ((decoded as Map<String, dynamic>)['operations'] ??
              decoded['content'] ??
              decoded['data'] ??
              const []);
    final operations = (rows as List)
        .cast<Map<String, dynamic>>()
        .map(OfflineOperation.fromJson)
        .toList();
    await _localRepository.saveOperations(operations);
    return operations;
  }

  Future<dynamic> loadFieldSpecs(String operationId) =>
      _getJson('$_base/sync/field-specs?operationId=$operationId');
  Future<dynamic> loadCrops(String operationId) =>
      _getJson('$_base/sync/crops?operationId=$operationId');
  Future<dynamic> loadLocations(String operationId) =>
      _getJson('$_base/sync/locations?operationId=$operationId');
  Future<dynamic> loadWarehouseActivities() =>
      _getJson('$_base/sync/warehouse/activities');

  /// AMCOS is a national catalogue; the response is stored under each
  /// operation so registration remains fully available offline after pull.
  Future<dynamic> loadAmcos() => _getJson(
    '$_base/sync/amcos',
    maxBodyLength: ApiLogger.defaultMaxBodyLength,
  );
  Future<dynamic> loadDocuments() => _getJson('$_base/sync/documents');
  Future<void> syncOperation(OfflineOperation operation) async {
    final fieldSpecs = await loadFieldSpecs(operation.id);
    final crops = await loadCrops(operation.id);
    final locations = await loadLocations(operation.id);
    final amcos = await loadAmcos();
    final documents = await loadDocuments();
    await Future.wait([
      _localRepository.saveReferenceData(
        operationId: operation.id,
        kind: 'field-specs',
        payload: fieldSpecs,
      ),
      _localRepository.saveReferenceData(
        operationId: operation.id,
        kind: 'crops',
        payload: crops,
      ),
      _localRepository.saveReferenceData(
        operationId: operation.id,
        kind: 'locations',
        payload: locations,
      ),
      _localRepository.saveReferenceData(
        operationId: operation.id,
        kind: 'amcos',
        payload: amcos,
      ),
      _localRepository.saveReferenceData(
        operationId: operation.id,
        kind: 'documents',
        payload: documents,
      ),
      if (operation.registrationType == OfflineRegistrationType.warehouseOwner)
        loadWarehouseActivities().then(
          (payload) => _localRepository.saveReferenceData(
            operationId: operation.id,
            kind: 'warehouse-activities',
            payload: payload,
          ),
        ),
    ]);
    try {
      await CertificationV2CorrectionSync(
        local: _localRepository,
        sync: this,
      ).refresh(operationId: operation.id);
    } catch (error) {
      debugPrint(
        '[CertificationV2] Corrections will retry on next online refresh: $error',
      );
    }
  }

  Future<bool> isOperationReady(String operationId) =>
      _localRepository.isOperationReady(operationId);

  Future<dynamic> _getJson(
    String url, {
    int maxBodyLength = ApiLogger.noTruncation,
  }) async {
    final token = await _storage.ensureValidToken();
    final userId = await _storage.getUserId();
    debugPrint('🌐 [CertificationV2] GET $url');
    debugPrint('👤 [CertificationV2] Caller: ${userId ?? 'unavailable'}');
    try {
      final response = await _getWithSessionRetry(url, token, userId);
      final successful = response.statusCode == 200;
      debugPrint(
        '${successful ? '✅' : '❌'} [CertificationV2] ${response.statusCode} ${response.reasonPhrase ?? ''}',
      );
      ApiLogger.logResponse(
        'CertificationV2',
        response,
        maxBodyLength: maxBodyLength,
      );
      if (response.statusCode != 200) {
        throw CertificationV2SyncException(response.statusCode, response.body);
      }
      return jsonDecode(response.body);
    } on TimeoutException {
      debugPrint('❌ [CertificationV2] Timed out after 20 seconds: $url');
      throw const CertificationV2SyncException(
        408,
        'The local certification service did not respond in time.',
      );
    } catch (error) {
      debugPrint('❌ [CertificationV2] Request failed: $error');
      rethrow;
    }
  }

  Future<http.Response> _getWithSessionRetry(
    String url,
    String? token,
    String? userId,
  ) async {
    Future<http.Response> request(String? accessToken) => _client
        .get(
          Uri.parse(url),
          headers: {
            'Authorization': 'Bearer $accessToken',
            if (userId != null && userId.isNotEmpty) 'X-User-Id': userId,
          },
        )
        .timeout(const Duration(seconds: 20));

    final response = await request(token);
    if (response.statusCode != 401) return response;

    debugPrint('🔐 [CertificationV2] 401 received; refreshing session');
    final refreshedToken = await _storage.forceRefreshToken();
    if (refreshedToken == null) return response;
    return request(refreshedToken);
  }
}

class CertificationV2SyncException implements Exception {
  const CertificationV2SyncException(this.statusCode, this.body);
  final int statusCode;
  final String body;
}
