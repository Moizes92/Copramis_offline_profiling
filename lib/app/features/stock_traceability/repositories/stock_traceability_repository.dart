import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:retry/retry.dart';

import '../../../core/services/endpoints/api_endpoints.dart';
import '../../../core/services/endpoints/api_logger.dart';
import '../../../core/services/storage/secure_storage_service.dart';

class StockTraceabilityRepository {
  StockTraceabilityRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  final _storage = SecureStorageService();
  static const _timeout = Duration(seconds: 45);

  Future<Map<String, String>> get _headers async {
    final token = await _storage.ensureValidToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<T> _retryRequest<T>(Future<T> Function() request) {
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

    final newToken = await _storage.forceRefreshToken();
    if (newToken == null) return response;

    return requestFn({
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $newToken',
    });
  }

  Future<List<Map<String, dynamic>>> getOfflineConfig() async {
    final json = await _getApiJson(
      ApiEndpoints.stockTraceability.eventOfflineConfig,
      fallbackMessage: 'Failed to pull offline stock configuration',
    );
    final data = json['data'];
    if (data is! List) {
      throw const StockTraceabilityException('Invalid offline configuration');
    }
    return data.whereType<Map<String, dynamic>>().toList();
  }

  Future<List<Map<String, dynamic>>> getBbtGrowers() async {
    final json = await _getApiJson(
      ApiEndpoints.stockTraceability.bbtGrowers,
      fallbackMessage: 'Failed to pull BBT growers',
      maxResponseLogLength: ApiLogger.noTruncation,
    );
    final data = json['data'];
    if (data is! List) {
      throw const StockTraceabilityException('Invalid BBT growers response');
    }
    return data.whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> pushCropEvent(
    Map<String, dynamic> payload,
  ) async {
    final url = ApiEndpoints.stockTraceability.cropEvents;
    final body = payload;

    ApiLogger.logRequest('StockTraceRepo', 'POST', url);

    final http.Response response;
    try {
      response = await _withTokenRetry(
        (headers) => _retryRequest(
          () => _client
              .post(Uri.parse(url), headers: headers, body: jsonEncode(body))
              .timeout(_timeout),
        ),
      );
    } on SocketException catch (e) {
      throw StockTraceabilityException('Network error: $e', 0, true);
    } on TimeoutException {
      throw const StockTraceabilityException('Request timed out', 0, true);
    }

    ApiLogger.logResponse('StockTraceRepo', response);

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw StockTraceabilityException(
        _extractErrorMessage(response.body) ?? 'Failed to push stock event',
        response.statusCode,
        response.statusCode >= 500,
      );
    }

    final json = _decodeJsonObject(response.body);
    if (json['success'] == false) {
      throw StockTraceabilityException(
        _extractErrorMessageFromJson(json) ?? 'Stock event was rejected',
        response.statusCode,
      );
    }

    return json;
  }

  Future<Map<String, dynamic>> _getApiJson(
    String url, {
    required String fallbackMessage,
    int maxResponseLogLength = ApiLogger.defaultMaxBodyLength,
  }) async {
    ApiLogger.logRequest('StockTraceRepo', 'GET', url);
    final http.Response response;
    try {
      response = await _withTokenRetry(
        (headers) => _retryRequest(
          () => _client.get(Uri.parse(url), headers: headers).timeout(_timeout),
        ),
      );
    } on SocketException catch (e) {
      throw StockTraceabilityException('Network error: $e', 0, true);
    } on TimeoutException {
      throw const StockTraceabilityException('Request timed out', 0, true);
    }

    ApiLogger.logResponse(
      'StockTraceRepo',
      response,
      maxBodyLength: maxResponseLogLength,
    );

    if (response.statusCode != 200) {
      throw StockTraceabilityException(
        _extractErrorMessage(response.body) ?? fallbackMessage,
        response.statusCode,
      );
    }

    final json = _decodeJsonObject(response.body);
    if (json['success'] == false) {
      throw StockTraceabilityException(
        _extractErrorMessageFromJson(json) ?? fallbackMessage,
        response.statusCode,
      );
    }
    return json;
  }

  Map<String, dynamic> _decodeJsonObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    throw const StockTraceabilityException('Invalid response from server');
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
    return null;
  }
}

class StockTraceabilityException implements Exception {
  const StockTraceabilityException(
    this.message, [
    this.statusCode,
    this.isRecoverable = false,
  ]);

  final String message;
  final int? statusCode;
  final bool isRecoverable;

  @override
  String toString() => message;
}
