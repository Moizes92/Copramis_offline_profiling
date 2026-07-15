import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:retry/retry.dart';

import '../config/environment_config.dart';
import '../models/sync/sync_models.dart';
import '../models/sync/sync_status_model.dart';
import '../services/storage/secure_storage_service.dart';

/// Repository for offline profiling reference-data sync.
///
/// Portal realm keeps the legacy agent/certificate endpoints. Backoffice/staff
/// realm uses the security-context staff/BBT endpoints with no certificate IDs.
class SyncRepository {
  SyncRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final _storage = SecureStorageService();
  static const _timeout = Duration(seconds: 30);
  static const _portalBasePath = '/certification/portal/api/v1/offline/sync';
  static const _staffBasePath = '/certification/backoffice/api/v1/offline';

  bool get _isPortal => EnvironmentConfig.isPortalRealm;
  String get _baseUrl =>
      '${EnvironmentConfig.baseUrl}${_isPortal ? _portalBasePath : _staffBasePath}';

  Future<Map<String, String>> get _headers async {
    final token = await _storage.ensureValidToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<T> _retryRequest<T>(Future<T> Function() request) async {
    const options = RetryOptions(
      maxAttempts: 3,
      delayFactor: Duration(seconds: 1),
    );
    return options.retry(
      request,
      retryIf: (e) => e is SocketException || e is TimeoutException,
    );
  }

  Future<http.Response> _withTokenRetry(
    Future<http.Response> Function(Map<String, String> headers) requestFn,
  ) async {
    final response = await requestFn(await _headers);
    if (response.statusCode != 401) return response;

    debugPrint('[SyncRepo] 401 - refreshing token and retrying');
    final newToken = await _storage.forceRefreshToken();
    if (newToken == null) return response;

    return requestFn({
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $newToken',
    });
  }

  Future<AgentSyncModel> getAgentInfo(String userId) async {
    final json = await _getJson(
      '${EnvironmentConfig.baseUrl}$_portalBasePath/agent/$userId',
      fallbackMessage: 'Failed to get agent information',
    );
    return AgentSyncModel.fromJson(json);
  }

  Future<SyncStatusModel> getSyncStatus(String certificateId) async {
    final json = await _getJson(
      '${EnvironmentConfig.baseUrl}$_portalBasePath/status/$certificateId',
      fallbackMessage: 'Failed to get sync status',
    );
    return SyncStatusModel.fromJson(json);
  }

  Future<LocationSyncResponse> getLocations({String? certificateId}) async {
    final json = await _getJson(
      _syncUrl('/locations', '/sync/locations', certificateId: certificateId),
      fallbackMessage: 'Failed to get locations',
    );
    _throwIfErrorPayload(
      json,
      expectedKeys: const ['wardHierarchy', 'villages'],
      fallbackMessage: 'Failed to get locations',
    );
    final data = LocationSyncResponse.fromJson(json);
    debugPrint(
      '[SyncRepo] Locations: ${data.wardHierarchy.length} hierarchy, ${data.villages.length} villages',
    );
    return data;
  }

  Future<ServiceSyncResponse> getServiceFields({String? certificateId}) async {
    final json = await _getJson(
      _syncUrl('/service', '/sync/service', certificateId: certificateId),
      fallbackMessage: 'Failed to get service fields',
    );
    _throwIfErrorPayload(
      json,
      expectedKeys: const ['service', 'requiredFields'],
      fallbackMessage: 'Failed to get service fields',
    );
    if (!json.containsKey('service')) {
      throw SyncException('Invalid service fields response: missing service');
    }
    final data = ServiceSyncResponse.fromJson(json);
    debugPrint(
      '[SyncRepo] Service: ${data.service.name}, fields: ${data.requiredFields.length}',
    );
    return data;
  }

  Future<DocumentSyncResponse> getRequiredDocuments({String? certificateId}) async {
    final json = await _getJson(
      _syncUrl(
        '/required-documents',
        '/sync/required-documents',
        certificateId: certificateId,
      ),
      fallbackMessage: 'Failed to get required documents',
    );
    _throwIfErrorPayload(
      json,
      expectedKeys: const ['documents'],
      fallbackMessage: 'Failed to get required documents',
    );
    final data = DocumentSyncResponse.fromJson(json);
    debugPrint('[SyncRepo] Documents: ${data.documents.length} required');
    return data;
  }

  Future<CropSyncResponse> getCrops({String? certificateId}) async {
    final json = await _getJson(
      _syncUrl('/crops', '/sync/crops', certificateId: certificateId),
      fallbackMessage: 'Failed to get crops',
    );
    _throwIfErrorPayload(
      json,
      expectedKeys: const ['crops'],
      fallbackMessage: 'Failed to get crops',
    );
    final data = CropSyncResponse.fromJson(json);
    debugPrint('[SyncRepo] Crops: ${data.crops.length} total');
    return data;
  }

  String _syncUrl(
    String portalPath,
    String staffPath, {
    String? certificateId,
  }) {
    if (!_isPortal) return '$_baseUrl$staffPath';
    if (certificateId == null || certificateId.isEmpty) {
      throw SyncException('Agent certificate is required for portal sync');
    }
    final uri = Uri.parse('$_baseUrl$portalPath').replace(
      queryParameters: {'certificateId': certificateId},
    );
    return uri.toString();
  }

  Future<Map<String, dynamic>> _getJson(
    String url, {
    required String fallbackMessage,
  }) async {
    debugPrint('[SyncRepo] GET $url');
    final http.Response response;
    try {
      response = await _withTokenRetry(
        (headers) => _retryRequest(
          () => _client.get(Uri.parse(url), headers: headers).timeout(_timeout),
        ),
      );
    } on SocketException catch (e) {
      throw SyncException('Network error: $e', 0);
    } on TimeoutException {
      throw SyncException('Request timed out', 0);
    }

    debugPrint('[SyncRepo] HTTP ${response.statusCode}');
    if (response.statusCode != 200) {
      throw SyncException(
        _messageForStatus(response.statusCode, response.body) ??
            fallbackMessage,
        response.statusCode,
        _tryDecodeJson(response.body),
      );
    }
    return _decodeJsonObject(response.body);
  }

  Map<String, dynamic> _decodeJsonObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    throw SyncException('Invalid response from server');
  }

