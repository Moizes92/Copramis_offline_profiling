import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/services/endpoints/api_endpoints.dart';
import 'package:copramis_tool/app/core/services/endpoints/api_logger.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/core/services/database/database_service.dart';

class CertificationV2UploadRepository {
  CertificationV2UploadRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  final _storage = SecureStorageService();

  String get _base => EnvironmentConfig.isPortalRealm
      ? ApiEndpoints.portal.certificationOfflineV2Base
      : ApiEndpoints.backoffice.certificationOfflineV2Base;

  Future<Map<String, dynamic>> submitProducer(Map<String, dynamic> batch) =>
      _post('$_base/uploads/producer', batch);

  Future<Map<String, dynamic>> corrections(
    String operationId, {
    int page = 0,
    int size = 25,
  }) async {
    final url = Uri.parse('$_base/corrections').replace(
      queryParameters: {
        'operationId': operationId,
        'page': '$page',
        'size': '$size',
      },
    );
    final response = await _withSessionRetry(
      token: await _storage.ensureValidToken(),
      userId: await _storage.getUserId(),
      request: (headers) => _client.get(url, headers: headers),
    );
    return _decode(response, const [200], url.toString(), fullResponse: true);
  }

  Future<Map<String, dynamic>> acknowledgeCorrection(String itemId) async {
    final url = Uri.parse(
      '$_base/corrections/${Uri.encodeComponent(itemId)}/acknowledgement',
    );
    final response = await _withSessionRetry(
      token: await _storage.ensureValidToken(),
      userId: await _storage.getUserId(),
      request: (headers) => _client.put(url, headers: headers),
    );
    return _decode(response, const [200], url.toString(), fullResponse: true);
  }

