import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:retry/retry.dart';
import '../config/environment_config.dart';
import '../services/storage/secure_storage_service.dart';
import '../models/sync/sync_models.dart';

/// Repository for sync API operations
class SyncRepository {
  SyncRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final _storage = SecureStorageService();
  static const _timeout = Duration(seconds: 30);
  static const _basePath = '/certification/portal/api/v1/offline/sync';

  String get _syncUrl => '${EnvironmentConfig.baseUrl}$_basePath';

  Future<Map<String, String>> get _headers async {
    final token = await _storage.ensureValidToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<T> _retryRequest<T>(Future<T> Function() request) async {
    final r = RetryOptions(
      maxAttempts: 3,
      delayFactor: const Duration(seconds: 1),
    );
    return await r.retry(
      request,
      retryIf: (e) => e is SocketException || e is TimeoutException,
    );
  }

  /// Makes an HTTP request. On 401, force-refreshes the token and retries once.
  Future<http.Response> _withTokenRetry(
    Future<http.Response> Function(Map<String, String> headers) requestFn,
  ) async {
    final hdrs = await _headers;
    final response = await requestFn(hdrs);
    if (response.statusCode != 401) return response;
    debugPrint('[SyncRepo] 🔄 401 — force-refreshing token and retrying...');
    final newToken = await _storage.forceRefreshToken();
    if (newToken == null) return response;
    debugPrint('[SyncRepo] 🔁 Retrying with new token...');
    return requestFn({
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $newToken',
    });
  }

  /// Get agent info by user ID (from Keycloak token)
  Future<AgentSyncModel> getAgentInfo() async {
    debugPrint('[SyncRepo] ==========================================');
    debugPrint('[SyncRepo] 🎫 GET AGENT INFO (CERTIFICATE)');
    debugPrint('[SyncRepo] ==========================================');
    final userId = await _storage.getUserId();
    if (userId == null) {
      debugPrint('[SyncRepo] ❌ User not authenticated - no userId');
      throw SyncException('User not authenticated', 401);
    }
    debugPrint('[SyncRepo] User ID from token: $userId');
    final url = '$_syncUrl/agent/$userId';
    debugPrint('[SyncRepo] Full URL: $url');
    debugPrint('[SyncRepo] Base URL: ${EnvironmentConfig.baseUrl}');
    debugPrint('[SyncRepo] 📡 Making GET request...');
    debugPrint('[SyncRepo] Headers: [Content-Type, Authorization]');

    http.Response response;
    try {
      debugPrint('[SyncRepo] Full Endpoint: $url');
      response = await _withTokenRetry(
        (h) => _retryRequest(
          () => _client.get(Uri.parse(url), headers: h).timeout(_timeout),
        ),
      );

      debugPrint('[SyncRepo] ------------------------------------------');
      debugPrint('[SyncRepo] ✅ Response received');
      debugPrint('[SyncRepo] Full Endpoint: $url');
      debugPrint('[SyncRepo] Status Code: ${response.statusCode}');
      debugPrint('[SyncRepo] Response Headers: ${response.headers}');
      debugPrint('[SyncRepo] Response Body: [redacted, ${response.body.length} chars]');
      debugPrint('[SyncRepo] ------------------------------------------');
    } catch (e, stackTrace) {
      debugPrint('[SyncRepo] ------------------------------------------');
      debugPrint('[SyncRepo] ❌ REQUEST FAILED');
      debugPrint('[SyncRepo] Full Endpoint: $url');
      debugPrint('[SyncRepo] Error Type: ${e.runtimeType}');
      debugPrint('[SyncRepo] Error Message: $e');
      debugPrint(
        '[SyncRepo] Status Code: N/A (request failed before response)',
      );
      debugPrint('[SyncRepo] Response Body: N/A');
      debugPrint('[SyncRepo] Stack Trace: $stackTrace');
      debugPrint('[SyncRepo] ------------------------------------------');
      rethrow;
    }

    if (response.statusCode != 200) {
      debugPrint('[SyncRepo] ❌ Agent not found or not eligible');
      debugPrint('[SyncRepo] Status Code: ${response.statusCode}');
      debugPrint('[SyncRepo] Response Body: [redacted, ${response.body.length} chars]');
      throw SyncException(
        _extractErrorMessage(response.body) ?? 'Agent not found or not eligible',
        response.statusCode,
      );
    }

    final agent = AgentSyncModel.fromJson(_decodeJsonObject(response.body));
    debugPrint('[SyncRepo] ✅ CERTIFICATE RETRIEVED!');
    debugPrint('[SyncRepo] 👤 Agent Name: ${agent.name}');
    debugPrint('[SyncRepo] 🆔 Agent ID: ${agent.agentId}');
    debugPrint('[SyncRepo] 🎫 Certificate ID: ${agent.certificateId}');
    debugPrint('[SyncRepo] 📜 Certificate Number: ${agent.certificateNumber}');
    debugPrint('[SyncRepo] ✔️ Status: ${agent.status}');
    debugPrint('[SyncRepo] 🔄 Eligible for Sync: ${agent.eligibleForSync}');
    debugPrint('[SyncRepo] ==========================================');
    return agent;
  }

  /// Get sync status for agent
  Future<SyncStatusModel> getSyncStatus(String certificateId) async {
    debugPrint('[SyncRepo] ========== GET SYNC STATUS ==========');
    final url = '$_syncUrl/status/$certificateId';
    debugPrint('[SyncRepo] 📡 GET $url');
    final response = await _withTokenRetry(
      (h) => _retryRequest(
        () => _client.get(Uri.parse(url), headers: h).timeout(_timeout),
      ),
    );
    debugPrint('[SyncRepo] Response status: ${response.statusCode}');
    debugPrint('[SyncRepo] Response body: [redacted, ${response.body.length} chars]');
    if (response.statusCode != 200) {
      debugPrint('[SyncRepo] ❌ Failed to get sync status');
      throw SyncException(
        _extractErrorMessage(response.body) ?? 'Failed to get sync status',
        response.statusCode,
      );
    }
    final status = SyncStatusModel.fromJson(_decodeJsonObject(response.body));
    debugPrint(
      '[SyncRepo] ✅ Status: ${status.status}, RequiresResync: ${status.requiresResync}, PendingTypes: ${status.pendingSyncTypes}',
    );
    return status;
  }

  /// Get locations for sync
  Future<LocationSyncResponse> getLocations(String certificateId) async {
    debugPrint('[SyncRepo] ========== GET LOCATIONS ==========');
    final url = '$_syncUrl/locations?certificateId=$certificateId';
    debugPrint('[SyncRepo] 📡 GET $url');
    final response = await _withTokenRetry(
      (h) => _retryRequest(
        () => _client.get(Uri.parse(url), headers: h).timeout(_timeout),
      ),
    );
    debugPrint('[SyncRepo] Response status: ${response.statusCode}');
    if (response.statusCode != 200) {
      debugPrint('[SyncRepo] ❌ Failed to get locations');
      throw SyncException(
        _extractErrorMessage(response.body) ?? 'Failed to get locations',
        response.statusCode,
      );
    }
    final json = _decodeJsonObject(response.body);
    _throwIfErrorPayload(
      json,
      expectedKeys: const ['wardHierarchy', 'villages'],
      fallbackMessage: 'Failed to get locations',
    );
    final data = LocationSyncResponse.fromJson(json);
    debugPrint(
      '[SyncRepo] ✅ Locations: ${data.wardHierarchy.length} hierarchy, ${data.villages.length} villages',
    );
    return data;
  }

  /// Get service and required fields
  Future<ServiceSyncResponse> getServiceFields(String certificateId) async {
    debugPrint('[SyncRepo] ========== GET SERVICE FIELDS ==========');
    final url = '$_syncUrl/service?certificateId=$certificateId';
    debugPrint('[SyncRepo] 📡 GET $url');
    final response = await _withTokenRetry(
      (h) => _retryRequest(
        () => _client.get(Uri.parse(url), headers: h).timeout(_timeout),
      ),
    );
    debugPrint('[SyncRepo] Response status: ${response.statusCode}');
    if (response.statusCode != 200) {
      debugPrint('[SyncRepo] ❌ Failed to get service fields');
      throw SyncException(
        _extractErrorMessage(response.body) ?? 'Failed to get service fields',
        response.statusCode,
      );
    }
    final json = _decodeJsonObject(response.body);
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
      '[SyncRepo] ✅ Service: ${data.service.name}, Fields: ${data.requiredFields.length}',
    );
    return data;
  }

