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
      debugPrint('[SyncRepo] Response Body: ${response.body}');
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
      debugPrint('[SyncRepo] Response Body: ${response.body}');
      throw SyncException(
        'Agent not found or not eligible',
        response.statusCode,
      );
    }

    final agent = AgentSyncModel.fromJson(jsonDecode(response.body));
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
    debugPrint('[SyncRepo] Response body: ${response.body}');
    if (response.statusCode != 200) {
      debugPrint('[SyncRepo] ❌ Failed to get sync status');
      throw SyncException('Failed to get sync status', response.statusCode);
    }
    final status = SyncStatusModel.fromJson(jsonDecode(response.body));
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
      throw SyncException('Failed to get locations', response.statusCode);
    }
    debugPrint('[SyncRepo] 📦 Locations raw response: ${response.body}');
    final data = LocationSyncResponse.fromJson(jsonDecode(response.body));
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
      throw SyncException('Failed to get service fields', response.statusCode);
    }
    debugPrint('[SyncRepo] 📦 Service fields raw response: ${response.body}');
    final data = ServiceSyncResponse.fromJson(jsonDecode(response.body));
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
        'Failed to get required documents',
        response.statusCode,
      );
    }
    debugPrint('[SyncRepo] 📦 Documents raw response: ${response.body}');
    final data = DocumentSyncResponse.fromJson(jsonDecode(response.body));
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
      throw SyncException('Failed to get crops', response.statusCode);
    }
    debugPrint('[SyncRepo] 📦 Crops raw response: ${response.body}');
    final data = CropSyncResponse.fromJson(jsonDecode(response.body));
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
        'Failed to push registration',
        response.statusCode,
        jsonDecode(response.body),
      );
    }
    return jsonDecode(response.body);
  }
}

class SyncException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic details;

  SyncException(this.message, [this.statusCode, this.details]);

  @override
  String toString() => 'SyncException: $message (status: $statusCode)';
}