  Future<List<Map<String, dynamic>>> acknowledgeCorrections(
    List<String> itemIds,
  ) async {
    if (itemIds.isEmpty) return [];
    final ids = itemIds.toSet();
    final url = Uri.parse('$_base/corrections/acknowledgements');
    final response = await _withSessionRetry(
      token: await _storage.ensureValidToken(),
      userId: await _storage.getUserId(),
      contentType: 'application/json',
      request: (headers) => _client.put(
        url,
        headers: headers,
        body: jsonEncode({'itemIds': ids.toList()}),
      ),
    );
    ApiLogger.logResponse(
      'CertificationV2',
      response,
      maxBodyLength: ApiLogger.noTruncation,
    );
    if (response.statusCode != 200) {
      throw CertificationV2UploadException(
        response.statusCode,
        response.body,
        retryAfter: response.headers['retry-after'],
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List ||
        decoded.any((item) => item is! Map<String, dynamic>)) {
      throw const FormatException('Expected correction acknowledgement list');
    }
    final receipts = decoded.cast<Map<String, dynamic>>();
    final receivedIds = receipts.map((item) => item['itemId']).toSet();
    if (receipts.length != ids.length ||
        receivedIds.length != ids.length ||
        !receivedIds.containsAll(ids)) {
      throw const FormatException(
        'Correction acknowledgement IDs do not match request',
      );
    }
    return receipts;
  }

  Future<Map<String, dynamic>> submitWarehouse(Map<String, dynamic> batch) =>
      _post('$_base/uploads/warehouse', batch);

  Future<Map<String, dynamic>> status(String batchId) async {
    final token = await _storage.ensureValidToken();
    final userId = await _storage.getUserId();
    final url = '$_base/uploads/$batchId';
    debugPrint('🔁 [CertificationV2] Poll GET $url');
    debugPrint('👤 [CertificationV2] Caller: ${userId ?? 'unavailable'}');
    final response = await _withSessionRetry(
      token: token,
      userId: userId,
      request: (headers) => _client.get(Uri.parse(url), headers: headers),
    );
    return _decode(response, const [200], url);
  }

  /// Only an explicit 404 establishes that an uncertain upload is absent.
  Future<Map<String, dynamic>?> lookupByClientBatchId(
    String clientBatchId, {
    String? operationId,
  }) async {
    final url =
        Uri.parse(
          '$_base/uploads/${EnvironmentConfig.isPortalRealm ? 'by-client-batch-id' : 'my-receipt'}',
        ).replace(
          queryParameters: {
            'clientBatchId': clientBatchId,
            if (operationId != null && operationId.isNotEmpty)
              'operationId': operationId,
          },
        );
    final response = await _withSessionRetry(
      token: await _storage.ensureValidToken(),
      userId: await _storage.getUserId(),
      request: (headers) => _client.get(url, headers: headers),
    );
    if (response.statusCode == 404) return null;
    return _decode(response, const [200], url.toString());
  }

  Future<Map<String, dynamic>> _post(
    String url,
    Map<String, dynamic> body,
  ) async {
    final token = await _storage.ensureValidToken();
    final userId = await _storage.getUserId();
    debugPrint('🌐 [CertificationV2] POST $url');
    debugPrint('👤 [CertificationV2] Caller: ${userId ?? 'unavailable'}');
    debugPrint(
      '📤 [CertificationV2] Batch: ${body['clientBatchId'] ?? 'unknown'} · ${((body['items'] as List?)?.length ?? 0)} item(s)',
    );
    final uploadType = url.endsWith('/uploads/warehouse')
        ? 'Warehouse'
        : 'Producer';
    final encodedBody = jsonEncode(body);
    debugPrint('📦 [CertificationV2] $uploadType upload payload:');
    _debugPayload(jsonEncode(_shortenFileContent(body)));

    final response = await _withSessionRetry(
      token: token,
      userId: userId,
      contentType: 'application/json',
      request: (headers) =>
          _client.post(Uri.parse(url), headers: headers, body: encodedBody),
    );
    return _decode(response, const [200, 202], url);
  }

  Future<http.Response> _withSessionRetry({
    required String? token,
    required String? userId,
    required Future<http.Response> Function(Map<String, String> headers)
    request,
    String? contentType,
  }) async {
    final workspace = DatabaseService().activeWorkspaceId;
    void checkScope() {
      if (DatabaseService().activeWorkspaceId != workspace) {
        throw StateError('Account changed during certification request');
      }
    }

    Map<String, String> headers(String? accessToken) {
      final requestHeaders = <String, String>{
        'Authorization': 'Bearer $accessToken',
        'Accept': 'application/json',
      };
      if (contentType != null) requestHeaders['Content-Type'] = contentType;
      if (userId != null && userId.isNotEmpty) {
        requestHeaders['X-User-Id'] = userId;
      }
      return requestHeaders;
    }

    final response = await request(
      headers(token),
    ).timeout(const Duration(seconds: 30));
    checkScope();
    if (response.statusCode != 401) return response;

    debugPrint('🔐 [CertificationV2] 401 received; refreshing session');
    final refreshedToken = await _storage.forceRefreshToken();
    checkScope();
    if (refreshedToken == null) return response;
    final retried = await request(
      headers(refreshedToken),
    ).timeout(const Duration(seconds: 30));
    checkScope();
    return retried;
  }

  Map<String, dynamic> _decode(
    http.Response response,
    List<int> expected,
    String url, {
    bool fullResponse = false,
  }) {
    final successful = expected.contains(response.statusCode);
    debugPrint(
      '${successful ? '✅' : '❌'} [CertificationV2] ${response.statusCode} ${response.reasonPhrase ?? ''} $url',
    );
    if (fullResponse) {
      ApiLogger.logResponse(
        'CertificationV2',
        response,
        maxBodyLength: ApiLogger.noTruncation,
        maxBase64Length: 10,
      );
    } else {
      debugPrint('📥 [CertificationV2] Response: ${response.body}');
    }
    if (!expected.contains(response.statusCode)) {
      throw CertificationV2UploadException(
        response.statusCode,
        response.body,
        retryAfter: response.headers['retry-after'],
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Expected certification v2 object response');
  }

  /// Shorten encoded file content in a separate logging copy, including files
  /// nested inside farms, attributes and documents. The request stays intact.
  Object? _shortenFileContent(Object? value, [String? key]) {
    if (value is String &&
        key != null &&
        key.toLowerCase().contains('base64')) {
      return value.length > 5 ? '${value.substring(0, 5)}… [truncated]' : value;
    }
    if (value is Map) {
      return value.map(
        (k, v) => MapEntry(k, _shortenFileContent(v, k.toString())),
      );
    }
    if (value is List) {
      return value.map((item) => _shortenFileContent(item)).toList();
    }
    return value;
  }

  /// Keep each log entry small enough to avoid platform truncation.
  void _debugPayload(String payload) {
    const chunkSize = 800;
    final chunkCount = (payload.length / chunkSize).ceil();
    for (
      var start = 0, index = 1;
      start < payload.length;
      start += chunkSize, index++
    ) {
      final end = (start + chunkSize).clamp(0, payload.length);
      debugPrint(
        '📦 [CertificationV2] Payload chunk $index/$chunkCount: '
        '${payload.substring(start, end)}',
      );
    }
  }
}

class CertificationV2UploadException implements Exception {
  const CertificationV2UploadException(
    this.statusCode,
    this.body, {
    this.retryAfter,
  });
  final int statusCode;
  final String body;
  final String? retryAfter;
}