  /// Get required documents
  Future<DocumentSyncResponse> getRequiredDocuments(
    String certificateId,
  ) async {
    debugPrint('[SyncRepo] ========== GET REQUIRED DOCUMENTS ==========');
    final url = '$_syncUrl/required-documents?certificateId=$certificateId';
    debugPrint('[SyncRepo] 📡 GET $url');
    final response = await _withTokenRetry(
      (h) => _retryRequest(
        () => _client.get(Uri.parse(url), headers: h).timeout(_timeout),
      ),
    );
    debugPrint('[SyncRepo] Response status: ${response.statusCode}');
    if (response.statusCode != 200) {
      debugPrint('[SyncRepo] ❌ Failed to get required documents');
      throw SyncException(
        _extractErrorMessage(response.body) ??
            'Failed to get required documents',
        response.statusCode,
      );
    }
    final json = _decodeJsonObject(response.body);
    _throwIfErrorPayload(
      json,
      expectedKeys: const ['documents'],
      fallbackMessage: 'Failed to get required documents',
    );
    final data = DocumentSyncResponse.fromJson(json);
    debugPrint('[SyncRepo] ✅ Documents: ${data.documents.length} required');
    return data;
  }

  /// Get crops for sync
  Future<CropSyncResponse> getCrops(String certificateId) async {
    debugPrint('[SyncRepo] ========== GET CROPS ==========');
    final url = '$_syncUrl/crops?certificateId=$certificateId';
    debugPrint('[SyncRepo] 📡 GET $url');
    final response = await _withTokenRetry(
      (h) => _retryRequest(
        () => _client.get(Uri.parse(url), headers: h).timeout(_timeout),
      ),
    );
    debugPrint('[SyncRepo] Response status: ${response.statusCode}');
    if (response.statusCode != 200) {
      debugPrint('[SyncRepo] ❌ Failed to get crops');
      throw SyncException(
        _extractErrorMessage(response.body) ?? 'Failed to get crops',
        response.statusCode,
      );
    }
    final json = _decodeJsonObject(response.body);
    _throwIfErrorPayload(
      json,
      expectedKeys: const ['crops'],
      fallbackMessage: 'Failed to get crops',
    );
    final data = CropSyncResponse.fromJson(json);
    debugPrint('[SyncRepo] ✅ Crops: ${data.crops.length} total');
    return data;
  }

  /// Push registration to server (for future implementation)
  Future<Map<String, dynamic>> pushRegistration(
    Map<String, dynamic> payload,
  ) async {
    final response = await _withTokenRetry(
      (h) => _retryRequest(
        () => _client
            .post(
              Uri.parse('$_syncUrl/registrations'),
              headers: h,
              body: jsonEncode(payload),
            )
            .timeout(_timeout),
      ),
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw SyncException(
        _extractErrorMessage(response.body) ?? 'Failed to push registration',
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
    } catch (_) {
      // Throw a repository-specific exception below.
    }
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

  String? _extractErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return _extractErrorMessageFromJson(decoded);
      }
    } catch (_) {
      // Non-JSON error bodies are ignored here to avoid showing HTML to users.
    }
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
