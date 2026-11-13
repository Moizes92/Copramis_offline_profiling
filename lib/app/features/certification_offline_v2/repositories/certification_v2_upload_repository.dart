import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:copramis_tool/app/core/config/environment_config.dart';
import 'package:copramis_tool/app/core/services/endpoints/api_endpoints.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';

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
    final response = await _withSessionRetry(
      token: token,
      userId: userId,
      contentType: 'application/json',
      request: (headers) => _client.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(body),
      ),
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
    Map<String, String> headers(String? accessToken) {
      final requestHeaders = <String, String>{
        'Authorization': 'Bearer $accessToken',
      };
      if (contentType != null) requestHeaders['Content-Type'] = contentType;
      if (userId != null && userId.isNotEmpty) {
        requestHeaders['X-User-Id'] = userId;
      }
      return requestHeaders;
    }

    final response = await request(headers(token));
    if (response.statusCode != 401) return response;

    debugPrint('🔐 [CertificationV2] 401 received; refreshing session');
    final refreshedToken = await _storage.forceRefreshToken();
    if (refreshedToken == null) return response;
    return request(headers(refreshedToken));
  }

  Map<String, dynamic> _decode(
    http.Response response,
    List<int> expected,
    String url,
  ) {
    final successful = expected.contains(response.statusCode);
    debugPrint(
      '${successful ? '✅' : '❌'} [CertificationV2] ${response.statusCode} ${response.reasonPhrase ?? ''} $url',
    );
    debugPrint('📥 [CertificationV2] Response: ${response.body}');
    if (!expected.contains(response.statusCode)) {
      throw CertificationV2UploadException(response.statusCode, response.body);
    }
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Expected certification v2 object response');
  }
}

class CertificationV2UploadException implements Exception {
  const CertificationV2UploadException(this.statusCode, this.body);
  final int statusCode;
  final String body;
}