  void _throwIfErrorPayload(
    Map<String, dynamic> json, {
    required List<String> expectedKeys,
    required String fallbackMessage,
  }) {
    final hasExpectedData = expectedKeys.any(json.containsKey);
    if (hasExpectedData) return;

    final backendMessage = _extractErrorMessageFromJson(json);
    if (backendMessage == null) return;

    final success = json['success'];
    if (success == false || json.length <= 3) {
      throw SyncException(
        backendMessage.isEmpty ? fallbackMessage : backendMessage,
      );
    }
  }

  String? _messageForStatus(int statusCode, String body) {
    if (statusCode == 403 && !_isPortal) {
      return 'Your account is not assigned to a staff/BBT profiling operation.';
    }
    return _extractErrorMessage(body);
  }

  String? _extractErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return _extractErrorMessageFromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  String? _extractErrorMessageFromJson(Map<String, dynamic> json) {
    for (final key in const [
      'message',
      'error_description',
      'error',
      'detail',
      'title',
    ]) {
      final value = json[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }

    final errors = json['errors'];
    if (errors is List && errors.isNotEmpty) {
      final first = errors.first;
      if (first is String && first.trim().isNotEmpty) return first.trim();
      if (first is Map<String, dynamic>) {
        return _extractErrorMessageFromJson(first);
      }
    }

    return null;
  }

  dynamic _tryDecodeJson(String body) {
    try {
      return jsonDecode(body);
    } catch (_) {
      return _preview(body);
    }
  }

  String _preview(String value, {int maxLength = 240}) {
    final compact = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.length <= maxLength) return compact;
    return '${compact.substring(0, maxLength)}...';
  }
}

class SyncException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic details;

  SyncException(this.message, [this.statusCode, this.details]);

  @override
  String toString() => message;
}
